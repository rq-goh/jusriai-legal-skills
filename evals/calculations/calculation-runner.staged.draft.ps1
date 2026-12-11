# Phase 3 LOCAL REFERENCE CALCULATION ENGINE.
#
# A reference test harness for demonstrating calculation.rules.json semantics on this machine.
# PowerShell is NOT the chosen production implementation language and no production decision
# follows from this file.
#
# Contract:
#   - generic dispatch by algorithm kind; there is no switch on any individual CALC ID
#   - no arbitrary expression evaluation, and no Invoke-Expression
#   - decimal money arithmetic throughout; binary floating point is never used for money
#   - date-only calendar arithmetic; no time, no timezone
#   - dependency-driven execution over a topologically ordered graph
#   - cooperates with CALC_DEPENDENT validation gates declared in validation.rules.json
#   - records provenance for every derived value
#   - fails closed on an unknown algorithm, an unaddressable path or a dependency cycle

Set-StrictMode -Version 2.0

class CalcRegistryError : System.Exception { CalcRegistryError([string]$m) : base($m) {} }

# ------------------------------------------------------------------- helpers ----

function AsList($v) { return @($v | Where-Object { $null -ne $_ }) }

function Has($obj, [string]$name) {
    if ($null -eq $obj) { return $false }
    return (@($obj.PSObject.Properties | ForEach-Object { $_.Name }) -contains $name)
}

# ------------------------------------------------------------------ registry ----

