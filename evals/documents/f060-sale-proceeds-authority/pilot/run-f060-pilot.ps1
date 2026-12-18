param(
    [Parameter(Mandatory = $true)]
    [string]$MatterPath,

    [Parameter(Mandatory = $true)]
    [string]$OutDir,

    [switch]$GenAIExtracted,

    [string]$ExtractionEnvelopePath = ''
)

$ErrorActionPreference = 'Stop'

$here = $PSScriptRoot
$family = Split-Path -Parent $here
$root = (Resolve-Path (
    Join-Path $here '..\..\..\..'
)).Path

$enc = New-Object System.Text.UTF8Encoding($false)

function Read-F060Json([string]$Path) {

    return (
        [IO.File]::ReadAllText($Path, $enc) |
            ConvertFrom-Json
    )
}

function Write-F060Json([string]$Path, $Value) {

    if (Test-Path -LiteralPath $Path) {
        throw "OUTPUT_FILE_EXISTS: $Path"
    }

    $json = ConvertTo-Json `
        -InputObject $Value -Depth 100

    $bytes = $enc.GetBytes($json)

    $stream = [IO.File]::Open(
        $Path,
        [IO.FileMode]::CreateNew,
        [IO.FileAccess]::Write,
        [IO.FileShare]::None
    )

    try {
        $stream.Write($bytes, 0, $bytes.Length)
    }
    finally {
        $stream.Dispose()
    }
}

function Assert-F060SourceUnchanged {

    $actual = (
        Get-FileHash -LiteralPath $MatterPath `
            -Algorithm SHA256
    ).Hash

    if ($actual -cne $sourceHash) {
        throw 'SOURCE_MATTER_CHANGED'
    }

    if ($GenAIExtracted.IsPresent) {

        $actualEnvelope = (
            Get-FileHash -LiteralPath $ExtractionEnvelopePath `
                -Algorithm SHA256
        ).Hash

        if ($actualEnvelope -cne $envelopeHash) {
            throw 'EXTRACTION_ENVELOPE_CHANGED'
        }
    }
}

$MatterPath = (
    Resolve-Path -LiteralPath $MatterPath
).Path

if (-not [IO.Path]::IsPathRooted($OutDir)) {
    $OutDir = Join-Path (Get-Location).Path $OutDir
}

$OutDir = [IO.Path]::GetFullPath($OutDir)

if (Test-Path -LiteralPath $OutDir) {
    throw "OUTPUT_EXISTS: $OutDir"
}

# Pilot outputs must remain outside the repository.
$repoPrefix = $root.TrimEnd('\') + '\'

if ($OutDir.Equals(
        $root,
        [StringComparison]::OrdinalIgnoreCase
    ) -or
    $OutDir.StartsWith(
        $repoPrefix,
        [StringComparison]::OrdinalIgnoreCase
    )) {
    throw 'OUTPUT_DIRECTORY_INSIDE_REPOSITORY'
}

$schema = Join-Path $root `
    'knowledge\shared\schemas\matter.schema.json'

$validationPath = Join-Path $root `
    'knowledge\shared\validation\validation.rules.json'

$calculationPath = Join-Path $root `
    'knowledge\shared\calculations\calculation.rules.json'

$assemblyModel = Join-Path $root `
    'knowledge\shared\generation\assembly-model.json'

$manifestPath = Join-Path $root `
    'knowledge\documents\f060-sale-proceeds-authority\f060-block-manifest.json'

$schemaValidator = Join-Path $root `
    'evals\documents\f010-option-to-purchase\pilot\validate_matter_schema.py'

$renderer = Join-Path $here 'render_f060_docx.py'
$verifier = Join-Path $here 'verify_f060_docx.py'
$profile = Join-Path $here 'layout-profile.f060.json'

$validationRunner = Join-Path $root `
    'evals\validation\validation-runner.ps1'

$calculationRunner = Join-Path $root `
    'evals\calculations\calculation-runner.staged.draft.ps1'

$assemblyRunner = Join-Path $root `
    'evals\assembly\assembly-runner.ps1'

$scope = Join-Path $here 'f060-calculation-scope.ps1'
$adapter = Join-Path $here 'calc-f060-matter.ps1'
$builder = Join-Path $family 'f060-builder.ps1'

$required = @(
    $schema,
    $validationPath,
    $calculationPath,
    $assemblyModel,
    $manifestPath,
    $schemaValidator,
    $renderer,
    $verifier,
    $profile,
    $validationRunner,
    $calculationRunner,
    $assemblyRunner,
    $scope,
    $adapter,
    $builder
)

foreach ($file in $required) {

    if (-not (Test-Path -LiteralPath $file -PathType Leaf)) {
        throw "REQUIRED_COMPONENT_MISSING: $file"
    }
}

$sourceHash = (
    Get-FileHash -LiteralPath $MatterPath -Algorithm SHA256
).Hash

$matter = Read-F060Json $MatterPath

$envelopeHash = $null
$envelopeVerified = $false

Write-Host "`n===== 1. EXTRACTION ENVELOPE ====="

if ($GenAIExtracted.IsPresent) {

    if ([string]::IsNullOrWhiteSpace(
        $ExtractionEnvelopePath
    )) {
        throw 'GENAI_EXTRACTED_REQUIRES_ENVELOPE'
    }

    $ExtractionEnvelopePath = (
        Resolve-Path -LiteralPath $ExtractionEnvelopePath
    ).Path

    $envelopeHash = (
        Get-FileHash -LiteralPath $ExtractionEnvelopePath `
            -Algorithm SHA256
    ).Hash

    $envelope = Read-F060Json $ExtractionEnvelopePath

    if ($envelope.document -cne 'F060' -or
        $envelope.status -cne 'READY_FOR_VALIDATION' -or
        $null -eq $envelope.matter) {
        throw 'ENVELOPE_INVALID_STRUCTURE'
    }

    $envelopeJson = ConvertTo-Json `
        -InputObject $envelope.matter -Depth 100 -Compress

    $matterJson = ConvertTo-Json `
        -InputObject $matter -Depth 100 -Compress

    if ($envelopeJson -cne $matterJson) {
        throw 'ENVELOPE_MATTER_MISMATCH'
    }

    # Derived vendor names must originate from CALC-024,
    # not from the GenAI extraction layer.
    if ($null -ne $matter.vendors -and
        $null -ne $matter.vendors.PSObject.Properties[
            'names_joined'
        ]) {
        throw 'GENAI_DERIVED_VENDOR_NAMES_NOT_ALLOWED'
    }

    $envelopeVerified = $true

    Write-Host '[PASS] Extraction envelope verified'
}
else {

    if (-not [string]::IsNullOrWhiteSpace(
        $ExtractionEnvelopePath
    )) {
        throw 'ENVELOPE_REQUIRES_GENAI_EXTRACTED_SWITCH'
    }

    Write-Host '[INFO] Direct canonical matter input'
}

Assert-F060SourceUnchanged

New-Item -ItemType Directory -Path $OutDir |
    Out-Null

$reportPath = Join-Path $OutDir 'pipeline-report.json'

$report = [ordered]@{
    document = 'F060'
    ok = $false
    status = 'IN_PROGRESS'
    stage = 'PRE_SCHEMA'
    source_matter = $MatterPath
    source_sha256 = $sourceHash
    genai_extracted = $GenAIExtracted.IsPresent
    extraction_envelope_verified = $envelopeVerified
    extraction_envelope_path = $ExtractionEnvelopePath
    extraction_envelope_sha256 = $envelopeHash
    input_schema_valid = $false
    calculation_invoked = $false
    calculation_valid = $false
    calculated_schema_valid = $false
    post_calc_validation_valid = $false
    post_calc_validation_report = $null
    assembly_valid = $false
    independent_manifest = $false
    assembly_generated = $false
    docx_generated = $false
    independent_docx_verification = $false
    independent_docx_verification_report = $null
    candidate_docx_path = $null
    source_unchanged = $false
    legal_approval = $false
    calculated_matter_path = $null
    calculation_report = $null
    assembly_path = $null
    docx_path = $null
    docx_sha256 = $null
    error = $null
}

$promotedByThisRun = $false

try {

    Write-Host "`n===== 2. INPUT SCHEMA ====="

    & python -B -X utf8 $schemaValidator `
        --matter $MatterPath `
        --schema $schema

    if ($LASTEXITCODE -ne 0) {
        throw 'INPUT_SCHEMA_FAILED'
    }

    $report.input_schema_valid = $true

    Assert-F060SourceUnchanged

    Write-Host "`n===== 3. VALIDATION AND CALCULATION ====="

    $report.stage = 'VALIDATION_CALCULATION'

    . $validationRunner
    . $calculationRunner
    . $scope
    . $adapter

    $validationLoaded = Import-ValidationRegistry `
        -RegistryPath $validationPath `
        -SchemaPath $schema

    $calculationLoaded = Import-F060CalculationRegistry `
        -RegistryPath $calculationPath `
        -SchemaPath $schema `
        -ValidationRegistryPath $validationPath

    $result = Invoke-F060MatterCalculation `
        -Matter $matter `
        -ValidationLoaded $validationLoaded `
        -CalculationLoaded $calculationLoaded

    $calcReportPath = Join-Path $OutDir `
        'calculation-report.json'

    Write-F060Json $calcReportPath $result

    $report.calculation_report = $calcReportPath
    $report.calculation_invoked = $result.calculation_invoked

    if ($result.ok -ne $true -or
        $result.stage -cne 'CALCULATED' -or
        $null -eq $result.matter) {

        $report.stage = $result.stage

        throw "MATTER_CALCULATION_REJECTED: $($result.stage)"
    }

    $report.calculation_valid = $true

    $calculatedPath = Join-Path $OutDir `
        'calculated-matter.json'

    Write-F060Json $calculatedPath $result.matter

    $report.calculated_matter_path = $calculatedPath

    Write-Host '[PASS] F060 validation and CALC-024'

    Write-Host "`n===== 4. POST-CALCULATION SCHEMA ====="

    $report.stage = 'POST_SCHEMA'

    & python -B -X utf8 $schemaValidator `
        --matter $calculatedPath `
        --schema $schema

    if ($LASTEXITCODE -ne 0) {
        throw 'CALCULATED_SCHEMA_FAILED'
    }

    $report.calculated_schema_valid = $true

    $calculated = Read-F060Json $calculatedPath

    Write-Host "`n===== 4A. POST_CALC VALIDATION ====="

    $report.stage = 'POST_CALC'

    $beforePostCalc = ConvertTo-Json `
        -InputObject $calculated -Depth 100 -Compress

    $postCalc = Invoke-Validation `
        -Loaded $validationLoaded `
        -Matter $calculated `
        -Document 'F060' `
        -Phase 'POST_CALC' `
        -AvailableCalculations @($result.calculation.succeeded)

    $postCalcPath = Join-Path $OutDir `
        'post-calc-validation-report.json'

    Write-F060Json $postCalcPath $postCalc

    $report.post_calc_validation_report = $postCalcPath

    if ($postCalc.valid -ne $true -or
        $postCalc.document -cne 'F060' -or
        $postCalc.phase -cne 'POST_CALC' -or
        @($postCalc.failures).Count -ne 0 -or
        @($postCalc.deferred).Count -ne 0 -or
        @($postCalc.blocked_calculations).Count -ne 0) {
        throw 'POST_CALC_VALIDATION_FAILED'
    }

    $afterPostCalc = ConvertTo-Json `
        -InputObject $calculated -Depth 100 -Compress

    if ($beforePostCalc -cne $afterPostCalc) {
        throw 'POST_CALC_MUTATED_MATTER'
    }

    $report.post_calc_validation_valid = $true

    Write-Host '[PASS] POST_CALC validation'

    Assert-F060SourceUnchanged

    Write-Host "`n===== 5. ASSEMBLY ====="

    $report.stage = 'ASSEMBLY'

    . $assemblyRunner
    . $builder

    $asm = Import-AssemblyModel `
        -ModelPath $assemblyModel `
        -MatterSchemaPath $schema `
        -CalculationRegistryPath $calculationPath

    $manifest = Read-F060Json $manifestPath

    if ($manifest.document_id -cne 'F060' -or
        $manifest.document_key -cne 'sale-proceeds-authority' -or
        $manifest.top_level_block_count -ne 38 -or
        @($manifest.top_level_block_order).Count -ne 38 -or
        @($manifest.top_level_block_order |
            Sort-Object -Unique).Count -ne 38 -or
        $manifest.condition_count -ne 0 -or
        $manifest.prohibited_manual_blank_count -ne 5) {
        throw 'INVALID_F060_INDEPENDENT_MANIFEST'
    }

    $doc = Build-F060Assembly -Matter $calculated

    $orderManifest = @($manifest.top_level_block_order)

    $actualOrder = @(
        $doc.sections[0].blocks |
            ForEach-Object { $_.trace.spec_block_id }
    )

    if (($actualOrder -join '|') -cne
        ($orderManifest -join '|')) {
        throw 'F060_INDEPENDENT_BLOCK_ORDER_MISMATCH'
    }

    # Preserve the independent 38-block body comparison above.
    # ASM-07 also traverses the footer and nested signature blocks.
    if ($manifest.page_setup.header_present -ne $false -or
        $manifest.page_setup.footer_present -ne $true -or
        $manifest.signature_repeat.spec_block_id -cne 'F060-X-01' -or
        $manifest.signature_repeat.collection_source -cne 'vendors.entries' -or
        $orderManifest[-1] -cne 'F060-X-01') {
        throw 'INVALID_F060_EXPANDED_MANIFEST_CONTRACT'
    }

    $vendorCount = @($calculated.vendors.entries).Count

    if ($vendorCount -lt 1) {
        throw 'INVALID_F060_MANIFEST_VENDOR_COUNT'
    }

    # Expected order comes from the accepted manifest and
    # validated matter, never from the generated assembly.
    $expandedOrderManifest = @('F060-FOOTER') + $orderManifest

    for ($i = 0; $i -lt $vendorCount; $i++) {
        $expandedOrderManifest += @(
            'F060-X-01',
            'F060-X-01'
        )
    }

    if ($expandedOrderManifest.Count -ne (39 + 2 * $vendorCount)) {
        throw 'INVALID_F060_EXPANDED_MANIFEST_COUNT'
    }

    Write-Host (
        '[PASS] Independent manifest: 38 body blocks; {0} expanded entries' -f
        $expandedOrderManifest.Count
    )

    $assemblyResult = Test-Assembly `
        -Loaded $asm `
        -Document $doc `
        -Matter $calculated `
        -OrderManifest $expandedOrderManifest

    if ($assemblyResult.ok -ne $true) {

        $assemblyResult.failures | Format-List

        throw 'ASSEMBLY_VALIDATION_FAILED'
    }

    $report.assembly_valid = $true
    $report.independent_manifest = $true

    $assemblyPath = Join-Path $OutDir 'f060.assembly.json'

    if (Test-Path -LiteralPath $assemblyPath) {
        throw 'ASSEMBLY_OUTPUT_EXISTS'
    }

    [IO.File]::WriteAllText(
        $assemblyPath,
        (ConvertTo-CanonicalAssemblyJson $asm $doc),
        $enc
    )

    $report.assembly_generated = $true
    $report.assembly_path = $assemblyPath

    Write-Host '[PASS] Assembly and independent block order'

    Assert-F060SourceUnchanged

    Write-Host "`n===== 6. DOCX GENERATION ====="

    $report.stage = 'RENDER'

    $docxPath = Join-Path $OutDir 'F060-DRAFT.docx'

    $candidatePath = Join-Path $OutDir `
        'F060-CANDIDATE.docx'

    $verificationPath = Join-Path $OutDir `
        'docx-verification-report.json'

    $report.candidate_docx_path = $candidatePath

    $assemblyHash = (
        Get-FileHash -LiteralPath $assemblyPath `
            -Algorithm SHA256
    ).Hash

    & python -B -X utf8 $renderer `
        --assembly $assemblyPath `
        --output $candidatePath `
        --profile $profile

    if ($LASTEXITCODE -ne 0) {
        throw 'DOCX_RENDER_FAILED'
    }

    if (-not (Test-Path -LiteralPath $candidatePath -PathType Leaf)) {
        throw 'DOCX_OUTPUT_MISSING'
    }

    if ((Get-Item -LiteralPath $candidatePath).Length -le 0) {
        throw 'DOCX_OUTPUT_EMPTY'
    }

    Assert-F060SourceUnchanged

    if ((Get-FileHash -LiteralPath $assemblyPath).Hash `
        -cne $assemblyHash) {
        throw 'ASSEMBLY_CHANGED_DURING_RENDER'
    }

    $candidateHash = (
        Get-FileHash -LiteralPath $candidatePath `
            -Algorithm SHA256
    ).Hash

    Write-Host "`n===== 7. INDEPENDENT DOCX VERIFICATION ====="

    $report.stage = 'DOCX_VERIFICATION'

    & python -B -X utf8 $verifier `
        --assembly $assemblyPath `
        --docx $candidatePath `
        --report $verificationPath

    if ($LASTEXITCODE -ne 0) {
        throw 'INDEPENDENT_DOCX_VERIFICATION_FAILED'
    }

    if (-not (Test-Path -LiteralPath $verificationPath -PathType Leaf)) {
        throw 'DOCX_VERIFICATION_REPORT_MISSING'
    }

    $verification = Read-F060Json $verificationPath

    $report.independent_docx_verification_report = `
        $verificationPath

    if ($verification.ok -ne $true -or
        $verification.document -cne 'F060' -or
        $verification.legal_approval -ne $false -or
        $verification.checks_passed -ne 25 -or
        $verification.vendor_count -ne $vendorCount -or
        $verification.assembly_sha256 -ine $assemblyHash -or
        $verification.docx_sha256 -ine $candidateHash) {
        throw 'INVALID_DOCX_VERIFICATION_REPORT'
    }

    if ((Get-FileHash -LiteralPath $assemblyPath).Hash `
        -cne $assemblyHash) {
        throw 'ASSEMBLY_CHANGED_DURING_VERIFICATION'
    }

    if ((Get-FileHash -LiteralPath $candidatePath).Hash `
        -cne $candidateHash) {
        throw 'DOCX_CHANGED_DURING_VERIFICATION'
    }

    Assert-F060SourceUnchanged

    $report.independent_docx_verification = $true

    Write-Host '[PASS] Independent DOCX verification'

    Write-Host "`n===== 8. VERIFIED DRAFT PROMOTION ====="

    $report.stage = 'PROMOTION'

    # File.Move refuses to overwrite an existing destination.
    [IO.File]::Move($candidatePath, $docxPath)

    $promotedByThisRun = $true

    if ((Get-FileHash -LiteralPath $docxPath).Hash `
        -cne $candidateHash) {
        throw 'PROMOTED_DOCX_CHECKSUM_MISMATCH'
    }

    Assert-F060SourceUnchanged

    $report.docx_generated = $true
    $report.docx_path = $docxPath
    $report.docx_sha256 = $candidateHash
    $report.candidate_docx_path = $null

    $report.source_unchanged = $true
    $report.stage = 'COMPLETE'
    $report.status = 'DRAFT_PENDING_REVIEW'
    $report.ok = $true

    Write-F060Json $reportPath $report

    Write-Host "`n[PASS] Original matter unchanged"
    Write-Host '[PASS] F060 draft generated'
    Write-Host "DOCX=$docxPath"
    Write-Host "REPORT=$reportPath"
    Write-Host 'STATUS=DRAFT_PENDING_REVIEW'
    Write-Host 'F060 PILOT COMPLETE'
}
catch {

    $report.ok = $false
    $report.status = 'FAILED'
    $report.error = $_.Exception.Message

    # If a later operation fails after promotion, withdraw
    # the final draft created by this run.
    if ($promotedByThisRun -and
        (Test-Path -LiteralPath $docxPath -PathType Leaf)) {

        try {
            $failedPath = Join-Path $OutDir `
                'F060-FAILED-CANDIDATE.docx'

            [IO.File]::Move($docxPath, $failedPath)

            $report.candidate_docx_path = $failedPath
        }
        catch {
            $report.error += (
                '; FINAL_DRAFT_WITHDRAWAL_FAILED: ' +
                $_.Exception.Message
            )
        }
    }

    $report.docx_generated = $false
    $report.docx_path = $null
    $report.docx_sha256 = $null

    try {
        Assert-F060SourceUnchanged
        $report.source_unchanged = $true
    }
    catch {
        $report.source_unchanged = $false
    }

    if (-not (Test-Path -LiteralPath $reportPath)) {
        Write-F060Json $reportPath $report
    }

    Write-Host 'STATUS=FAILED'
    Write-Host "STAGE=$($report.stage)"
    Write-Host "REPORT=$reportPath"

    throw
}