# Phase 3 calculation fixture runner.
#
# LOCAL REFERENCE TEST HARNESS ONLY. PowerShell is not the chosen production implementation
# language and nothing about the production runtime follows from this script.
#
# Fixture .json files are pure canonical matter JSON. All test metadata and every expected
# output lives in the paired <fixture>.meta.json sidecar.
#
# Sidecar keys:
#   name, fixture, document, expected (valid|invalid), purpose, data
#   gates               validation_id -> passed|failed|deferred, fed to the engine as the
#                       CALC_DEPENDENT gate state. The engine never evaluates a validation rule.
#   expect_paths        canonical path -> exact expected value
#   expect_absent       canonical paths that must NOT have been written
#   forbidden_values    canonical path -> a value that must NEVER appear (derivation traps)
#   expect_status       calculation_id -> SUCCEEDED|SKIPPED_NOT_REQUIRED|DEFERRED|BLOCKED
#   expect_availability canonical path -> DERIVED_BY_CALCULATION|AUTHORITATIVE_INPUT_PRESENT
#   expect_blocked      calculation ids that must be blocked
#   expect_deferred     calculation ids that must be deferred
#   expect_conflicts    canonical paths that must be reported as an entered/derived conflict
#   expect_gate_failure validation ids that must be reported as a gate failure
#   expect_error        true when the engine must fail closed with a registry error

$ErrorActionPreference = 'Stop'
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$root = Split-Path -Parent (Split-Path -Parent $here)
$enc  = New-Object System.Text.UTF8Encoding($false)

. (Join-Path $here 'calculation-runner.ps1')

$regPath = Join-Path $root 'knowledge\shared\calculations\calculation.rules.json'
$schPath = Join-Path $root 'knowledge\shared\schemas\matter.schema.json'
$valPath = Join-Path $root 'knowledge\shared\validation\validation.rules.json'

$pass = 0; $fail = 0
function Ok($m)  { Write-Host ("  [PASS] {0}" -f $m); $script:pass++ }
function Bad($m) { Write-Host ("  [FAIL] {0}" -f $m); $script:fail++ }