function Import-CalculationRegistry {
    param([string]$RegistryPath, [string]$SchemaPath, [string]$ValidationRegistryPath)

    $enc = New-Object System.Text.UTF8Encoding($false)
    $reg = [System.IO.File]::ReadAllText($RegistryPath, $enc)           | ConvertFrom-Json
    $sch = [System.IO.File]::ReadAllText($SchemaPath, $enc)             | ConvertFrom-Json
    $val = $null
    if ($ValidationRegistryPath -and (Test-Path $ValidationRegistryPath)) {
        $val = [System.IO.File]::ReadAllText($ValidationRegistryPath, $enc) | ConvertFrom-Json
    }

    # Addressable canonical paths, so an unaddressable path is distinguishable from an
    # unanswered one.
    $paths = New-Object System.Collections.Generic.HashSet[string]
    $roles = @{}
    $deref = { param($n) if (Has $n '$ref') { return $sch.'$defs'.($n.'$ref' -replace '^#/\$defs/', '') } ; return $n }
    $expand = $null
    $expand = {
        param($n, $p, $inherited)
        $raw = $n; $n = & $deref $n
        if ($null -eq $n) { return }
        if ($p) { [void]$paths.Add($p) }
        $role = $inherited
        if (Has $raw 'x-role') { $role = $raw.'x-role' } elseif (Has $n 'x-role') { $role = $n.'x-role' }
        if ($role -and $p) { $roles[$p] = $role }
        if ($n.type -eq 'array') {
            $it = & $deref $n.items
            if ($it -and (Has $it 'properties')) {
                foreach ($q in $it.properties.PSObject.Properties) { & $expand $q.Value ($p + '[].' + $q.Name) $role }
            }
            return
        }
        if (Has $n 'properties') {
            foreach ($q in $n.properties.PSObject.Properties) { & $expand $q.Value $(if ($p) { "$p.$($q.Name)" } else { $q.Name }) $role }
        }
    }
    foreach ($q in $sch.properties.PSObject.Properties) { & $expand $q.Value $q.Name $null }
    foreach ($inst in @('property_tax','rent','maintenance')) {
        foreach ($f in $sch.'$defs'.apportionment_line.properties.PSObject.Properties) {
            $roles["apportionments.$inst.$($f.Name)"] = 'derived'
        }
    }

    $algorithms = @($reg.algorithms.PSObject.Properties.Name)
    $seen = New-Object System.Collections.Generic.HashSet[string]
    $need = @('id','name','category','applies_to','inputs','outputs','depends_on',
              'missing_input_behaviour','rounding','override','steps','source_refs','approved_rule_refs')

    foreach ($rule in $reg.rules) {
        foreach ($k in $need) {
            if (-not (Has $rule $k)) { throw [CalcRegistryError]::new("rule '$($rule.id)' lacks required key '$k'") }
        }
        if (-not $seen.Add($rule.id)) { throw [CalcRegistryError]::new("duplicate calculation ID '$($rule.id)'") }

        foreach ($p in (AsList $rule.inputs))  { if (-not $paths.Contains($p)) { throw [CalcRegistryError]::new("$($rule.id) input path '$p' is not addressable in matter.schema.json") } }
        foreach ($p in (AsList $rule.outputs)) { if (-not $paths.Contains($p)) { throw [CalcRegistryError]::new("$($rule.id) output path '$p' is not addressable in matter.schema.json") } }

        $declared = New-Object System.Collections.Generic.HashSet[string]
        foreach ($step in (AsList $rule.steps)) {
            if (-not (Has $step 'id'))        { throw [CalcRegistryError]::new("$($rule.id) has a step with no id") }
            if (-not (Has $step 'algorithm')) { throw [CalcRegistryError]::new("$($step.id) has no algorithm") }
            if ($algorithms -notcontains $step.algorithm) { throw [CalcRegistryError]::new("$($step.id) uses unknown algorithm '$($step.algorithm)'") }
            foreach ($o in $step.outputs.PSObject.Properties) {
                if (-not $paths.Contains($o.Value)) { throw [CalcRegistryError]::new("$($step.id) writes unaddressable path '$($o.Value)'") }
                [void]$declared.Add($o.Value)
            }
            if ((Has $step 'when') -and $null -ne $step.when) {
                if (-not (Has $step.when 'path')) { throw [CalcRegistryError]::new("$($step.id) has a when with no path") }
                if (-not $paths.Contains($step.when.path)) { throw [CalcRegistryError]::new("$($step.id) when path '$($step.when.path)' is not addressable") }
            }
            # every parameter that names a path must resolve
            foreach ($pp in $step.params.PSObject.Properties) {
                if ($pp.Name -in @('multiplier','divide_by','min','days_literal','separator','final_separator','replacement','equals','zero_semantics','terms','sign')) { continue }
                $v = $pp.Value
                if ($v -is [string] -and $v -and -not $paths.Contains($v)) {
                    throw [CalcRegistryError]::new("$($step.id) parameter '$($pp.Name)' names unaddressable path '$v'")
                }
            }
            if ($step.algorithm -eq 'signed_sum') {
                foreach ($t in $step.params.terms) {
                    if (-not $paths.Contains($t.path)) { throw [CalcRegistryError]::new("$($step.id) term path '$($t.path)' is not addressable") }
                    if ($t.sign -ne 1 -and $t.sign -ne -1) { throw [CalcRegistryError]::new("$($step.id) term '$($t.path)' has sign '$($t.sign)'; only 1 and -1 are permitted") }
                }
            }
        }
        # the rule's declared outputs must match what its steps actually write
        $ruleOut = @(AsList $rule.outputs | Sort-Object)
        $stepOut = @($declared | Sort-Object)
        if (($ruleOut -join '|') -ne ($stepOut -join '|')) {
            throw [CalcRegistryError]::new("$($rule.id) declares outputs [$($ruleOut -join ',')] but its steps write [$($stepOut -join ',')]")
        }
    }

    # dependency edges must resolve
    $ids = @($reg.rules | ForEach-Object { $_.id })
    foreach ($rule in $reg.rules) {
        foreach ($d in (AsList $rule.depends_on)) {
            if ($ids -notcontains $d) { throw [CalcRegistryError]::new("$($rule.id) depends on unknown calculation '$d'") }
        }
    }

    # controlled alternative producers: two rules may write one path only when each declares an
    # output_selector on the same path with different values
    $producers = @{}
    foreach ($rule in $reg.rules) {
        foreach ($o in (AsList $rule.outputs)) {
            if (-not $producers.ContainsKey($o)) { $producers[$o] = @() }
            $producers[$o] += $rule.id
        }
    }
    foreach ($o in $producers.Keys) {
        $ps = @($producers[$o])
        if ($ps.Count -le 1) { continue }
        $sels = @()
        foreach ($id in $ps) {
            $rr = $reg.rules | Where-Object { $_.id -eq $id }
            if (-not (Has $rr 'output_selector')) { throw [CalcRegistryError]::new("path '$o' has uncontrolled multiple producers: $($ps -join ', ')") }
            $sels += "$($rr.output_selector.path)=$($rr.output_selector.value)"
        }
        if (@($sels | Sort-Object -Unique).Count -ne $ps.Count) { throw [CalcRegistryError]::new("path '$o' producers do not declare mutually exclusive selectors: $($sels -join ', ')") }
        if (@($ps | ForEach-Object { ($reg.rules | Where-Object { $_.id -eq $_ }) } ) -eq $null) { }
    }

    # topological order; a cycle fails closed
    $order = New-Object System.Collections.Generic.List[string]
    $mark  = @{}
    $visit = $null
    $visit = {
        param($id, $stack)
        if ($mark[$id] -eq 'done') { return }
        if ($mark[$id] -eq 'open') { throw [CalcRegistryError]::new("dependency cycle: $(($stack + $id) -join ' -> ')") }
        $mark[$id] = 'open'
        $rr = $reg.rules | Where-Object { $_.id -eq $id }
        foreach ($d in (AsList $rr.depends_on)) { & $visit $d ($stack + $id) }
        $mark[$id] = 'done'
        $order.Add($id)
    }
    foreach ($id in $ids) { & $visit $id @() }

    return [pscustomobject]@{
        Registry   = $reg
        Validation = $val
        Paths      = $paths
        Roles      = $roles
        Order      = @($order.ToArray())
        Producers  = $producers
    }
}

# ---------------------------------------------------------------- resolution ----

function Get-CanonicalValue {
    param($Matter, [string]$Path, $Known)
    if (-not $Known.Contains($Path)) { throw [CalcRegistryError]::new("path '$Path' is not addressable in matter.schema.json") }

    if ($Path.Contains('[]')) {
        $i = $Path.IndexOf('[].')
        $arr = Get-Plain $Matter $Path.Substring(0, $i)
        $leaf = $Path.Substring($i + 3)
        if (-not $arr.found) { return [pscustomobject]@{ kind='projection'; found=$false; items=@() } }
        $items = @()
        foreach ($e in @($arr.value)) {
            if ($null -ne $e -and (Has $e $leaf) -and $null -ne $e.$leaf) { $items += [pscustomobject]@{ present=$true; value=$e.$leaf } }
            else { $items += [pscustomobject]@{ present=$false; value=$null } }
        }
        return [pscustomobject]@{ kind='projection'; found=$true; items=$items }
    }
    $r = Get-Plain $Matter $Path
    return [pscustomobject]@{ kind='scalar'; found=$r.found; value=$r.value }
}

