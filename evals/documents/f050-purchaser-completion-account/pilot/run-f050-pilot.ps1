param(
    [Parameter(Mandatory=$true)]
    [string]$MatterPath,

    [Parameter(Mandatory=$true)]
    [string]$OutDir
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$base = Split-Path -Parent $here
$root = (Resolve-Path (Join-Path $here '..\..\..\..')).Path

$MatterPath = (Resolve-Path -LiteralPath $MatterPath).Path

if (-not [System.IO.Path]::IsPathRooted($OutDir)) {
    $OutDir = Join-Path (Get-Location).Path $OutDir
}

$OutDir = [System.IO.Path]::GetFullPath($OutDir)

if (Test-Path -LiteralPath $OutDir) {
    throw "OUTPUT_EXISTS: $OutDir"
}

$enc = New-Object System.Text.UTF8Encoding($false)

$schema = Join-Path $root 'knowledge\shared\schemas\matter.schema.json'
$calc = Join-Path $root 'knowledge\shared\calculations\calculation.rules.json'

$sourceHash = (Get-FileHash -LiteralPath $MatterPath -Algorithm SHA256).Hash

Write-Host "`n===== 1. CALCULATION PIPELINE ====="

$calcOut = Join-Path $OutDir 'calculation'

& powershell.exe -NoProfile -ExecutionPolicy Bypass `
    -File (Join-Path $here 'calc-f050-matter.ps1') `
    -MatterPath $MatterPath `
    -OutDir $calcOut

if ($LASTEXITCODE -ne 0) {
    throw 'CALCULATION_PIPELINE_FAILED'
}

$calculatedPath = Join-Path $calcOut 'calculated-matter.json'
$calcReportPath = Join-Path $calcOut 'calculation-report.json'

$calcReport = Get-Content -LiteralPath $calcReportPath `
    -Raw -Encoding UTF8 | ConvertFrom-Json

if ($calcReport.ok -ne $true) {
    throw 'CALCULATION_REPORT_FAILED'
}

Write-Host "`n===== 2. POST-CALCULATION SCHEMA ====="

& python `
    (Join-Path $root 'evals\documents\f010-option-to-purchase\pilot\validate_matter_schema.py') `
    --matter $calculatedPath `
    --schema $schema

if ($LASTEXITCODE -ne 0) {
    throw 'CALCULATED_SCHEMA_FAILED'
}

$matter = Get-Content -LiteralPath $calculatedPath `
    -Raw -Encoding UTF8 | ConvertFrom-Json

. (Join-Path $root 'evals\assembly\assembly-runner.ps1')
. (Join-Path $root 'evals\conditions\condition-runner.ps1')
. (Join-Path $base 'f050-builder.ps1')

$asm = Import-AssemblyModel `
    -ModelPath (Join-Path $root 'knowledge\shared\generation\assembly-model.json') `
    -MatterSchemaPath $schema `
    -CalculationRegistryPath $calc

$cm = Import-ConditionModel `
    -ModelPath (Join-Path $root 'knowledge\shared\generation\condition-model.json') `
    -SchemaPath $schema `
    -CalculationRegistryPath $calc

Write-Host "`n===== 3. CONDITIONS ====="

$flags = @{}

foreach ($id in @(
    'COND-F050-001',
    'COND-F050-002',
    'COND-F050-003',
    'COND-F050-004',
    'INL-F050-001',
    'INL-F050-002'
)) {
    if ($id -eq 'INL-F050-002' -and
        $flags.ContainsKey('COND-F050-004') -and
        $flags['COND-F050-004'] -eq $false) {

        $flags[$id] = $false
        Write-Host "[SKIP] $id : maintenance not applicable"
        continue
    }

    $r = Invoke-Condition `
        -Loaded $cm `
        -Matter $matter `
        -ConditionId $id

    if ($r.status -notin @('TRUE','FALSE')) {
        throw "CONDITION_UNRESOLVED: $id"
    }

    $flags[$id] = ($r.status -eq 'TRUE')

    Write-Host "[PASS] $id : $($r.status)"
}

Write-Host "`n===== 4. ASSEMBLY ====="

$doc = Build-F050Assembly $matter $flags

$result = Test-Assembly `
    -Loaded $asm `
    -Document $doc `
    -Matter $matter `
    -OrderManifest @(Get-BlockManifest $doc)

if (-not $result.ok) {
    $result.failures | Format-List
    throw 'ASSEMBLY_FAILED'
}

$assemblyPath = Join-Path $OutDir 'f050.assembly.json'

[System.IO.File]::WriteAllText(
    $assemblyPath,
    (ConvertTo-CanonicalAssemblyJson $asm $doc),
    $enc
)

Write-Host '[PASS] Assembly validation'

if ((Get-FileHash -LiteralPath $MatterPath -Algorithm SHA256).Hash -ne $sourceHash) {
    throw 'SOURCE_MATTER_CHANGED'
}

Write-Host "`n===== 5. DOCX GENERATION ====="

$docxPath = Join-Path $OutDir 'F050-DRAFT.docx'

& python `
    (Join-Path $here 'render_f050_docx.py') `
    $assemblyPath `
    $docxPath

if ($LASTEXITCODE -ne 0) {
    throw 'DOCX_RENDER_FAILED'
}

if (-not (Test-Path -LiteralPath $docxPath)) {
    throw 'DOCX_OUTPUT_MISSING'
}

$report = [ordered]@{
    document = 'F050'
    ok = $true
    status = 'DRAFT_PENDING_REVIEW'
    source_matter = $MatterPath
    source_sha256 = $sourceHash
    calculation_report = $calcReportPath
    calculated_schema_valid = $true
    conditions = $flags
    assembly_valid = $true
    independent_manifest = $false
    independent_financial_verification = $false
    independent_docx_verification = $false
    assembly_path = $assemblyPath
    docx_path = $docxPath
    legal_approval = $false
}

[System.IO.File]::WriteAllText(
    (Join-Path $OutDir 'pipeline-report.json'),
    (ConvertTo-Json -InputObject $report -Depth 30),
    $enc
)

Write-Host "`n[PASS] Original matter unchanged"
Write-Host "[PASS] F050 draft generated"
Write-Host "DOCX=$docxPath"
Write-Host "STATUS=DRAFT_PENDING_REVIEW"
Write-Host "F050 PILOT COMPLETE"