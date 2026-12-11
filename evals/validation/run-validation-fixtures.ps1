# Phase 2 validation fixture runner.
#
# LOCAL REFERENCE TEST HARNESS ONLY. Demonstrates validation.rules.json semantics on this
# machine. PowerShell is not the chosen production implementation language and nothing about
# the production runtime follows from this script.
#
# Fixture .json files are pure canonical matter JSON, carrying no test-only properties, so the
# Phase 1 schema validator can also be pointed at them. Test metadata lives in a paired
# <fixture>.meta.json sidecar naming the document, the phase, and for an invalid fixture the
# exact VAL IDs that must fire.
#
# An invalid fixture must fail for its intended rules and for NOTHING ELSE: the fired ID set is
# compared for equality, so a spurious extra failure fails the fixture.
#
# Section 2 runs harness negative controls against deliberately corrupted registry copies,
# proving the runner itself fails closed. Those copies are written to the temp directory and
# never into the repository.

$ErrorActionPreference = 'Stop'
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$root = Split-Path -Parent (Split-Path -Parent $here)

. (Join-Path $here 'validation-runner.ps1')

$regPath = Join-Path $root 'knowledge\shared\validation\validation.rules.json'
$schPath = Join-Path $root 'knowledge\shared\schemas\matter.schema.json'

$pass = 0; $fail = 0
function Ok($msg)   { Write-Host ("  [PASS] {0}" -f $msg); $script:pass++ }
function Bad($msg)  { Write-Host ("  [FAIL] {0}" -f $msg); $script:fail++ }

Write-Host ''
Write-Host '========== PHASE 2 VALIDATION FIXTURES =========='

$loaded = Import-ValidationRegistry -RegistryPath $regPath -SchemaPath $schPath
Write-Host ''
Write-Host ("Registry loaded: {0} rules, {1} operators" -f $loaded.Registry.rules.Count, @($loaded.Registry.operators.PSObject.Properties.Name).Count)

function Get-Fixtures($dir) {
    Get-ChildItem (Join-Path $here $dir) -Filter *.json |
        Where-Object { $_.Name -notlike '*.meta.json' } | Sort-Object Name
}

function Invoke-Fixture($file, $expectedDir) {
    $sidecarPath = $file.FullName -replace '\.json$', '.meta.json'
    if (-not (Test-Path $sidecarPath)) { Bad "$($file.Name): missing sidecar"; return }
    $meta = Get-Content $sidecarPath -Raw | ConvertFrom-Json

    # sidecar hygiene
    $issues = @()
    if ($meta.expected -ne $expectedDir)  { $issues += "sidecar expected='$($meta.expected)' but directory implies '$expectedDir'" }
    if ($meta.fixture  -ne $file.Name)    { $issues += "sidecar fixture='$($meta.fixture)' does not match" }
    if (-not $meta.document)              { $issues += 'sidecar has no document' }
    if (-not $meta.phase)                 { $issues += 'sidecar has no phase' }
    if (-not $meta.purpose)               { $issues += 'sidecar has no purpose' }
    if ($expectedDir -eq 'invalid' -and @($meta.expected_rules).Count -eq 0) { $issues += 'invalid fixture names no expected_rules' }
    # fixture bodies must stay pure canonical matter JSON
    $raw = Get-Content $file.FullName -Raw
    if ($raw -match '"_') { $issues += 'test-only property present in fixture body' }
    if ($issues.Count -gt 0) { Bad ("{0}: {1}" -f $file.Name, ($issues -join '; ')); return }

    $matter = Get-Content $file.FullName -Raw | ConvertFrom-Json
    # available_calculations is synthetic calculated state for the CALC_DEPENDENT stage.
    # No formula is evaluated here; Phase 2 implements no calculations.
    $calcs = @()
    if ($meta.PSObject.Properties.Name -contains 'available_calculations') {
        $calcs = @($meta.available_calculations | Where-Object { $_ })
    }
    $result = Invoke-Validation -Loaded $loaded -Matter $matter -Document $meta.document -Phase $meta.phase -AvailableCalculations $calcs

    $fired = @($result.failures | ForEach-Object { $_.validation_id } | Sort-Object -Unique)

    if ($expectedDir -eq 'valid') {
        if ($result.valid -and $fired.Count -eq 0) {
            Ok ("{0}  [{1}/{2}]" -f $file.Name, $meta.document, $meta.phase)
        } else {
            Bad ("{0}  [{1}/{2}] expected no failures, got: {3}" -f $file.Name, $meta.document, $meta.phase,
                 (($result.failures | ForEach-Object { "$($_.validation_id) $($_.message)" }) -join ' | '))
        }
        return
    }

    $want = @($meta.expected_rules | Sort-Object -Unique)
    if ($result.valid) {
        Bad ("{0}  [{1}/{2}] expected {3} but nothing fired" -f $file.Name, $meta.document, $meta.phase, ($want -join ','))
        return
    }
    if (($fired -join ',') -ne ($want -join ',')) {
        Bad ("{0}  [{1}/{2}] expected exactly [{3}], fired [{4}]" -f $file.Name, $meta.document, $meta.phase, ($want -join ','), ($fired -join ','))
        return
    }
    $n = @($result.failures).Count
    $cats = @($result.failures | ForEach-Object { $_.category } | Sort-Object -Unique) -join ','
    Ok ("{0}  [{1}/{2}] -> {3} ({4} failure(s), {5})" -f $file.Name, $meta.document, $meta.phase, ($fired -join ','), $n, $cats)
}