function Get-Plain($node, [string]$path) {
    foreach ($seg in $path.Split('.')) {
        if ($null -eq $node) { return @{ found=$false; value=$null } }
        $names = @($node.PSObject.Properties | ForEach-Object { $_.Name })
        if ($names -notcontains $seg) { return @{ found=$false; value=$null } }
        $node = $node.$seg
    }
    if ($null -eq $node) { return @{ found=$false; value=$null } }
    return @{ found=$true; value=$node }
}

function Set-CanonicalValue {
    param($Matter, [string]$Path, $Value, $Known)
    if (-not $Known.Contains($Path)) { throw [CalcRegistryError]::new("cannot write unaddressable path '$Path'") }
    if ($Path.Contains('[]')) { throw [CalcRegistryError]::new("cannot write to a repeat projection '$Path'") }
    $segs = $Path.Split('.')
    $node = $Matter
    for ($i = 0; $i -lt $segs.Count - 1; $i++) {
        $names = @($node.PSObject.Properties | ForEach-Object { $_.Name })
        if ($names -notcontains $segs[$i] -or $null -eq $node.$($segs[$i])) {
            $node | Add-Member -NotePropertyName $segs[$i] -NotePropertyValue ([pscustomobject]@{}) -Force
        }
        $node = $node.$($segs[$i])
    }
    $node | Add-Member -NotePropertyName $segs[-1] -NotePropertyValue $Value -Force
}

# ------------------------------------------------------------------- numbers ----
# Money is decimal. Binary floating point is never used for a monetary value.

function ToDecimal($v) {
    if ($null -eq $v) { return $null }
    if ($v -is [string]) { throw [CalcRegistryError]::new("expected a number, got the string '$v'") }
    if ($v -is [bool])   { throw [CalcRegistryError]::new("expected a number, got a boolean") }
    return [decimal]$v
}

function Round2([decimal]$v) { return [math]::Round($v, 2, [System.MidpointRounding]::AwayFromZero) }

function Apply-Rounding($value, [string]$kind) {
    switch ($kind) {
        'money_2dp_half_up'   { return Round2 ([decimal]$value) }
        'percent_2dp_half_up' { return Round2 ([decimal]$value) }
        'full_precision'      { return $value }
        'none'                { return $value }
        default { throw [CalcRegistryError]::new("unknown rounding kind '$kind'") }
    }
}

# --------------------------------------------------------------------- dates ----

function ToDate([string]$s) {
    if ([string]::IsNullOrWhiteSpace($s)) { throw [CalcRegistryError]::new("expected an ISO date, got an empty value") }
    $d = [datetime]::MinValue
    if (-not [datetime]::TryParseExact($s, 'yyyy-MM-dd', [System.Globalization.CultureInfo]::InvariantCulture,
            [System.Globalization.DateTimeStyles]::None, [ref]$d)) {
        throw [CalcRegistryError]::new("expected an ISO yyyy-MM-dd date, got '$s'")
    }
    return $d.Date
}
function FromDate([datetime]$d) { return $d.ToString('yyyy-MM-dd', [System.Globalization.CultureInfo]::InvariantCulture) }

$script:MonthsInPeriod = @{ 'monthly' = 1; 'quarterly' = 3; 'half_yearly' = 6; 'annual' = 12 }

function MonthsFor([string]$billingPeriod) {
    if (-not $script:MonthsInPeriod.ContainsKey($billingPeriod)) {
        throw [CalcRegistryError]::new("unknown billing period '$billingPeriod'")
    }
    return $script:MonthsInPeriod[$billingPeriod]
}

# ---------------------------------------------------------------- algorithms ----
# One function per algorithm kind. Each returns a hashtable of named results, or $null when a
# required input is unanswered. No function is aware of any CALC ID.

function Alg-Resolve($ctx, [string]$path) { return Get-CanonicalValue $ctx.Matter $path $ctx.Known }

