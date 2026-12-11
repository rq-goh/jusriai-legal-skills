# Phase 3 mechanical consistency check.
#
# Cross-checks knowledge/shared/calculations/calculation.rules.json against its sources:
#   calculation-rules.md            - the accepted calculation text
#   the five document-spec.md files - per-document calculation-ID tables
#   matter.schema.json              - canonical serialization paths and x-role
#   validation.rules.json           - VAL IDs and the CALC_DEPENDENT gate declarations
#   approved-migration-rules.md     - AMR / TA references
#
# Requires zero errors.

$ErrorActionPreference = 'Stop'
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$root = Split-Path -Parent (Split-Path -Parent $here)
$enc  = New-Object System.Text.UTF8Encoding($false)
function Read-Utf8($p) { [System.IO.File]::ReadAllText($p, $enc) }

$md  = Read-Utf8 (Join-Path $root 'knowledge\shared\calculations\calculation-rules.md')
$reg = Read-Utf8 (Join-Path $root 'knowledge\shared\calculations\calculation.rules.json') | ConvertFrom-Json
$sch = Read-Utf8 (Join-Path $root 'knowledge\shared\schemas\matter.schema.json')          | ConvertFrom-Json
$val = Read-Utf8 (Join-Path $root 'knowledge\shared\validation\validation.rules.json')    | ConvertFrom-Json
$amr = Read-Utf8 (Join-Path $root 'docs\approved-migration-rules.md')

$fail = 0
function Report($name, $ok, $detail) {
    $tag = if ($ok) { 'PASS' } else { 'FAIL' }
    Write-Host ("  [{0}] {1}{2}" -f $tag, $name, $(if ($detail) { "  ($detail)" } else { '' }))
    if (-not $ok) { $script:fail++ }
}
function AsList($v) { return @($v | Where-Object { $null -ne $_ }) }
function Has($o, $n) { if ($null -eq $o) { return $false }; return (@($o.PSObject.Properties | ForEach-Object { $_.Name }) -contains $n) }

# ---------------------------------------------------------------- schema paths ----
$paths = New-Object System.Collections.Generic.HashSet[string]
$roles = @{}
function Resolve-Node($n) { if (Has $n '$ref') { return $sch.'$defs'.($n.'$ref' -replace '^#/\$defs/', '') }; return $n }
function Expand($n, $p, $inherited) {
    $raw = $n; $n = Resolve-Node $n
    if ($null -eq $n) { return }
    if ($p) { [void]$paths.Add($p) }
    $role = $inherited
    if (Has $raw 'x-role') { $role = $raw.'x-role' } elseif (Has $n 'x-role') { $role = $n.'x-role' }
    if ($role -and $p) { $roles[$p] = $role }
    if ($n.type -eq 'array') {
        $it = Resolve-Node $n.items
        if ($it -and (Has $it 'properties')) { foreach ($q in $it.properties.PSObject.Properties) { Expand $q.Value ($p + '[].' + $q.Name) $role } }
        return
    }
    if (Has $n 'properties') { foreach ($q in $n.properties.PSObject.Properties) { Expand $q.Value $(if ($p) { "$p.$($q.Name)" } else { $q.Name }) $role } }
}
foreach ($q in $sch.properties.PSObject.Properties) { Expand $q.Value $q.Name $null }
foreach ($inst in @('property_tax','rent','maintenance')) {
    foreach ($f in $sch.'$defs'.apportionment_line.properties.PSObject.Properties) { $roles["apportionments.$inst.$($f.Name)"] = 'derived' }
}

Write-Host ''
Write-Host '========== PHASE 3 CALCULATION REGISTRY CONSISTENCY =========='
Write-Host ''

