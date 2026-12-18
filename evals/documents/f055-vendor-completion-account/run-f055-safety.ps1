Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$root = (Resolve-Path (Join-Path $here '..\..\..')).Path
$enc = New-Object System.Text.UTF8Encoding($false)
$culture = [System.Globalization.CultureInfo]::InvariantCulture

. (Join-Path $root 'evals\conditions\condition-runner.ps1')
. (Join-Path $here 'f055-builder.ps1')

$fixtureJson = [IO.File]::ReadAllText(
    (Join-Path $here 'valid\full-complexity.json'),
    $enc
)

$cm = Import-ConditionModel `
    -ModelPath (
        Join-Path $root `
            'knowledge\shared\generation\condition-model.json'
    ) `
    -SchemaPath (
        Join-Path $root `
            'knowledge\shared\schemas\matter.schema.json'
    ) `
    -CalculationRegistryPath (
        Join-Path $root `
            'knowledge\shared\calculations\calculation.rules.json'
    )

function New-SafetyMatter {
    return ($fixtureJson | ConvertFrom-Json)
}

function New-SafetyFlags {

    $flags = @{}

    foreach ($i in 1..9) {
        $flags[('COND-F055-{0:D3}' -f $i)] = $true
    }

    return $flags
}

function Get-SafetyText {
    param($Node)

    if ($null -eq $Node) {
        return
    }

    if ($Node.kind -eq 'paragraph') {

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

    if (
        $Node.kind -eq 'resolved_conditional' -and
        $Node.outcome -eq 'omitted'
    ) {
        return
    }

    if ($Node.kind -in @('cell','resolved_conditional')) {

        foreach ($child in @($Node.blocks)) {
            Get-SafetyText $child
        }
    }
}

function Format-SafetyMoney {
    param(
        [decimal]$Amount,
        [string]$Prefix = '$'
    )

    return (
        $Prefix +
        $Amount.ToString('#,##0.00', $culture)
    )
}

$negativeCases = @(

    @{
        Name = 'different-mortgagees'
        Mutation = {
            param($m,$f)

            $m.loan_redemptions.entries[1].mortgagee_name =
                'Different Example Bank Ltd'
        }
        ErrorPrefix = 'DOCUMENT_CAPABILITY_EXCEEDED: multiple mortgagees'
    }

    @{
        Name = 'selected-redemption-missing-data'
        Mutation = {
            param($m,$f)

            $m.loan_redemptions.entries = @()
        }
        ErrorPrefix = 'INPUT_MISSING: loan redemption entries'
    }

    @{
        Name = 'stakeholding-release-mismatch'
        Mutation = {
            param($m,$f)

            $m.stakeholder_monies.release_amount = (
                [decimal]$m.stakeholder_monies.release_amount + 1
            )
        }
        ErrorPrefix = 'STAKEHOLDING_RELEASE_MISMATCH:'
    }

    @{
        Name = 'missing-property-tax-input'
        Mutation = {
            param($m,$f)

            $m.property.PSObject.Properties.Remove('annual_value')
        }
        ErrorPrefix = "INPUT_MISSING: 'annual_value' is absent"
    }

    @{
        Name = 'subtotal-mismatch'
        Mutation = {
            param($m,$f)

            $m.completion_account.vendor.proceeds_before_apportionments = (
                [decimal]$m.completion_account.vendor.proceeds_before_apportionments + 1
            )
        }
        ErrorPrefix = 'SUBTOTAL_MISMATCH:'
    }

    @{
        Name = 'final-mismatch'
        Mutation = {
            param($m,$f)

            $m.completion_account.vendor.net_proceeds = (
                [decimal]$m.completion_account.vendor.net_proceeds + 1
            )
        }
        ErrorPrefix = 'FINAL_TOTAL_MISMATCH:'
    }

    @{
        Name = 'missing-condition-resolution'
        Mutation = {
            param($m,$f)

            $f.Remove('COND-F055-001')
        }
        ErrorPrefix = 'CONDITION_UNRESOLVED: COND-F055-001'
    }

    @{
        Name = 'non-boolean-condition'
        Mutation = {
            param($m,$f)

            $f['COND-F055-001'] = 'true'
        }
        ErrorPrefix = 'CONDITION_UNRESOLVED: COND-F055-001 must be Boolean'
    }

    @{
        Name = 'selected-cpf-without-entries'
        Mutation = {
            param($m,$f)

            $m.cpf_refunds.entries = @()
        }
        ErrorPrefix = 'INPUT_MISSING: CPF refund entries'
    }

    @{
        Name = 'missing-property-tax-rate'
        Mutation = {
            param($m,$f)

            $m.property.PSObject.Properties.Remove('tax_rate_percent')
        }
        ErrorPrefix = "INPUT_MISSING: 'tax_rate_percent' is absent"
    }

    @{
        Name = 'missing-property-tax-billing-period'
        Mutation = {
            param($m,$f)

            $m.property.PSObject.Properties.Remove('tax_billing_period')
        }
        ErrorPrefix = "INPUT_MISSING: 'tax_billing_period' is absent"
    }

    @{
        Name = 'missing-property-tax-period-start'
        Mutation = {
            param($m,$f)

            $m.property.PSObject.Properties.Remove('tax_period_start_date')
        }
        ErrorPrefix = "INPUT_MISSING: 'tax_period_start_date' is absent"
    }

    @{
        Name = 'missing-derived-property-tax-amount'
        Mutation = {
            param($m,$f)

            $m.apportionments.property_tax.PSObject.Properties.Remove('amount')
        }
        ErrorPrefix = "INPUT_MISSING: 'amount' is absent"
    }

    @{
        Name = 'missing-apportionment-start-date'
        Mutation = {
            param($m,$f)

            $m.apportionments.PSObject.Properties.Remove('start_date')
        }
        ErrorPrefix = "INPUT_MISSING: 'start_date' is absent"
    }
)

$zeroCases = @(

    @{
        Name = 'zero-agent-commission'
        Mutation = {
            param($m)

            $m.agent.commission_amount = 0
        }
        Subtotal = [decimal]388435.48
        Total = [decimal]469154.84
        Rows = @(10)
    }

    @{
        Name = 'zero-solicitor-bills'
        Mutation = {
            param($m)

            $m.completion.vendor_solicitor_bills_amount = 0
        }
        Subtotal = [decimal]376935.48
        Total = [decimal]457654.84
        Rows = @(11)
    }

    @{
        Name = 'zero-agent-and-bills'
        Mutation = {
            param($m)

            $m.agent.commission_amount = 0
            $m.completion.vendor_solicitor_bills_amount = 0
        }
        Subtotal = [decimal]392935.48
        Total = [decimal]473654.84
        Rows = @(10,11)
    }

    @{
        Name = 'zero-property-tax'
        Mutation = {
            param($m)

            $m.property.tax_rate_percent = 0
            $m.apportionments.property_tax.amount = 0
            $m.apportionments.property_tax.monthly_amount = 0
        }
        Subtotal = [decimal]372435.48
        Total = [decimal]450977.42
        Rows = @(17)
    }
)

Write-Host "`n===== F055 PERMANENT SAFETY RUNNER ====="

$timer = [Diagnostics.Stopwatch]::StartNew()

# Establish that the unmodified fixture is accepted.

$control = New-SafetyMatter
$controlBefore = $control | ConvertTo-Json -Depth 100 -Compress

$controlDoc = Build-F055Assembly `
    -Matter $control `
    -Conditions (New-SafetyFlags)

$controlAfter = $control | ConvertTo-Json -Depth 100 -Compress

if (
    $null -eq $controlDoc -or
    $controlDoc.kind -ne 'document' -or
    $controlBefore -cne $controlAfter
) {
    throw 'Positive control failed.'
}

Write-Host "Positive control: PASS"

$negativePassed = 0
$correctReasons = 0
$noOutput = 0
$negativeUnchanged = 0

Write-Host "`n===== NEGATIVE CONTROLS ====="

foreach ($case in $negativeCases) {

    $matter = New-SafetyMatter
    $flags = New-SafetyFlags

    & $case.Mutation $matter $flags

    $before = $matter | ConvertTo-Json -Depth 100 -Compress

    $output = New-Object 'System.Collections.Generic.List[object]'

    $rejected = $false
    $message = ''

    try {

        Build-F055Assembly `
            -Matter $matter `
            -Conditions $flags |
            ForEach-Object {
                $output.Add($_)
            }
    }
    catch {

        $rejected = $true
        $message = $_.Exception.Message
    }

    $after = $matter | ConvertTo-Json -Depth 100 -Compress

    $reasonOK = $message.StartsWith(
        $case.ErrorPrefix,
        [System.StringComparison]::Ordinal
    )

    # Missing resolution must not be confused with wrong type.

    if ($case.Name -eq 'missing-condition-resolution') {
        $reasonOK = $message -ceq $case.ErrorPrefix
    }

    $outputOK = $output.Count -eq 0
    $matterOK = $before -ceq $after

    if ($rejected -and $reasonOK) {
        $correctReasons++
    }

    if ($outputOK) {
        $noOutput++
    }

    if ($matterOK) {
        $negativeUnchanged++
    }

    if (
        $rejected -and
        $reasonOK -and
        $outputOK -and
        $matterOK
    ) {
        $negativePassed++

        Write-Host "PASS: $($case.Name)" -ForegroundColor Green
    }
    else {

        Write-Host "FAIL: $($case.Name)" -ForegroundColor Red
        Write-Host "Expected: $($case.ErrorPrefix)"
        Write-Host "Actual: $message"
        Write-Host "Rejected: $rejected"
        Write-Host "No output: $outputOK"
        Write-Host "Input unchanged: $matterOK"
    }
}

$zeroPassed = 0
$zeroRowsPassed = 0
$zeroConditionsPassed = 0
$zeroFinancialPassed = 0
$zeroUnchanged = 0

Write-Host "`n===== ZERO-VALUE CONTROLS ====="

foreach ($case in $zeroCases) {

    $name = $case.Name

    try {

        $matter = New-SafetyMatter

        & $case.Mutation $matter

        $matter.completion_account.vendor.proceeds_before_apportionments =
            $case.Subtotal

        $matter.completion_account.vendor.net_proceeds =
            $case.Total

        $before = $matter |
            ConvertTo-Json -Depth 100 -Compress

        $flags = @{}

        foreach ($i in 1..9) {

            $id = 'COND-F055-{0:D3}' -f $i

            $result = Invoke-Condition `
                -Loaded $cm `
                -Matter $matter `
                -ConditionId $id

            if ($result.status -ne 'TRUE') {
                throw "Unexpected condition: $name $id"
            }

            $flags[$id] = $true
            $zeroConditionsPassed++
        }

        $doc = Build-F055Assembly `
            -Matter $matter `
            -Conditions $flags

        $blocks = @($doc.sections[0].blocks)
        $table = $blocks[4]

        if (@($table.rows).Count -ne 20) {
            throw "Incorrect physical row count."
        }

        foreach ($number in $case.Rows) {

            $row = $table.rows[$number - 1]

            $column = 1
            $expectedMoney = '$0.00'

            switch ($number) {

                10 {
                    $expectedLabel = (
                        'Housing Agent' +
                        [char]0x2019 +
                        's Commission'
                    )
                }

                11 {
                    $expectedLabel = (
                        'Solicitor' +
                        [char]0x2019 +
                        's Bills (acting for Vendor in sale, CPF refund, redemption of loan, if applicable)'
                    )
                }

                17 {
                    $column = 2
                    $expectedMoney = '$ 0.00'

                    $expectedLabel = (
                        'Apportionment of Property Tax' +
                        "`n" +
                        'from 21 August 2026 to 31 December 2026 @ 0.00 % pa on IRAS Annual Value of $60,000.00'
                    )
                }
            }

            $label = @(
                Get-SafetyText $row.cells[0]
            ) -join "`n"

            $money = @(
                Get-SafetyText $row.cells[$column]
            ) -join "`n"

            if (
                $label -cne $expectedLabel -or
                $money -cne $expectedMoney
            ) {
                throw "Zero-value row mismatch: R$number"
            }

            $zeroRowsPassed++
        }

        $subtotal = @(
            Get-SafetyText $table.rows[12].cells[2]
        ) -join "`n"

        $total = @(
            Get-SafetyText $table.rows[19].cells[1]
        ) -join "`n"

        $closing = @(
            Get-SafetyText $blocks[6]
        ) -join "`n"

        $expectedClosing = (
            'The total amount payable to the Vendor on Completion is ' +
            (Format-SafetyMoney $case.Total)
        )

        if (
            $subtotal -cne (Format-SafetyMoney $case.Subtotal '$ ') -or
            $total -cne (Format-SafetyMoney $case.Total '$ ') -or
            $closing -cne $expectedClosing
        ) {
            throw 'Financial presentation mismatch.'
        }

        $zeroFinancialPassed++

        $after = $matter |
            ConvertTo-Json -Depth 100 -Compress

        if ($before -cne $after) {
            throw 'Input matter mutated.'
        }

        $zeroUnchanged++
        $zeroPassed++

        Write-Host "PASS: $name" -ForegroundColor Green
    }
    catch {

        Write-Host "FAIL: $name" -ForegroundColor Red
        Write-Host $_.Exception.Message
    }
}