Write-Host ''
Write-Host '========== PHASE 3 CALCULATION FIXTURES =========='
$L = Import-CalculationRegistry -RegistryPath $regPath -SchemaPath $schPath -ValidationRegistryPath $valPath
Write-Host ''
Write-Host ("Registry loaded: {0} calculations, {1} algorithms, topological order resolved" -f `
    $L.Registry.rules.Count, @($L.Registry.algorithms.PSObject.Properties.Name).Count)

function Get-Fixtures($dir) {
    Get-ChildItem (Join-Path $here $dir) -Filter *.json |
        Where-Object { $_.Name -notlike '*.meta.json' } | Sort-Object Name
}

function HasProp($o, $n) { if ($null -eq $o) { return $false }; return (@($o.PSObject.Properties | ForEach-Object { $_.Name }) -contains $n) }

function Invoke-Fixture($file, $expectedDir) {
    $sc = $file.FullName -replace '\.json$', '.meta.json'
    if (-not (Test-Path $sc)) { Bad "$($file.Name): missing sidecar"; return }
    $meta = [System.IO.File]::ReadAllText($sc, $enc) | ConvertFrom-Json

    $issues = @()
    if ($meta.expected -ne $expectedDir) { $issues += "sidecar expected='$($meta.expected)' but the directory implies '$expectedDir'" }
    if ($meta.fixture -ne $file.Name)    { $issues += "sidecar fixture does not match the file name" }
    if (-not $meta.document)             { $issues += 'sidecar has no document' }
    if (-not $meta.purpose)              { $issues += 'sidecar has no purpose' }
    $raw = [System.IO.File]::ReadAllText($file.FullName, $enc)
    if ($raw -match '"expect_' -or $raw -match '"purpose"') { $issues += 'test metadata present in the fixture body' }
    if ($issues.Count -gt 0) { Bad ("{0}: {1}" -f $file.Name, ($issues -join '; ')); return }

    $gates = @{}
    if (HasProp $meta 'gates') { foreach ($g in $meta.gates.PSObject.Properties) { $gates[$g.Name] = $g.Value } }

    $matter = [System.IO.File]::ReadAllText($file.FullName, $enc) | ConvertFrom-Json
    $r = Invoke-Calculations -Loaded $L -Matter $matter -Document $meta.document -ValidationGateResults $gates

    $bad = @()

    # fail-closed expectation
    if ((HasProp $meta 'expect_error') -and $meta.expect_error) {
        if ($r.error) { Ok ("{0}  [{1}] failed closed: {2}" -f $file.Name, $meta.document, $r.error) }
        else { Bad ("{0}: expected the engine to fail closed, but it returned ok={1}" -f $file.Name, $r.ok) }
        return
    }
    if ($r.error) { Bad ("{0}: unexpected registry error: {1}" -f $file.Name, $r.error); return }

    # exact expected outputs
    if (HasProp $meta 'expect_paths') {
        foreach ($p in $meta.expect_paths.PSObject.Properties) {
            $g = Get-CanonicalValue $matter $p.Name $L.Paths
            if (-not $g.found) { $bad += "$($p.Name) absent, want $($p.Value)"; continue }
            $same = $false
            if ($g.value -is [bool] -or $p.Value -is [bool]) { $same = ([bool]$g.value -eq [bool]$p.Value) }
            elseif ($g.value -is [string] -and $p.Value -is [string]) { $same = ([string]$g.value -ceq [string]$p.Value) }
            else { $same = ((ToDecimal $g.value) -eq (ToDecimal $p.Value)) }
            if (-not $same) { $bad += "$($p.Name) got $($g.value), want $($p.Value)" }
        }
    }
    if (HasProp $meta 'expect_absent') {
        foreach ($p in @($meta.expect_absent)) {
            if ((Get-CanonicalValue $matter $p $L.Paths).found) { $bad += "$p should not have been written" }
        }
    }
    if (HasProp $meta 'forbidden_values') {
        foreach ($p in $meta.forbidden_values.PSObject.Properties) {
            $g = Get-CanonicalValue $matter $p.Name $L.Paths
            if ($g.found -and (ToDecimal $g.value) -eq (ToDecimal $p.Value)) { $bad += "$($p.Name) holds the FORBIDDEN value $($p.Value)" }
        }
    }
    if (HasProp $meta 'expect_status') {
        foreach ($s in $meta.expect_status.PSObject.Properties) {
            $got = if ($r.status.ContainsKey($s.Name)) { $r.status[$s.Name] } else { '(not in closure)' }
            if ($got -ne $s.Value) { $bad += "$($s.Name) status $got, want $($s.Value)" }
        }
    }
    if (HasProp $meta 'expect_availability') {
        foreach ($a in $meta.expect_availability.PSObject.Properties) {
            $got = if ($r.data_availability.ContainsKey($a.Name)) { $r.data_availability[$a.Name] } else { 'MISSING' }
            if ($got -ne $a.Value) { $bad += "$($a.Name) availability $got, want $($a.Value)" }
        }
    }
    $blockedIds = @($r.blocked | ForEach-Object { $_.calculation_id } | Sort-Object -Unique)
    if (HasProp $meta 'expect_blocked') {
        $want = @($meta.expect_blocked | Sort-Object -Unique)
        if (($blockedIds -join ',') -ne ($want -join ',')) { $bad += "blocked [$($blockedIds -join ',')], want [$($want -join ',')]" }
    }
    if (HasProp $meta 'expect_deferred') {
        $got = @($r.deferred | ForEach-Object { $_.calculation_id } | Sort-Object -Unique)
        $want = @($meta.expect_deferred | Sort-Object -Unique)
        if (($got -join ',') -ne ($want -join ',')) { $bad += "deferred [$($got -join ',')], want [$($want -join ',')]" }
    }
    if (HasProp $meta 'expect_conflicts') {
        $got = @($r.conflicts | ForEach-Object { $_.path } | Sort-Object -Unique)
        $want = @($meta.expect_conflicts | Sort-Object -Unique)
        if (($got -join ',') -ne ($want -join ',')) { $bad += "conflicts [$($got -join ',')], want [$($want -join ',')]" }
    }
    if (HasProp $meta 'expect_gate_failure') {
        $got = @($r.validation_gate_failures | ForEach-Object { $_.validation_id } | Sort-Object -Unique)
        foreach ($w in @($meta.expect_gate_failure)) { if ($got -notcontains $w) { $bad += "expected a gate failure for $w" } }
    }

    if ($expectedDir -eq 'valid') {
        if (-not $r.ok) { $bad += "engine reported not-ok: blocked [$($blockedIds -join ',')], conflicts $(@($r.conflicts).Count)" }
        # every derived output must carry provenance
        foreach ($w in @($r.outputs_written | Sort-Object -Unique)) {
            $t = @($r.trace | Where-Object { $_.output_path -eq $w })
            if ($t.Count -eq 0) { $bad += "no provenance recorded for $w" }
            elseif (-not $t[0].calculation_id) { $bad += "provenance for $w has no calculation_id" }
        }
    } else {
        if ($r.ok) { $bad += 'engine reported ok for an invalid fixture' }
    }

    if ($bad.Count -eq 0) {
        Ok ("{0}  [{1}] {2} succeeded, {3} written, {4} skipped, {5} deferred, {6} blocked" -f `
            $file.Name, $meta.document, @($r.succeeded).Count, @($r.outputs_written).Count,
            @($r.skipped).Count, @($r.deferred).Count, @($r.blocked).Count)
    } else {
        Bad ("{0}  [{1}]: {2}" -f $file.Name, $meta.document, ($bad -join ' | '))
    }
}

