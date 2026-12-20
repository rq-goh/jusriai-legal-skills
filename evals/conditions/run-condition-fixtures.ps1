# Phase 4 condition fixture runner.
#
# LOCAL REFERENCE TEST HARNESS ONLY. PowerShell is not the chosen production implementation
# language. Fixture bodies are canonical matter JSON; expected results live in sidecars.

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version 2.0

$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$root = Split-Path -Parent (Split-Path -Parent $here)
$enc  = New-Object System.Text.UTF8Encoding($false)

. (Join-Path $here 'condition-runner.ps1')

$modPath = Join-Path $root 'knowledge\shared\generation\condition-model.json'
$schPath = Join-Path $root 'knowledge\shared\schemas\matter.schema.json'
$calPath = Join-Path $root 'knowledge\shared\calculations\calculation.rules.json'

$pass = 0; $fail = 0
function Ok($m)  { Write-Host ("  [PASS] {0}" -f $m); $script:pass++ }
function Bad($m) { Write-Host ("  [FAIL] {0}" -f $m); $script:fail++ }
function HasP($o,$n) {
    if ($null -eq $o) { return $false }
    return (@($o.PSObject.Properties | ForEach-Object { $_.Name }) -contains $n)
}

Write-Host ''
Write-Host '========== PHASE 4 CONDITION FIXTURES =========='
$L = Import-ConditionModel -ModelPath $modPath -SchemaPath $schPath -CalculationRegistryPath $calPath
Write-Host ("Model loaded: {0} conditions, {1} branch chains, {2} operators" -f `
    $L.Model.conditions.Count, $L.Model.branch_chains.Count, $L.Operators.Count)

function Get-Fixtures($dir) {
    Get-ChildItem (Join-Path $here $dir) -Filter *.json |
        Where-Object { $_.Name -notlike '*.meta.json' } |
        Sort-Object Name
}

function Invoke-Fixture($file, $expectedDir) {
    $sc = $file.FullName -replace '\.json$', '.meta.json'
    if (-not (Test-Path $sc)) { Bad "$($file.Name): missing sidecar"; return }

    $meta = [System.IO.File]::ReadAllText($sc, $enc) | ConvertFrom-Json
    $issues = @()

    if ($meta.expected -ne $expectedDir) { $issues += "sidecar expected='$($meta.expected)' but directory implies '$expectedDir'" }
    if ($meta.fixture -ne $file.Name)    { $issues += 'sidecar fixture does not match file name' }
    if (-not $meta.document)             { $issues += 'sidecar has no document' }
    if (-not $meta.purpose)              { $issues += 'sidecar has no purpose' }

    $raw = [System.IO.File]::ReadAllText($file.FullName, $enc)
    if ($raw -match '"expect_' -or $raw -match '"purpose"') {
        $issues += 'test metadata present in the fixture body'
    }

    if ($issues.Count -gt 0) {
        Bad ("{0}: {1}" -f $file.Name, ($issues -join '; '))
        return
    }

    $matter = $raw | ConvertFrom-Json
    $bad = @()

    if (HasP $meta 'expect_conditions') {
        foreach ($e in $meta.expect_conditions.PSObject.Properties) {
            $r = Invoke-Condition $L $matter $e.Name
            if ($r.status -ne $e.Value) {
                $bad += "$($e.Name) is $($r.status), want $($e.Value)$(if($r.error){" [$($r.error)]"})"
            }
        }
    }

    if (HasP $meta 'expect_item_conditions') {
        foreach ($case in @($meta.expect_item_conditions)) {
            $id = [string]$case.condition_id
            $statuses = @($case.statuses)
            for ($i=0; $i -lt $statuses.Count; $i++) {
                $r = Invoke-Condition $L $matter $id -RepeatIndex $i
                if ($r.status -ne $statuses[$i]) {
                    $bad += "$id item[$i] is $($r.status), want $($statuses[$i])$(if($r.error){" [$($r.error)]"})"
                }
            }
        }
    }

    if (HasP $meta 'expect_chains') {
        foreach ($e in $meta.expect_chains.PSObject.Properties) {
            $r = Invoke-BranchChain $L $matter $e.Name
            if ($r.status -ne 'RESOLVED') {
                $bad += "$($e.Name) status $($r.status): $($r.error)"
            } elseif ($r.selected_branch -ne $e.Value) {
                $bad += "$($e.Name) selected '$($r.selected_branch)', want '$($e.Value)'"
            }
        }
    }

    if (HasP $meta 'expect_condition_errors') {
        foreach ($id in @($meta.expect_condition_errors)) {
            $r = Invoke-Condition $L $matter $id
            if ($r.status -ne 'ERROR') { $bad += "$id is $($r.status), want ERROR" }
        }
    }

    if (HasP $meta 'expect_chain_errors') {
        foreach ($id in @($meta.expect_chain_errors)) {
            $r = Invoke-BranchChain $L $matter $id
            if ($r.status -ne 'ERROR' -or $null -ne $r.selected_branch) {
                $bad += "$id is $($r.status), selected '$($r.selected_branch)', want ERROR with no branch"
            }
        }
    }

    if (HasP $meta 'expect_chain_unselected') {
        foreach ($id in @($meta.expect_chain_unselected)) {
            $r = Invoke-BranchChain $L $matter $id
            if ($r.status -ne 'RESOLVED') { $bad += "$id status $($r.status), want RESOLVED" }
            elseif ($null -ne $r.selected_branch) { $bad += "$id selected '$($r.selected_branch)', want none" }
        }
    }

    if (HasP $meta 'expect_document_condition_count') {
        $n = @($L.Model.conditions | Where-Object { $_.document -eq $meta.document }).Count +
             @($L.Model.branch_chains | Where-Object { $_.document -eq $meta.document }).Count
        if ($n -ne [int]$meta.expect_document_condition_count) {
            $bad += "$($meta.document) defines $n condition objects, want $($meta.expect_document_condition_count)"
        }
    }

    if ($bad.Count -eq 0) { Ok ("{0}  [{1}]" -f $file.Name, $meta.document) }
    else { Bad ("{0}  [{1}]: {2}" -f $file.Name, $meta.document, ($bad -join ' | ')) }
}

Write-Host ''
Write-Host '-- VALID fixtures'
foreach ($f in Get-Fixtures 'valid') { Invoke-Fixture $f 'valid' }

Write-Host ''
Write-Host '-- INVALID fixtures'
foreach ($f in Get-Fixtures 'invalid') { Invoke-Fixture $f 'invalid' }

# ---------------------------------------------------------- behavioural proofs ----

Write-Host ''
Write-Host '-- BEHAVIOURAL PROOFS'

function LoadM($rel) {
    return [System.IO.File]::ReadAllText((Join-Path $here $rel), $enc) | ConvertFrom-Json
}

# 1. F011 first-true-wins
$m = LoadM 'valid\f011-chain-first-branch-no-top.json'
$r = Invoke-BranchChain $L $m 'CHAIN-F011-C-10'
$ev = @($r.evaluated_conditions)
if ($r.selected_branch -eq 'F011-C-10.no_top' -and $ev.Count -eq 1) {
    Ok 'F011 ELSE IF: first TRUE branch wins and later branches are not selected'
} else {
    Bad ("F011 first-true-wins wrong: selected=$($r.selected_branch), evaluated=$($ev.Count)")
}

# 2. second and third branches require clean FALSE results before them
$m = LoadM 'valid\f011-chain-second-branch-vacant.json'
$r2 = Invoke-BranchChain $L $m 'CHAIN-F011-C-10'
$m = LoadM 'valid\f011-chain-third-branch-tenanted.json'
$r3 = Invoke-BranchChain $L $m 'CHAIN-F011-C-10'
if ($r2.selected_branch -eq 'F011-C-10.vacant' -and @($r2.evaluated_conditions).Count -eq 2 -and
    $r3.selected_branch -eq 'F011-C-10.tenanted' -and @($r3.evaluated_conditions).Count -eq 3) {
    Ok 'F011 ELSE IF: second and third branches are reached only after earlier FALSE branches'
} else {
    Bad 'F011 later-branch ordering is wrong'
}

# 3. no-ELSE chain errors on unknown input; it does not "cleanly" select nothing
$m = LoadM 'invalid\i02-chain-no-branch-matches.json'
$r = Invoke-BranchChain $L $m 'CHAIN-F011-C-10'
if ($r.status -eq 'ERROR' -and $null -eq $r.selected_branch) {
    Ok 'F011 no-ELSE chain: unresolved occupancy is ERROR, never a clean no-match'
} else {
    Bad ("F011 no-ELSE unknown input resolved as status=$($r.status), selected=$($r.selected_branch)")
}

# 4. earlier branch type error aborts and never falls through
$m = LoadM 'invalid\i07-chain-earlier-type-error.json'
$r = Invoke-BranchChain $L $m 'CHAIN-F011-C-10'
if ($r.status -eq 'ERROR' -and $null -eq $r.selected_branch) {
    Ok 'F011 ELSE IF: an earlier branch type error aborts the whole chain'
} else {
    Bad ("F011 chain did not abort on earlier error: status=$($r.status), selected=$($r.selected_branch)")
}

# 5. F010/F011 IF/ELSE chains select exactly one branch on valid input
$checks = @(
    @('valid\f010-tenanted.json','CHAIN-F010-C-12'),
    @('valid\f010-completion-n-weeks.json','CHAIN-F010-C-04'),
    @('valid\f011-completion-n-weeks.json','CHAIN-F011-C-05')
)
$badChain = @()
foreach ($x in $checks) {
    $rr = Invoke-BranchChain $L (LoadM $x[0]) $x[1]
    if ($rr.status -ne 'RESOLVED' -or @($rr.evaluated_conditions | Where-Object { $_.selected }).Count -ne 1) {
        $badChain += $x[1]
    }
}
if ($badChain.Count -eq 0) { Ok 'chains with ELSE select exactly one branch on valid input' }
else { Bad ("ELSE chain selection failed: {0}" -f ($badChain -join ', ')) }

# 6. F011 not_equals
$noTop = Invoke-Condition $L (LoadM 'valid\f011-not-equals-no-top.json') 'COND-F011-005'
$vacant = Invoke-Condition $L (LoadM 'valid\f011-chain-second-branch-vacant.json') 'COND-F011-005'
$unknown = Invoke-Condition $L (LoadM 'invalid\i01-not-equals-unanswered.json') 'COND-F011-005'
if ($noTop.status -eq 'FALSE' -and $vacant.status -eq 'TRUE' -and $unknown.status -eq 'ERROR') {
    Ok 'F011 !=: equal -> FALSE, different canonical value -> TRUE, unanswered -> ERROR'
} else {
    Bad ("F011 != wrong: no_top=$($noTop.status), vacant=$($vacant.status), unanswered=$($unknown.status)")
}

# 7. ANSWERED: numeric zero is present
$m = LoadM 'valid\f055-zero-amounts-are-answered.json'
$a = Invoke-Condition $L $m 'COND-F055-006'
$b = Invoke-Condition $L $m 'COND-F055-007'
if ($a.status -eq 'TRUE' -and $b.status -eq 'TRUE') {
    Ok 'ANSWERED: 0 and 0.00 are present, not falsey/unanswered'
} else { Bad "ANSWERED zero semantics wrong: commission=$($a.status), bills=$($b.status)" }

# 8. ANSWERED: boolean false is present (synthetic operator probe; no accepted condition uses ANSWERED on a boolean)
$m = [pscustomobject]@{ stakeholder_monies = [pscustomobject]@{ held_by_vendor_solicitors = $false } }
$t = [pscustomobject]@{ op='answered'; path='stakeholder_monies.held_by_vendor_solicitors' }
$tr = New-Object System.Collections.Generic.List[string]
try {
    $v = Test-ConditionTree $L $m $t $tr $null
    if ($v) { Ok 'ANSWERED: boolean false is still ANSWERED' } else { Bad 'ANSWERED treated boolean false as unanswered' }
} catch { Bad ("ANSWERED boolean-false probe errored: {0}" -f $_.Exception.Message) }

# 9. ANSWERED: absent/null/empty string are false
$st = @()
foreach ($f in @('valid\answered-absent-is-unanswered.json',
                  'invalid\answered-null-is-unanswered.json',
                  'valid\answered-empty-string-is-unanswered.json')) {
    $st += (Invoke-Condition $L (LoadM $f) 'COND-F010-004').status
}
if (@($st | Where-Object { $_ -ne 'FALSE' }).Count -eq 0) {
    Ok 'ANSWERED: absent, null and empty string are all unanswered'
} else { Bad ("ANSWERED absence semantics wrong: {0}" -f ($st -join ',')) }

# 10. repeat-item signature variants resolve per item, not from a global party value
$m = LoadM 'valid\f010-signature-party-types.json'
$v0 = Invoke-Condition $L $m 'INL-F010-015' -RepeatIndex 0
$v1 = Invoke-Condition $L $m 'INL-F010-015' -RepeatIndex 1
$p0 = Invoke-Condition $L $m 'INL-F010-016' -RepeatIndex 0
$p1 = Invoke-Condition $L $m 'INL-F010-016' -RepeatIndex 1
if ($v0.status -eq 'FALSE' -and $v1.status -eq 'TRUE' -and
    $p0.status -eq 'FALSE' -and $p1.status -eq 'TRUE') {
    Ok 'repeat-item conditions: individual/company signature wording resolves independently per item'
} else { Bad 'repeat-item party-type resolution is wrong' }

# 11. missing repeat-item index is an error
$r = Invoke-Condition $L $m 'INL-F010-015'
if ($r.status -eq 'ERROR') { Ok 'repeat-item condition without an item index fails closed' }
else { Bad "repeat-item condition without index returned $($r.status)" }

# 12. derived number-agreement flag must exist
$m = LoadM 'invalid\i04-missing-derived-value.json'
$r = Invoke-Condition $L $m 'INL-F010-003'
if ($r.status -eq 'ERROR' -and $r.error -match 'CALC-023|derived') {
    Ok 'derived dependency: missing CALC-023 flag is CONDITION_UNRESOLVED'
} else { Bad ("derived dependency did not fail as required: {0} {1}" -f $r.status,$r.error) }

# 13. strict runtime matter typing
$m = LoadM 'invalid\i03-wrong-value-type.json'
$r = Invoke-Condition $L $m 'COND-F010-002'
if ($r.status -eq 'ERROR') { Ok 'strict type: string "yes" is not coerced to boolean true' }
else { Bad "wrong-typed matter value was coerced/resolved as $($r.status)" }

# 14. equals and contains unresolved operands fail closed
$e = Invoke-Condition $L (LoadM 'invalid\i05-equals-unanswered.json') 'COND-F010-001'
$c = Invoke-Condition $L (LoadM 'invalid\i06-contains-unanswered.json') 'COND-F055-002'
if ($e.status -eq 'ERROR' -and $c.status -eq 'ERROR') {
    Ok 'non-ANSWERED operators: absent operands are ERROR, not FALSE'
} else { Bad "absent operand behaviour wrong: equals=$($e.status), contains=$($c.status)" }

# 15. F050 greater_than presentation gates
$m = LoadM 'valid\f050-whole-month-gates-positive.json'
$g1 = Invoke-Condition $L $m 'INL-F050-001'
$g2 = Invoke-Condition $L $m 'INL-F050-002'
$m0 = LoadM 'valid\f050-whole-month-gates-zero.json'
$z1 = Invoke-Condition $L $m0 'INL-F050-001'
$z2 = Invoke-Condition $L $m0 'INL-F050-002'
if ($g1.status -eq 'TRUE' -and $g2.status -eq 'TRUE' -and $z1.status -eq 'FALSE' -and $z2.status -eq 'FALSE') {
    Ok 'F050 greater_than: positive whole-month counts include the fragment; zero suppresses it'
} else { Bad "F050 greater_than results wrong: +[$($g1.status),$($g2.status)] 0[$($z1.status),$($z2.status)]" }

# 16. parent-gated maintenance inline condition is not evaluated when the row is excluded
$m = LoadM 'valid\f050-maintenance-parent-off.json'
$parent = Invoke-Condition $L $m 'COND-F050-004'
$child = Invoke-Condition $L $m 'INL-F050-002'
$cmeta = $L.Model.conditions | Where-Object { $_.condition_id -eq 'INL-F050-002' } | Select-Object -First 1
if ($parent.status -eq 'FALSE' -and $cmeta.parent_condition_id -eq 'COND-F050-004' -and $child.status -eq 'ERROR') {
    Ok 'parent gate: excluded F050 maintenance row prevents evaluation of its unavailable derived child variant'
} else { Bad "parent-gate contract wrong: parent=$($parent.status), direct child=$($child.status)" }

# 17. greater_than refuses a wrong-typed derived value
$m = LoadM 'invalid\i10-greater-than-wrong-type.json'
$r = Invoke-Condition $L $m 'INL-F050-001'
if ($r.status -eq 'ERROR') { Ok 'greater_than: string whole_months is ERROR, not numerically coerced' }
else { Bad "greater_than coerced wrong-typed operand to $($r.status)" }

# 18. VAL-S20 capability-only operators: less_than and OR
$m = LoadM 'valid\f050-whole-month-gates-zero.json'
$lt = [pscustomobject]@{ op='less_than'; path='apportionments.property_tax.whole_months'; value=1 }
$tr = New-Object System.Collections.Generic.List[string]
try {
    $lv = Test-ConditionTree $L $m $lt $tr $null
    if ($lv) { Ok 'VAL-S20 capability: typed less_than executes correctly' } else { Bad 'less_than capability returned FALSE unexpectedly' }
} catch { Bad ("less_than capability errored: {0}" -f $_.Exception.Message) }

$orMatter = [pscustomobject]@{ property=[pscustomobject]@{ use_type='residential'; building_type='flat' } }
$orTree = [pscustomobject]@{
    op='or'
    conditions=@(
        [pscustomobject]@{op='equals';path='property.use_type';value='residential'},
        [pscustomobject]@{op='equals';path='property.building_type';value='landed'}
    )
}
$tr = New-Object System.Collections.Generic.List[string]
try {
    $ov = Test-ConditionTree $L $orMatter $orTree $tr $null
    if ($ov) { Ok 'VAL-S20 capability: OR executes correctly on typed operands' } else { Bad 'OR capability returned FALSE unexpectedly' }
} catch { Bad ("OR capability errored: {0}" -f $_.Exception.Message) }

# OR is deliberately fail-closed: an early TRUE cannot hide an unresolved later operand.
$orIncomplete = [pscustomobject]@{ property=[pscustomobject]@{ use_type='residential' } }
$tr = New-Object System.Collections.Generic.List[string]
try {
    $null = Test-ConditionTree $L $orIncomplete $orTree $tr $null
    Bad 'OR short-circuited and hid an unresolved later operand'
} catch [ConditionError] {
    Ok 'OR fail-closed: an unresolved sibling is not hidden by an earlier TRUE'
}

# 19. no condition re-counts parties; number agreement uses CALC-023 flags
$badCounts = @()
foreach ($cnd in $L.Model.conditions) {
    foreach ($p in @($cnd.paths_consumed)) {
        if ($p -eq 'vendors.count' -or $p -eq 'purchasers.count') { $badCounts += "$($cnd.condition_id):$p" }
    }
}
if ($badCounts.Count -eq 0) { Ok 'number agreement uses is_plural flags rather than re-counting parties' }
else { Bad ("conditions consume count fields: {0}" -f ($badCounts -join ', ')) }

# 16. F060 defines zero condition objects
$n = @($L.Model.conditions | Where-Object { $_.document -eq 'F060' }).Count +
     @($L.Model.branch_chains | Where-Object { $_.document -eq 'F060' }).Count
if ($n -eq 0) { Ok 'F060 defines zero content conditions and zero branch chains' }
else { Bad "F060 defines $n condition objects" }

# 17. no legacy field name is executable
$legacy = @('PropType','PropFlatType','PropVacancy','VenNumber','PurNumber','RdemptionType',
            'AgentCommission','AgentName','NomineeType','FurnitureIncluded','OptionStakeholdingType',
            'VenSolBills','PropTaxDeduction','CompletionDateScheduled','VenType','PurType')
$exec = @()
function ScanTree($t,$who) {
    if ($null -eq $t) { return }
    if (HasP $t 'path') {
        foreach ($lf in $legacy) {
            if ([string]$t.path -ceq $lf) { $script:exec += "$who -> $($t.path)" }
        }
    }
    if (HasP $t 'conditions') { foreach ($s in @($t.conditions)) { ScanTree $s $who } }
}
foreach ($cnd in $L.Model.conditions) { ScanTree $cnd.expression $cnd.condition_id }
foreach ($ch in $L.Model.branch_chains) {
    foreach ($br in @($ch.branches)) { if ((HasP $br 'when') -and $null -ne $br.when) { ScanTree $br.when $br.branch_id } }
}
if ($exec.Count -eq 0) { Ok 'no legacy field name appears as an executable condition path' }
else { Bad ("legacy names executable: {0}" -f ($exec -join ', ')) }

# ------------------------------------------------------------ negative controls ----

Write-Host ''
Write-Host '-- HARNESS NEGATIVE CONTROLS'
$tmp = Join-Path $env:TEMP ("cond-neg-" + $PID)
if (-not (Test-Path $tmp)) { New-Item -ItemType Directory -Path $tmp | Out-Null }

function Test-Rejected($label, $mutate, $expectMatch) {
    $mod = [System.IO.File]::ReadAllText($modPath, $enc) | ConvertFrom-Json
    & $mutate $mod
    $p = Join-Path $tmp ("mod-" + ($label -replace '[^a-zA-Z0-9]','-') + '.json')
    [System.IO.File]::WriteAllText($p, ($mod | ConvertTo-Json -Depth 40), $enc)
    try {
        Import-ConditionModel -ModelPath $p -SchemaPath $schPath -CalculationRegistryPath $calPath | Out-Null
        Bad ("{0}: mutated model was ACCEPTED" -f $label)
    } catch {
        if ($_.Exception.Message -match $expectMatch) { Ok ("{0} rejected: {1}" -f $label, $_.Exception.Message) }
        else { Bad ("{0}: rejected for wrong reason: {1}" -f $label, $_.Exception.Message) }
    }
}
function FindC($m,$id) { return ($m.conditions | Where-Object { $_.condition_id -eq $id } | Select-Object -First 1) }
function FindCh($m,$id) { return ($m.branch_chains | Where-Object { $_.chain_id -eq $id } | Select-Object -First 1) }

Test-Rejected 'unknown operator' {
    param($m) (FindC $m 'COND-F010-001').expression.op = 'matches_regex'
} 'unknown operator'

Test-Rejected 'unknown canonical path' {
    param($m) (FindC $m 'COND-F010-001').expression.path = 'property.not_a_field'
} 'not addressable'

Test-Rejected 'malformed tree' {
    param($m) (FindC $m 'COND-F010-001').expression.PSObject.Properties.Remove('op')
} "no 'op'"

Test-Rejected 'wrong enum literal case' {
    param($m) (FindC $m 'COND-F010-001').expression.value = 'Commercial'
} 'not a valid canonical value'

Test-Rejected 'string enum compared to boolean' {
    param($m) (FindC $m 'COND-F010-001').expression.value = $true
} 'expects string'

Test-Rejected 'boolean compared to string' {
    param($m) (FindC $m 'COND-F010-002').expression.value = 'true'
} 'expects boolean'

Test-Rejected 'numeric compared to string' {
    param($m)
    $c = FindC $m 'COND-F010-001'
    $c.expression.path = 'agent.commission_amount'
    $c.expression.value = '10'
} 'expects number'

Test-Rejected 'greater_than literal has wrong type' {
    param($m) (FindC $m 'INL-F050-001').expression.value = '0'
} 'expects integer'

Test-Rejected 'ANSWERED collection semantics are undefined in v1.0' {
    param($m) (FindC $m 'COND-F010-004').expression.path = 'redemption.types'
} 'ANSWERED on a collection path'

Test-Rejected 'unknown calculation dependency' {
    param($m) (FindC $m 'INL-F010-003').derived_dependencies = @('CALC-999')
} 'unknown calculation'

Test-Rejected 'and with one child' {
    param($m) $c=FindC $m 'COND-F010-003'; $c.expression.conditions=@($c.expression.conditions[0])
} 'at least two'

Test-Rejected 'or with one child' {
    param($m)
    $c=FindC $m 'COND-F010-003'
    $c.expression.op='or'
    $c.expression.conditions=@($c.expression.conditions[0])
} 'at least two'

Test-Rejected 'duplicate condition ID' {
    param($m) $m.conditions[1].condition_id = $m.conditions[0].condition_id
} 'duplicate condition ID'

Test-Rejected 'duplicate branch ID' {
    param($m) $ch=FindCh $m 'CHAIN-F011-C-10'; $ch.branches[1].branch_id=$ch.branches[0].branch_id
} 'duplicate branch ID'

Test-Rejected 'two ELSE branches' {
    param($m)
    $ch=FindCh $m 'CHAIN-F010-C-12'
    $extra=[pscustomobject]@{branch_id='extra';when=$null;is_else=$true;purpose='x'}
    $ch.branches=@($ch.branches[0],$extra,$ch.branches[1])
} 'ELSE branch that is not last|ELSE branches'

Test-Rejected 'ELSE not last' {
    param($m) $ch=FindCh $m 'CHAIN-F010-C-12'; $ch.branches=@($ch.branches[1],$ch.branches[0])
} 'ELSE branch that is not last'

Test-Rejected 'branch missing condition' {
    param($m) $ch=FindCh $m 'CHAIN-F011-C-10'; $ch.branches[0].when=$null
} 'has no condition and is not marked as ELSE'

Test-Rejected 'legacy field executable' {
    param($m) (FindC $m 'COND-F010-001').expression.path='PropType'
} 'not addressable'

Test-Rejected 'global condition uses repeat path' {
    param($m)
    $c=FindC $m 'COND-F010-001'
    $c.expression.path='vendors.entries[].party_type'
    $c.expression.value='company'
} 'global but consumes repeat-item path'

Test-Rejected 'repeat condition lacks collection' {
    param($m) (FindC $m 'INL-F010-015').PSObject.Properties.Remove('repeat_collection')
} 'has no repeat_collection'

Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue

Write-Host ''
Write-Host ("TOTAL: {0} checks, {1} passed, {2} failed" -f ($pass + $fail), $pass, $fail)
Write-Host 'SCOPE: local reference harness; PowerShell is not the production implementation language.'
if ($fail -gt 0) { exit 1 } else { exit 0 }
