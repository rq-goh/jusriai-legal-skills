# Phase 2 mechanical consistency check.
#
# Cross-checks knowledge/shared/validation/validation.rules.json against its sources:
#   validation-rules.md              - the accepted rule text
#   the five document-spec.md files  - baseline required-field tables
#   matter.schema.json               - canonical serialization paths and x-role
#   approved-migration-rules.md / calculation-rules.md - rule references
#
# Verifies:
#    1. every VAL ID in validation-rules.md appears exactly once
#    2. no extra VAL ID exists
#    3. every canonical path referenced exists in matter.schema.json or a documented namespace
#    4. every document scope is valid
#    5. every approved-rule reference exists
#    6. every operator used is in the allowed set, and every declared operator is used
#    7. phasing, including the POST_CALC set in both directions
#    8. no F060 manual bank/payment blank appears in field_dependencies or any baseline
#    9. document_requirements reproduces each spec's required-fields table exactly
#   10. every rule carries exactly one classification, and the counts reconcile
#   11. calculation-dependent scheduling is declared and coherent
#
# Requires zero errors.

$ErrorActionPreference = 'Stop'
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$root = Split-Path -Parent (Split-Path -Parent $here)
$enc  = New-Object System.Text.UTF8Encoding($false)

function Read-Utf8($p) { [System.IO.File]::ReadAllText($p, $enc) }

$md  = Read-Utf8 (Join-Path $root 'knowledge\shared\validation\validation-rules.md')
$reg = Read-Utf8 (Join-Path $root 'knowledge\shared\validation\validation.rules.json') | ConvertFrom-Json
$sch = Read-Utf8 (Join-Path $root 'knowledge\shared\schemas\matter.schema.json') | ConvertFrom-Json
$amr = Read-Utf8 (Join-Path $root 'docs\approved-migration-rules.md')
$cal = Read-Utf8 (Join-Path $root 'knowledge\shared\calculations\calculation-rules.md')
$dlPath = Join-Path $root 'docs\decision-log.md'
$dl  = if (Test-Path $dlPath) { Read-Utf8 $dlPath } else { '' }

$fail = 0
function Report($name, $ok, $detail) {
    $tag = if ($ok) { 'PASS' } else { 'FAIL' }
    Write-Host ("  [{0}] {1}{2}" -f $tag, $name, $(if ($detail) { "  ($detail)" } else { '' }))
    if (-not $ok) { $script:fail++ }
}

# PowerShell counts @($null) as one element. Use this wherever a possibly-absent
# registry array is counted.
function AsList($v) { return @($v | Where-Object { $null -ne $_ }) }

# ---------------------------------------------------------------- schema paths ----
$schemaPaths = New-Object System.Collections.Generic.HashSet[string]
$schemaRoles = @{}

function Resolve-Node($node) {
    if ($null -ne $node -and $node.PSObject.Properties.Name -contains '$ref') {
        return $sch.'$defs'.($node.'$ref' -replace '^#/\$defs/', '')
    }
    return $node
}

function Expand-Schema($node, $path, $inheritedRole) {
    $raw  = $node
    $node = Resolve-Node $node
    if ($null -eq $node) { return }
    if ($path) { [void]$schemaPaths.Add($path) }

    $role = $inheritedRole
    if ($raw.PSObject.Properties.Name -contains 'x-role')      { $role = $raw.'x-role' }
    elseif ($node.PSObject.Properties.Name -contains 'x-role') { $role = $node.'x-role' }
    if ($role -and $path) { $schemaRoles[$path] = $role }

    if ($node.type -eq 'array') {
        $it = Resolve-Node $node.items
        if ($it -and $it.PSObject.Properties.Name -contains 'properties') {
            foreach ($p in $it.properties.PSObject.Properties) {
                Expand-Schema $p.Value ($path + '[].' + $p.Name) $role
            }
        }
        return
    }
    if ($node.PSObject.Properties.Name -contains 'properties') {
        foreach ($p in $node.properties.PSObject.Properties) {
            Expand-Schema $p.Value $(if ($path) { "$path.$($p.Name)" } else { $p.Name }) $role
        }
    }
}
foreach ($p in $sch.properties.PSObject.Properties) { Expand-Schema $p.Value $p.Name $null }