Write-Host ''
Write-Host '-- VALID fixtures: expect NO failures'
foreach ($f in Get-Fixtures 'valid')   { Invoke-Fixture $f 'valid' }

Write-Host ''
Write-Host '-- INVALID fixtures: expect exactly their intended rule(s)'
foreach ($f in Get-Fixtures 'invalid') { Invoke-Fixture $f 'invalid' }

# ---------------------------------------------------------- behavioural proofs ----
# Assertions about runner behaviour that no single fixture verdict expresses.

Write-Host ''
Write-Host '-- BEHAVIOURAL PROOFS'

$m = Get-Content (Join-Path $here 'invalid\f010-multiple-missing-fields.json') -Raw | ConvertFrom-Json
$r = Invoke-Validation -Loaded $loaded -Matter $m -Document 'F010' -Phase 'PRE_CALC'
if (@($r.failures).Count -ge 3) { Ok ("all missing fields reported together ({0} failures in one result)" -f @($r.failures).Count) }
else { Bad ("expected 3 or more failures in one result, got {0}" -f @($r.failures).Count) }

$m = Get-Content (Join-Path $here 'invalid\f010-unresolved-occupancy-gate.json') -Raw | ConvertFrom-Json
$r = Invoke-Validation -Loaded $loaded -Matter $m -Document 'F010' -Phase 'PRE_CALC'
$gate = @($r.failures | Where-Object { $_.category -eq 'CONDITION_UNRESOLVED' })
$tenancyLeak = @($r.failures | Where-Object { ($_.paths -join ',') -like '*tenancy.*' })
if ($gate.Count -ge 1 -and $tenancyLeak.Count -eq 0) { Ok ("unresolved gate reported as CONDITION_UNRESOLVED, no tenancy cascade (gated_rule={0})" -f $gate[0].gated_rule) }
else { Bad ("gate handling wrong: {0} gate failure(s), {1} tenancy failure(s)" -f $gate.Count, $tenancyLeak.Count) }

$m = Get-Content (Join-Path $here 'valid\f050-no-mcst.json') -Raw | ConvertFrom-Json
$r = Invoke-Validation -Loaded $loaded -Matter $m -Document 'F050' -Phase 'PRE_CALC'
$mcstLeak = @($r.failures | Where-Object { ($_.paths -join ',') -like '*maintenance*' })
if ($mcstLeak.Count -eq 0) { Ok 'a false gate answer deactivates its branch; maintenance fields not demanded' }
else { Bad 'a false gate answer wrongly demanded its branch fields' }

