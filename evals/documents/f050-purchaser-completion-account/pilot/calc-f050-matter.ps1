param(
    [Parameter(Mandatory=$true)]
    [string]$MatterPath,

    [Parameter(Mandatory=$true)]
    [string]$OutDir
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$root = (Resolve-Path (Join-Path $here '..\..\..\..')).Path

$matterPath = (Resolve-Path -LiteralPath $MatterPath).Path

$schema = Join-Path $root 'knowledge\shared\schemas\matter.schema.json'
$valPath = Join-Path $root 'knowledge\shared\validation\validation.rules.json'
$calcPath = Join-Path $root 'knowledge\shared\calculations\calculation.rules.json'

$schemaValidator = Join-Path $root 'evals\documents\f010-option-to-purchase\pilot\validate_matter_schema.py'

if (Test-Path -LiteralPath $OutDir) {
    throw "OUTPUT_EXISTS: $OutDir"
}

if (-not [System.IO.Path]::IsPathRooted($OutDir)) {
    $OutDir = Join-Path (Get-Location).Path $OutDir
}
$OutDir = [System.IO.Path]::GetFullPath($OutDir)

. (Join-Path $root 'evals\validation\validation-runner.ps1')
. (Join-Path $root 'evals\calculations\calculation-runner.staged.draft.ps1')
. (Join-Path $here 'f050-validation-adapter.ps1')

$enc = New-Object System.Text.UTF8Encoding($false)

Write-Host '===== 1. SCHEMA VALIDATION ====='

& python $schemaValidator --matter $matterPath --schema $schema

if ($LASTEXITCODE -ne 0) {
    throw 'SCHEMA_GATE_FAILED'
}

$matter = [System.IO.File]::ReadAllText(
    $matterPath, $enc
) | ConvertFrom-Json

$validationRegistry = Import-ValidationRegistry $valPath $schema
$calculationRegistry = Import-CalculationRegistry $calcPath $schema $valPath

Write-Host '===== 2. MANDATORY INPUTS ====='

$missing = Get-MissingInputs `
    -Loaded $validationRegistry `
    -Matter $matter `
    -Document 'F050' `
    -Phase 'PRE_CALC'

if ($missing.complete -ne $true) {
    $missing | ConvertTo-Json -Depth 30
    throw 'MISSING_INPUTS: nothing generated'
}

Write-Host '[PASS] Mandatory inputs complete'

Write-Host '===== 3. PRE-CALCULATION VALIDATION ====='

$pre = Invoke-Validation `
    -Loaded $validationRegistry `
    -Matter $matter `
    -Document 'F050' `
    -Phase 'PRE_CALC'

if ($pre.valid -ne $true -or
    @($pre.failures).Count -gt 0) {

    $pre | ConvertTo-Json -Depth 30
    throw 'PRE_CALC_VALIDATION_FAILED'
}

Write-Host '[PASS] Pre-calculation validation'

Write-Host '===== 4. LIVE CALCULATIONS ====='

$callback = {
    param($CurrentMatter, $CurrentDocument, $Completed)

    Invoke-F050CalculationValidation `
        -Loaded $validationRegistry `
        -Matter $CurrentMatter `
        -Document $CurrentDocument `
        -AvailableCalculations $Completed
}

$calc = Invoke-Calculations `
    -Loaded $calculationRegistry `
    -Matter $matter `
    -Document 'F050' `
    -ValidationCallback $callback

if ($calc.ok -ne $true) {
    $calc | ConvertTo-Json -Depth 50
    throw 'CALCULATION_FAILED'
}

if ($calc.succeeded -notcontains 'CALC-022') {
    throw 'CALCULATION_INCOMPLETE: CALC-022 missing'
}

Write-Host '[PASS] Calculations completed'

Write-Host '===== 5. POST-CALCULATION VALIDATION ====='

$post = Invoke-Validation `
    -Loaded $validationRegistry `
    -Matter $matter `
    -Document 'F050' `
    -Phase 'POST_CALC' `
    -AvailableCalculations @($calc.succeeded)

if ($post.valid -ne $true -or
    @($post.failures).Count -gt 0 -or
    @($post.deferred).Count -gt 0) {

    $post | ConvertTo-Json -Depth 30
    throw 'POST_CALC_VALIDATION_FAILED'
}

Write-Host '[PASS] Post-calculation validation'

Write-Host '===== 6. EXPORT CALCULATED MATTER ====='

New-Item -ItemType Directory -Path $OutDir |
    Out-Null

$report = [ordered]@{
    document = 'F050'
    ok = $true
    source_matter = $matterPath
    schema_valid = $true
    mandatory_inputs = $missing
    validation_pre_calc = $pre
    calculations = $calc
    validation_post_calc = $post
}

[System.IO.File]::WriteAllText(
    (Join-Path $OutDir 'calculated-matter.json'),
    (ConvertTo-Json -InputObject $matter -Depth 100),
    $enc
)

[System.IO.File]::WriteAllText(
    (Join-Path $OutDir 'calculation-report.json'),
    (ConvertTo-Json -InputObject $report -Depth 100),
    $enc
)

Write-Host ('CALCULATED_MATTER=' +
    (Join-Path $OutDir 'calculated-matter.json'))

Write-Host ('CALCULATION_REPORT=' +
    (Join-Path $OutDir 'calculation-report.json'))

Write-Host 'F050 CALCULATION STAGE COMPLETE'