# ------------------------------------------------------------- 1. CALC IDs ----
Write-Host '-- RULE COVERAGE'
$mdIds  = @([regex]::Matches($md, '###\s+(CALC-\d{3})\s') | ForEach-Object { $_.Groups[1].Value } | Sort-Object -Unique)
$regIds = @($reg.rules | ForEach-Object { $_.id })
$missing = @($mdIds  | Where-Object { $regIds -notcontains $_ })
$extra   = @($regIds | Where-Object { $mdIds  -notcontains $_ })
$dupes   = @($regIds | Group-Object | Where-Object { $_.Count -gt 1 } | ForEach-Object { $_.Name })
Report ("every CALC ID in calculation-rules.md is represented ({0} IDs)" -f $mdIds.Count) ($missing.Count -eq 0) ("missing: " + ($missing -join ', '))
Report 'no extra CALC ID exists' ($extra.Count -eq 0) ("extra: " + ($extra -join ', '))
Report 'each CALC ID appears exactly once' ($dupes.Count -eq 0) ("duplicated: " + ($dupes -join ', '))

# ------------------------------------------------------------- 2. paths ----
Write-Host ''
Write-Host '-- CANONICAL PATHS'
$refIn = New-Object System.Collections.Generic.HashSet[string]
$refOut = New-Object System.Collections.Generic.HashSet[string]
foreach ($r in $reg.rules) {
    foreach ($p in (AsList $r.inputs))  { [void]$refIn.Add($p) }
    foreach ($p in (AsList $r.outputs)) { [void]$refOut.Add($p) }
    foreach ($s in (AsList $r.steps)) {
        foreach ($o in $s.outputs.PSObject.Properties) { [void]$refOut.Add($o.Value) }
        if ((Has $s 'when') -and $null -ne $s.when) { [void]$refIn.Add($s.when.path) }
        foreach ($pp in $s.params.PSObject.Properties) {
            if ($pp.Name -eq 'terms') { foreach ($t in $pp.Value) { [void]$refIn.Add($t.path) }; continue }
            if ($pp.Value -is [string] -and $pp.Value -and $pp.Value.Contains('.')) { [void]$refIn.Add($pp.Value) }
        }
    }
}
$badIn  = @($refIn  | Where-Object { -not $paths.Contains($_) } | Sort-Object)
$badOut = @($refOut | Where-Object { -not $paths.Contains($_) } | Sort-Object)
Report ("every canonical input path resolves ({0} distinct)" -f $refIn.Count)  ($badIn.Count  -eq 0) ("unknown: " + ($badIn  -join ', '))
Report ("every canonical output path resolves ({0} distinct)" -f $refOut.Count) ($badOut.Count -eq 0) ("unknown: " + ($badOut -join ', '))

# every output must be a derived (or input-or-derived) role: a calculation never writes a pure input
$badRole = @()
foreach ($p in $refOut) {
    $r = if ($roles.ContainsKey($p)) { $roles[$p] } else { $null }
    if ($r -notin @('derived','input-or-derived')) { $badRole += "$p role=$r" }
}
Report 'every output path has an accepted derived role in matter.schema.json' ($badRole.Count -eq 0) ($badRole -join ' | ')

$leaked = @(@($refIn) + @($refOut) | Where-Object { ($_ -split '[\.\[\]]' | Where-Object { $_ -cmatch '[A-Z]' }) })
Report 'no referenced path uses a legacy HotDocs name' ($leaked.Count -eq 0) (($leaked | Sort-Object -Unique) -join ', ')

# ------------------------------------------------------------- 3. graph ----
Write-Host ''
Write-Host '-- DEPENDENCY GRAPH'
$edges = 0; $badDep = @()
foreach ($r in $reg.rules) {
    foreach ($d in (AsList $r.depends_on)) {
        $edges++
        if ($regIds -notcontains $d) { $badDep += "$($r.id) -> $d" }
    }
}
Report ("every dependency CALC ID exists ({0} nodes, {1} edges)" -f $reg.rules.Count, $edges) ($badDep.Count -eq 0) ($badDep -join ', ')

