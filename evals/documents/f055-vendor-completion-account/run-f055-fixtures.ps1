[CmdletBinding()]
param(
    [ValidateSet('Quick','Full')]
    [string]$Mode = 'Quick'
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$root = (Resolve-Path (Join-Path $here '..\..\..')).Path
$enc = New-Object System.Text.UTF8Encoding($false)

. (Join-Path $root 'evals\assembly\assembly-runner.ps1')
. (Join-Path $root 'evals\conditions\condition-runner.ps1')
. (Join-Path $here 'f055-builder.ps1')

function Read-F055FixtureJson {
    param([string]$Path)

    return (
        [IO.File]::ReadAllText($Path, $enc) |
        ConvertFrom-Json
    )
}

function Get-F055FixtureProperty {
    param($Object, [string]$Name)

    if ($null -eq $Object) {
        return $null
    }

    if ($Object -is [System.Collections.IDictionary]) {
        if ($Object.Contains($Name)) {
            return $Object[$Name]
        }

        return $null
    }

    $property = $Object.PSObject.Properties[$Name]

    if ($null -ne $property) {
        return $property.Value
    }

    return $null
}

function Get-F055FixtureParagraphs {
    param($Node)

    if ($null -eq $Node) {
        return
    }

    $kind = Get-F055FixtureProperty $Node 'kind'

    if ($kind -eq 'paragraph') {

        $text = @(
            foreach ($run in @($Node.runs)) {
                [string]$run.text
            }
        ) -join ''

        if ($text.Length -gt 0) {
            Write-Output $text
        }

        return
    }

    if ($kind -eq 'spacer') {
        return
    }

    if (
        $kind -eq 'resolved_conditional' -and
        $Node.outcome -eq 'omitted'
    ) {
        return
    }

    foreach ($child in @(
        Get-F055FixtureProperty $Node 'blocks'
    )) {
        Get-F055FixtureParagraphs $child
    }
}

function Assert-F055Fixture {
    param(
        [bool]$Passed,
        [string]$Message
    )

    if (-not $Passed) {
        throw $Message
    }
}

function Assert-F055FixtureText {
    param(
        [string]$Expected,
        [string]$Actual,
        [string]$Context
    )

    if ($Expected -cne $Actual) {
        throw (
            "$Context mismatch. " +
            "Expected: [$Expected] Actual: [$Actual]"
        )
    }
}

function Test-F055IndependentContent {
    param(
        $Document,
        $Golden
    )

    $name = [string]$Golden.scenario

    Assert-F055Fixture `
        (@($Document.sections).Count -eq 1) `
        "$name section count"

    $section = $Document.sections[0]
    $blocks = @($section.blocks)

    Assert-F055Fixture `
        ($blocks.Count -eq 7) `
        "$name body block count"

    foreach ($i in 0..2) {

        $actual = @(
            Get-F055FixtureParagraphs $blocks[$i]
        ) -join "`n"

        Assert-F055FixtureText `
            ([string]$Golden.heading[$i]) `
            $actual `
            "$name heading $i"
    }

    Assert-F055Fixture `
        (
            $blocks[1].kind -eq 'paragraph' -and
            @(Get-F055FixtureParagraphs $blocks[1]).Count -eq 0
        ) `
        "$name blank heading paragraph"

    Assert-F055Fixture `
        (
            $blocks[3].kind -eq 'spacer' -and
            (Get-F055FixtureProperty $blocks[3] 'count') -eq 1
        ) `
        "$name heading spacer"

    Assert-F055Fixture `
        (
            $blocks[5].kind -eq 'spacer' -and
            (Get-F055FixtureProperty $blocks[5] 'count') `
                -eq $Golden.post_table_spacer_count
        ) `
        "$name post-table spacer"

    Assert-F055FixtureText `
        ([string]$Golden.closing_sentence) `
        (@(Get-F055FixtureParagraphs $blocks[6]) -join "`n") `
        "$name closing sentence"

    Assert-F055FixtureText `
        ([string]$Golden.footer) `
        (@(Get-F055FixtureParagraphs $section.footer) -join "`n") `
        "$name footer"

    $table = $blocks[4]

    Assert-F055Fixture `
        (
            $table.kind -eq 'table' -and
            @($table.rows).Count -eq 20 -and
            @($Golden.rows).Count -eq 20
        ) `
        "$name table structure"

    foreach ($i in 0..19) {

        $expected = $Golden.rows[$i]
        $row = $table.rows[$i]
        $cells = @($row.cells)

        $rowId = [string]$row.trace.spec_block_id

        Assert-F055FixtureText `
            ([string]$expected.row_id) `
            $rowId `
            "$name row identity"

        $merged = [bool]$expected.merged_label

        $expectedCells = 3

        if ($merged) {
            $expectedCells = 2
        }

        Assert-F055Fixture `
            ($cells.Count -eq $expectedCells) `
            "$name $rowId cell count"

        $label = @(
            Get-F055FixtureParagraphs $cells[0]
        ) -join "`n"

        Assert-F055FixtureText `
            (@($expected.label_paragraphs) -join "`n") `
            $label `
            "$name $rowId label"

        $deduction = ''

        if ($merged) {

            Assert-F055Fixture `
                (
                    (Get-F055FixtureProperty $cells[0] 'grid_span') `
                        -eq 2
                ) `
                "$name $rowId merged span"

            $running = @(
                Get-F055FixtureParagraphs $cells[1]
            ) -join "`n"
        }
        else {

            $deduction = @(
                Get-F055FixtureParagraphs $cells[1]
            ) -join "`n"

            $running = @(
                Get-F055FixtureParagraphs $cells[2]
            ) -join "`n"
        }

        Assert-F055FixtureText `
            ([string]$expected.deduction) `
            $deduction `
            "$name $rowId deduction"

        Assert-F055FixtureText `
            ([string]$expected.running_amount) `
            $running `
            "$name $rowId running amount"
    }
}

Write-Host "`n===== F055 PERMANENT FIXTURE RUNNER ====="
Write-Host "Mode: $Mode"

$timer = [Diagnostics.Stopwatch]::StartNew()

$schemaPath = Join-Path $root `
    'knowledge\shared\schemas\matter.schema.json'

$calcPath = Join-Path $root `
    'knowledge\shared\calculations\calculation.rules.json'

$asm = Import-AssemblyModel `
    -ModelPath (
        Join-Path $root `
            'knowledge\shared\generation\assembly-model.json'
    ) `
    -MatterSchemaPath $schemaPath `
    -CalculationRegistryPath $calcPath

$cm = Import-ConditionModel `
    -ModelPath (
        Join-Path $root `
            'knowledge\shared\generation\condition-model.json'
    ) `
    -SchemaPath $schemaPath `
    -CalculationRegistryPath $calcPath

$expectedNames = @(
    'baseline-no-redemption'
    'commercial-gst'
    'cpf-and-loan-coexist'
    'cpf-only'
    'full-complexity'
    'loan-multiple-same-mortgagee'
    'mcst-and-stakeholding'
    'tenanted'
)

$fixtures = @(
    Get-ChildItem `
        -LiteralPath (Join-Path $here 'valid') `
        -Filter '*.meta.json' -File |
        Sort-Object Name
)

$actualNames = @(
    $fixtures | ForEach-Object {
        $_.Name -replace '\.meta\.json$', ''
    }
)

Assert-F055Fixture `
    (
        (($actualNames | Sort-Object) -join '|') -ceq
        (($expectedNames | Sort-Object) -join '|')
    ) `
    'Unexpected F055 fixture inventory'

$passed = 0
$failed = 0
$conditionPasses = 0
$contentPasses = 0
$canonicalPasses = 0
$manifestPasses = 0
$unchangedMatters = 0
$fullPasses = 0

foreach ($file in $fixtures) {

    $name = $file.Name -replace '\.meta\.json$', ''

    try {

        $matter = Read-F055FixtureJson (
            Join-Path $here "valid\$name.json"
        )

        $meta = Read-F055FixtureJson $file.FullName

        $content = Read-F055FixtureJson (
            Join-Path $here "goldens\$name.content.golden.json"
        )

        Assert-F055Fixture `
            ($content.scenario -ceq $name) `
            "$name content golden identity"

        $before = $matter |
            ConvertTo-Json -Depth 100 -Compress

        $flags = @{}

        foreach ($i in 1..9) {

            $id = 'COND-F055-{0:D3}' -f $i

            $result = Invoke-Condition `
                -Loaded $cm `
                -Matter $matter `
                -ConditionId $id

            Assert-F055Fixture `
                ($result.status -in @('TRUE','FALSE')) `
                "$name $id unresolved"

            $actual = $result.status -eq 'TRUE'

            $expected = Get-F055FixtureProperty `
                $meta.expected_conditions $id

            $independent = Get-F055FixtureProperty `
                $content.conditions $id

            Assert-F055Fixture `
                (
                    $expected -is [bool] -and
                    $independent -is [bool] -and
                    $actual -eq $expected -and
                    $actual -eq $independent
                ) `
                "$name $id condition mismatch"

            $flags[$id] = $actual
            $conditionPasses++
        }

        $doc = Build-F055Assembly `
            -Matter $matter `
            -Conditions $flags

        $actualManifest = @(Get-BlockManifest $doc)

        Assert-F055Fixture `
            (
                ($actualManifest -join '|') -ceq
                (@($meta.order_manifest) -join '|')
            ) `
            "$name assembly order mismatch"

        $manifestPasses++

        Test-F055IndependentContent `
            -Document $doc `
            -Golden $content

        $contentPasses++

        $actualJson = ConvertTo-CanonicalAssemblyJson $asm $doc

        $expectedJson = [IO.File]::ReadAllText(
            (Join-Path $here "goldens\$name.golden.json"),
            $enc
        )

        Assert-F055Fixture `
            ($actualJson -ceq $expectedJson) `
            "$name canonical golden mismatch"

        $canonicalPasses++

        if ($Mode -eq 'Full') {

            $validation = Test-Assembly `
                -Loaded $asm `
                -Document $doc `
                -Matter $matter `
                -OrderManifest @($meta.order_manifest)

            if (-not $validation.ok) {

                $details = @(
                    $validation.failures | ForEach-Object {
                        $_.check_id + ': ' + $_.message
                    }
                ) -join '; '

                throw "$name shared assembly validation: $details"
            }

            $fullPasses++
        }

        $after = $matter |
            ConvertTo-Json -Depth 100 -Compress

        Assert-F055Fixture `
            ($before -ceq $after) `
            "$name input matter mutated"

        $unchangedMatters++
        $passed++

        Write-Host "PASS: $name" -ForegroundColor Green
    }
    catch {

        $failed++

        Write-Host "FAIL: $name" -ForegroundColor Red
        Write-Host $_.Exception.Message
    }
}

$timer.Stop()

Write-Host "`n===== F055 FIXTURE SUMMARY ====="
Write-Host "Mode: $Mode"
Write-Host "Scenarios passed: $passed/8"
Write-Host "Scenarios failed: $failed"
Write-Host "Shared condition matches: $conditionPasses/72"
Write-Host "Independent content matches: $contentPasses/8"
Write-Host "Canonical golden matches: $canonicalPasses/8"
Write-Host "Order manifest matches: $manifestPasses/8"
Write-Host "Input matters unchanged: $unchangedMatters/8"

if ($Mode -eq 'Full') {
    Write-Host "Full assembly validation: $fullPasses/8"
}
else {
    Write-Host "Full assembly validation: NOT RUN (Quick mode)"
}

Write-Host (
    "Elapsed seconds: " +
    [Math]::Round($timer.Elapsed.TotalSeconds, 2)
)

if (
    $failed -ne 0 -or
    $passed -ne 8 -or
    $conditionPasses -ne 72 -or
    $contentPasses -ne 8 -or
    $canonicalPasses -ne 8 -or
    $manifestPasses -ne 8 -or
    $unchangedMatters -ne 8 -or
    ($Mode -eq 'Full' -and $fullPasses -ne 8)
) {
    throw 'F055 fixture regression failed.'
}

Write-Host "`nF055 FIXTURE RUNNER: PASS" -ForegroundColor Green