Write-Host ''
Write-Host '-- VALID fixtures: expected outputs must match exactly'
foreach ($f in Get-Fixtures 'valid')   { Invoke-Fixture $f 'valid' }

Write-Host ''
Write-Host '-- INVALID fixtures: the engine must block, defer or fail closed'
foreach ($f in Get-Fixtures 'invalid') { Invoke-Fixture $f 'invalid' }

# ---------------------------------------------------------- behavioural proofs ----
Write-Host ''
Write-Host '-- BEHAVIOURAL PROOFS'
$G = @{ 'VAL-S08'='passed'; 'VAL-S15'='passed' }
function LoadM($rel) { return [System.IO.File]::ReadAllText((Join-Path $here $rel), $enc) | ConvertFrom-Json }

# A. deposit AMOUNT input path
$m = LoadM 'valid\c007-deposit-amount-path-preserved.json'
$r = Invoke-Calculations -Loaded $L -Matter $m -Document 'F010' -ValidationGateResults $G
$t = Get-CanonicalValue $m 'deposit.total_amount' $L.Paths
if ($r.status['CALC-005'] -eq 'SKIPPED_NOT_REQUIRED' -and $r.status['CALC-006'] -eq 'SUCCEEDED' -and
    $r.status['CALC-007'] -eq 'SUCCEEDED' -and (ToDecimal $t.value) -eq [decimal]25000 -and @($r.conflicts).Count -eq 0) {
    Ok 'A. deposit amount path: CALC-005 skipped, CALC-006 still runs from the entered total, CALC-007 does not overwrite it'
} else { Bad ("A. deposit amount path wrong: 005=$($r.status['CALC-005']) 006=$($r.status['CALC-006']) 007=$($r.status['CALC-007']) total=$($t.value)") }

# A2. round trip: percentage path and amount path agree
$mp = LoadM 'valid\c005-deposit-percentage-path.json'
$rp = Invoke-Calculations -Loaded $L -Matter $mp -Document 'F010' -ValidationGateResults $G
$a = @('deposit.total_amount','deposit.percentage','deposit.amount_payable_on_exercise') |
     ForEach-Object { (Get-CanonicalValue $mp $_ $L.Paths).value }
$b = @('deposit.total_amount','deposit.percentage','deposit.amount_payable_on_exercise') |
     ForEach-Object { (Get-CanonicalValue $m  $_ $L.Paths).value }
if (($a -join '|') -eq ($b -join '|')) { Ok ("A2. deposit round trip: both input sides yield {0}" -f ($a -join ' / ')) }
else { Bad ("A2. deposit round trip differs: percentage [$($a -join ',')] vs amount [$($b -join ',')]") }