# apportionment_line instances share one shape; every instance field is derived
foreach ($inst in @('property_tax','rent','maintenance')) {
    foreach ($f in $sch.'$defs'.apportionment_line.properties.PSObject.Properties) {
        $schemaRoles["apportionments.$inst.$($f.Name)"] = 'derived'
    }
}

$contextPaths = New-Object System.Collections.Generic.HashSet[string]
foreach ($ns in $reg.context_namespaces.PSObject.Properties) {
    foreach ($cp in $ns.Value.paths.PSObject.Properties) { [void]$contextPaths.Add($cp.Name) }
}

function Test-PathKnown([string]$p) { return ($schemaPaths.Contains($p) -or $contextPaths.Contains($p)) }
function Get-SchemaRole([string]$p) { if ($schemaRoles.ContainsKey($p)) { return $schemaRoles[$p] } ; return $null }

Write-Host ''
Write-Host '========== PHASE 2 VALIDATION REGISTRY CONSISTENCY =========='
Write-Host ''

# ------------------------------------------------------------- 1 & 2. VAL IDs ----
Write-Host '-- RULE COVERAGE'
$mdIds  = @([regex]::Matches($md, '###\s+(VAL-[SD]\d{2})\s') | ForEach-Object { $_.Groups[1].Value } | Sort-Object -Unique)
$regIds = @($reg.rules | ForEach-Object { $_.id })

$missing = @($mdIds | Where-Object { $regIds -notcontains $_ })
Report ("every VAL ID in validation-rules.md is in the registry ({0} IDs)" -f $mdIds.Count) ($missing.Count -eq 0) ("missing: " + ($missing -join ', '))

$extra = @($regIds | Where-Object { $mdIds -notcontains $_ })
Report 'no extra VAL ID exists in the registry' ($extra.Count -eq 0) ("extra: " + ($extra -join ', '))

$dupes = @($regIds | Group-Object | Where-Object { $_.Count -gt 1 } | ForEach-Object { $_.Name })
Report 'each VAL ID appears exactly once' ($dupes.Count -eq 0) ("duplicated: " + ($dupes -join ', '))

# ------------------------------------------------------------------ 3. paths ----
Write-Host ''
Write-Host '-- CANONICAL PATHS'
$refPaths = New-Object System.Collections.Generic.HashSet[string]
function Collect-Paths($c) {
    if ($null -eq $c) { return }
    if ($c.op -eq 'and') { foreach ($s in $c.conditions) { Collect-Paths $s }; return }
    if ($c.path)       { [void]$refPaths.Add($c.path) }
    if ($c.other_path) { [void]$refPaths.Add($c.other_path) }
    if ($c.of)         { foreach ($o in $c.of) { [void]$refPaths.Add($o) } }
}
foreach ($rule in $reg.rules) {
    Collect-Paths $rule.trigger.condition
    foreach ($g in $rule.trigger.gating_fields)   { [void]$refPaths.Add($g) }
    foreach ($a in $rule.assertions) {
        Collect-Paths $a.when
        Collect-Paths $a.condition
        foreach ($p in $a.paths) { [void]$refPaths.Add($p) }
    }
    foreach ($p in $rule.field_dependencies)      { [void]$refPaths.Add($p) }
    foreach ($p in $rule.prohibited_source_paths) { [void]$refPaths.Add($p) }
}
$unknownPaths = @($refPaths | Where-Object { -not (Test-PathKnown $_) } | Sort-Object)
Report ("every referenced path resolves ({0} distinct)" -f $refPaths.Count) ($unknownPaths.Count -eq 0) ("unknown: " + ($unknownPaths -join ', '))

$leaked = @($refPaths | Where-Object { ($_ -split '[\.\[\]]' | Where-Object { $_ -cmatch '[A-Z]' }) -and $_ -notlike 'request.*' })
Report 'no referenced path uses a legacy HotDocs name' ($leaked.Count -eq 0) ($leaked -join ', ')