$m = Get-Content (Join-Path $here 'valid\f055-precalc-ignores-postcalc-values.json') -Raw | ConvertFrom-Json
$r = Invoke-Validation -Loaded $loaded -Matter $m -Document 'F055' -Phase 'PRE_CALC'
$postIds = @('VAL-S17','VAL-D07','VAL-D08')
$early = @($r.failures | Where-Object { $postIds -contains $_.validation_id })
if ($early.Count -eq 0) { Ok 'post-calculation rules do not fire in PRE_CALC' }
else { Bad ("post-calculation rules fired early: {0}" -f (($early | ForEach-Object { $_.validation_id }) -join ',')) }

$r2 = Invoke-Validation -Loaded $loaded -Matter $m -Document 'F055' -Phase 'POST_CALC'
$late = @($r2.failures | Where-Object { $postIds -contains $_.validation_id } | ForEach-Object { $_.validation_id } | Sort-Object -Unique)
if ($late.Count -ge 2) { Ok ("the same matter does fail POST_CALC: {0}" -f ($late -join ',')) }
else { Bad 'post-calculation rules did not fire in POST_CALC either' }

$m = Get-Content (Join-Path $here 'valid\f060-blanks-absent.json') -Raw | ConvertFrom-Json
$r = Invoke-Validation -Loaded $loaded -Matter $m -Document 'F060' -Phase 'PRE_CALC'
if ($r.valid) { Ok 'F060 manual blanks are not required inputs; the document validates complete' }
else { Bad ("F060 wrongly blocked: {0}" -f (($r.failures | ForEach-Object { $_.message }) -join ' | ')) }

$m = Get-Content (Join-Path $here 'invalid\f055-different-mortgagees.json') -Raw | ConvertFrom-Json
$r = Invoke-Validation -Loaded $loaded -Matter $m -Document 'F050' -Phase 'PRE_CALC'
$d03 = @($r.failures | Where-Object { $_.validation_id -eq 'VAL-D03' })
if ($d03.Count -eq 0) { Ok 'VAL-D03 is scoped to F055 and does not fire for F050' }
else { Bad 'VAL-D03 fired for F050' }

$m = Get-Content (Join-Path $here 'invalid\f010-single-missing-field.json') -Raw | ConvertFrom-Json
$r = Invoke-Validation -Loaded $loaded -Matter $m -Document 'F010' -Phase 'PRE_CALC'
$f = @($r.failures)[0]
$shape = ($null -ne $f.validation_id) -and ($null -ne $f.category) -and ($null -ne $f.document) -and
         (@($f.paths).Count -gt 0) -and ($null -ne $f.message) -and ($null -ne $f.source.rule) -and
         (@($f.source.source_refs).Count -gt 0)
if ($shape) { Ok 'every failure carries id, category, document, paths, message and source trace' }
else { Bad 'failure object is missing required fields of the error contract' }

# ------------------------------------------------- baseline requirement tests ----
# The runtime must be able to answer "what does Fxxx need?" from the registry alone.

Write-Host ''
Write-Host '-- BASELINE DOCUMENT REQUIREMENTS'

$empty = [pscustomobject]@{ schema_version = '1.0.0' }
foreach ($doc in @('F010','F011','F050','F055','F060')) {
    $req  = $loaded.Registry.document_requirements.$doc
    $want = @($req.unconditional).Count + @($req.either_of).Count
    $r    = Get-MissingInputs -Loaded $loaded -Matter $empty -Document $doc
    $base = @($r.missing | Where-Object { $_.origin -eq 'baseline' })
    if ($base.Count -eq $want) { Ok ("{0} baseline: an empty matter reports all {1} baseline inputs as missing" -f $doc, $want) }
    else { Bad ("{0} baseline: expected {1} baseline items, got {2}" -f $doc, $want, $base.Count) }
}

# a complete matter has no baseline gaps
$m = Get-Content (Join-Path $here 'valid\f010-complete.json') -Raw | ConvertFrom-Json
$r = Get-MissingInputs -Loaded $loaded -Matter $m -Document 'F010'
if ($r.complete) { Ok 'a complete F010 matter reports no missing inputs at all' }
else { Bad ("complete F010 still reports missing: {0}" -f (($r.missing | ForEach-Object { $_.path }) -join ', ')) }

