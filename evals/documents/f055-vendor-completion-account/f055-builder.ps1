Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

. (Join-Path $PSScriptRoot 'f055-assembly-helpers.ps1')
. (Join-Path $PSScriptRoot 'f055-builder-guards.ps1')

function New-F055Label {
    param(
        [string]$Id,
        [string]$Text,
        [int]$Order = 0,
        [string[]]$Fields = @(),
        [string[]]$Calcs = @(),
        [string[]]$Rens = @(),
        [bool]$Bold = $false,
        [string]$Alignment = $null,
        [string]$Condition = $null
    )

    $run = New-F055Run `
        $Id 0 $Text $Fields $Calcs $Rens $Bold $Condition

    return New-F055Paragraph `
        $Id $Order @($run) $Fields $Calcs $Rens `
        $null $Alignment $null $Condition
}

function New-F055DocumentAmount {
    param(
        $Matter,
        [string]$Id,
        [string]$Path,
        [string[]]$Calcs = @(),
        [int]$Column = 3,
        [bool]$Bold = $false,
        [string]$Prefix = '$',
        [string]$Condition = $null
    )

    $value = Get-F055MoneyValue $Matter $Path

    $paragraph = New-F055MoneyParagraph `
        $Id 0 $Path $value $Calcs $Column `
        $Bold $Prefix $Condition

    if ($Bold) {
        foreach ($run in $paragraph.runs) {
            $run | Add-Member `
                -NotePropertyName bold `
                -NotePropertyValue $true `
                -Force
        }
    }

    return $paragraph
}