# B. completion DATE input path
$m = LoadM 'valid\f050-account-total-worked-example.json'
$r = Invoke-Calculations -Loaded $L -Matter $m -Document 'F050' -ValidationGateResults $G
$sd = Get-CanonicalValue $m 'completion.scheduled_date' $L.Paths
$st = Get-CanonicalValue $m 'apportionments.start_date' $L.Paths
if ($r.status['CALC-003'] -eq 'SKIPPED_NOT_REQUIRED' -and $r.status['CALC-009'] -eq 'SUCCEEDED' -and
    $sd.value -eq '2026-08-20' -and $st.value -eq '2026-08-21') {
    Ok 'B. completion date path: CALC-003 skipped, entered date preserved, CALC-009 still derives [A] from it'
} else { Bad ("B. completion date path wrong: 003=$($r.status['CALC-003']) 009=$($r.status['CALC-009']) date=$($sd.value) A=$($st.value)") }

# B2. period path still works
$m = LoadM 'valid\c003-completion-date-from-period.json'
$r = Invoke-Calculations -Loaded $L -Matter $m -Document 'F010' -ValidationGateResults $G
$sd = Get-CanonicalValue $m 'completion.scheduled_date' $L.Paths
if ($r.status['CALC-003'] -eq 'SUCCEEDED' -and $sd.value -eq '2026-10-15') { Ok 'B2. completion period path: CALC-003 derives the date from the exercise date' }
else { Bad "B2. completion period path wrong: 003=$($r.status['CALC-003']) date=$($sd.value)" }

# C. an unused calculation is never executed
$m = LoadM 'valid\f050-account-total-worked-example.json'
$r = Invoke-Calculations -Loaded $L -Matter $m -Document 'F050' -ValidationGateResults $G
$vendorOnly = @('CALC-016','CALC-017','CALC-019','CALC-020','CALC-021')
$leak = @($vendorOnly | Where-Object { $r.status.ContainsKey($_) })
if ($leak.Count -eq 0) { Ok 'C. F050 never executes a vendor-account calculation; the closure excludes CALC-016/017/019/020/021' }
else { Bad ("C. vendor calculations leaked into F050: {0}" -f ($leak -join ',')) }

# D. F060 pulls in no financial calculation
$m = LoadM 'valid\c023-c025-one-party.json'
$r = Invoke-Calculations -Loaded $L -Matter $m -Document 'F060' -ValidationGateResults $G
$fin = @($r.status.Keys | Where-Object { $_ -in @('CALC-008','CALC-016','CALC-017','CALC-019','CALC-020','CALC-021','CALC-022') })
if ($fin.Count -eq 0 -and $r.status.ContainsKey('CALC-024')) { Ok ("D. F060 closure is presentation only: {0}" -f (($r.status.Keys | Sort-Object) -join ',')) }
else { Bad ("D. F060 closure wrong: {0}" -f (($r.status.Keys | Sort-Object) -join ',')) }

# E. CALC-018 can never derive the commission amount
$m = LoadM 'valid\c018-rate-and-amount-both-present.json'
$r = Invoke-Calculations -Loaded $L -Matter $m -Document 'F055' -ValidationGateResults $G
$amt = (Get-CanonicalValue $m 'agent.commission_amount' $L.Paths).value
$derivedTrace = @($r.trace | Where-Object { $_.output_path -eq 'agent.commission_amount' })
if ((ToDecimal $amt) -eq [decimal]7500 -and $derivedTrace.Count -eq 0) {
    Ok 'E. CALC-018: the entered 7,500.00 stands, and no calculation ever wrote agent.commission_amount'
} else { Bad ("E. CALC-018 violated: amount={0} writes={1}" -f $amt, $derivedTrace.Count) }

# E2. no calculation anywhere declares a CPF or loan entry amount as an output
$srcPaths = @('cpf_refunds.entries[].amount','loan_redemptions.entries[].amount','agent.commission_amount','agent.commission_rate_percent')
$producers = @()
foreach ($rule in $L.Registry.rules) { foreach ($o in (AsList $rule.outputs)) { if ($srcPaths -contains $o) { $producers += "$($rule.id)->$o" } } }
if ($producers.Count -eq 0) { Ok 'E2. no calculation produces a CPF amount, a loan amount or either agent field; all four remain inputs' }
else { Bad ("E2. externally supplied values have producers: {0}" -f ($producers -join ',')) }

