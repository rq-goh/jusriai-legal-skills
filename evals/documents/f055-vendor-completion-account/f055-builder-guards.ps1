# F055 document-specific builder safeguards.
# These checks supplement shared validation and calculation.
# They do not replace the authoritative calculation engine.

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Get-F055Path {
    param(
        $Matter,
        [string]$Path
    )

    $value = $Matter

    foreach ($part in $Path.Split('.')) {
        $value = F055-Get $value $part
    }

    return ,$value
}

function Get-F055StrictCondition {
    param(
        $Conditions,
        [string]$Id
    )

    if ($null -eq $Conditions -or
        -not $Conditions.ContainsKey($Id)) {
        throw "CONDITION_UNRESOLVED: $Id"
    }

    $value = $Conditions[$Id]

    if ($value -isnot [bool]) {
        throw "CONDITION_UNRESOLVED: $Id must be Boolean"
    }

    return $value
}

function Get-F055MoneyValue {
    param(
        $Matter,
        [string]$Path
    )

    $value = Get-F055Path $Matter $Path

    if ($value -is [bool] -or
        $value -is [string] -or
        $value -is [array] -or
        $value -is [pscustomobject]) {
        throw "INVALID_MONEY: $Path"
    }

    try {
        $amount = [decimal]$value
    }
    catch {
        throw "INVALID_MONEY: $Path"
    }

    return [decimal]::Round(
        $amount,
        2,
        [System.MidpointRounding]::AwayFromZero
    )
}

function Assert-F055MoneyEqual {
    param(
        [decimal]$Actual,
        [decimal]$Expected,
        [string]$ErrorCode
    )

    if ($Actual -ne $Expected) {
        throw "${ErrorCode}: expected $Expected; received $Actual"
    }
}

function Assert-F055BuilderInputs {
    param(
        $Matter,
        $Conditions
    )

    $flags = @{}

    foreach ($i in 1..9) {
        $id = 'COND-F055-{0:D3}' -f $i

        $flags[$id] = Get-F055StrictCondition `
            $Conditions $id
    }

    # Mandatory document inputs.

    $requiredPaths = @(
        'matter.reference'
        'property.address'
        'completion.scheduled_date'
        'apportionments.start_date'
        'property.annual_value'
        'property.tax_rate_percent'
        'property.tax_billing_period'
        'property.tax_period_start_date'
        'apportionments.property_tax.end_date'
    )

    foreach ($path in $requiredPaths) {
        $value = Get-F055Path $Matter $path

        if ($value -is [string] -and
            [string]::IsNullOrWhiteSpace($value)) {
            throw "INPUT_MISSING: $path"
        }
    }

    # Completion date and apportionment start date.

    $ci = [System.Globalization.CultureInfo]::InvariantCulture

    $completionDate = [datetime]::ParseExact(
        [string](Get-F055Path $Matter 'completion.scheduled_date'),
        'yyyy-MM-dd',
        $ci
    )

    $startDate = [datetime]::ParseExact(
        [string](Get-F055Path $Matter 'apportionments.start_date'),
        'yyyy-MM-dd',
        $ci
    )

    if ($startDate -ne $completionDate.AddDays(1)) {
        throw "APPORTIONMENT_START_MISMATCH"
    }

    # Reconcile already-calculated monetary values.
    # Do not write calculated values back to Matter.

    $sale = Get-F055MoneyValue $Matter 'sale.price_amount'
    $deposit = Get-F055MoneyValue $Matter 'deposit.total_amount'

    [decimal]$subtotal = $sale - $deposit

    if ($flags['COND-F055-001']) {
        $subtotal += Get-F055MoneyValue $Matter 'gst.amount'
    }

    if ($flags['COND-F055-002']) {

        $cpf = Get-F055Path $Matter 'cpf_refunds'
        $entries = @(F055-Get $cpf 'entries')

        if ($entries.Count -eq 0) {
            throw "INPUT_MISSING: CPF refund entries"
        }

        $subtotal -= Get-F055MoneyValue `
            $Matter 'cpf_refunds.total_amount'
    }

    if ($flags['COND-F055-003']) {

        $loans = Get-F055Path $Matter 'loan_redemptions'
        $entries = @(F055-Get $loans 'entries')

        if ($entries.Count -eq 0) {
            throw "INPUT_MISSING: loan redemption entries"
        }

        $names = @(
            foreach ($entry in $entries) {

                $name = [string](F055-Get $entry 'mortgagee_name')

                if ([string]::IsNullOrWhiteSpace($name)) {
                    throw "INPUT_MISSING: mortgagee_name"
                }

                [void](F055-Get $entry 'amount')

                $name.Trim()
            }
        )

        $distinct = @($names | Sort-Object -Unique)

        if ($distinct.Count -ne 1) {
            throw "DOCUMENT_CAPABILITY_EXCEEDED: multiple mortgagees"
        }

        $subtotal -= Get-F055MoneyValue `
            $Matter 'loan_redemptions.total_amount'
    }

    if ($flags['COND-F055-004']) {
        $subtotal -= Get-F055MoneyValue `
            $Matter 'tenancy.security_deposit_amount'
    }

    if ($flags['COND-F055-005']) {

        [void](Get-F055Path $Matter 'tenancy.monthly_rent_amount')
        [void](Get-F055Path $Matter 'apportionments.rent.end_date')

        $subtotal -= Get-F055MoneyValue `
            $Matter 'apportionments.rent.amount'
    }

    if ($flags['COND-F055-006']) {
        $subtotal -= Get-F055MoneyValue `
            $Matter 'agent.commission_amount'
    }

    if ($flags['COND-F055-007']) {
        $subtotal -= Get-F055MoneyValue `
            $Matter 'completion.vendor_solicitor_bills_amount'
    }

    $recordedSubtotal = Get-F055MoneyValue `
        $Matter 'completion_account.vendor.proceeds_before_apportionments'

    Assert-F055MoneyEqual `
        $recordedSubtotal $subtotal 'SUBTOTAL_MISMATCH'

    [decimal]$final = $recordedSubtotal

    if ($flags['COND-F055-008']) {

        [void](Get-F055Path $Matter 'mcst.monthly_maintenance_amount')
        [void](Get-F055Path $Matter 'apportionments.maintenance.end_date')

        $final += Get-F055MoneyValue `
            $Matter 'apportionments.maintenance.amount'
    }

    $final += Get-F055MoneyValue `
        $Matter 'apportionments.property_tax.amount'

    if ($flags['COND-F055-009']) {

        $release = Get-F055MoneyValue `
            $Matter 'stakeholder_monies.release_amount'

        $exerciseAmount = Get-F055MoneyValue `
            $Matter 'deposit.amount_payable_on_exercise'

        Assert-F055MoneyEqual `
            $release $exerciseAmount 'STAKEHOLDING_RELEASE_MISMATCH'

        $final += $release
    }

    $recordedFinal = Get-F055MoneyValue `
        $Matter 'completion_account.vendor.net_proceeds'

    Assert-F055MoneyEqual `
        $recordedFinal $final 'FINAL_TOTAL_MISMATCH'

    return [pscustomobject][ordered]@{
        conditions = $flags
        subtotal = $recordedSubtotal
        final_total = $recordedFinal
    }
}