# baseline and conditional are returned together, in one set
$m = Get-Content (Join-Path $here 'valid\f050-complete.json') -Raw | ConvertFrom-Json
$m.property.use_type = 'commercial'          # activates VAL-S11 (conditional)
$m.property.PSObject.Properties.Remove('annual_value')   # removes a baseline input
$r = Get-MissingInputs -Loaded $loaded -Matter $m -Document 'F050'
$hasBase = @($r.missing | Where-Object { $_.origin -eq 'baseline'    -and $_.path -eq 'property.annual_value' }).Count -eq 1
$hasCond = @($r.missing | Where-Object { $_.origin -eq 'conditional' -and $_.path -eq 'gst.rate_percent' }).Count -eq 1
if ($hasBase -and $hasCond) { Ok ("baseline and active conditional inputs are returned together ({0} items, both origins)" -f @($r.missing).Count) }
else { Bad ("expected both origins; got: {0}" -f (($r.missing | ForEach-Object { "$($_.origin):$($_.path)" }) -join ', ')) }

# an inactive branch contributes nothing to the missing set
$m = Get-Content (Join-Path $here 'valid\f050-complete.json') -Raw | ConvertFrom-Json
$r = Get-MissingInputs -Loaded $loaded -Matter $m -Document 'F050'
$inactive = @($r.missing | Where-Object { $_.path -like 'tenancy.*' -or $_.path -like '*maintenance*' -or $_.path -eq 'gst.rate_percent' })
if ($inactive.Count -eq 0) { Ok 'inactive branches (tenancy, MCST, commercial GST) contribute nothing to the missing set' }
else { Bad ("inactive branch fields demanded: {0}" -f (($inactive | ForEach-Object { $_.path }) -join ', ')) }

# ------------------------------------------------------- over-questioning guards ----
Write-Host ''
Write-Host '-- OVER-QUESTIONING GUARDS'

# field_dependencies is documentation metadata. VAL-S19 lists agent.commission_amount, and that
# must never cause F055 to ask for it: its absence is valid and suppresses the deduction row.
$m = Get-Content (Join-Path $here 'valid\f055-complete.json') -Raw | ConvertFrom-Json
$r = Get-MissingInputs -Loaded $loaded -Matter $m -Document 'F055'
$agentAsked = @($r.missing | Where-Object { $_.path -like 'agent.*' })
$s19 = $loaded.Registry.rules | Where-Object { $_.id -eq 'VAL-S19' }
$s19listsIt = @($s19.field_dependencies) -contains 'agent.commission_amount'
if ($s19listsIt -and $agentAsked.Count -eq 0) { Ok 'VAL-S19 lists agent.commission_amount as a field dependency, yet F055 never requests it' }
else { Bad ("agent fields requested for F055: {0} (S19 lists it: {1})" -f (($agentAsked | ForEach-Object { $_.path }) -join ', '), $s19listsIt) }

# the same for the other presence-gated F055 deduction
$billsAsked = @($r.missing | Where-Object { $_.path -eq 'completion.vendor_solicitor_bills_amount' })
if ($billsAsked.Count -eq 0) { Ok 'the presence-gated solicitor-bills amount is not requested when absent' }
else { Bad 'solicitor-bills amount wrongly requested' }

# no rule-level field_dependencies union may leak into a missing-input set
$m = Get-Content (Join-Path $here 'valid\f010-complete.json') -Raw | ConvertFrom-Json
$r = Get-MissingInputs -Loaded $loaded -Matter $m -Document 'F010'
$allDeps = @($loaded.Registry.rules | ForEach-Object { $_.field_dependencies } | Where-Object { $_ } | Sort-Object -Unique)
$leak = @($r.missing | Where-Object { $_.origin -eq 'documentation' })
if ($r.complete -and $leak.Count -eq 0) { Ok ("no missing input originates from the {0} documented field_dependencies" -f $allDeps.Count) }
else { Bad 'field_dependencies leaked into the missing-input set' }