$mark = @{}; $cycle = $null; $order = New-Object System.Collections.Generic.List[string]
function Visit($id, $stack) {
    if ($mark[$id] -eq 'done') { return }
    if ($mark[$id] -eq 'open') { $script:cycle = (($stack + $id) -join ' -> '); return }
    $mark[$id] = 'open'
    foreach ($d in (AsList ($reg.rules | Where-Object { $_.id -eq $id }).depends_on)) { Visit $d ($stack + $id) }
    $mark[$id] = 'done'; $order.Add($id)
}
foreach ($id in $regIds) { Visit $id @() }
Report 'the graph is acyclic and topologically resolvable' ($null -eq $cycle) $cycle

# maximum dependency depth
$depth = @{}
function Depth($id) {
    if ($depth.ContainsKey($id)) { return $depth[$id] }
    $ds = @(AsList ($reg.rules | Where-Object { $_.id -eq $id }).depends_on)
    $m = 0
    foreach ($d in $ds) { $x = (Depth $d) + 1; if ($x -gt $m) { $m = $x } }
    $depth[$id] = $m; return $m
}
$maxDepth = 0; $deepest = ''
foreach ($id in $regIds) { $x = Depth $id; if ($x -gt $maxDepth) { $maxDepth = $x; $deepest = $id } }
Report ("maximum dependency depth is {0} (deepest: {1})" -f $maxDepth, $deepest) ($maxDepth -gt 0)

# controlled duplicate producers
$producers = @{}
foreach ($r in $reg.rules) { foreach ($o in (AsList $r.outputs)) { if (-not $producers.ContainsKey($o)) { $producers[$o] = @() }; $producers[$o] += $r.id } }
$uncontrolled = @()
foreach ($o in $producers.Keys) {
    $ps = @($producers[$o]); if ($ps.Count -le 1) { continue }
    $sels = @()
    foreach ($id in $ps) {
        $rr = $reg.rules | Where-Object { $_.id -eq $id }
        if (-not (Has $rr 'output_selector')) { $uncontrolled += "$o produced by $($ps -join ',') with no selector"; continue }
        $sels += "$($rr.output_selector.path)=$($rr.output_selector.value)"
    }
    if (@($sels | Sort-Object -Unique).Count -ne $ps.Count) { $uncontrolled += "$o selectors are not mutually exclusive: $($sels -join ', ')" }
}
$multi = @($producers.Keys | Where-Object { @($producers[$_]).Count -gt 1 })
Report ("every output has one producer, or alternatives controlled by an input-side selector ({0} controlled)" -f $multi.Count) ($uncontrolled.Count -eq 0) ($uncontrolled -join ' | ')

# ------------------------------------------------------------- 4. algorithms ----
Write-Host ''
Write-Host '-- ALGORITHMS'
$declared = @($reg.algorithms.PSObject.Properties.Name)
$used = @($reg.rules | ForEach-Object { $_.steps } | ForEach-Object { $_.algorithm } | Sort-Object -Unique)
Report ("every algorithm used is declared ({0} families)" -f $declared.Count) ((@($used | Where-Object { $declared -notcontains $_ })).Count -eq 0) (($used | Where-Object { $declared -notcontains $_ }) -join ', ')
Report 'no algorithm is declared but unused' ((@($declared | Where-Object { $used -notcontains $_ })).Count -eq 0) (($declared | Where-Object { $used -notcontains $_ }) -join ', ')
Write-Host ("         {0}" -f ($declared -join ', '))

# no executable content anywhere in the registry
$raw = Read-Utf8 (Join-Path $root 'knowledge\shared\calculations\calculation.rules.json')
$exec = @()
foreach ($kw in @('Invoke-Expression','function ', '=>', 'lambda ', 'eval(')) { if ($raw -match [regex]::Escape($kw)) { $exec += $kw } }
Report 'the registry contains no executable code or expression strings' ($exec.Count -eq 0) ($exec -join ', ')

# ------------------------------------------------------------- 5. references ----
Write-Host ''
Write-Host '-- REFERENCES'
$badVal = @()
foreach ($r in $reg.rules) {
    foreach ($v in (AsList $r.validation_dependencies)) {
        if (-not ($val.rules | Where-Object { $_.id -eq $v })) { $badVal += "$($r.id) -> $v" }
    }
}
foreach ($g in $reg.validation_gates.gates) {
    if (-not ($val.rules | Where-Object { $_.id -eq $g.validation_id })) { $badVal += "gate -> $($g.validation_id)" }
}
Report 'every referenced validation ID exists in validation.rules.json' ($badVal.Count -eq 0) ($badVal -join ', ')