function Invoke-Algorithm {
    param($ctx, [string]$kind, $params)

    switch ($kind) {

        'date_add_days' {
            $b = Alg-Resolve $ctx $params.base
            if (-not $b.found) { return $null }
            $n = $null
            if ((Has $params 'days_literal') -and $null -ne $params.days_literal) { $n = [int]$params.days_literal }
            else {
                $d = Alg-Resolve $ctx $params.days
                if (-not $d.found) { return $null }
                $n = [int]$d.value
            }
            $mult = 1; if (Has $params 'multiplier') { $mult = [int]$params.multiplier }
            return @{ value = FromDate ((ToDate $b.value).AddDays($n * $mult)) }
        }

        'date_diff_days' {
            $a = Alg-Resolve $ctx $params.from
            $z = Alg-Resolve $ctx $params.to
            if (-not $a.found -or -not $z.found) { return $null }
            return @{ value = [int]((ToDate $z.value) - (ToDate $a.value)).Days }
        }

        'date_add_months_minus_day' {
            $b = Alg-Resolve $ctx $params.base
            $p = Alg-Resolve $ctx $params.months_from_billing_period
            if (-not $b.found -or -not $p.found) { return $null }
            $m = MonthsFor ([string]$p.value)
            return @{ value = FromDate ((ToDate $b.value).AddMonths($m).AddDays(-1)) }
        }

        'percent_of' {
            $b = Alg-Resolve $ctx $params.base
            $p = Alg-Resolve $ctx $params.percent
            if (-not $b.found -or -not $p.found) { return $null }
            $div = 1; if (Has $params 'divide_by') { $div = [int]$params.divide_by }
            return @{ value = ((ToDecimal $b.value) * (ToDecimal $p.value) / [decimal]100) / [decimal]$div }
        }

        'ratio_percent' {
            $n = Alg-Resolve $ctx $params.numerator
            $d = Alg-Resolve $ctx $params.denominator
            if (-not $n.found -or -not $d.found) { return $null }
            $dd = ToDecimal $d.value
            if ($dd -eq [decimal]0) { return $null }
            return @{ value = (ToDecimal $n.value) * [decimal]100 / $dd }
        }

        'divide_by_billing_period' {
            $a = Alg-Resolve $ctx $params.amount
            $p = Alg-Resolve $ctx $params.billing_period
            if (-not $a.found -or -not $p.found) { return $null }
            return @{ value = (ToDecimal $a.value) / [decimal](MonthsFor ([string]$p.value)) }
        }

        'signed_sum' {
            $zero = $false; if (Has $params 'zero_semantics') { $zero = [bool]$params.zero_semantics }
            $total = [decimal]0
            foreach ($t in $params.terms) {
                $v = Alg-Resolve $ctx $t.path
                if (-not $v.found) {
                    if (-not $zero) { return $null }
                    continue
                }
                $total += (ToDecimal $v.value) * [decimal]$t.sign
            }
            return @{ value = $total }
        }

        'collection_sum' {
            $zero = $true; if (Has $params 'zero_semantics') { $zero = [bool]$params.zero_semantics }
            $r = Alg-Resolve $ctx $params.projection
            if (-not $r.found) { return @{ value = [decimal]0 } }
            $total = [decimal]0
            foreach ($i in $r.items) {
                if (-not $i.present) { if (-not $zero) { return $null }; continue }
                $total += ToDecimal $i.value
            }
            return @{ value = $total }
        }

        'copy' {
            $v = Alg-Resolve $ctx $params.from
            if (-not $v.found) { return $null }
            return @{ value = $v.value }
        }

        'predicate_equals' {
            $v = Alg-Resolve $ctx $params.path
            if (-not $v.found) { return @{ value = $false } }
            if ($params.equals -is [bool] -or $v.value -is [bool]) { return @{ value = ([bool]$v.value -eq [bool]$params.equals) } }
            return @{ value = ([string]$v.value -ceq [string]$params.equals) }
        }

        'apportionment_decomposition' {
            $sa = Alg-Resolve $ctx $params.start_date
            $sb = Alg-Resolve $ctx $params.end_date
            if (-not $sa.found -or -not $sb.found) { return $null }
            return Get-ApportionmentDecomposition (ToDate $sa.value) (ToDate $sb.value)
        }

        'apportionment_amount' {
            $m  = Alg-Resolve $ctx $params.monthly_amount
            $x  = Alg-Resolve $ctx $params.whole_months
            $yn = Alg-Resolve $ctx $params.first_partial_numerator
            $yd = Alg-Resolve $ctx $params.first_partial_denominator
            $zn = Alg-Resolve $ctx $params.final_partial_numerator
            $zd = Alg-Resolve $ctx $params.final_partial_denominator
            foreach ($r in @($m,$x,$yn,$yd,$zn,$zd)) { if (-not $r.found) { return $null } }
            $monthly = ToDecimal $m.value
            $X = [decimal][int]$x.value
            $Yn = [decimal][int]$yn.value; $Yd = [decimal][int]$yd.value
            $Zn = [decimal][int]$zn.value; $Zd = [decimal][int]$zd.value
            if ($Yd -le 0 -or $Zd -le 0) { throw [CalcRegistryError]::new("apportionment denominator must be at least 1") }
            # one division, performed last, over a common denominator: maximum decimal exactness
            $numer = $monthly * (($X * $Yd * $Zd) + ($Yn * $Zd) + ($Zn * $Yd))
            return @{ value = $numer / ($Yd * $Zd) }
        }

        'collection_count' {
            $r = Alg-Resolve $ctx $params.collection
            if (-not $r.found) { return @{ value = 0 } }
            return @{ value = [int]@($r.value).Count }
        }

        'collection_count_at_least' {
            $r = Alg-Resolve $ctx $params.collection
            $n = 0; if ($r.found) { $n = @($r.value).Count }
            return @{ value = ($n -ge [int]$params.min) }
        }

        'join_names' {
            $r = Alg-Resolve $ctx $params.projection
            if (-not $r.found) { return $null }
            $vals = @()
            foreach ($i in $r.items) { if (-not $i.present) { return $null }; $vals += [string]$i.value }
            if ($vals.Count -eq 0) { return $null }
            if ($vals.Count -eq 1) { return @{ value = $vals[0] } }
            if ($vals.Count -eq 2) { return @{ value = ($vals[0] + $params.final_separator + $vals[1]) } }
            $head = $vals[0..($vals.Count - 2)] -join $params.separator
            return @{ value = ($head + $params.final_separator + $vals[-1]) }
        }

        'flatten_lines' {
            $r = Alg-Resolve $ctx $params.path
            if (-not $r.found) { return $null }
            $vals = @()
            foreach ($i in $r.items) {
                if (-not $i.present) { return $null }
                $vals += (([string]$i.value) -replace "`r`n", "`n") -replace "`n", $params.replacement
            }
            if ($vals.Count -eq 0) { return $null }
            return @{ value = ($vals -join $params.replacement) }
        }

        'no_derivation' { return @{} }

        default { throw [CalcRegistryError]::new("unknown algorithm '$kind'") }
    }
}