# ----------------------------------------------------------------- 4. scopes ----
Write-Host ''
Write-Host '-- DOCUMENT SCOPE'
$validDocs = @($reg.document_scopes)
$badScope = @()
foreach ($rule in $reg.rules) {
    if ($rule.scope -notin @('SHARED', 'DOCUMENT_SPECIFIC')) { $badScope += "$($rule.id) scope=$($rule.scope)" }
    $n = (AsList $rule.applies_to).Count
    if ($n -eq 0) { $badScope += "$($rule.id) applies_to is empty" }
    foreach ($d in $rule.applies_to) { if ($validDocs -notcontains $d) { $badScope += "$($rule.id) applies_to=$d" } }
    if ($rule.scope -eq 'DOCUMENT_SPECIFIC' -and $n -ne 1) { $badScope += "$($rule.id) is DOCUMENT_SPECIFIC but applies to $n documents" }
    if ($rule.scope -eq 'SHARED' -and $n -lt 2)            { $badScope += "$($rule.id) is SHARED but applies to $n document(s)" }
}
Report 'every document scope is valid' ($badScope.Count -eq 0) ($badScope -join ' | ')

$s01 = $reg.rules | Where-Object { $_.id -eq 'VAL-S01' }
$s01docs = @($s01.applies_to | Sort-Object) -join ','
$s01ok = ($s01docs -eq 'F010,F011') -and ((AsList $s01.assertions).Count -eq 2) -and
         ($s01.assertions[0].when.path -eq 'request.document') -and
         ($s01.assertions[0].condition.path -eq 'matter.workflow')
Report 'F010/F011 mutual exclusion is represented on VAL-S01' $s01ok ("applies_to=$s01docs")

# ------------------------------------------------------- 5. rule references ----
Write-Host ''
Write-Host '-- APPROVED-RULE REFERENCES'
$badRefs = @()
foreach ($rule in $reg.rules) {
    foreach ($ref in $rule.approved_rule_refs) {
        $found = switch -Regex ($ref) {
            '^(AMR|TA|TP)-\d+$' { $amr -match ('\b' + [regex]::Escape($ref) + '\b') }
            '^CALC-\d+$'        { $cal -match ('\b' + [regex]::Escape($ref) + '\b') }
            '^DL-\d+$'          { $dl  -match ('\b' + [regex]::Escape($ref) + '\b') }
            default             { $false }
        }
        if (-not $found) { $badRefs += "$($rule.id) -> $ref" }
    }
}
$refCount = (($reg.rules | ForEach-Object { (AsList $_.approved_rule_refs).Count }) | Measure-Object -Sum).Sum
Report ("every approved-rule reference exists ({0} refs)" -f $refCount) ($badRefs.Count -eq 0) ($badRefs -join ', ')

# ------------------------------------------------------------- 6. operators ----
Write-Host ''
Write-Host '-- OPERATORS'
$allowed = @($reg.operators.PSObject.Properties.Name)
$usedOps = New-Object System.Collections.Generic.HashSet[string]
$badOps = @()
function Check-Op($c, $who) {
    if ($null -eq $c) { return }
    if (-not $c.op) { $script:badOps += "$who : condition with no op"; return }
    [void]$usedOps.Add($c.op)
    if ($allowed -notcontains $c.op) { $script:badOps += "$who : $($c.op)"; return }
    if ($c.op -eq 'and') {
        if ((AsList $c.conditions).Count -lt 2) { $script:badOps += "$who : and with fewer than two conditions" }
        foreach ($s in $c.conditions) { Check-Op $s $who }
        return
    }
    switch ($c.op) {
        'equals' {
            $hasV = $c.PSObject.Properties.Name -contains 'value'
            $hasO = $c.PSObject.Properties.Name -contains 'other_path'
            if ($hasV -eq $hasO) { $script:badOps += "$who : equals needs exactly one of value / other_path" }
        }
        'greater_than_or_equal' {
            $hasV = $c.PSObject.Properties.Name -contains 'value'
            $hasO = $c.PSObject.Properties.Name -contains 'other_path'
            if ($hasV -eq $hasO) { $script:badOps += "$who : greater_than_or_equal needs exactly one of value / other_path" }
        }
        'in'             { if ((AsList $c.values).Count -lt 1) { $script:badOps += "$who : in needs values" } }
        'equals_sum'     { if ((AsList $c.of).Count -lt 2)     { $script:badOps += "$who : equals_sum needs at least two operands" } }
        'count_at_least' { if ($null -eq $c.value)             { $script:badOps += "$who : count_at_least needs value" } }
    }
}
foreach ($rule in $reg.rules) {
    Check-Op $rule.trigger.condition $rule.id
    foreach ($a in $rule.assertions) { Check-Op $a.when $a.id; Check-Op $a.condition $a.id }
}
Report ("every operator used is in the allowed set ({0} allowed)" -f $allowed.Count) ($badOps.Count -eq 0) ($badOps -join ' | ')