# F. money is decimal, not binary floating point
$m = LoadM 'valid\m01-money-half-cent-half-up.json'
$r = Invoke-Calculations -Loaded $L -Matter $m -Document 'F010' -ValidationGateResults $G
$v = (Get-CanonicalValue $m 'deposit.total_amount' $L.Paths).value
$dbl = [math]::Round([double]1005 * [double]0.1 / [double]100, 2, [System.MidpointRounding]::AwayFromZero)
if ((ToDecimal $v) -eq [decimal]1.01 -and $dbl -ne 1.01) {
    Ok ("F. money precision: decimal gives 1.01 where binary floating point gives {0}" -f $dbl)
} elseif ((ToDecimal $v) -eq [decimal]1.01) { Ok 'F. money precision: decimal half-up gives 1.01' }
else { Bad ("F. money precision wrong: got {0}, want 1.01" -f $v) }

# G. intermediate precision is not rounded early
$m = LoadM 'valid\m02-money-decimal-not-binary.json'
$r = Invoke-Calculations -Loaded $L -Matter $m -Document 'F050' -ValidationGateResults $G
$amt = (Get-CanonicalValue $m 'apportionments.property_tax.amount' $L.Paths).value
$early = [math]::Round([math]::Round([decimal]370/[decimal]12,2,[System.MidpointRounding]::AwayFromZero) * ([decimal]135/[decimal]31), 2, [System.MidpointRounding]::AwayFromZero)
if ((ToDecimal $amt) -eq [decimal]134.27 -and $early -eq [decimal]134.26) {
    Ok 'G. intermediate precision: the monthly amount is held unrounded, giving 134.27 where premature rounding gives 134.26'
} else { Bad ("G. intermediate precision wrong: got {0}, early-rounded would be {1}" -f $amt, $early) }

# H. account total is the sum of the ROUNDED line items
$m = LoadM 'valid\f050-full-complexity.json'
$r = Invoke-Calculations -Loaded $L -Matter $m -Document 'F050' -ValidationGateResults $G
$plc = (Get-CanonicalValue $m 'completion_account.purchaser.price_less_credits' $L.Paths).value
$tax = (Get-CanonicalValue $m 'apportionments.property_tax.amount' $L.Paths).value
$mnt = (Get-CanonicalValue $m 'apportionments.maintenance.amount' $L.Paths).value
$bal = (Get-CanonicalValue $m 'completion_account.purchaser.balance_payable' $L.Paths).value
if ((ToDecimal $bal) -eq ((ToDecimal $plc) + (ToDecimal $tax) + (ToDecimal $mnt))) {
    Ok ("H. TA-3: the printed total {0} is exactly the sum of the rounded line items" -f $bal)
} else { Bad ("H. total {0} is not the sum of the rounded lines {1} + {2} + {3}" -f $bal,$plc,$tax,$mnt) }

# I. provenance is complete for every derived output
$m = LoadM 'valid\f055-full-complexity.json'
$r = Invoke-Calculations -Loaded $L -Matter $m -Document 'F055' -ValidationGateResults $G
$missingProv = @()
foreach ($w in @($r.outputs_written | Sort-Object -Unique)) {
    $t = @($r.trace | Where-Object { $_.output_path -eq $w })
    if ($t.Count -eq 0 -or -not $t[0].calculation_id -or -not $t[0].step_id -or @($t[0].inputs).Count -eq 0) { $missingProv += $w }
}
if ($missingProv.Count -eq 0) { Ok ("I. provenance: all {0} derived outputs carry calculation_id, step_id, input paths and output path" -f @($r.outputs_written | Sort-Object -Unique).Count) }
else { Bad ("I. provenance incomplete for: {0}" -f ($missingProv -join ',')) }

# ------------------------------------------------------------ negative controls ----
# Each control mutates a COPY of the registry, written to the temp directory. The repository
# registry is never modified.
Write-Host ''
Write-Host '-- HARNESS NEGATIVE CONTROLS (the registry must be rejected)'

$tmp = Join-Path $env:TEMP ("calc-neg-" + $PID)
if (-not (Test-Path $tmp)) { New-Item -ItemType Directory -Path $tmp | Out-Null }