# CALC-012's five-case table. Exact integers only; nothing here is rounded.
function Get-ApportionmentDecomposition([datetime]$A, [datetime]$B) {
    $A2 = [datetime]::DaysInMonth($A.Year, $A.Month)
    $B2 = [datetime]::DaysInMonth($B.Year, $B.Month)
    $A1 = $A2 - $A.Day + 1
    $B1 = $B.Day
    $M  = 12 * ($B.Year - $A.Year) + $B.Month - $A.Month
    $firstA = ($A.Day -eq 1)
    $lastB  = ($B.Day -eq $B2)

    # the same-month row is evaluated FIRST; it is the one case the four-way branch misses
    if ($A.Year -eq $B.Year -and $A.Month -eq $B.Month -and -not ($firstA -and $lastB)) {
        return @{ whole_months = 0; first_partial_numerator = ($B.Day - $A.Day + 1); first_partial_denominator = $A2
                  final_partial_numerator = 0; final_partial_denominator = 1 }
    }
    if ($firstA -and $lastB) {
        return @{ whole_months = ($M + 1); first_partial_numerator = 0; first_partial_denominator = 1
                  final_partial_numerator = 0; final_partial_denominator = 1 }
    }
    if (-not $firstA -and $lastB) {
        return @{ whole_months = $M; first_partial_numerator = $A1; first_partial_denominator = $A2
                  final_partial_numerator = 0; final_partial_denominator = 1 }
    }
    if ($firstA -and -not $lastB) {
        return @{ whole_months = $M; first_partial_numerator = 0; first_partial_denominator = 1
                  final_partial_numerator = $B1; final_partial_denominator = $B2 }
    }
    return @{ whole_months = ($M - 1); first_partial_numerator = $A1; first_partial_denominator = $A2
              final_partial_numerator = $B1; final_partial_denominator = $B2 }
}

# ------------------------------------------------------------------ closure ----

function Get-CalculationClosure {
    param($Loaded, [string]$Document)
    $reg = $Loaded.Registry
    $spec = $reg.document_calculations.$Document
    if ($null -eq $spec) { throw [CalcRegistryError]::new("no document_calculations entry for '$Document'") }

    # Seed from the document's own 'uses' set, then close over depends_on. The spec's
    # 'upstream' list is documentary: an upstream calculation enters the closure only when
    # something in it actually depends on the value that calculation produces. CALC-004
    # produces completion.elapsed_days, which no account document consumes, so it correctly
    # drops out of the F050/F055/F060 closures.
    $want = New-Object System.Collections.Generic.HashSet[string]
    foreach ($id in (AsList $spec.uses)) { [void]$want.Add($id) }

    $changed = $true
    while ($changed) {
        $changed = $false
        foreach ($id in @($want)) {
            $rr = $reg.rules | Where-Object { $_.id -eq $id }
            foreach ($d in (AsList $rr.depends_on)) { if ($want.Add($d)) { $changed = $true } }
        }
    }
    # topological order, so an unused calculation is never executed
    return @($Loaded.Order | Where-Object { $want.Contains($_) })
}

# Provenance: the canonical input paths a step consumed.
function Get-StepInputPaths($step) {
    $out = New-Object System.Collections.Generic.List[string]
    foreach ($pp in $step.params.PSObject.Properties) {
        if ($pp.Name -eq 'terms') { foreach ($t in $pp.Value) { $out.Add($t.path) }; continue }
        $v = $pp.Value
        if ($v -is [string] -and $v -and $v.Contains('.')) { $out.Add($v) }
    }
    if ((Has $step 'when') -and $null -ne $step.when) { $out.Add($step.when.path) }
    return @($out.ToArray() | Sort-Object -Unique)
}


# ---------------------------------------------------------------- execution ----
#
# CALCULATION STATUS (per rule)      DATA AVAILABILITY (per path)
#   SUCCEEDED                          DERIVED_BY_CALCULATION
#   SKIPPED_NOT_REQUIRED               AUTHORITATIVE_INPUT_PRESENT
#   DEFERRED                           MISSING
#   BLOCKED
#
# A declared producer dependency is satisfied when EITHER the producer succeeded, OR the value
# this rule needs is already authoritatively present because the accepted input-side rules say
# the entered value is preserved on the active branch. "Producer skipped because its branch is
# inactive" is NOT the same as "dependency failed".

function Test-DependenciesSatisfied {
    param($Loaded, $Matter, $rule, $status, $availability)

    $reg = $Loaded.Registry; $known = $Loaded.Paths
    $unsatisfied = @()

    foreach ($d in (AsList $rule.depends_on)) {
        $ds = 'UNKNOWN'
        if ($status.ContainsKey($d)) { $ds = $status[$d] }
        if ($ds -eq 'SUCCEEDED') { continue }

        $dRule  = $reg.rules | Where-Object { $_.id -eq $d }
        $needed = @((AsList $dRule.outputs) | Where-Object { (AsList $rule.inputs) -contains $_ })

        if ($needed.Count -eq 0) { continue }
        if ($ds -eq 'BLOCKED' -or $ds -eq 'DEFERRED') { $unsatisfied += "$d is $ds"; continue }

        $allPresent = $true
        foreach ($np in $needed) {
            if (-not (Get-CanonicalValue $Matter $np $known).found) { $allPresent = $false }
        }
        if ($allPresent) {
            foreach ($np in $needed) {
                if (-not $availability.ContainsKey($np)) { $availability[$np] = 'AUTHORITATIVE_INPUT_PRESENT' }
            }
            continue
        }
        $unsatisfied += "$d is $ds and [$($needed -join ', ')] is not present"
    }
    return , @($unsatisfied)
}