$unusedOps = @($allowed | Where-Object { -not $usedOps.Contains($_) })
Report 'no operator is declared but unused' ($unusedOps.Count -eq 0) ("unused: " + ($unusedOps -join ', '))

# --------------------------------------------------------------- 7. phasing ----
Write-Host ''
Write-Host '-- PHASING'
$validPhases = @($reg.phases.PSObject.Properties.Name)
$badPhase = @($reg.rules | Where-Object { $validPhases -notcontains $_.phase } | ForEach-Object { "$($_.id)=$($_.phase)" })
Report 'every rule declares a known phase' ($badPhase.Count -eq 0) ($badPhase -join ', ')

$mustBePost = @('VAL-S17', 'VAL-D07', 'VAL-D08')
$notPost = @()
foreach ($id in $mustBePost) {
    $r = $reg.rules | Where-Object { $_.id -eq $id }
    if ($null -eq $r) { $notPost += "$id absent" }
    elseif ($r.phase -ne 'POST_CALC') { $notPost += "$id is $($r.phase)" }
}
Report 'VAL-S17, VAL-D07 and VAL-D08 are marked POST_CALC' ($notPost.Count -eq 0) ($notPost -join ', ')

$postRules = @($reg.rules | Where-Object { $_.phase -eq 'POST_CALC' } | ForEach-Object { $_.id } | Sort-Object)
Report 'no other rule is marked POST_CALC' (($postRules -join ',') -eq (($mustBePost | Sort-Object) -join ',')) ($postRules -join ', ')

# A PRE_CALC rule may not assert on a calculated value. Rules needing one are CALC_DEPENDENT.
$preOnDerived = @()
foreach ($rule in $reg.rules) {
    if ($rule.phase -ne 'PRE_CALC') { continue }
    foreach ($a in $rule.assertions) {
        foreach ($x in @($a.condition.path, $a.condition.other_path) + @($a.condition.of)) {
            if ($x -and (Get-SchemaRole $x) -eq 'derived') { $preOnDerived += "$($rule.id) asserts on derived $x" }
        }
    }
}
Report 'no PRE_CALC rule asserts on a derived path' ($preOnDerived.Count -eq 0) ($preOnDerived -join ' | ')

foreach ($ph in $validPhases) {
    $ids = @($reg.rules | Where-Object { $_.phase -eq $ph } | ForEach-Object { $_.id })
    Write-Host ("         {0,-18} {1,2}   {2}" -f $ph, $ids.Count, ($ids -join ', '))
}

# ------------------------------------------------------- 8. F060 manual blanks ----
Write-Host ''
Write-Host '-- F060 MANUAL BLANKS'
$d10 = $reg.rules | Where-Object { $_.id -eq 'VAL-D10' }
$blanks = @($d10.manual_blank_labels)
Report ("VAL-D10 declares its manual blanks ({0})" -f $blanks.Count) ($blanks.Count -gt 0) ($blanks -join ', ')

$blankLeak = @()
foreach ($rule in $reg.rules) {
    foreach ($rf in $rule.field_dependencies) {
        foreach ($b in $blanks) { if ($rf -like "*$b*") { $blankLeak += "$($rule.id) lists $rf (manual blank $b)" } }
    }
}
Report 'no F060 manual blank appears in any field_dependencies' ($blankLeak.Count -eq 0) ($blankLeak -join ' | ')