# F060 manual blanks are never requested, from any source
$m = Get-Content (Join-Path $here 'valid\f060-blanks-absent.json') -Raw | ConvertFrom-Json
$r = Get-MissingInputs -Loaded $loaded -Matter $m -Document 'F060'
$d10 = $loaded.Registry.rules | Where-Object { $_.id -eq 'VAL-D10' }
$blankAsked = @()
foreach ($item in $r.missing) { foreach ($b in $d10.manual_blank_labels) { if ($item.path -like "*$b*") { $blankAsked += $item.path } } }
if ($r.complete -and $blankAsked.Count -eq 0) { Ok 'F060 requests none of its eight manual blanks, and validates complete' }
else { Bad ("F060 requested: {0}" -f (($r.missing | ForEach-Object { $_.path }) -join ', ')) }

# ------------------------------------------------- calculation-dependent schedule ----
Write-Host ''
Write-Host '-- CALCULATION-DEPENDENT SCHEDULING'

# A. VAL-S08 does not execute before CALC-006 is available
$m = Get-Content (Join-Path $here 'invalid\f010-deposit-invariant.json') -Raw | ConvertFrom-Json
$r = Invoke-Validation -Loaded $loaded -Matter $m -Document 'F010' -Phase 'CALC_DEPENDENT' -AvailableCalculations @()
$fired    = @($r.failures | Where-Object { $_.validation_id -eq 'VAL-S08' })
$deferred = @($r.deferred | Where-Object { $_.validation_id -eq 'VAL-S08' })
if ($fired.Count -eq 0 -and $deferred.Count -eq 1) { Ok ("A. VAL-S08 does not execute before CALC-006; it is deferred awaiting [{0}]" -f ($deferred[0].awaiting -join ',')) }
else { Bad ("A. VAL-S08 scheduling wrong: {0} failure(s), {1} deferred" -f $fired.Count, $deferred.Count) }

# B. VAL-S08 executes once CALC-006 is supplied
$r = Invoke-Validation -Loaded $loaded -Matter $m -Document 'F010' -Phase 'CALC_DEPENDENT' -AvailableCalculations @('CALC-006')
$fired = @($r.failures | Where-Object { $_.validation_id -eq 'VAL-S08' })
if ($fired.Count -eq 1 -and @($r.deferred).Count -eq 0) { Ok 'B. VAL-S08 executes once CALC-006 is supplied, and catches the discrepancy' }
else { Bad ("B. VAL-S08 did not execute with CALC-006 available: {0} failure(s), {1} deferred" -f $fired.Count, @($r.deferred).Count) }

# C. VAL-S15 does not execute before CALC-009/CALC-010 are available
$m = Get-Content (Join-Path $here 'invalid\f050-apportionment-b-before-a.json') -Raw | ConvertFrom-Json
$r = Invoke-Validation -Loaded $loaded -Matter $m -Document 'F050' -Phase 'CALC_DEPENDENT' -AvailableCalculations @('CALC-009')
$fired    = @($r.failures | Where-Object { $_.validation_id -eq 'VAL-S15' })
$deferred = @($r.deferred | Where-Object { $_.validation_id -eq 'VAL-S15' })
if ($fired.Count -eq 0 -and $deferred.Count -eq 1 -and (@($deferred[0].awaiting) -contains 'CALC-010')) {
    Ok 'C. VAL-S15 does not execute with only CALC-009 available; it awaits CALC-010'
} else { Bad ("C. VAL-S15 scheduling wrong: {0} failure(s), {1} deferred" -f $fired.Count, $deferred.Count) }

# D. VAL-S15 blocks CALC-012 before downstream apportionment proceeds
$r = Invoke-Validation -Loaded $loaded -Matter $m -Document 'F050' -Phase 'CALC_DEPENDENT' -AvailableCalculations @('CALC-009','CALC-010')
$fired = @($r.failures | Where-Object { $_.validation_id -eq 'VAL-S15' })
if ($fired.Count -eq 1 -and (@($r.blocked_calculations) -contains 'CALC-012')) {
    Ok ("D. VAL-S15 fails and blocks CALC-012 before apportionment proceeds (category {0})" -f $fired[0].category)
} else { Bad ("D. VAL-S15 did not block CALC-012: fired={0} blocked=[{1}]" -f $fired.Count, (@($r.blocked_calculations) -join ',')) }