function Test-Rejected($label, $mutate, $expectMatch) {
    $reg = [System.IO.File]::ReadAllText($regPath, $enc) | ConvertFrom-Json
    & $mutate $reg
    $p = Join-Path $tmp ("reg-" + ($label -replace '[^a-zA-Z0-9]', '-') + ".json")
    [System.IO.File]::WriteAllText($p, ($reg | ConvertTo-Json -Depth 40), $enc)
    try {
        Import-CalculationRegistry -RegistryPath $p -SchemaPath $schPath | Out-Null
        Bad ("{0}: the registry was ACCEPTED; the harness did not fail closed" -f $label)
    } catch {
        if ($_.Exception.Message -match $expectMatch) { Ok ("{0} rejected: {1}" -f $label, $_.Exception.Message) }
        else { Bad ("{0}: rejected for the wrong reason: {1}" -f $label, $_.Exception.Message) }
    }
}

Test-Rejected 'unknown algorithm' { param($r) $r.rules[0].steps[0].algorithm = 'compound_interest' } 'unknown algorithm'
Test-Rejected 'unknown CALC dependency' { param($r) $r.rules[5].depends_on = @('CALC-999') } 'depends on unknown calculation'
Test-Rejected 'dependency cycle' {
    param($r)
    ($r.rules | Where-Object { $_.id -eq 'CALC-005' }).depends_on = @('CALC-006')
} 'dependency cycle'
Test-Rejected 'unknown canonical path' { param($r) $r.rules[0].steps[0].params.base = 'option.not_a_field' } 'unaddressable path'
Test-Rejected 'duplicate CALC ID' { param($r) $r.rules[1].id = $r.rules[0].id } 'duplicate calculation ID'
Test-Rejected 'duplicate uncontrolled output producer' {
    param($r)
    ($r.rules | Where-Object { $_.id -eq 'CALC-005' }).PSObject.Properties.Remove('output_selector')
} 'uncontrolled multiple producers'
Test-Rejected 'malformed algorithm parameters' {
    param($r)
    ($r.rules | Where-Object { $_.id -eq 'CALC-006' }).steps[0].params.terms[0].sign = 2
} 'only 1 and -1 are permitted'
Test-Rejected 'output not declared by its rule' {
    param($r)
    ($r.rules | Where-Object { $_.id -eq 'CALC-001' }).outputs = @('option.period_days')
} 'declares outputs'

# validation gate not evaluated: an unevaluated gate must not be treated as passed
$m = LoadM 'valid\f050-account-total-worked-example.json'
$r = Invoke-Calculations -Loaded $L -Matter $m -Document 'F050' -ValidationGateResults @{ 'VAL-S08'='passed' }
$def = @($r.deferred | Where-Object { $_.calculation_id -eq 'CALC-012' })
$wrote = @($r.outputs_written | Where-Object { $_ -like 'apportionments.property_tax.whole_months' })
if ($def.Count -eq 1 -and $wrote.Count -eq 0 -and -not $r.ok) {
    Ok 'validation gate not evaluated: CALC-012 is DEFERRED, nothing downstream is computed, and the result is not ok'
} else { Bad ("gate-not-evaluated control wrong: deferred={0} wrote={1} ok={2}" -f $def.Count, $wrote.Count, $r.ok) }

# forbidden overwrite attempt: an entered authoritative value is never replaced
$m = LoadM 'invalid\i04-conflicting-entered-expiry.json'
$r = Invoke-Calculations -Loaded $L -Matter $m -Document 'F010' -ValidationGateResults $G
$v = (Get-CanonicalValue $m 'option.expiry_date' $L.Paths).value
$c = @($r.conflicts | Where-Object { $_.path -eq 'option.expiry_date' })
if ($v -eq '2026-08-20' -and $c.Count -eq 1 -and -not $r.ok) {
    Ok ("forbidden overwrite: the entered 2026-08-20 stands, the derived {0} is not written, and the conflict is reported" -f $c[0].computed)
} else { Bad ("overwrite control wrong: value={0} conflicts={1} ok={2}" -f $v, $c.Count, $r.ok) }

Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue

Write-Host ''
Write-Host ("TOTAL: {0} checks, {1} passed, {2} failed" -f ($pass + $fail), $pass, $fail)
Write-Host ''
Write-Host 'SCOPE: local reference harness. PowerShell is not the production implementation language.'
if ($fail -gt 0) { exit 1 } else { exit 0 }