Report 'VAL-D10 is inverted: no assertions, severity none, no failure category' `
    (((AsList $d10.assertions).Count -eq 0) -and ($d10.severity -eq 'none') -and ($null -eq $d10.failure_category))

$prohibLeak = @()
foreach ($rule in $reg.rules) {
    foreach ($pp in $rule.prohibited_source_paths) {
        if ($rule.field_dependencies -contains $pp) { $prohibLeak += "$($rule.id): $pp both listed and prohibited" }
    }
}
Report 'no rule both lists and prohibits the same path' ($prohibLeak.Count -eq 0) ($prohibLeak -join ' | ')

# ------------------------------------------------- 9. baseline requirements ----
# document_requirements must reproduce each accepted specification's required-fields table
# exactly, so the runtime never parses Markdown to discover baseline inputs.
Write-Host ''
Write-Host '-- BASELINE DOCUMENT REQUIREMENTS'

$specFiles = @{
    'F010' = 'knowledge\documents\f010-option-to-purchase\document-spec.md'
    'F011' = 'knowledge\documents\f011-option-under-development\document-spec.md'
    'F050' = 'knowledge\documents\f050-purchaser-completion-account\document-spec.md'
    'F055' = 'knowledge\documents\f055-vendor-completion-account\document-spec.md'
    'F060' = 'knowledge\documents\f060-sale-proceeds-authority\document-spec.md'
}
$wrappedCollections = @('vendors', 'purchasers', 'cpf_refunds', 'loan_redemptions')

function Convert-SpecPath([string]$p) {
    foreach ($w in $wrappedCollections) {
        $p = $p -replace ('^' + [regex]::Escape($w) + '\[\]'), ($w + '.entries[]')
    }
    return $p
}

# Headings are numbered ("## 4. Required matter fields"), so locate by regex.
function Get-SpecTablePaths([string]$text, [string]$headingPattern) {
    $m = [regex]::Match($text, '(?m)^##\s+\d+\.\s+' + $headingPattern + '\s*$')
    if (-not $m.Success) { return @() }
    $i = $m.Index + $m.Length
    $rest = $text.Substring($i)
    $n = [regex]::Match($rest, '(?m)^##\s')
    $block = if ($n.Success) { $rest.Substring(0, $n.Index) } else { $rest }

    $paths = New-Object System.Collections.Generic.List[string]
    foreach ($line in ($block -split "`r?`n")) {
        if ($line -notmatch '^\|')            { continue }
        if ($line -match '^\|\s*-')           { continue }
        if ($line -match '^\|\s*Canonical')   { continue }
        $cells = $line -split '\|'
        if ($cells.Count -lt 2) { continue }
        $toks = @([regex]::Matches($cells[1], '`([^`]+)`') | ForEach-Object { $_.Groups[1].Value })
        if ($toks.Count -eq 0) { continue }
        $head = $toks[0]
        if ($head -match '\[\]$') {
            # "vendors[] - name, party_type, address" expands to one path per subfield
            foreach ($sub in @($toks | Select-Object -Skip 1)) { $paths.Add((Convert-SpecPath ($head + '.' + $sub))) }
        } else {
            foreach ($t in $toks) { $paths.Add((Convert-SpecPath $t)) }
        }
    }
    return , @($paths | Sort-Object -Unique)
}