# the gate mirror must agree with validation.rules.json rather than restate it differently
$badGate = @()
foreach ($g in $reg.validation_gates.gates) {
    $vr = $val.rules | Where-Object { $_.id -eq $g.validation_id }
    $vDeps  = @(AsList $vr.depends_on_calculations | Sort-Object)
    $gDeps  = @(AsList $g.eligible_after | Sort-Object)
    $vBlock = @(AsList $vr.blocks_calculations | Sort-Object)
    $gBlock = @(AsList $g.blocks_calculations | Sort-Object)
    if (($vDeps -join ',') -ne ($gDeps -join ','))   { $badGate += "$($g.validation_id) eligible_after [$($gDeps -join ',')] vs validation depends_on_calculations [$($vDeps -join ',')]" }
    if (($vBlock -join ',') -ne ($gBlock -join ',')) { $badGate += "$($g.validation_id) blocks [$($gBlock -join ',')] vs validation blocks_calculations [$($vBlock -join ',')]" }
}
Report 'the CALC_DEPENDENT gate mirror agrees with validation.rules.json exactly' ($badGate.Count -eq 0) ($badGate -join ' | ')

$badRef = @()
foreach ($r in $reg.rules) {
    foreach ($a in (AsList $r.approved_rule_refs)) {
        if ($a -match '^(AMR|TA|TP)-\d+$') { if ($amr -notmatch ('\b' + [regex]::Escape($a) + '\b')) { $badRef += "$($r.id) -> $a" } }
        elseif ($a -match '^CALC-\d+$')    { if ($regIds -notcontains $a) { $badRef += "$($r.id) -> $a" } }
        else { $badRef += "$($r.id) -> $a (unrecognised form)" }
    }
}
Report 'every approved-rule reference exists' ($badRef.Count -eq 0) ($badRef -join ', ')

# ------------------------------------------------- 6. document calculations ----
Write-Host ''
Write-Host '-- DOCUMENT CALCULATION SETS'
$specFiles = @{
  'F010' = 'knowledge\documents\f010-option-to-purchase\document-spec.md'
  'F011' = 'knowledge\documents\f011-option-under-development\document-spec.md'
  'F050' = 'knowledge\documents\f050-purchaser-completion-account\document-spec.md'
  'F055' = 'knowledge\documents\f055-vendor-completion-account\document-spec.md'
  'F060' = 'knowledge\documents\f060-sale-proceeds-authority\document-spec.md'
}
function Get-SpecCalcTable([string]$text) {
  $m = [regex]::Match($text, '(?m)^##\s+\d+\.\s+(Relevant calculation IDs|Calculation IDs referenced)\s*$')
  if (-not $m.Success) { return @() }
  $rest = $text.Substring($m.Index + $m.Length)
  $n = [regex]::Match($rest, '(?m)^##\s')
  $block = if ($n.Success) { $rest.Substring(0, $n.Index) } else { $rest }
  $ids = New-Object System.Collections.Generic.List[string]
  foreach ($line in ($block -split "`r?`n")) {
    if ($line -notmatch '^\|')  { continue }
    if ($line -match '^\|\s*-') { continue }
    $cells = $line -split '\|'
    if ($cells.Count -lt 2) { continue }
    foreach ($x in [regex]::Matches($cells[1], 'CALC-\d{3}')) { $ids.Add($x.Value) }
  }
  return , @($ids | Sort-Object -Unique)
}
$docIssues = @(); $counts = @()
foreach ($doc in @('F010','F011','F050','F055','F060')) {
  $entry = $reg.document_calculations.$doc
  if ($null -eq $entry) { $docIssues += "$doc has no document_calculations entry"; continue }
  $declared2 = @(@(AsList $entry.uses) + @(AsList $entry.upstream) | Sort-Object -Unique)
  $spec = Get-SpecCalcTable (Read-Utf8 (Join-Path $root $specFiles[$doc]))
  if (@($spec).Count -eq 0) { $docIssues += "$doc : could not locate the calculation-ID table"; continue }
  $onlySpec = @($spec      | Where-Object { $declared2 -notcontains $_ })
  $onlyReg  = @($declared2 | Where-Object { $spec      -notcontains $_ })
  if ($onlySpec.Count -gt 0) { $docIssues += "$doc in spec but not registry: $($onlySpec -join ',')" }
  if ($onlyReg.Count -gt 0)  { $docIssues += "$doc in registry but not spec: $($onlyReg -join ',')" }
  foreach ($id in $declared2) { if ($regIds -notcontains $id) { $docIssues += "$doc references unknown $id" } }
  foreach ($id in (AsList $entry.not_used)) { if ((AsList $entry.uses) -contains $id) { $docIssues += "$doc lists $id as both used and not used" } }
  $counts += ("{0}={1}" -f $doc, @(AsList $entry.uses).Count)
}
Report ("every document calculation set matches its specification table ({0})" -f ($counts -join ' ')) ($docIssues.Count -eq 0) ($docIssues -join ' | ')