function New-F055PhysicalRow {
    param(
        [int]$Number,
        [object[]]$Label = @(),
        [object[]]$Amount = @(),
        [int]$AmountColumn = 0,
        [string]$Condition = $null,
        [bool]$Included = $true,
        [string[]]$ConditionFields = @()
    )

    $id = 'F055-R-{0:D2}' -f $Number
    $widths = @(4518,2340,2385)

    $cells = New-Object System.Collections.Generic.List[object]

    foreach ($column in 1..3) {

        if ($Number -eq 20 -and $column -eq 2) {
            continue
        }

        $cellId = "$id-C$column"
        $width = $widths[$column - 1]
        $span = 1

        if ($Number -eq 20 -and $column -eq 1) {
            $span = 2
            $width = $widths[0] + $widths[1]
        }

        $blocks = @()

        if ($column -eq 1) {
            $blocks = @($Label)
        }
        elseif ($column -eq $AmountColumn) {
            $blocks = @($Amount)
        }

        if ($Condition -and
            ($column -eq 1 -or $column -eq $AmountColumn)) {

            $blocks = @(
                (New-F055Conditional `
                    $id 0 $Condition $Included `
                    $blocks $ConditionFields)
            )
        }

        if ($blocks.Count -eq 0) {
            $blocks = @(
                (New-F055EmptyParagraph $cellId)
            )
        }

        $cell = New-F055Cell `
            $cellId $cells.Count $width $blocks $span

        if ($Number -eq 12 -and $column -eq 3) {
            $cell.borders.bottom = New-F055Border $true
        }

        if ($Number -eq 13 -and $column -eq 2) {
            $cell.borders.right = New-F055Border $true
        }

        if ($Number -eq 14 -and $column -eq 3) {
            $cell.borders.top = New-F055Border $true
        }

        if ($Number -eq 19 -and $column -eq 3) {
            $cell.borders.bottom = New-F055Border $true
        }

        if ($Number -eq 20 -and $column -eq 1) {
            $cell.borders.right = New-F055Border $true
        }

        $cells.Add($cell)
    }

    return New-F055Row `
        $id ($Number - 1) $cells.ToArray()
}

function Build-F055Assembly {
    param(
        $Matter,
        $Conditions
    )

    $guard = Assert-F055BuilderInputs $Matter $Conditions
    $flags = $guard.conditions

    $rows = New-Object System.Collections.Generic.List[object]

    $start = Format-F055Date (
        Get-F055Path $Matter 'apportionments.start_date'
    )

    $apoCalcs = @(
        'CALC-009','CALC-010','CALC-011'
    )

    # R01 - Sale price

    $rows.Add((New-F055PhysicalRow 1 @(
        (New-F055Label 'F055-R-01' 'Sale Price')
    ) @(
        (New-F055DocumentAmount $Matter `
            'F055-R-01' 'sale.price_amount')
    ) 3))

    # R02 - Spacer

    $rows.Add((New-F055PhysicalRow 2))

    # R03 - GST

    $c = 'COND-F055-001'
    $label = @()
    $amount = @()

    if ($flags[$c]) {

        $label = @(
            (New-F055Paragraph 'F055-R-03' 0 @(
                (New-F055Run 'F055-R-03' 0 `
                    'ADD ' @() @() @() $true $c),
                (New-F055Run 'F055-R-03' 1 `
                    'GST payable on Sale of Commercial Property' `
                    @() @() @() $false $c)
            ) @('property.use_type') @() @() `
                $null $null $null $c)
        )

        $amount = @(
            (New-F055DocumentAmount $Matter `
                'F055-R-03' 'gst.amount' `
                @('CALC-008') 3 $false '$' $c)
        )
    }

    $rows.Add((New-F055PhysicalRow 3 `
        $label $amount 3 $c $flags[$c] `
        @('property.use_type')))

    # R04 - LESS

    $rows.Add((New-F055PhysicalRow 4 @(
        (New-F055Label 'F055-R-04' 'LESS')
    )))

    # R05 - Deposit

    $rows.Add((New-F055PhysicalRow 5 @(
        (New-F055Label 'F055-R-05' `
            'Deposit (Option fee + fee paid on exercise of option)')
    ) @(
        (New-F055DocumentAmount $Matter `
            'F055-R-05' 'deposit.total_amount' `
            @('CALC-007') 2)
    ) 2))

    # R06 - CPF refund

    $c = 'COND-F055-002'
    $label = @()
    $amount = @()

    if ($flags[$c]) {
        $label = @(
            (New-F055Label 'F055-R-06' `
                'Refund to CPF Account' -Condition $c)
        )

        $amount = @(
            (New-F055DocumentAmount $Matter `
                'F055-R-06' 'cpf_refunds.total_amount' `
                @('CALC-016') 2 $false '$' $c)
        )
    }

    $rows.Add((New-F055PhysicalRow 6 `
        $label $amount 2 $c $flags[$c] `
        @('redemption.types')))

    # R07 - Loan redemption

    $c = 'COND-F055-003'
    $label = @()
    $amount = @()

    if ($flags[$c]) {

        $loans = Get-F055Path $Matter 'loan_redemptions'
        $entries = @(F055-Get $loans 'entries')

        $mortgagee = [string](
            F055-Get $entries[0] 'mortgagee_name'
        )

        $p = New-F055Label 'F055-R-07' `
            ('Redemption of loan from ' + $mortgagee) `
            -Fields @('loan_redemptions.entries[0].mortgagee_name') `
            -Condition $c

        $p.trace.validation_ids = @('VAL-D03','VAL-D04')
        $p.runs[0].trace.validation_ids = @('VAL-D03','VAL-D04')

        $label = @($p)

        $amount = @(
            (New-F055DocumentAmount $Matter `
                'F055-R-07' 'loan_redemptions.total_amount' `
                @('CALC-017') 2 $false '$' $c)
        )
    }

    $rows.Add((New-F055PhysicalRow 7 `
        $label $amount 2 $c $flags[$c] `
        @('redemption.types')))

    # R08 - Rental deposit

    $c = 'COND-F055-004'
    $label = @()
    $amount = @()

    if ($flags[$c]) {
        $label = @(
            (New-F055Label 'F055-R-08' `
                'Transfer of Rental Deposit to Purchaser' `
                -Condition $c)
        )

        $amount = @(
            (New-F055DocumentAmount $Matter `
                'F055-R-08' 'tenancy.security_deposit_amount' `
                @() 2 $false '$' $c)
        )
    }

    $rows.Add((New-F055PhysicalRow 8 `
        $label $amount 2 $c $flags[$c] `
        @('property.occupancy')))

    # R09 - Rent apportionment

    $c = 'COND-F055-005'
    $label = @()
    $amount = @()

    if ($flags[$c]) {

        $end = Format-F055Date (
            Get-F055Path $Matter 'apportionments.rent.end_date'
        )

        $monthly = Format-F055Money (
            Get-F055MoneyValue $Matter 'tenancy.monthly_rent_amount'
        )

        $text = "$start to $end @ $monthly per month"

        $label = @(
            (New-F055Label 'F055-R-09' `
                'Apportionment of Rent from' -Condition $c),

            (New-F055Label 'F055-R-09' $text `
                -Order 1 `
                -Fields @(
                    'apportionments.start_date'
                    'apportionments.rent.end_date'
                    'tenancy.monthly_rent_amount'
                ) `
                -Calcs $apoCalcs `
                -Rens @('REN-001','REN-006') `
                -Condition $c)
        )

        $amount = @(
            (New-F055DocumentAmount $Matter `
                'F055-R-09' 'apportionments.rent.amount' `
                @('CALC-013') 2 $false '$' $c)
        )
    }

    $rows.Add((New-F055PhysicalRow 9 `
        $label $amount 2 $c $flags[$c] `
        @('property.occupancy')))

    # R10 - Housing agent commission

    $c = 'COND-F055-006'
    $label = @()
    $amount = @()

    if ($flags[$c]) {

        $text = 'Housing Agent' + [char]0x2019 + 's Commission'

        $label = @(
            (New-F055Label 'F055-R-10' $text -Condition $c)
        )

        $amount = @(
            (New-F055DocumentAmount $Matter `
                'F055-R-10' 'agent.commission_amount' `
                @() 2 $false '$' $c)
        )
    }

    $rows.Add((New-F055PhysicalRow 10 `
        $label $amount 2 $c $flags[$c] `
        @(if ($flags[$c]) { 'agent.commission_amount' })))

    # R11 - Solicitor bills

    $c = 'COND-F055-007'
    $label = @()
    $amount = @()

    if ($flags[$c]) {

        $text = 'Solicitor' + [char]0x2019 +
            's Bills (acting for Vendor in sale, CPF refund, redemption of loan, if applicable)'

        $label = @(
            (New-F055Label 'F055-R-11' $text -Condition $c)
        )

        $amount = @(
            (New-F055DocumentAmount $Matter `
                'F055-R-11' 'completion.vendor_solicitor_bills_amount' `
                @() 2 $false '$' $c)
        )
    }

    $rows.Add((New-F055PhysicalRow 11 `
        $label $amount 2 $c $flags[$c] `
        @(if ($flags[$c]) { 'completion.vendor_solicitor_bills_amount' })))

    # R12 - Spacer with border

    $rows.Add((New-F055PhysicalRow 12))

    # R13 - Vendor subtotal

    $rows.Add((New-F055PhysicalRow 13 @() @(
        (New-F055DocumentAmount $Matter `
            'F055-R-13' `
            'completion_account.vendor.proceeds_before_apportionments' `
            @('CALC-019') 3 $true '$ ')
    ) 3))

    # R14 - Spacer with border

    $rows.Add((New-F055PhysicalRow 14))

    # R15 - ADD

    $rows.Add((New-F055PhysicalRow 15 @(
        (New-F055Label 'F055-R-15' 'ADD')
    )))

    # R16 - Maintenance apportionment

    $c = 'COND-F055-008'
    $label = @()
    $amount = @()

    if ($flags[$c]) {

        $end = Format-F055Date (
            Get-F055Path $Matter 'apportionments.maintenance.end_date'
        )

        $monthly = Format-F055Money (
            Get-F055MoneyValue $Matter 'mcst.monthly_maintenance_amount'
        )

        $text = 'Apportionment of Maintenance Charges (including Sinking Fund) from ' +
            "$start to $end @ " + '$' + "$monthly per month"

        $label = @(
            (New-F055Label 'F055-R-16' $text `
                -Fields @(
                    'apportionments.start_date'
                    'apportionments.maintenance.end_date'
                    'mcst.monthly_maintenance_amount'
                ) `
                -Calcs $apoCalcs `
                -Rens @('REN-001','REN-004','REN-006') `
                -Condition $c)
        )

        $amount = @(
            (New-F055DocumentAmount $Matter `
                'F055-R-16' 'apportionments.maintenance.amount' `
                @('CALC-015') 3 $false '$ ' $c)
        )
    }

    $rows.Add((New-F055PhysicalRow 16 `
        $label $amount 3 $c $flags[$c] `
        @('mcst.subject_to_mcst')))

    # R17 - Property tax apportionment (always included)

    $end = Format-F055Date (
        Get-F055Path $Matter 'apportionments.property_tax.end_date'
    )

    $rate = ([decimal](
        Get-F055Path $Matter 'property.tax_rate_percent'
    )).ToString(
        '0.00',
        [System.Globalization.CultureInfo]::InvariantCulture
    )

    $annual = Format-F055Money (
        Get-F055MoneyValue $Matter 'property.annual_value'
    )

    $text = "from $start to $end @ $rate % pa on IRAS Annual Value of " +
        '$' + $annual

    $rows.Add((New-F055PhysicalRow 17 @(
        (New-F055Label 'F055-R-17' `
            'Apportionment of Property Tax'),

        (New-F055Label 'F055-R-17' $text `
            -Order 1 `
            -Fields @(
                'apportionments.start_date'
                'apportionments.property_tax.end_date'
                'property.tax_rate_percent'
                'property.annual_value'
            ) `
            -Calcs @('CALC-009','CALC-010') `
            -Rens @('REN-001','REN-004','REN-005','REN-006'))
    ) @(
        (New-F055DocumentAmount $Matter `
            'F055-R-17' 'apportionments.property_tax.amount' `
            @('CALC-014') 3 $false '$ ')
    ) 3))

    # R18 - Stakeholding release

    $c = 'COND-F055-009'
    $label = @()
    $amount = @()

    if ($flags[$c]) {

        $label = @(
            (New-F055Label 'F055-R-18' `
                'Release of Option Monies held in Stakeholding' `
                -Condition $c)
        )

        $p = New-F055DocumentAmount $Matter `
            'F055-R-18' 'stakeholder_monies.release_amount' `
            @('CALC-020') 3 $false '$' $c

        $p.trace.validation_ids = @('VAL-D07')

        foreach ($run in $p.runs) {
            $run.trace.validation_ids = @('VAL-D07')
        }

        $amount = @($p)
    }

    $rows.Add((New-F055PhysicalRow 18 `
        $label $amount 3 $c $flags[$c] `
        @('stakeholder_monies.held_by_vendor_solicitors')))

    # R19 - Spacer with border

    $rows.Add((New-F055PhysicalRow 19))

    # R20 - Completion total

    $rows.Add((New-F055PhysicalRow 20 @(
        (New-F055Label 'F055-R-20' `
            'COMPLETION TOTAL' -Bold $true -Alignment 'right')
    ) @(
        (New-F055DocumentAmount $Matter `
            'F055-R-20' 'completion_account.vendor.net_proceeds' `
            @('CALC-021') 3 $true '$ ')
    ) 3))

    # Table assembly

    if ($rows.Count -ne 20) {
        throw 'ASSEMBLY_ERROR: F055 requires 20 physical rows'
    }

    $table = [pscustomobject][ordered]@{
        kind = 'table'
        trace = New-F055Trace 'F055-T-01'
        order = 4
        column_widths = @(4518,2340,2385)
        layout = 'fixed'
        default_borders = [pscustomobject][ordered]@{
            top = New-F055Border $true
            bottom = New-F055Border $true
            left = New-F055Border $true
            right = New-F055Border $true
        }
        rows = $rows.ToArray()
    }

    # Closing sentence

    $finalText = 'The total amount payable to the Vendor on Completion is $' +
        (Format-F055Money $guard.final_total)

    $closing = New-F055Label 'F055-F-01' $finalText `
        -Order 6 `
        -Fields @('completion_account.vendor.net_proceeds') `
        -Calcs @('CALC-021') `
        -Rens @('REN-001','REN-004')

    # Footer

    $footerRun = New-F055Run 'F055-FOOTER' 0 `
        'F055 - Completion Account to Vendor Client' `
        @() @() @('REN-040')

    $footerParagraph = New-F055Paragraph `
        'F055-FOOTER' 0 @($footerRun) `
        @() @() @('REN-040') 'Footer'

    $footer = [pscustomobject][ordered]@{
        kind = 'footer'
        trace = New-F055Trace 'F055-FOOTER' @() @() @('REN-040')
        order = 0
        blocks = @($footerParagraph)
        is_empty = $false
    }

    # Top-level document blocks

    $address = [string](
        Get-F055Path $Matter 'property.address'
    )

    $blocks = @(
        (New-F055Paragraph 'F055-H-01' 0 @(
            (New-F055Run 'F055-H-01' 0 `
                'COMPLETION ACCOUNT RELATING TO SALE OF')
        ) @() @() @() 'Title'),

        (New-F055Paragraph 'F055-H-02' 1 `
            @() @() @() @() 'Title'),

        (New-F055Paragraph 'F055-H-03' 2 @(
            (New-F055Run 'F055-H-03' 0 $address `
                @('property.address'))
        ) @('property.address') @() @() 'Title'),

        (New-F055Spacer 'F055-H-04' 3 1),

        $table,

        (New-F055Spacer 'F055-Z-POSTTABLE' 5 1),

        $closing
    )

    $section = [pscustomobject][ordered]@{
        kind = 'section'
        trace = New-F055Trace 'F055-SECTION-01' @() @() @('REN-040')
        order = 0
        page_width = 11907
        page_height = 16840
        margin_top = 1152
        margin_bottom = 1152
        margin_left = 1440
        margin_right = 1440
        footer = $footer
        blocks = $blocks
    }

    return [pscustomobject][ordered]@{
        kind = 'document'
        trace = New-F055Trace 'F055-DOCUMENT'
        order = 0
        document_key = 'completion-account-vendor'
        title = 'Completion Account to Vendor Client'
        base_styles = 'legacy-f055-v1'
        spec_version = '1.0.0'
        matter_ref = [string](
            Get-F055Path $Matter 'matter.reference'
        )
        required_styles = @(
            'Title','Header','Heading2','Footer'
        )
        sections = @($section)
    }
}