$baselineIssues = @()
$baselineCounts = @()
foreach ($doc in @('F010','F011','F050','F055','F060')) {
    $req = $reg.document_requirements.$doc
    if ($null -eq $req) { $baselineIssues += "$doc has no document_requirements entry"; continue }

    $regPathList = New-Object System.Collections.Generic.List[string]
    foreach ($e in $req.unconditional) {
        $regPathList.Add($e.path)
        foreach ($a in $e.alternatives) { $regPathList.Add($a) }
    }
    foreach ($g in $req.either_of) { foreach ($p in $g.paths) { $regPathList.Add($p) } }
    $regSet = @($regPathList | Sort-Object -Unique)

    $txt = Read-Utf8 (Join-Path $root $specFiles[$doc])
    $specSet = Get-SpecTablePaths $txt 'Required matter fields'
    if (@($specSet).Count -eq 0) { $specSet = Get-SpecTablePaths $txt 'Required canonical matter fields' }
    if (@($specSet).Count -eq 0) { $baselineIssues += "$doc : could not locate the required-fields table"; continue }

    $onlySpec = @($specSet | Where-Object { $regSet -notcontains $_ })
    $onlyReg  = @($regSet  | Where-Object { $specSet -notcontains $_ })
    if ($onlySpec.Count -gt 0) { $baselineIssues += "$doc in spec but not registry: $($onlySpec -join ', ')" }
    if ($onlyReg.Count -gt 0)  { $baselineIssues += "$doc in registry but not spec: $($onlyReg -join ', ')" }
    $baselineCounts += ("{0}={1}" -f $doc, (AsList $req.unconditional).Count)

    foreach ($e in $req.unconditional) {
        if (-not (Test-PathKnown $e.path)) { $baselineIssues += "$doc baseline path '$($e.path)' is not addressable" }
        if (-not $e.role)                  { $baselineIssues += "$doc baseline '$($e.path)' has no role" }
    }
    foreach ($n in $req.not_required) {
        if ($regSet -contains $n.path) { $baselineIssues += "$doc lists '$($n.path)' as both required and not required" }
        if (-not $n.reason)            { $baselineIssues += "$doc not_required '$($n.path)' has no reason" }
    }
    # conditional fields named by the spec must not appear in the unconditional baseline
    foreach ($c in (Get-SpecTablePaths $txt 'Conditional matter fields')) {
        if ($regSet -contains $c) { $baselineIssues += "$doc has conditional field '$c' in its baseline" }
    }
}
Report ("every baseline matches its specification's required-fields table ({0})" -f ($baselineCounts -join ' ')) ($baselineIssues.Count -eq 0) ($baselineIssues -join ' | ')

$roleIssues = @()
foreach ($doc in @('F010','F011','F050','F055','F060')) {
    foreach ($e in $reg.document_requirements.$doc.unconditional) {
        $actual = Get-SchemaRole $e.path
        if ($null -eq $actual) { continue }
        if ($e.role -ne $actual) { $roleIssues += "$doc $($e.path): registry=$($e.role) schema=$actual" }
    }
}
Report 'every baseline role matches the schema x-role' ($roleIssues.Count -eq 0) ($roleIssues -join ' | ')