$financial = @('CALC-008','CALC-016','CALC-017','CALC-019','CALC-020','CALC-021','CALC-022')
$f060 = $reg.document_calculations.F060
$closure = New-Object System.Collections.Generic.HashSet[string]
foreach ($id in (AsList $f060.uses)) { [void]$closure.Add($id) }
$changed = $true
while ($changed) {
  $changed = $false
  foreach ($id in @($closure)) {
    foreach ($d in (AsList ($reg.rules | Where-Object { $_.id -eq $id }).depends_on)) { if ($closure.Add($d)) { $changed = $true } }
  }
}
$leak = @($financial | Where-Object { $closure.Contains($_) })
Report ("F060 pulls in no completion-account financial calculation (closure: {0})" -f ((@($closure) | Sort-Object) -join ',')) ($leak.Count -eq 0) ($leak -join ',')

# ------------------------------------------------------- 7. input provenance ----
Write-Host ''
Write-Host '-- EXTERNALLY SUPPLIED VALUES REMAIN INPUTS'
$c18 = $reg.rules | Where-Object { $_.id -eq 'CALC-018' }
Report 'CALC-018 declares no output and derives nothing' `
  ((@(AsList $c18.outputs).Count -eq 0) -and (@($c18.steps | Where-Object { $_.algorithm -ne 'no_derivation' }).Count -eq 0) -and (@($c18.steps[0].outputs.PSObject.Properties).Count -eq 0))
Report 'CALC-018 records the forbidden derivations explicitly' ((Has $c18 'forbidden_derivations') -and (@($c18.forbidden_derivations).Count -ge 2))

$mustBeInputs = @('cpf_refunds.entries[].amount','loan_redemptions.entries[].amount','agent.commission_amount','agent.commission_rate_percent')
$hasProducer = @()
foreach ($p in $mustBeInputs) { if ($producers.ContainsKey($p)) { $hasProducer += "$p produced by $($producers[$p] -join ',')" } }
Report 'no calculation produces a CPF amount, a loan amount or either agent field' ($hasProducer.Count -eq 0) ($hasProducer -join ' | ')

$badColl = @()
foreach ($id in @('CALC-016','CALC-017')) {
  $r = $reg.rules | Where-Object { $_.id -eq $id }
  foreach ($s in $r.steps) {
    if ($s.algorithm -ne 'collection_sum') { $badColl += "$id uses $($s.algorithm)" }
    elseif (-not $s.params.projection.Contains('[].')) { $badColl += "$id does not sum a repeat projection" }
  }
}
Report 'CALC-016 and CALC-017 only sum supplied entry amounts' ($badColl.Count -eq 0) ($badColl -join ' | ')

# ------------------------------------------------- 8. conditional producers ----
Write-Host ''
Write-Host '-- CONDITIONAL PRODUCER DEPENDENCIES'
$condPairs = @(
  @('CALC-006','CALC-005','deposit.total_amount'),
  @('CALC-009','CALC-003','completion.scheduled_date')
)
$condIssues = @()
foreach ($c in $condPairs) {
  $consumer = $reg.rules | Where-Object { $_.id -eq $c[0] }
  $producer = $reg.rules | Where-Object { $_.id -eq $c[1] }
  if ((AsList $consumer.depends_on) -notcontains $c[1]) { $condIssues += "$($c[0]) does not declare $($c[1])" }
  if ((AsList $producer.outputs)    -notcontains $c[2]) { $condIssues += "$($c[1]) does not produce $($c[2])" }
  if ((AsList $consumer.inputs)     -notcontains $c[2]) { $condIssues += "$($c[0]) does not consume $($c[2])" }
  $role = if ($roles.ContainsKey($c[2])) { $roles[$c[2]] } else { $null }
  if ($role -ne 'input-or-derived') { $condIssues += "$($c[2]) has role $role; it must be input-or-derived to be satisfiable as an entered value" }
  if (@($producer.steps | Where-Object { $null -eq $_.when }).Count -gt 0) { $condIssues += "$($c[1]) has an ungated step, so it can never be legitimately skipped" }
}
Report 'conditional producer dependencies can be satisfied by an authoritative entered value' ($condIssues.Count -eq 0) ($condIssues -join ' | ')

# ------------------------------------------------------------ well-formedness ----
Write-Host ''
Write-Host '-- REGISTRY WELL-FORMEDNESS'
$need = @('id','name','category','applies_to','inputs','outputs','depends_on','validation_dependencies',
          'missing_input_behaviour','rounding','override','steps','source_refs','approved_rule_refs')
$missKey = @()
foreach ($r in $reg.rules) { foreach ($k in $need) { if (-not (Has $r $k)) { $missKey += "$($r.id) lacks $k" } } }
Report ("every rule carries all {0} required keys" -f $need.Count) ($missKey.Count -eq 0) ($missKey -join ', ')

$validRound = @($reg.rounding_kinds.PSObject.Properties.Name)
$validMiss  = @($reg.missing_input_kinds.PSObject.Properties.Name)
$badEnum = @()
foreach ($r in $reg.rules) {
  if ($validRound -notcontains $r.rounding) { $badEnum += "$($r.id) rounding=$($r.rounding)" }
  if ($validMiss  -notcontains $r.missing_input_behaviour) { $badEnum += "$($r.id) missing=$($r.missing_input_behaviour)" }
  foreach ($s in $r.steps) { if ($validRound -notcontains $s.rounding) { $badEnum += "$($s.id) rounding=$($s.rounding)" } }
}
Report 'every rounding and missing-input kind is declared' ($badEnum.Count -eq 0) ($badEnum -join ', ')

$stepIds = @($reg.rules | ForEach-Object { $_.steps } | ForEach-Object { $_.id })
$stepDupes = @($stepIds | Group-Object | Where-Object { $_.Count -gt 1 } | ForEach-Object { $_.Name })
Report ("step IDs are unique ({0} steps)" -f $stepIds.Count) ($stepDupes.Count -eq 0) ($stepDupes -join ', ')

$noOverwrite = @($reg.rules | ForEach-Object { $_.steps } | Where-Object { $_.overwrite_policy -ne 'preserve_entered' } | ForEach-Object { $_.id })
Report 'every step declares overwrite_policy = preserve_entered' ($noOverwrite.Count -eq 0) ($noOverwrite -join ', ')

Write-Host ''
Write-Host ("calculations: {0}   algorithms: {1}   steps: {2}   graph edges: {3}   max depth: {4}" -f `
    $reg.rules.Count, $declared.Count, $stepIds.Count, $edges, $maxDepth)
Write-Host ''
if ($fail -gt 0) { Write-Host ("RESULT: {0} check(s) FAILED" -f $fail); exit 1 }
Write-Host 'RESULT: all consistency checks passed'
exit 0
