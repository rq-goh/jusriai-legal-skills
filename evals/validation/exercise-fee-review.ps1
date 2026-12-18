# JusriAI v2 - Shared exercise fee review safeguard
# Step 29D.10B
#
# Reference pilot workflow component.
# Does not calculate, adjust or render financial amounts.
# Must execute after successful calculation and validation
# and before document assembly or rendering.
#
# Zero-fee treatment remains subject to lawyer review.
# Confirmation records must originate from a trusted
# user-interaction boundary, not GenAI-extracted matter data.

function Test-ExerciseFeeReview {
    param(
        [string]$Document,
        $TotalDeposit,
        $OptionFee,
        $ExerciseFee,
        [string]$MatterHash,
        $Confirmation = $null
    )

    if ($Document -cnotin @('F010','F011','F050','F055')) {
        return 'BLOCK_INVALID_INPUT'
    }

    if ($MatterHash -notmatch '^[a-fA-F0-9]{64}$') {
        return 'BLOCK_INVALID_INPUT'
    }

    foreach ($value in @($TotalDeposit, $OptionFee, $ExerciseFee)) {
        if (
            $null -eq $value -or
            (
                $value -isnot [decimal] -and
                $value -isnot [double] -and
                $value -isnot [single] -and
                $value -isnot [int] -and
                $value -isnot [long]
            )
        ) {
            return 'BLOCK_INVALID_INPUT'
        }
    }

    try {
        $TotalDeposit = [decimal]$TotalDeposit
        $OptionFee = [decimal]$OptionFee
        $ExerciseFee = [decimal]$ExerciseFee
    }
    catch {
        return 'BLOCK_INVALID_INPUT'
    }

    if ($TotalDeposit -ne ($OptionFee + $ExerciseFee)) {
        return 'BLOCK_INCONSISTENT'
    }

    if ($ExerciseFee -lt 0) {
        return 'BLOCK_NEGATIVE'
    }

    if ($ExerciseFee -gt 0) {
        return 'CONTINUE'
    }

    if ($null -eq $Confirmation) {
        return 'REVIEW_REQUIRED'
    }

    $required = @(
        'confirmed',
        'document',
        'matter_hash',
        'total_deposit',
        'option_fee',
        'exercise_fee'
    )

    foreach ($name in $required) {
        if ($null -eq $Confirmation.PSObject.Properties[$name]) {
            return 'REVIEW_REQUIRED'
        }

        if ($null -eq $Confirmation.$name) {
            return 'REVIEW_REQUIRED'
        }
    }

    foreach ($name in @(
        'total_deposit',
        'option_fee',
        'exercise_fee'
    )) {
        $value = $Confirmation.$name

        if (
            $value -isnot [decimal] -and
            $value -isnot [double] -and
            $value -isnot [single] -and
            $value -isnot [int] -and
            $value -isnot [long]
        ) {
            return 'REVIEW_REQUIRED'
        }
    }

    try {
        $matches = (
            $Confirmation.confirmed -is [bool] -and
            $Confirmation.confirmed -eq $true -and
            $Confirmation.document -is [string] -and
            $Confirmation.document -ceq $Document -and
            $Confirmation.matter_hash -is [string] -and
            $Confirmation.matter_hash -ceq $MatterHash -and
            [decimal]$Confirmation.total_deposit -eq $TotalDeposit -and
            [decimal]$Confirmation.option_fee -eq $OptionFee -and
            [decimal]$Confirmation.exercise_fee -eq $ExerciseFee
        )
    }
    catch {
        return 'REVIEW_REQUIRED'
    }

    if ($matches) {
        return 'CONTINUE_CONFIRMED'
    }

    return 'REVIEW_REQUIRED'
}