function Invoke-F055CalculationValidation {

    param(
        $Loaded,
        $Matter,
        [string]$Document,
        [string[]]$AvailableCalculations = @()
    )

    if ($Document -cne 'F055') {
        throw "F055 adapter received an unsupported document."
    }

    $result = Invoke-Validation `
        -Loaded $Loaded `
        -Matter $Matter `
        -Document $Document `
        -Phase 'CALC_DEPENDENT' `
        -AvailableCalculations $AvailableCalculations

    $passed = New-Object System.Collections.Generic.List[string]
    $additional = New-Object System.Collections.Generic.List[object]

    $ctx = [pscustomobject]@{
        request = [pscustomobject]@{
            document = $Document
        }
    }

    $known = $Loaded.Paths

    if ($result.valid -eq $true) {

        $rules = @(
            $Loaded.Registry.rules |
                Where-Object {
                    $_.applies_to -contains $Document -and
                    $_.phase -eq 'CALC_DEPENDENT'
                }
        )

        $ids = @($rules | ForEach-Object { $_.id })

        if ($rules.Count -ne 2 -or
            $ids -notcontains 'VAL-S08' -or
            $ids -notcontains 'VAL-S15') {

            throw "Unexpected F055 calculation-dependent rule set."
        }

        foreach ($rule in $rules) {

            $pending = @(
                $rule.depends_on_calculations |
                    Where-Object {
                        $AvailableCalculations -notcontains $_
                    }
            )

            if ($pending.Count -gt 0) {
                continue
            }

            if (@($result.deferred |
                Where-Object {
                    $_.validation_id -eq $rule.id
                }).Count -gt 0) {

                continue
            }

            $required = @()

            switch ($rule.id) {

                'VAL-S08' {
                    $required = @('VAL-S08.a1', 'VAL-S08.a2')
                }

                'VAL-S15' {

                    $required = @('VAL-S15.a1')

                    $occupancy = Resolve-CanonicalPath `
                        $Matter $ctx 'property.occupancy' $known

                    $mcst = Resolve-CanonicalPath `
                        $Matter $ctx 'mcst.subject_to_mcst' $known

                    if (-not $occupancy.found -or
                        -not $mcst.found) {

                        throw "Required F055 branch selectors are missing."
                    }

                    if ($occupancy.value -ceq 'tenanted') {
                        $required += 'VAL-S15.a2'
                    }
                    elseif ($occupancy.value -cne 'vacant') {
                        throw "Unsupported F055 occupancy value."
                    }

                    if ($mcst.value -isnot [bool]) {
                        throw "MCST selector must be Boolean."
                    }

                    if ($mcst.value) {
                        $required += 'VAL-S15.a3'
                    }
                }
            }

            $confirmed = $true

            foreach ($assertionId in $required) {

                $matches = @(
                    $rule.assertions |
                        Where-Object { $_.id -eq $assertionId }
                )

                if ($matches.Count -ne 1) {
                    throw "Unexpected assertion: $assertionId"
                }

                $assertion = $matches[0]

                $eligible = Test-Condition `
                    $assertion.when $Matter $ctx $known

                if (-not $eligible) {

                    $confirmed = $false

                    $additional.Add([pscustomobject]@{
                        validation_id = $rule.id
                        assertion_id = $assertionId
                        category = 'CALCULATION_BLOCKED'
                        document = $Document
                        phase = 'CALC_DEPENDENT'
                        paths = @($assertion.paths)
                        message = 'Required assertion operands are unavailable.'
                    })

                    continue
                }

                if (-not (Test-Condition `
                    $assertion.condition $Matter $ctx $known)) {

                    $confirmed = $false

                    $additional.Add([pscustomobject]@{
                        validation_id = $rule.id
                        assertion_id = $assertionId
                        category = $rule.failure_category
                        document = $Document
                        phase = 'CALC_DEPENDENT'
                        paths = @($assertion.paths)
                        message = $assertion.message
                    })
                }
            }

            if ($confirmed) {
                $passed.Add($rule.id)
            }
        }
    }

    $result.failures = @($result.failures) +
        @($additional.ToArray())

    $result.valid = (
        $result.valid -eq $true -and
        $result.failures.Count -eq 0
    )

    $result | Add-Member `
        -NotePropertyName 'passed_gate_ids' `
        -NotePropertyValue @($passed.ToArray())

    return $result
}