function Invoke-CheckedCalculationValidationCallback {
    param(
        [scriptblock]$Callback,
        $Matter,
        [string]$Document,
        [string[]]$Completed
    )

    try {
        $ErrorActionPreference = 'Stop'

        $response = & $Callback $Matter $Document $Completed

        if ($null -eq $response) {
            throw "Validation callback returned no response."
        }

        if ($response -isnot [pscustomobject]) {
            throw "Validation callback must return one response object."
        }

        $required = @(
            'valid',
            'document',
            'phase',
            'failures',
            'deferred',
            'blocked_calculations',
            'passed_gate_ids'
        )

        $names = @($response.PSObject.Properties.Name)

        foreach ($name in $required) {
            if ($names -cnotcontains $name) {
                throw "Validation response missing property: $name"
            }
        }

        if ($response.valid -isnot [bool]) {
            throw "Validation response validity must be Boolean."
        }

        if ($response.document -isnot [string] -or
            $response.document -cne $Document) {
            throw "Validation response document mismatch."
        }

        if ($response.phase -isnot [string] -or
            $response.phase -cne 'CALC_DEPENDENT') {
            throw "Validation response phase mismatch."
        }

        foreach ($name in @(
            'failures',
            'deferred',
            'blocked_calculations',
            'passed_gate_ids'
        )) {
            if ($response.$name -isnot [array]) {
                throw "Validation response property must be an array: $name"
            }
        }

        foreach ($entry in $response.deferred) {
            if ($null -eq $entry -or
                @($entry.PSObject.Properties.Name) -cnotcontains 'validation_id') {
                throw "Malformed deferred validation entry."
            }

            if ($entry.validation_id -isnot [string] -or
                [string]::IsNullOrWhiteSpace($entry.validation_id)) {
                throw "Invalid deferred validation identifier."
            }
        }

        foreach ($gateId in $response.passed_gate_ids) {
            if ($gateId -isnot [string] -or
                [string]::IsNullOrWhiteSpace($gateId)) {
                throw "Invalid passed gate identifier."
            }
        }

        return $response
    }
    catch {
        return [pscustomobject]@{
            valid = $false
            document = $Document
            phase = 'CALC_DEPENDENT'
            failures = @(
                [pscustomobject]@{
                    validation_id = $null
                    assertion_id = $null
                    category = 'CALLBACK_ERROR'
                    document = $Document
                    phase = 'CALC_DEPENDENT'
                    paths = @()
                    message = $_.Exception.Message
                }
            )
            deferred = @()
            blocked_calculations = @()
            passed_gate_ids = @()
        }
    }
}