# D2. a still-deferred gate also blocks what it gates: the graph must not run past it
$r = Invoke-Validation -Loaded $loaded -Matter $m -Document 'F050' -Phase 'CALC_DEPENDENT' -AvailableCalculations @()
if (@($r.blocked_calculations) -contains 'CALC-012') { Ok 'D2. a deferred VAL-S15 still blocks CALC-012; the graph cannot run past an unevaluated gate' }
else { Bad 'D2. a deferred gate failed to block its downstream calculation' }

# D3. the valid boundary case releases the block
$m = Get-Content (Join-Path $here 'valid\f050-apportionment-boundary-equal.json') -Raw | ConvertFrom-Json
$r = Invoke-Validation -Loaded $loaded -Matter $m -Document 'F050' -Phase 'CALC_DEPENDENT' -AvailableCalculations @('CALC-009','CALC-010')
if ($r.valid -and @($r.blocked_calculations).Count -eq 0) { Ok 'D3. [B] = [A] passes and blocks nothing, so CALC-012 may proceed' }
else { Bad 'D3. the boundary case wrongly blocked the calculation graph' }

# E. POST_CALC rules run only after the completed graph, never in the earlier stages
$m = Get-Content (Join-Path $here 'valid\f055-precalc-ignores-postcalc-values.json') -Raw | ConvertFrom-Json
$postIds = @('VAL-S17','VAL-D07','VAL-D08')
$early = @()
foreach ($ph in @('PRE_CALC','CALC_DEPENDENT')) {
    $r = Invoke-Validation -Loaded $loaded -Matter $m -Document 'F055' -Phase $ph -AvailableCalculations @('CALC-006','CALC-009','CALC-010')
    $early += @($r.failures | Where-Object { $postIds -contains $_.validation_id })
}
$r = Invoke-Validation -Loaded $loaded -Matter $m -Document 'F055' -Phase 'POST_CALC'
$late = @($r.failures | Where-Object { $postIds -contains $_.validation_id } | ForEach-Object { $_.validation_id } | Sort-Object -Unique)
if ($early.Count -eq 0 -and $late.Count -ge 2) { Ok ("E. POST_CALC rules fire only in POST_CALC ({0}), never in PRE_CALC or CALC_DEPENDENT" -f ($late -join ',')) }
else { Bad ("E. POST_CALC leakage: {0} early, {1} late" -f $early.Count, $late.Count) }

# ------------------------------------------------------------ classification ----
Write-Host ''
Write-Host '-- CLASSIFICATION COVERAGE'
$rules = $loaded.Registry.rules
$kinds = @($loaded.Registry.classification_kinds.PSObject.Properties.Name | Where-Object { $_ -ne 'description' })
$unclassified = @($rules | Where-Object { -not $_.classification -or $kinds -notcontains $_.classification })
$grouped = @($rules | Group-Object classification)
$sum = ($grouped | Measure-Object Count -Sum).Sum
if ($unclassified.Count -eq 0 -and $sum -eq $rules.Count) {
    Ok ("all {0} VAL rules classified exactly once; counts reconcile across {1} categories" -f $rules.Count, $grouped.Count)
} else { Bad ("classification: {0} unclassified, sum {1} vs {2} rules" -f $unclassified.Count, $sum, $rules.Count) }

# ------------------------------------------------------------ negative controls ----
# Prove the harness fails closed on a corrupted registry. Each control mutates a COPY.

Write-Host ''
Write-Host '-- HARNESS NEGATIVE CONTROLS (registry must be rejected)'

$tmp = Join-Path $env:TEMP ("val-neg-" + $PID)
if (-not (Test-Path $tmp)) { New-Item -ItemType Directory -Path $tmp | Out-Null }

