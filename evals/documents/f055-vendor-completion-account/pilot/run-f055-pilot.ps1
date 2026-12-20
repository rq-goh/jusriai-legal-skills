param(
    [Parameter(Mandatory=$true)]
    [string]$MatterPath,

    [Parameter(Mandatory=$true)]
    [string]$OutDir,

    [switch]$InteractiveReview,

    [switch]$GenAIExtracted,

    [string]$ExtractionEnvelopePath = ''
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

if ($GenAIExtracted.IsPresent) {

    if ([string]::IsNullOrEmpty($ExtractionEnvelopePath)) {
        throw 'GENAI_EXTRACTED_REQUIRES_ENVELOPE'
    }

    if (-not (Test-Path -LiteralPath $ExtractionEnvelopePath)) {
        throw 'GENAI_ENVELOPE_NOT_FOUND'
    }

    $envelopeContent = [System.IO.File]::ReadAllText(
        (Resolve-Path -LiteralPath $ExtractionEnvelopePath).Path,
        $enc
    )

    $envelopeObj = $envelopeContent | ConvertFrom-Json

    if (
        $envelopeObj.document -cne 'F055' -or
        $envelopeObj.status -cne 'READY_FOR_VALIDATION' -or
        $null -eq $envelopeObj.matter
    ) {
        throw 'ENVELOPE_INVALID_STRUCTURE'
    }

    $envelopeMatterJson = $envelopeObj.matter |
        ConvertTo-Json -Depth 100 -Compress

    $submittedMatterObj = [System.IO.File]::ReadAllText(
        $MatterPath, $enc
    ) | ConvertFrom-Json

    $submittedMatterJson = $submittedMatterObj |
        ConvertTo-Json -Depth 100 -Compress

    if ($envelopeMatterJson -cne $submittedMatterJson) {
        throw 'ENVELOPE_MATTER_MISMATCH'
    }

    Write-Host '[PASS] Extraction envelope verified against submitted matter'
}

Write-Host "`n===== 1. CALCULATION PIPELINE ====="

$calcOut = Join-Path $OutDir 'calculation'

& powershell.exe -NoProfile -ExecutionPolicy Bypass `
    -File (Join-Path $here 'calc-f055-matter.ps1') `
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

Write-Host "`n===== 3. EXERCISE FEE REVIEW ====="

. (Join-Path $root 'evals\validation\exercise-fee-review.ps1')

if (
    (Get-FileHash -LiteralPath $MatterPath -Algorithm SHA256).Hash `
        -cne $sourceHash
) {
    throw 'SOURCE_MATTER_CHANGED'
}

$reviewArguments = @{
    Document = 'F055'
    TotalDeposit = $matter.deposit.total_amount
    OptionFee = $matter.option.fee_amount
    ExerciseFee = $matter.deposit.amount_payable_on_exercise
    MatterHash = $sourceHash
}

$confirmation = $null

$reviewStatus = Test-ExerciseFeeReview @reviewArguments

if (
    $reviewStatus -ceq 'REVIEW_REQUIRED' -and
    $InteractiveReview
) {
    Write-Host ''
    Write-Host 'The amount payable on exercise is zero.'
    Write-Host "Total contractual deposit: $($reviewArguments.TotalDeposit)"
    Write-Host "Option fee: $($reviewArguments.OptionFee)"
    Write-Host "Exercise fee: $($reviewArguments.ExerciseFee)"
    Write-Host 'No financial amounts have been changed.'
    Write-Host 'This arrangement remains subject to lawyer review.'
    Write-Host ''

    $answer = Read-Host 'Type CONFIRM ZERO EXERCISE FEE to proceed'

    if ($answer -ceq 'CONFIRM ZERO EXERCISE FEE') {

        $confirmation = [pscustomobject]@{
            confirmed = $true
            document = 'F055'
            matter_hash = $sourceHash
            total_deposit = $reviewArguments.TotalDeposit
            option_fee = $reviewArguments.OptionFee
            exercise_fee = $reviewArguments.ExerciseFee
            confirmed_at_utc = [DateTime]::UtcNow.ToString('o')
            confirmation_source = 'LOCAL_INTERACTIVE_OPERATOR'
        }

        $reviewStatus = Test-ExerciseFeeReview `
            @reviewArguments `
            -Confirmation $confirmation
    }
}

if (
    (Get-FileHash -LiteralPath $MatterPath -Algorithm SHA256).Hash `
        -cne $sourceHash
) {
    throw 'SOURCE_MATTER_CHANGED'
}

$reviewRecord = [ordered]@{
    document = 'F055'
    status = $reviewStatus
    source_sha256 = $sourceHash
    total_deposit = $reviewArguments.TotalDeposit
    option_fee = $reviewArguments.OptionFee
    exercise_fee = $reviewArguments.ExerciseFee
    confirmation = $confirmation
    financial_amounts_adjusted = $false
    legal_approval = $false
}

[IO.File]::WriteAllText(
    (Join-Path $OutDir 'exercise-fee-review.json'),
    (ConvertTo-Json -InputObject $reviewRecord -Depth 20),
    $enc
)

if ($reviewStatus -cnotin @('CONTINUE','CONTINUE_CONFIRMED')) {

    $heldReport = [ordered]@{
        document = 'F055'
        ok = $false
        status = $reviewStatus
        source_matter = $MatterPath
        source_sha256 = $sourceHash
        calculation_report = $calcReportPath
        calculated_schema_valid = $true
        exercise_fee_review = $reviewRecord
        assembly_generated = $false
        docx_generated = $false
        genai_used = $GenAIExtracted.IsPresent
        extraction_envelope_path = $ExtractionEnvelopePath
        legal_approval = $false
    }

    [IO.File]::WriteAllText(
        (Join-Path $OutDir 'pipeline-report.json'),
        (ConvertTo-Json -InputObject $heldReport -Depth 30),
        $enc
    )

    Write-Host "STATUS=$reviewStatus"
    Write-Host 'Document generation has been stopped.'
    throw "EXERCISE_FEE_REVIEW_STOPPED: $reviewStatus"
}

Write-Host "[PASS] Exercise fee review: $reviewStatus"

. (Join-Path $root 'evals\assembly\assembly-runner.ps1')
. (Join-Path $root 'evals\conditions\condition-runner.ps1')
. (Join-Path $base 'f055-builder.ps1')

$asm = Import-AssemblyModel `
    -ModelPath (Join-Path $root 'knowledge\shared\generation\assembly-model.json') `
    -MatterSchemaPath $schema `
    -CalculationRegistryPath $calc

$cm = Import-ConditionModel `
    -ModelPath (Join-Path $root 'knowledge\shared\generation\condition-model.json') `
    -SchemaPath $schema `
    -CalculationRegistryPath $calc

Write-Host "`n===== 4. CONDITIONS ====="

$flags = @{}

foreach ($i in 1..9) {

    $id = 'COND-F055-{0:D3}' -f $i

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

Write-Host "`n===== 5. ASSEMBLY ====="

$doc = Build-F055Assembly `
    -Matter $matter `
    -Conditions $flags

$result = Test-Assembly `
    -Loaded $asm `
    -Document $doc `
    -Matter $matter `
    -OrderManifest @(Get-BlockManifest $doc)

if (-not $result.ok) {
    $result.failures | Format-List
    throw 'ASSEMBLY_FAILED'
}

$assemblyPath = Join-Path $OutDir 'f055.assembly.json'

[System.IO.File]::WriteAllText(
    $assemblyPath,
    (ConvertTo-CanonicalAssemblyJson $asm $doc),
    $enc
)

Write-Host '[PASS] Assembly validation'

if ((Get-FileHash -LiteralPath $MatterPath -Algorithm SHA256).Hash -ne $sourceHash) {
    throw 'SOURCE_MATTER_CHANGED'
}

Write-Host "`n===== 6. DOCX GENERATION ====="

$docxPath = Join-Path $OutDir 'F055-DRAFT.docx'

& python `
    (Join-Path $here 'render_f055_docx.py') `
    $assemblyPath `
    $docxPath

if ($LASTEXITCODE -ne 0) {
    throw 'DOCX_RENDER_FAILED'
}

if (-not (Test-Path -LiteralPath $docxPath)) {
    throw 'DOCX_OUTPUT_MISSING'
}

if (
    (Get-FileHash -LiteralPath $MatterPath -Algorithm SHA256).Hash `
        -cne $sourceHash
) {
    throw 'SOURCE_MATTER_CHANGED_AFTER_RENDER'
}

$report = [ordered]@{
    document = 'F055'
    ok = $true
    status = 'DRAFT_PENDING_REVIEW'
    source_matter = $MatterPath
    source_sha256 = $sourceHash
    calculation_report = $calcReportPath
    calculated_schema_valid = $true
    exercise_fee_review = $reviewRecord
    conditions = $flags
    assembly_generated = $true
    docx_generated = $true
    genai_used = $GenAIExtracted.IsPresent
    extraction_envelope_path = $ExtractionEnvelopePath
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
Write-Host "[PASS] F055 draft generated"
Write-Host "DOCX=$docxPath"
Write-Host "STATUS=DRAFT_PENDING_REVIEW"
Write-Host "F055 PILOT COMPLETE"