function Invoke-Calculations {
    # ValidationGateResults maps validation_id -> 'passed' | 'failed' | 'deferred', supplied by
    # the caller from the Phase 2 validation runner. This engine never evaluates a validation
    # condition and never restates one.
    param($Loaded, $Matter, [string]$Document, [hashtable]$ValidationGateResults = @{}, [scriptblock]$ValidationCallback = $null)

    $reg   = $Loaded.Registry
    $known = $Loaded.Paths
    $ctx   = [pscustomobject]@{ Matter = $Matter; Known = $known }

    $status       = @{}
    $availability = @{}
    $succeeded = New-Object System.Collections.Generic.List[string]
    $skippedC  = New-Object System.Collections.Generic.List[object]
    $deferredC = New-Object System.Collections.Generic.List[object]
    $blockedC  = New-Object System.Collections.Generic.List[object]
    $stepSkip  = New-Object System.Collections.Generic.List[object]
    $missing   = New-Object System.Collections.Generic.List[object]
    $conflicts = New-Object System.Collections.Generic.List[object]
    $trace     = New-Object System.Collections.Generic.List[object]
    $written   = New-Object System.Collections.Generic.List[string]
    $gateFails = New-Object System.Collections.Generic.List[object]
    $liveValidation = New-Object System.Collections.Generic.List[object]

    if ($null -ne $ValidationCallback) {
        if ($ValidationGateResults.Count -ne 0) {
            throw "Live validation cannot use predefined gate results."
        }
        $ValidationGateResults = @{}
    }

    try {
        $closure = Get-CalculationClosure $Loaded $Document

        $gateFor = @{}
        foreach ($g in $reg.validation_gates.gates) {
            foreach ($c in (AsList $g.blocks_calculations)) {
                if (-not $gateFor.ContainsKey($c)) { $gateFor[$c] = @() }
                $gateFor[$c] += $g
            }
        }

        foreach ($id in $closure) {

            if ($null -ne $ValidationCallback) {

                $validation = Invoke-CheckedCalculationValidationCallback `
                    -Callback $ValidationCallback `
                    -Matter $Matter `
                    -Document $Document `
                    -Completed @($succeeded.ToArray())

                if ($null -eq $validation -or
                    $validation.valid -isnot [bool] -or
                    $validation.valid -ne $true -or
                    $validation.document -cne $Document -or
                    $validation.phase -cne 'CALC_DEPENDENT' -or
                    @($validation.failures).Count -ne 0) {

                    $liveValidation.Add($validation)

                    $blockedC.Add([pscustomobject]@{
                        calculation_id = $id
                        step_id = $null
                        reason = 'live_validation_failed'
                        detail = 'Calculation-dependent validation failed.'
                    })

                    break
                }

                $liveValidation.Add($validation)

                foreach ($g in $reg.validation_gates.gates) {

                    $pending = @(
                        $g.eligible_after | Where-Object {
                            -not $succeeded.Contains($_)
                        }
                    )

                    $deferred = @(
                        $validation.deferred | Where-Object {
                            $_.validation_id -eq $g.validation_id
                        }
                    )

                    if ($pending.Count -eq 0 -and
                        $deferred.Count -eq 0 -and
                        @($validation.passed_gate_ids) -contains $g.validation_id) {

                        $ValidationGateResults[$g.validation_id] = 'passed'

                    } else {

                        $ValidationGateResults[$g.validation_id] = 'deferred'
                    }
                }
            }
            $rule = $reg.rules | Where-Object { $_.id -eq $id }

            $gateStop = $false
            if ($gateFor.ContainsKey($id)) {
                foreach ($g in $gateFor[$id]) {
                    $state = 'deferred'
                    if ($ValidationGateResults.ContainsKey($g.validation_id)) { $state = $ValidationGateResults[$g.validation_id] }
                    if ($state -ne 'passed') {
                        $gateFails.Add([pscustomobject]@{ calculation_id=$id; validation_id=$g.validation_id; state=$state })
                        if ($state -eq 'deferred') {
                            $status[$id] = 'DEFERRED'
                            $deferredC.Add([pscustomobject]@{ calculation_id=$id; reason='validation_gate'; detail="$($g.validation_id) has not been evaluated" })
                        } else {
                            $status[$id] = 'BLOCKED'
                            $blockedC.Add([pscustomobject]@{ calculation_id=$id; step_id=$null; reason='validation_gate'; detail="$($g.validation_id) is $state, not passed" })
                        }
                        $gateStop = $true
                    }
                }
            }
            if ($gateStop) {
                if ($null -ne $ValidationCallback) { break }
                continue
            }

            $unsat = Test-DependenciesSatisfied $Loaded $Matter $rule $status $availability
            if ($unsat.Count -gt 0) {
                $status[$id] = 'BLOCKED'
                $blockedC.Add([pscustomobject]@{ calculation_id=$id; step_id=$null; reason='dependency_unsatisfied'; detail=($unsat -join '; ') })
                if ($null -ne $ValidationCallback) { break }
                continue
            }

            $r = Invoke-CalculationRule $ctx $rule $known $stepSkip $missing $conflicts $trace $written $availability

            if ($r.blocked) {
                $status[$id] = 'BLOCKED'
                $blockedC.Add([pscustomobject]@{ calculation_id=$id; step_id=$null; reason='missing_input'
                                                 detail="$($r.blockedSteps) step(s) lacked a required input"
                                                 missing_input_behaviour=$rule.missing_input_behaviour })
            } elseif ($r.wrote -eq 0 -and $r.preserved -eq 0 -and $r.gateClosed -gt 0) {
                $status[$id] = 'SKIPPED_NOT_REQUIRED'
                $skippedC.Add([pscustomobject]@{ calculation_id=$id; reason='inactive_branch'
                                                 detail='every step gate is closed on this branch; the value is supplied as authoritative input or the line is not produced' })
            } else {
                $status[$id] = 'SUCCEEDED'
                $succeeded.Add($id)
            }

            if ($null -ne $ValidationCallback -and
                ($blockedC.Count -gt 0 -or
                 $conflicts.Count -gt 0 -or
                 $gateFails.Count -gt 0)) {
                break
            }
        }

        if ($null -ne $ValidationCallback -and
            $blockedC.Count -eq 0 -and
            $conflicts.Count -eq 0 -and
            $gateFails.Count -eq 0) {

            $finalValidation = Invoke-CheckedCalculationValidationCallback `
                -Callback $ValidationCallback `
                -Matter $Matter `
                -Document $Document `
                -Completed @($succeeded.ToArray())

            $liveValidation.Add($finalValidation)

            $requiredFinalGates = @(
                $reg.validation_gates.gates |
                    Where-Object {
                        $gate = $_
                        @(
                            $closure | Where-Object {
                                $gate.eligible_after -contains $_
                            }
                        ).Count -gt 0
                    } |
                    ForEach-Object { $_.validation_id }
            )

            $missingFinalGates = @()

            if ($null -ne $finalValidation) {

                $missingFinalGates = @(
                    $requiredFinalGates |
                        Where-Object {
                            @($finalValidation.passed_gate_ids) -cnotcontains $_
                        }
                )

                foreach ($gateId in $missingFinalGates) {

                    $gateFails.Add([pscustomobject]@{
                        calculation_id = $null
                        validation_id = $gateId
                        state = 'unconfirmed_final'
                    })
                }
            }

            if ($null -eq $finalValidation -or
                $missingFinalGates.Count -gt 0 -or
                $finalValidation.valid -isnot [bool] -or
                $finalValidation.valid -ne $true -or
                $finalValidation.document -cne $Document -or
                $finalValidation.phase -cne 'CALC_DEPENDENT' -or
                @($finalValidation.failures).Count -ne 0 -or
                @($finalValidation.deferred).Count -ne 0) {

                $blockedC.Add([pscustomobject]@{
                    calculation_id = $null
                    step_id = $null
                    reason = 'final_live_validation_failed'
                    detail = 'Final calculation-dependent validation failed or remains unresolved.'
                })
            }
        }
    }
    catch [CalcRegistryError] {
        return [pscustomobject]@{
            ok=$false; document=$Document; status=@{}; data_availability=@{}
            succeeded=@(); outputs_written=@(); skipped=@(); step_skipped=@(); deferred=@(); blocked=@()
            missing_prerequisites=@(); conflicts=@(); validation_gate_failures=@(); trace=@()
            error="Registry error: $($_.Exception.Message)" }
    }

    return [pscustomobject]@{
        ok = (($blockedC.Count -eq 0) -and ($conflicts.Count -eq 0) -and ($gateFails.Count -eq 0))
        document = $Document
        status = $status
        data_availability = $availability
        succeeded = @($succeeded.ToArray())
        outputs_written = @($written.ToArray())
        skipped = @($skippedC.ToArray())
        step_skipped = @($stepSkip.ToArray())
        deferred = @($deferredC.ToArray())
        blocked = @($blockedC.ToArray())
        missing_prerequisites = @($missing.ToArray())
        conflicts = @($conflicts.ToArray())
        validation_gate_failures = @($gateFails.ToArray())
        live_validation = @($liveValidation.ToArray())
        trace = @($trace.ToArray())
        error = $null
    }
}