$timer.Stop()

Write-Host "`n===== F055 SAFETY SUMMARY ====="

Write-Host "Positive control: PASS"
Write-Host "Negative scenarios passed: $negativePassed/14"
Write-Host "Correct rejection reasons: $correctReasons/14"
Write-Host "Negative scenarios with no output: $noOutput/14"
Write-Host "Negative input matters unchanged: $negativeUnchanged/14"
Write-Host "Zero-value scenarios passed: $zeroPassed/4"
Write-Host "Zero-value rows retained: $zeroRowsPassed/5"
Write-Host "Zero-value shared conditions: $zeroConditionsPassed/36"
Write-Host "Zero-value financial checks: $zeroFinancialPassed/4"
Write-Host "Zero-value input matters unchanged: $zeroUnchanged/4"
Write-Host "Total safety scenarios passed: $($negativePassed + $zeroPassed)/18"

Write-Host (
    "Elapsed seconds: " +
    [Math]::Round($timer.Elapsed.TotalSeconds, 2)
)

if (
    $negativePassed -ne 14 -or
    $correctReasons -ne 14 -or
    $noOutput -ne 14 -or
    $negativeUnchanged -ne 14 -or
    $zeroPassed -ne 4 -or
    $zeroRowsPassed -ne 5 -or
    $zeroConditionsPassed -ne 36 -or
    $zeroFinancialPassed -ne 4 -or
    $zeroUnchanged -ne 4
) {
    throw 'F055 safety regression failed.'
}

Write-Host "`nF055 SAFETY RUNNER: PASS" -ForegroundColor Green