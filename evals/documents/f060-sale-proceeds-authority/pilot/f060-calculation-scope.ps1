# F060 document-specific calculation registry projection.
#
# This adapter does not implement any calculation algorithm.
# It preserves the original CALC-024 vendor step and removes
# the purchaser step from an isolated registry copy.
#
# The caller must load the shared calculation engine first.
# Production validation remains the caller's responsibility.

function Import-F060CalculationRegistry {
    param(
        [Parameter(Mandatory=$true)]
        [string]$RegistryPath,

        [Parameter(Mandatory=$true)]
        [string]$SchemaPath,

        [Parameter(Mandatory=$true)]
        [string]$ValidationRegistryPath
    )

    $ErrorActionPreference = 'Stop'

    foreach ($file in @(
        $RegistryPath,
        $SchemaPath,
        $ValidationRegistryPath
    )) {
        if (-not (Test-Path -LiteralPath $file -PathType Leaf)) {
            throw "F060_SCOPE_MISSING_FILE: $file"
        }
    }

    if (-not (Get-Command Import-CalculationRegistry `
        -ErrorAction SilentlyContinue)) {
        throw 'F060_SCOPE_ENGINE_NOT_LOADED'
    }

    # Validate the original registry before deriving a copy.
    $original = Import-CalculationRegistry `
        -RegistryPath $RegistryPath `
        -SchemaPath $SchemaPath `
        -ValidationRegistryPath $ValidationRegistryPath

    $enc = New-Object System.Text.UTF8Encoding($false)

    $sourceJson = [IO.File]::ReadAllText(
        $RegistryPath, $enc
    )

    $copy = ConvertFrom-Json -InputObject $sourceJson

    # Declared applicability is not the execution closure.
    # CALC-023 also declares F060 but is not executed.
    $originalClosure = @(
        Get-CalculationClosure $original 'F060'
    )

    if (($originalClosure -join '|') -cne 'CALC-024') {
        throw 'F060_SCOPE_UNEXPECTED_CALCULATION_SET'
    }

    $matches = @(
        $copy.rules | Where-Object {
            $_.id -ceq 'CALC-024'
        }
    )

    if ($matches.Count -ne 1 -or
        @($matches[0].applies_to) -cnotcontains 'F060') {
        throw 'F060_SCOPE_UNEXPECTED_CALC024_RULE'
    }

    $rule = $matches[0]

    if (@($rule.steps).Count -ne 2) {
        throw 'F060_SCOPE_UNEXPECTED_STEP_COUNT'
    }

    if ((@($rule.steps | ForEach-Object {
        $_.id
    }) -join '|') -cne
        'CALC-024.vendors|CALC-024.purchasers') {
        throw 'F060_SCOPE_UNEXPECTED_STEP_IDS'
    }

    if ((@($rule.inputs) -join '|') -cne
        'vendors.entries[].name|purchasers.entries[].name') {
        throw 'F060_SCOPE_UNEXPECTED_INPUTS'
    }

    if ((@($rule.outputs) -join '|') -cne
        'vendors.names_joined|purchasers.names_joined') {
        throw 'F060_SCOPE_UNEXPECTED_OUTPUTS'
    }

    if (@($rule.depends_on).Count -ne 0) {
        throw 'F060_SCOPE_UNEXPECTED_DEPENDENCIES'
    }

    if ((@($rule.validation_dependencies) -join '|') -cne
        'VAL-S09') {
        throw 'F060_SCOPE_UNEXPECTED_VALIDATION_DEPENDENCIES'
    }

    if ($rule.missing_input_behaviour -cne 'block' -or
        $rule.override -cne 'No') {
        throw 'F060_SCOPE_UNEXPECTED_SAFETY_POLICY'
    }

    $vendor = $rule.steps[0]

    if ($vendor.algorithm -cne 'join_names' -or
        $vendor.params.projection -cne 'vendors.entries[].name' -or
        $vendor.params.separator -cne ', ' -or
        $vendor.params.final_separator -cne ' and ' -or
        $vendor.outputs.value -cne 'vendors.names_joined' -or
        $vendor.overwrite_policy -cne 'preserve_entered' -or
        $vendor.rounding -cne 'none' -or
        $null -ne $vendor.when -or
        $null -ne $vendor.else_value) {
        throw 'F060_SCOPE_UNEXPECTED_VENDOR_STEP'
    }

    $vendorJson = ConvertTo-Json `
        -InputObject $vendor -Depth 100 -Compress

    # Scope only the isolated copy.
    $rule.applies_to = @('F060')
    $rule.inputs = @('vendors.entries[].name')
    $rule.outputs = @('vendors.names_joined')
    $rule.steps = @($vendor)

    # Retain all other rules unchanged. The document's
    # execution closure, not applies_to, selects rules.
    # The scoped closure is verified after registry reload.

    $temp = Join-Path ([IO.Path]::GetTempPath()) (
        'jusriai-f060-calculation-' +
        [Guid]::NewGuid().ToString('N') +
        '.json'
    )

    try {
        $json = ConvertTo-Json `
            -InputObject $copy -Depth 100

        [IO.File]::WriteAllText($temp, $json, $enc)

        $loaded = Import-CalculationRegistry `
            -RegistryPath $temp `
            -SchemaPath $SchemaPath `
            -ValidationRegistryPath $ValidationRegistryPath

        $scoped = @(
            $loaded.Registry.rules | Where-Object {
                $_.id -ceq 'CALC-024'
            }
        )

        if ($scoped.Count -ne 1 -or
            @($scoped[0].steps).Count -ne 1) {
            throw 'F060_SCOPE_RELOAD_FAILED'
        }

        $reloadedVendorJson = ConvertTo-Json `
            -InputObject $scoped[0].steps[0] `
            -Depth 100 -Compress

        if ($reloadedVendorJson -cne $vendorJson) {
            throw 'F060_SCOPE_VENDOR_STEP_CHANGED'
        }

        $closure = @(
            Get-CalculationClosure $loaded 'F060'
        )

        if (($closure -join '|') -cne 'CALC-024') {
            throw 'F060_SCOPE_UNEXPECTED_EXECUTION_CLOSURE'
        }

        return $loaded
    }
    finally {
        if (Test-Path -LiteralPath $temp) {
            Remove-Item -LiteralPath $temp -Force
        }
    }
}