# Execute one rule's steps. Generic: it never inspects the rule's identity.
function Invoke-CalculationRule($ctx, $rule, $known, $stepSkip, $missing, $conflicts, $trace, $written, $availability) {
    $Matter = $ctx.Matter
    $blockedSteps = 0; $wrote = 0; $preserved = 0; $gateClosed = 0

    foreach ($step in (AsList $rule.steps)) {

        if ($step.algorithm -eq 'no_derivation') { $wrote = $wrote; continue }

        $gateOpen = $true
        if ((Has $step 'when') -and $null -ne $step.when) {
            $w = Get-CanonicalValue $Matter $step.when.path $known
            if (-not $w.found) { $gateOpen = $false }
            elseif ($step.when.equals -is [bool] -or $w.value -is [bool]) { $gateOpen = ([bool]$w.value -eq [bool]$step.when.equals) }
            else { $gateOpen = ([string]$w.value -ceq [string]$step.when.equals) }
        }

        $results = $null
        if ($gateOpen) {
            $results = Invoke-Algorithm $ctx $step.algorithm $step.params
        } elseif ((Has $step 'else_value') -and $null -ne $step.else_value) {
            $results = @{ value = [decimal]$step.else_value }
        } else {
            $gateClosed++
            $stepSkip.Add([pscustomobject]@{ calculation_id=$rule.id; step_id=$step.id; reason='gate_closed' })
            continue
        }

        # provenance: a consumed path that resolves is authoritative input unless a calculation
        # already produced it. Needed for VAL-S18 traceability.
        foreach ($ip in (Get-StepInputPaths $step)) {
            if ($availability.ContainsKey($ip)) { continue }
            if ((Get-CanonicalValue $Matter $ip $known).found) { $availability[$ip] = 'AUTHORITATIVE_INPUT_PRESENT' }
        }

        if ($null -eq $results) {
            $blockedSteps++
            $missing.Add([pscustomobject]@{ calculation_id=$rule.id; step_id=$step.id
                                            detail="a required input of $($step.id) is unanswered"
                                            candidate_inputs=@(Get-StepInputPaths $step)
                                            missing_input_behaviour=$rule.missing_input_behaviour })
            continue
        }

        foreach ($o in $step.outputs.PSObject.Properties) {
            $key = $o.Name; $path = $o.Value
            if (-not $results.ContainsKey($key)) { throw [CalcRegistryError]::new("$($step.id): algorithm '$($step.algorithm)' produced no result '$key'") }
            $value = Apply-Rounding $results[$key] $step.rounding

            # NO SILENT OVERWRITE
            $existing = Get-CanonicalValue $Matter $path $known
            if ($existing.found -and $step.overwrite_policy -eq 'preserve_entered') {
                $same = $false
                if ($existing.value -is [bool] -or $value -is [bool]) { $same = ([bool]$existing.value -eq [bool]$value) }
                elseif ($existing.value -is [string] -or $value -is [string]) { $same = ([string]$existing.value -ceq [string]$value) }
                else { $same = ((ToDecimal $existing.value) -eq (ToDecimal $value)) }
                $preserved++
                # a value an earlier calculation produced stays DERIVED_BY_CALCULATION; only a
                # value that was already there before any calculation ran is authoritative input
                if (-not $availability.ContainsKey($path)) { $availability[$path] = 'AUTHORITATIVE_INPUT_PRESENT' }
                $trace.Add([pscustomobject]@{
                    calculation_id=$rule.id; step_id=$step.id; algorithm=$step.algorithm
                    output_path=$path; inputs=@(Get-StepInputPaths $step)
                    preserved_entered=$true; agrees=$same; value=$existing.value; computed=$value })
                if (-not $same) {
                    $conflicts.Add([pscustomobject]@{ calculation_id=$rule.id; step_id=$step.id; path=$path
                                                      entered=$existing.value; computed=$value
                                                      detail='an entered value differs from the derived value; the entered value stands and the conflict is reported rather than resolved by overwriting' })
                }
                continue
            }

            Set-CanonicalValue $Matter $path $value $known
            $written.Add($path)
            $availability[$path] = 'DERIVED_BY_CALCULATION'
            $wrote++
            $trace.Add([pscustomobject]@{
                calculation_id=$rule.id; step_id=$step.id; algorithm=$step.algorithm
                output_path=$path; inputs=@(Get-StepInputPaths $step)
                preserved_entered=$false; agrees=$true; value=$value; computed=$value })
        }
    }
    return [pscustomobject]@{ blocked=($blockedSteps -gt 0); blockedSteps=$blockedSteps
                              wrote=$wrote; preserved=$preserved; gateClosed=$gateClosed }
}