$d10labels  = @($d10.manual_blank_labels | Sort-Object)
$f060labels = @($reg.document_requirements.F060.manual_blanks | ForEach-Object { $_.label } | Sort-Object)
Report 'F060 manual blanks agree between VAL-D10 and document_requirements' `
    (($d10labels -join ',') -eq ($f060labels -join ',')) ("D10=[{0}]" -f ($d10labels -join ','))

$blankInBaseline = @()
foreach ($doc in @('F010','F011','F050','F055','F060')) {
    foreach ($e in $reg.document_requirements.$doc.unconditional) {
        foreach ($b in $d10labels) { if ($e.path -like "*$b*") { $blankInBaseline += "$doc requires $($e.path) (manual blank $b)" } }
    }
}
Report 'no F060 manual blank appears in any document baseline' ($blankInBaseline.Count -eq 0) ($blankInBaseline -join ' | ')

# ------------------------------------------------------- 10. classification ----
Write-Host ''
Write-Host '-- CLASSIFICATION'
$validClass = @($reg.classification_kinds.PSObject.Properties.Name | Where-Object { $_ -ne 'description' })
$classIssues = @()
foreach ($rule in $reg.rules) {
    if (-not $rule.classification) { $classIssues += "$($rule.id) has no classification"; continue }
    if ($validClass -notcontains $rule.classification) { $classIssues += "$($rule.id) -> $($rule.classification)"; continue }
    $n = (AsList $rule.assertions).Count
    if ($rule.classification -eq 'FULL_DATA_ASSERTION'    -and $n -eq 0) { $classIssues += "$($rule.id) FULL with no assertions" }
    if ($rule.classification -eq 'PARTIAL_DATA_ASSERTION' -and $n -eq 0) { $classIssues += "$($rule.id) PARTIAL with no assertions" }
    if ($rule.classification -eq 'PARTIAL_DATA_ASSERTION' -and -not $rule.declarative_gap) { $classIssues += "$($rule.id) PARTIAL with no declarative_gap" }
    if ($rule.classification -notin @('FULL_DATA_ASSERTION','PARTIAL_DATA_ASSERTION') -and $n -gt 0) {
        $classIssues += "$($rule.id) is $($rule.classification) but carries $n assertion(s)"
    }
}
Report 'every rule carries exactly one valid classification' ($classIssues.Count -eq 0) ($classIssues -join ' | ')

$byClass = @($reg.rules | Group-Object classification | Sort-Object Name)
$sum = ($byClass | Measure-Object Count -Sum).Sum
Report ("classification counts reconcile to the rule total ({0})" -f $reg.rules.Count) ($sum -eq $reg.rules.Count) ("sum=$sum")
foreach ($g in $byClass) { Write-Host ("         {0,-24} {1,2}   {2}" -f $g.Name, $g.Count, ((($g.Group | ForEach-Object { $_.id }) -join ', '))) }

$zero = @($reg.rules | Where-Object { (AsList $_.assertions).Count -eq 0 })
$zeroGap = @($zero | Where-Object { $_.classification -ne 'STANDING_EXCLUSION' })
Report ("zero-assertion rules accounted for: {0} with a declarative_gap plus {1} standing exclusion" -f $zeroGap.Count, ($zero.Count - $zeroGap.Count)) `
    ((@($zeroGap | Where-Object { -not $_.declarative_gap }).Count -eq 0)) `
    (($zeroGap | ForEach-Object { $_.id }) -join ', ')

# --------------------------------------------------------- 11. scheduling ----
Write-Host ''
Write-Host '-- CALCULATION-DEPENDENT SCHEDULING'
$schedIssues = @()
foreach ($rule in $reg.rules) {
    $deps   = AsList $rule.depends_on_calculations
    $blocks = AsList $rule.blocks_calculations
    if ($rule.phase -eq 'CALC_DEPENDENT') {
        if ($deps.Count -eq 0) { $schedIssues += "$($rule.id) is CALC_DEPENDENT but declares no depends_on_calculations" }
        if ($rule.PSObject.Properties.Name -notcontains 'blocks_calculations') { $schedIssues += "$($rule.id) is CALC_DEPENDENT but declares no blocks_calculations" }
    } elseif ($deps.Count -gt 0) {
        $schedIssues += "$($rule.id) declares calculation dependencies but is $($rule.phase)"
    }
    foreach ($c in ($deps + $blocks)) {
        if ($cal -notmatch ('\b' + [regex]::Escape($c) + '\b')) { $schedIssues += "$($rule.id) references unknown calculation $c" }
    }
}
Report 'calculation dependencies are declared only on CALC_DEPENDENT rules, and all CALC IDs exist' ($schedIssues.Count -eq 0) ($schedIssues -join ' | ')

foreach ($rule in @($reg.rules | Where-Object { $_.phase -eq 'CALC_DEPENDENT' })) {
    Write-Host ("         {0}  after [{1}]  before [{2}]" -f $rule.id, ((AsList $rule.depends_on_calculations) -join ','), ((AsList $rule.blocks_calculations) -join ','))
}

$undeclared = @()
foreach ($rule in $reg.rules) {
    if ($rule.phase -eq 'POST_CALC' -or $rule.phase -eq 'ASSEMBLY_PRECHECK') { continue }
    $deps = AsList $rule.depends_on_calculations
    foreach ($a in $rule.assertions) {
        foreach ($x in @($a.condition.path, $a.condition.other_path) + @($a.condition.of)) {
            if ($x -and (Get-SchemaRole $x) -eq 'derived' -and $deps.Count -eq 0) {
                $undeclared += "$($rule.id) asserts on derived $x with no declared dependency"
            }
        }
    }
}
Report 'every pre-completion rule asserting on a derived path declares its calculation dependency' ($undeclared.Count -eq 0) ($undeclared -join ' | ')

$s15 = $reg.rules | Where-Object { $_.id -eq 'VAL-S15' }
Report 'VAL-S15 gates CALC-012 rather than running after the whole graph' `
    (($s15.phase -eq 'CALC_DEPENDENT') -and ((AsList $s15.blocks_calculations) -contains 'CALC-012'))

