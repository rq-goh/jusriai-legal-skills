# F060 pilot validation and calculation boundary.
# Shared rules remain authoritative.
# No document assembly or rendering occurs here.

function Invoke-F060MatterCalculation {

    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        $Matter,

        [Parameter(Mandatory = $true)]
        $ValidationLoaded,

        [Parameter(Mandatory = $true)]
        $CalculationLoaded
    )

    # Work on a private copy. Never mutate caller matter.
    $originalJson = ConvertTo-Json `
        -InputObject $Matter -Depth 100 -Compress

    $working = ConvertFrom-Json -InputObject $originalJson

    $missing = Get-MissingInputs `
        -Loaded $ValidationLoaded `
        -Matter $working `
        -Document 'F060' `
        -Phase 'PRE_CALC'

    $pre = Invoke-Validation `
        -Loaded $ValidationLoaded `
        -Matter $working `
        -Document 'F060' `
        -Phase 'PRE_CALC'

    if ($missing.complete -isnot [bool] -or
        $pre.valid -isnot [bool] -or
        $missing.document -cne 'F060' -or
        $missing.phase -cne 'PRE_CALC' -or
        $pre.document -cne 'F060' -or
        $pre.phase -cne 'PRE_CALC') {
        throw 'F060_INVALID_VALIDATION_RESPONSE'
    }

    if ($originalJson -cne
        (ConvertTo-Json -InputObject $working `
            -Depth 100 -Compress)) {
        throw 'F060_VALIDATION_MUTATED_MATTER'
    }

    if (-not $missing.complete -or
        -not $pre.valid -or
        @($missing.missing).Count -ne 0 -or
        @($pre.failures).Count -ne 0 -or
        @($pre.deferred).Count -ne 0 -or
        @($pre.blocked_calculations).Count -ne 0) {

        return [pscustomobject][ordered]@{
            ok = $false
            document = 'F060'
            stage = 'PRE_CALC'
            calculation_invoked = $false
            missing_inputs = $missing
            validation = $pre
            calculation = $null
            matter = $null
        }
    }

    # Confirm the supplied registry is scoped to F060.
    $closure = @(
        Get-CalculationClosure $CalculationLoaded 'F060'
    )

    $rules = @(
        $CalculationLoaded.Registry.rules |
            Where-Object { $_.id -ceq 'CALC-024' }
    )

    if (($closure -join '|') -cne 'CALC-024' -or
        $rules.Count -ne 1) {
        throw 'F060_INVALID_CALCULATION_SCOPE'
    }

    $rule = $rules[0]

    if (@($rule.steps).Count -ne 1 -or
        $rule.steps[0].id -cne 'CALC-024.vendors' -or
        ($rule.inputs -join '|') -cne
            'vendors.entries[].name' -or
        ($rule.outputs -join '|') -cne
            'vendors.names_joined' -or
        ($rule.validation_dependencies -join '|') -cne
            'VAL-S09' -or
        $rule.steps[0].overwrite_policy -cne
            'preserve_entered') {
        throw 'F060_INVALID_CALCULATION_SCOPE'
    }

    # VAL-S09 has already been enforced by PRE_CALC.
    # Do not fabricate a calculation-dependent gate.
    $calc = Invoke-Calculations `
        -Loaded $CalculationLoaded `
        -Matter $working `
        -Document 'F060'

    if ($calc.ok -isnot [bool] -or
        $calc.document -cne 'F060') {
        throw 'F060_INVALID_CALCULATION_RESPONSE'
    }

    if (-not $calc.ok -or
        $calc.status.'CALC-024' -cne 'SUCCEEDED' -or
        @($calc.conflicts).Count -ne 0 -or
        @($calc.blocked).Count -ne 0 -or
        @($calc.deferred).Count -ne 0 -or
        @($calc.validation_gate_failures).Count -ne 0) {

        return [pscustomobject][ordered]@{
            ok = $false
            document = 'F060'
            stage = 'CALCULATION'
            calculation_invoked = $true
            missing_inputs = $missing
            validation = $pre
            calculation = $calc
            matter = $null
        }
    }

    # Only the approved vendor-name derivation may appear.
    $traces = @($calc.trace)

    if ($traces.Count -ne 1 -or
        $traces[0].calculation_id -cne 'CALC-024' -or
        $traces[0].step_id -cne 'CALC-024.vendors' -or
        $traces[0].output_path -cne 'vendors.names_joined' -or
        $traces[0].agrees -ne $true) {
        throw 'F060_UNEXPECTED_CALCULATION_TRACE'
    }

    if ($working.vendors.names_joined -isnot [string] -or
        [string]::IsNullOrWhiteSpace(
            $working.vendors.names_joined
        )) {
        throw 'F060_MISSING_DERIVED_VENDOR_NAMES'
    }

    # Prove no field other than names_joined changed.
    $originalComparable = ConvertFrom-Json `
        -InputObject $originalJson

    $calculatedComparable = ConvertFrom-Json `
        -InputObject (
            ConvertTo-Json -InputObject $working `
                -Depth 100 -Compress
        )

    $originalComparable.vendors.PSObject.Properties.Remove(
        'names_joined'
    )

    $calculatedComparable.vendors.PSObject.Properties.Remove(
        'names_joined'
    )

    if ((ConvertTo-Json -InputObject $originalComparable `
            -Depth 100 -Compress) -cne
        (ConvertTo-Json -InputObject $calculatedComparable `
            -Depth 100 -Compress)) {
        throw 'F060_UNEXPECTED_MATTER_MUTATION'
    }

    if ($originalJson -cne
        (ConvertTo-Json -InputObject $Matter `
            -Depth 100 -Compress)) {
        throw 'F060_CALLER_MATTER_MUTATED'
    }

    return [pscustomobject][ordered]@{
        ok = $true
        document = 'F060'
        stage = 'CALCULATED'
        calculation_invoked = $true
        missing_inputs = $missing
        validation = $pre
        calculation = $calc
        matter = $working
    }
}