function Test-Rejected($label, $mutate, $expectMatch) {
    $reg = Get-Content $regPath -Raw | ConvertFrom-Json
    & $mutate $reg
    $p = Join-Path $tmp ("reg-" + ($label -replace '[^a-z0-9]', '-') + ".json")
    ($reg | ConvertTo-Json -Depth 30) | Set-Content $p -Encoding UTF8
    try {
        Import-ValidationRegistry -RegistryPath $p -SchemaPath $schPath | Out-Null
        Bad ("{0}: registry was ACCEPTED; the harness did not fail closed" -f $label)
    }
    catch {
        if ($_.Exception.Message -match $expectMatch) { Ok ("{0} rejected: {1}" -f $label, $_.Exception.Message) }
        else { Bad ("{0}: rejected, but for the wrong reason: {1}" -f $label, $_.Exception.Message) }
    }
}

Test-Rejected 'unknown operator' {
    param($r)
    $rule = $r.rules | Where-Object { @($_.assertions).Count -gt 0 } | Select-Object -First 1
    $rule.assertions[0].condition.op = 'regex_match'
} 'unknown operator'

Test-Rejected 'unknown canonical path' {
    param($r)
    $rule = $r.rules | Where-Object { @($_.assertions).Count -gt 0 } | Select-Object -First 1
    $rule.assertions[0].condition.path = 'property.no_such_field'
} 'not addressable'

Test-Rejected 'malformed rule' {
    param($r)
    $r.rules[0].PSObject.Properties.Remove('failure_category')
} 'lacks required key'

Test-Rejected 'duplicated validation ID' {
    param($r)
    $r.rules[1].id = $r.rules[0].id
} 'duplicate validation ID'

Test-Rejected 'unknown phase' {
    param($r)
    $r.rules[0].phase = 'SOMETIME'
} 'unknown phase'

Test-Rejected 'unknown document scope' {
    param($r)
    $r.rules[0].applies_to = @('F999')
} 'unknown document'

# The runner itself must also fail closed at evaluation time, not only at load time.
$bad = [pscustomobject]@{
    Registry = ([pscustomobject]@{
        rules = @([pscustomobject]@{
            id='VAL-X99'; name='synthetic'; scope='SHARED'; applies_to=@('F010','F011'); phase='PRE_CALC';
            severity='blocking'; classification='FULL_DATA_ASSERTION'; enforcement='data_assertion';
            trigger=[pscustomobject]@{ description='x'; gating_fields=@(); condition=$null };
            assertions=@([pscustomobject]@{ id='VAL-X99.a1'; when=$null;
                condition=[pscustomobject]@{ op='exists'; path='property.not_a_real_path' };
                paths=@('property.not_a_real_path'); message='m' });
            field_dependencies=@(); failure_category='INPUT_MISSING'; user_message_purpose='x';
            source_refs=@('x'); approved_rule_refs=@()
        },
        # the gate owner, present so this control isolates the unaddressable path
        [pscustomobject]@{
            id='VAL-X98'; name='order'; scope='SHARED'; applies_to=@('F010','F011'); phase='PRE_CALC';
            severity='blocking'; classification='EVALUATION_ORDER'; enforcement='evaluation_order';
            trigger=[pscustomobject]@{ description='x'; gating_fields=@(); condition=$null };
            assertions=@(); field_dependencies=@(); failure_category='CONDITION_UNRESOLVED';
            user_message_purpose='x'; source_refs=@('x'); approved_rule_refs=@()
        })
        phases          = ([pscustomobject]@{ PRE_CALC = 'x' })
        document_scopes = @('F010','F011')
        operators       = ([pscustomobject]@{ exists = 'x' })
    })
    Paths = (New-Object System.Collections.Generic.HashSet[string])
}
$r = Invoke-Validation -Loaded $bad -Matter ([pscustomobject]@{}) -Document 'F010' -Phase 'PRE_CALC'
if (-not $r.valid -and @($r.failures)[0].message -like 'Registry error:*') {
    Ok ("evaluation-time unaddressable path fails closed: {0}" -f @($r.failures)[0].message)
} else {
    Bad 'evaluation-time unaddressable path did not fail closed'
}

Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue

Write-Host ''
Write-Host ("TOTAL: {0} checks, {1} passed, {2} failed" -f ($pass + $fail), $pass, $fail)
Write-Host ''
Write-Host 'SCOPE: local reference harness. PowerShell is not the production implementation language.'
if ($fail -gt 0) { exit 1 } else { exit 0 }