$s08 = $reg.rules | Where-Object { $_.id -eq 'VAL-S08' }
Report 'VAL-S08 is scheduled after CALC-006' `
    (($s08.phase -eq 'CALC_DEPENDENT') -and ((AsList $s08.depends_on_calculations) -contains 'CALC-006'))

# ------------------------------------------------------------ well-formedness ----
Write-Host ''
Write-Host '-- REGISTRY WELL-FORMEDNESS'
$requiredKeys = @('id','name','scope','applies_to','phase','severity','classification','enforcement',
                  'trigger','assertions','field_dependencies','failure_category','user_message_purpose',
                  'source_refs','approved_rule_refs')
$missingKeys = @()
foreach ($rule in $reg.rules) {
    foreach ($k in $requiredKeys) {
        if ($rule.PSObject.Properties.Name -notcontains $k) { $missingKeys += "$($rule.id) lacks $k" }
    }
}
Report ("every rule carries all {0} required keys" -f $requiredKeys.Count) ($missingKeys.Count -eq 0) ($missingKeys -join ', ')

$validCats = @($reg.failure_categories.PSObject.Properties.Name)
$badCat = @()
foreach ($rule in $reg.rules) {
    if ($null -eq $rule.failure_category) {
        if ($rule.severity -ne 'none') { $badCat += "$($rule.id) has no failure_category but severity=$($rule.severity)" }
    } elseif ($validCats -notcontains $rule.failure_category) {
        $badCat += "$($rule.id) -> $($rule.failure_category)"
    }
}
Report 'every failure_category is one of the engine error-model categories' ($badCat.Count -eq 0) ($badCat -join ', ')

$aIds = @($reg.rules | ForEach-Object { $_.assertions } | ForEach-Object { $_.id })
$aDupes = @($aIds | Group-Object | Where-Object { $_.Count -gt 1 } | ForEach-Object { $_.Name })
Report ("assertion IDs are unique ({0} assertions)" -f $aIds.Count) ($aDupes.Count -eq 0) ($aDupes -join ', ')

$noMsg = @($reg.rules | ForEach-Object { $_.assertions } | Where-Object { -not $_.message -or -not $_.paths } | ForEach-Object { $_.id })
Report 'every assertion carries a message and affected paths' ($noMsg.Count -eq 0) ($noMsg -join ', ')

$silent = @($reg.rules | Where-Object { (AsList $_.assertions).Count -eq 0 -and -not $_.declarative_gap -and $_.severity -ne 'none' } | ForEach-Object { $_.id })
Report 'every non-asserting rule documents its declarative_gap' ($silent.Count -eq 0) ($silent -join ', ')

$baseTotal = ((@('F010','F011','F050','F055','F060') | ForEach-Object { (AsList $reg.document_requirements.$_.unconditional).Count } | Measure-Object -Sum).Sum)
Write-Host ''
Write-Host ("rules: {0}   shared: {1}   document-specific: {2}   assertions: {3}   baseline entries: {4}" -f `
    $reg.rules.Count,
    @($reg.rules | Where-Object { $_.scope -eq 'SHARED' }).Count,
    @($reg.rules | Where-Object { $_.scope -eq 'DOCUMENT_SPECIFIC' }).Count,
    $aIds.Count, $baseTotal)
Write-Host ''
if ($fail -gt 0) { Write-Host ("RESULT: {0} check(s) FAILED" -f $fail); exit 1 }
Write-Host 'RESULT: all consistency checks passed'
exit 0
