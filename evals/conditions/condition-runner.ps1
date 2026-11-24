# Phase 4 LOCAL REFERENCE CONDITION EVALUATOR.
#
# A reference test harness for demonstrating condition-model.json semantics on this machine.
# PowerShell is NOT the chosen production implementation language.
#
# Contract:
#   - generic typed-tree evaluation; no switch on any individual condition ID
#   - closed operator catalogue, read from the registry
#   - canonical path resolution only; legacy field names are not executable
#   - strict schema typing: no PowerShell coercion of "true"/true or "10"/10
#   - explicit ANSWERED semantics: zero and false are ANSWERED
#   - non-ANSWERED operators fail closed on absent/null/empty operands
#   - AND evaluates every child so an unresolved operand cannot be hidden by short-circuiting
#   - repeat-item variants require an explicit item index
#   - UNKNOWN is CONDITION_UNRESOLVED / ERROR, never FALSE

Set-StrictMode -Version 2.0

class ConditionError : System.Exception {
    ConditionError([string]$m) : base($m) {}
}

function Has($o, [string]$n) {
    if ($null -eq $o) { return $false }
    return (@($o.PSObject.Properties | ForEach-Object { $_.Name }) -contains $n)
}
function Opt($o, [string]$n) {
    if (-not (Has $o $n)) { return @() }
    return @($o.$n | Where-Object { $null -ne $_ })
}
function AsList($v) {
    if ($null -eq $v) { return @() }
    return @($v)
}

function Get-JsonKind($v) {
    if ($null -eq $v) { return 'null' }
    if ($v -is [bool]) { return 'boolean' }
    if ($v -is [string]) { return 'string' }
    if ($v -is [byte] -or $v -is [sbyte] -or
        $v -is [int16] -or $v -is [uint16] -or
        $v -is [int32] -or $v -is [uint32] -or
        $v -is [int64] -or $v -is [uint64] -or
        $v -is [single] -or $v -is [double] -or $v -is [decimal]) { return 'number' }
    if ($v -is [System.Array]) { return 'array' }
    if ($v -is [System.Collections.IList]) { return 'array' }
    return 'object'
}

function Test-ValueType($v, [string]$want) {
    $got = Get-JsonKind $v
    switch ($want) {
        'number'  { return ($got -eq 'number') }
        'integer' {
            if ($got -ne 'number') { return $false }
            try { return ([decimal]$v -eq [decimal]([math]::Truncate([double]$v))) } catch { return $false }
        }
        'string'  { return ($got -eq 'string') }
        'boolean' { return ($got -eq 'boolean') }
        'array'   { return ($got -eq 'array') }
        'object'  { return ($got -eq 'object') }
        default   { return $false }
    }
}

# ---------------------------------------------------------------- schema metadata ----

function Import-ConditionModel {
    param(
        [string]$ModelPath,
        [string]$SchemaPath,
        [string]$CalculationRegistryPath
    )

    $enc = New-Object System.Text.UTF8Encoding($false)
    $mod = [System.IO.File]::ReadAllText($ModelPath, $enc)  | ConvertFrom-Json
    $sch = [System.IO.File]::ReadAllText($SchemaPath, $enc) | ConvertFrom-Json
    $cal = $null
    if ($CalculationRegistryPath -and (Test-Path $CalculationRegistryPath)) {
        $cal = [System.IO.File]::ReadAllText($CalculationRegistryPath, $enc) | ConvertFrom-Json
    }

    $paths = New-Object System.Collections.Generic.HashSet[string]
    $types = @{}
    $itemTypes = @{}
    $enums = @{}
    $roles = @{}

    $deref = {
        param($n)
        if ($null -eq $n) { return $null }
        if (Has $n '$ref') {
            $key = $n.'$ref' -replace '^#/\$defs/', ''
            if (-not (Has $sch.'$defs' $key)) {
                throw [ConditionError]::new("schema references unknown definition '$key'")
            }
            return $sch.'$defs'.$key
        }
        return $n
    }

    $expand = $null
    $expand = {
        param($n, [string]$p, $inheritedRole)
        $raw = $n
        $n = & $deref $n
        if ($null -eq $n) { return }

        $role = $inheritedRole
        if (Has $raw 'x-role') { $role = $raw.'x-role' }
        elseif (Has $n 'x-role') { $role = $n.'x-role' }

        if ($p) {
            [void]$paths.Add($p)
            if (Has $n 'type') { $types[$p] = [string]$n.type }
            if (Has $n 'enum') { $enums[$p] = @($n.enum) }
            if ($role) { $roles[$p] = [string]$role }
        }

        if ((Has $n 'type') -and $n.type -eq 'array') {
            $it = & $deref $n.items
            if ($null -ne $it) {
                if (Has $it 'type') { $itemTypes[$p] = [string]$it.type }
                if (Has $it 'enum') {
                    $enums[$p] = @($it.enum)
                    if (-not $itemTypes.ContainsKey($p) -and @($it.enum).Count -gt 0) {
                        $itemTypes[$p] = Get-JsonKind $it.enum[0]
                    }
                }
                if (Has $it 'properties') {
                    foreach ($q in $it.properties.PSObject.Properties) {
                        & $expand $q.Value ($p + '[].' + $q.Name) $role
                    }
                }
            }
            return
        }

        if (Has $n 'properties') {
            foreach ($q in $n.properties.PSObject.Properties) {
                $child = if ($p) { "$p.$($q.Name)" } else { $q.Name }
                & $expand $q.Value $child $role
            }
        }
    }

    foreach ($q in $sch.properties.PSObject.Properties) {
        & $expand $q.Value $q.Name $null
    }

    # calculation output producer map
    $producers = @{}
    if ($cal) {
        foreach ($r in $cal.rules) {
            foreach ($out in @($r.outputs)) {
                if (-not $producers.ContainsKey($out)) { $producers[$out] = @() }
                $producers[$out] = @($producers[$out]) + @($r.id)
            }
        }
    }

    $ops = @($mod.operators.PSObject.Properties.Name)
    $validDocs = @('F010','F011','F050','F055','F060')

    # ---- typed tree validation; every node is checked before runtime
    $checkLiteral = {
        param([string]$path, $value, [string]$who, [switch]$ArrayItem)

        $want = $null
        if ($ArrayItem) {
            if ($itemTypes.ContainsKey($path)) { $want = $itemTypes[$path] }
            elseif ($enums.ContainsKey($path) -and @($enums[$path]).Count -gt 0) {
                $want = Get-JsonKind $enums[$path][0]
            }
        } elseif ($types.ContainsKey($path)) {
            $want = $types[$path]
        }

        if ($want -and -not (Test-ValueType $value $want)) {
            throw [ConditionError]::new("$who : path '$path' expects $want but the literal is $(Get-JsonKind $value)")
        }

        if ($enums.ContainsKey($path)) {
            $ok = $false
            foreach ($e in @($enums[$path])) {
                if ((Get-JsonKind $e) -ne (Get-JsonKind $value)) { continue }
                if ($e -is [string]) {
                    if ([string]$e -ceq [string]$value) { $ok = $true; break }
                } elseif ($e -eq $value) {
                    $ok = $true; break
                }
            }
            if (-not $ok) {
                throw [ConditionError]::new("$who : '$value' is not a valid canonical value for '$path'; permitted: $(@($enums[$path]) -join ', ')")
            }
        }
    }

    $checkTree = $null
    $checkTree = {
        param($t, [string]$who)

        if ($null -eq $t) { throw [ConditionError]::new("$who : null condition tree") }
        if (-not (Has $t 'op')) { throw [ConditionError]::new("$who : condition node has no 'op'") }
        if ($ops -notcontains $t.op) { throw [ConditionError]::new("$who : unknown operator '$($t.op)'") }

        if ($t.op -eq 'and' -or $t.op -eq 'or') {
            if (-not (Has $t 'conditions') -or @(AsList $t.conditions).Count -lt 2) {
                throw [ConditionError]::new("$who : '$($t.op)' needs at least two conditions")
            }
            foreach ($s in @($t.conditions)) { & $checkTree $s $who }
            return
        }

        if (-not (Has $t 'path')) { throw [ConditionError]::new("$who : operator '$($t.op)' has no path") }
        if (-not $paths.Contains([string]$t.path)) {
            throw [ConditionError]::new("$who : path '$($t.path)' is not addressable in matter.schema.json")
        }

        if ($t.op -eq 'answered') {
            if ($types.ContainsKey($t.path) -and $types[$t.path] -eq 'array') {
                throw [ConditionError]::new("$who : ANSWERED on a collection path is not defined by any accepted Phase-4 condition")
            }
            return
        }

        if (-not (Has $t 'value')) {
            throw [ConditionError]::new("$who : operator '$($t.op)' has no typed literal 'value'")
        }

        if ($t.op -eq 'contains') {
            if (-not $types.ContainsKey($t.path) -or $types[$t.path] -ne 'array') {
                throw [ConditionError]::new("$who : contains requires an array path; '$($t.path)' is not an array")
            }
            & $checkLiteral $t.path $t.value $who -ArrayItem
            return
        }

        & $checkLiteral $t.path $t.value $who
    }

    $seenIds = New-Object System.Collections.Generic.HashSet[string]
    foreach ($c in $mod.conditions) {
        foreach ($k in @('condition_id','document','document_spec_block_id','kind','evaluation_scope',
                         'purpose','expression','paths_consumed','source_refs')) {
            if (-not (Has $c $k)) {
                throw [ConditionError]::new("condition '$($c.condition_id)' lacks required key '$k'")
            }
        }
        if (-not $seenIds.Add([string]$c.condition_id)) {
            throw [ConditionError]::new("duplicate condition ID '$($c.condition_id)'")
        }
        if ($validDocs -notcontains $c.document) {
            throw [ConditionError]::new("$($c.condition_id) names unknown document '$($c.document)'")
        }
        if (@('global','repeat_item') -notcontains $c.evaluation_scope) {
            throw [ConditionError]::new("$($c.condition_id) has unknown evaluation_scope '$($c.evaluation_scope)'")
        }

        & $checkTree $c.expression $c.condition_id

        $treePaths = New-Object System.Collections.Generic.HashSet[string]
        $scan = $null
        $scan = {
            param($t)
            if ($t.op -eq 'and' -or $t.op -eq 'or') { foreach ($s in @($t.conditions)) { & $scan $s }; return }
            if (Has $t 'path') { [void]$treePaths.Add([string]$t.path) }
        }
        & $scan $c.expression

        if ($c.evaluation_scope -eq 'global') {
            foreach ($p in $treePaths) {
                if ($p.Contains('[]')) {
                    throw [ConditionError]::new("$($c.condition_id) is global but consumes repeat-item path '$p'")
                }
            }
        } else {
            if (-not (Has $c 'repeat_collection')) {
                throw [ConditionError]::new("$($c.condition_id) is repeat_item but has no repeat_collection")
            }
            if (-not $paths.Contains([string]$c.repeat_collection) -or
                -not $types.ContainsKey([string]$c.repeat_collection) -or
                $types[[string]$c.repeat_collection] -ne 'array') {
                throw [ConditionError]::new("$($c.condition_id) repeat_collection '$($c.repeat_collection)' is not an addressable array")
            }
            foreach ($p in $treePaths) {
                $prefix = [string]$c.repeat_collection + '[].'
                if (-not $p.StartsWith($prefix, [System.StringComparison]::Ordinal)) {
                    throw [ConditionError]::new("$($c.condition_id) repeat-item path '$p' is outside '$($c.repeat_collection)'")
                }
            }
        }

        foreach ($d in (Opt $c 'derived_dependencies')) {
            if (-not $cal -or -not ($cal.rules | Where-Object { $_.id -eq $d })) {
                throw [ConditionError]::new("$($c.condition_id) references unknown calculation '$d'")
            }
        }
    }

    foreach ($ch in $mod.branch_chains) {
        foreach ($k in @('chain_id','document','document_spec_block_id','evaluation_scope','has_else','branches','paths_consumed','source_refs')) {
            if (-not (Has $ch $k)) { throw [ConditionError]::new("branch chain '$($ch.chain_id)' lacks required key '$k'") }
        }
        if (-not $seenIds.Add([string]$ch.chain_id)) {
            throw [ConditionError]::new("duplicate condition/chain ID '$($ch.chain_id)'")
        }
        if ($ch.evaluation_scope -ne 'global') {
            throw [ConditionError]::new("$($ch.chain_id) must be global in the accepted Phase-4 model")
        }

        $brs = @(AsList $ch.branches)
        if ($brs.Count -lt 1) { throw [ConditionError]::new("$($ch.chain_id) has no branches") }

        $bids = New-Object System.Collections.Generic.HashSet[string]
        $elseCount = 0
        for ($i = 0; $i -lt $brs.Count; $i++) {
            $b = $brs[$i]
            if (-not (Has $b 'branch_id')) { throw [ConditionError]::new("$($ch.chain_id) has a branch with no branch_id") }
            if (-not $bids.Add([string]$b.branch_id)) {
                throw [ConditionError]::new("$($ch.chain_id) has duplicate branch ID '$($b.branch_id)'")
            }
            $isElse = ((Has $b 'is_else') -and [bool]$b.is_else)
            if ($isElse) {
                $elseCount++
                if ($i -ne ($brs.Count - 1)) {
                    throw [ConditionError]::new("$($ch.chain_id) has an ELSE branch that is not last")
                }
                if ((Has $b 'when') -and $null -ne $b.when) {
                    throw [ConditionError]::new("$($ch.chain_id) ELSE branch '$($b.branch_id)' carries a condition")
                }
            } else {
                if (-not (Has $b 'when') -or $null -eq $b.when) {
                    throw [ConditionError]::new("$($ch.chain_id) branch '$($b.branch_id)' has no condition and is not marked as ELSE")
                }
                & $checkTree $b.when $b.branch_id
            }
        }
        if ($elseCount -gt 1) { throw [ConditionError]::new("$($ch.chain_id) has $elseCount ELSE branches") }
        if ([bool]$ch.has_else -and $elseCount -ne 1) {
            throw [ConditionError]::new("$($ch.chain_id) declares has_else but carries $elseCount ELSE branches")
        }
        if (-not [bool]$ch.has_else -and $elseCount -ne 0) {
            throw [ConditionError]::new("$($ch.chain_id) declares has_else false but carries an ELSE branch")
        }
    }

    return [pscustomobject]@{
        Model = $mod
        Schema = $sch
        Calculations = $cal
        Paths = $paths
        Types = $types
        ItemTypes = $itemTypes
        Enums = $enums
        Roles = $roles
        Producers = $producers
        Operators = $ops
    }
}

# ---------------------------------------------------------------- resolution ----

function Resolve-PlainPath {
    param($Node, [string]$Path)
    if (-not $Path) { return @{ present=$true; value=$Node } }
    foreach ($seg in $Path.Split('.')) {
        if ($null -eq $Node) { return @{ present=$false; value=$null } }
        $names = @($Node.PSObject.Properties | ForEach-Object { $_.Name })
        if ($names -notcontains $seg) { return @{ present=$false; value=$null } }
        $Node = $Node.$seg
    }
    if ($null -eq $Node) { return @{ present=$false; value=$null } }
    if ($Node -is [string] -and $Node.Length -eq 0) { return @{ present=$false; value=$null } }
    return @{ present=$true; value=$Node }
}

function Resolve-ConditionPath {
    param($Matter, [string]$Path, $Loaded, $RepeatContext)

    if (-not $Loaded.Paths.Contains($Path)) {
        throw [ConditionError]::new("path '$Path' is not addressable in matter.schema.json")
    }

    if ($Path.Contains('[].')) {
        if ($null -eq $RepeatContext) {
            throw [ConditionError]::new("CONDITION_UNRESOLVED: repeat-item path '$Path' requires an explicit item context")
        }
        $i = $Path.IndexOf('[].')
        $collection = $Path.Substring(0, $i)
        $leaf = $Path.Substring($i + 3)
        if ($RepeatContext.collection_path -cne $collection) {
            throw [ConditionError]::new("repeat context '$($RepeatContext.collection_path)' cannot resolve '$Path'")
        }
        $arr = Resolve-PlainPath $Matter $collection
        if (-not $arr.present) {
            throw [ConditionError]::new("CONDITION_UNRESOLVED: repeat collection '$collection' is unavailable")
        }
        if ((Get-JsonKind $arr.value) -ne 'array') {
            throw [ConditionError]::new("path '$collection' holds $(Get-JsonKind $arr.value), expected array")
        }
        $idx = [int]$RepeatContext.index
        $items = @($arr.value)
        if ($idx -lt 0 -or $idx -ge $items.Count) {
            throw [ConditionError]::new("CONDITION_UNRESOLVED: repeat index $idx is outside '$collection' (count $($items.Count))")
        }
        return Resolve-PlainPath $items[$idx] $leaf
    }

    return Resolve-PlainPath $Matter $Path
}

function Assert-ResolvedType {
    param($Loaded, [string]$Path, $Value)

    if (-not $Loaded.Types.ContainsKey($Path)) { return }

    $want = [string]$Loaded.Types[$Path]
    if (-not (Test-ValueType $Value $want)) {
        throw [ConditionError]::new("path '$Path' holds $(Get-JsonKind $Value), expected $want")
    }

    if ($want -eq 'array') {
        $itemWant = $null
        if ($Loaded.ItemTypes.ContainsKey($Path)) { $itemWant = [string]$Loaded.ItemTypes[$Path] }
        foreach ($item in @($Value)) {
            if ($itemWant -and -not (Test-ValueType $item $itemWant)) {
                throw [ConditionError]::new("path '$Path' contains $(Get-JsonKind $item), expected array items of type $itemWant")
            }
            if ($Loaded.Enums.ContainsKey($Path)) {
                $ok = $false
                foreach ($e in @($Loaded.Enums[$Path])) {
                    if ((Get-JsonKind $e) -ne (Get-JsonKind $item)) { continue }
                    if ($e -is [string]) {
                        if ([string]$e -ceq [string]$item) { $ok=$true; break }
                    } elseif ($e -eq $item) { $ok=$true; break }
                }
                if (-not $ok) {
                    throw [ConditionError]::new("path '$Path' contains non-canonical value '$item'")
                }
            }
        }
    } elseif ($Loaded.Enums.ContainsKey($Path)) {
        $ok = $false
        foreach ($e in @($Loaded.Enums[$Path])) {
            if ((Get-JsonKind $e) -ne (Get-JsonKind $Value)) { continue }
            if ($e -is [string]) {
                if ([string]$e -ceq [string]$Value) { $ok=$true; break }
            } elseif ($e -eq $Value) { $ok=$true; break }
        }
        if (-not $ok) {
            throw [ConditionError]::new("path '$Path' holds non-canonical value '$Value'")
        }
    }
}

# ---------------------------------------------------------------- evaluation ----
# Returns Boolean or throws ConditionError. Non-ANSWERED operators do not convert absence to FALSE.

function Test-ConditionTree {
    param($Loaded, $Matter, $Tree, $Trace, $RepeatContext)

    if ($null -eq $Tree) { throw [ConditionError]::new('null condition tree') }
    if (-not (Has $Tree 'op')) { throw [ConditionError]::new('condition node has no op') }
    if ($Loaded.Operators -notcontains $Tree.op) {
        throw [ConditionError]::new("unknown operator '$($Tree.op)'")
    }

    switch ($Tree.op) {
        'and' {
            if (@(AsList $Tree.conditions).Count -lt 2) {
                throw [ConditionError]::new("'and' needs at least two conditions")
            }
            $all = $true
            # Deliberately evaluate every child. This keeps unresolved data fail-closed.
            foreach ($s in @($Tree.conditions)) {
                $v = Test-ConditionTree $Loaded $Matter $s $Trace $RepeatContext
                if (-not $v) { $all = $false }
            }
            return $all
        }

        'or' {
            if (@(AsList $Tree.conditions).Count -lt 2) {
                throw [ConditionError]::new("'or' needs at least two conditions")
            }
            $any = $false
            # Deliberately evaluate every child. TRUE must not hide an unresolved sibling.
            foreach ($s in @($Tree.conditions)) {
                $v = Test-ConditionTree $Loaded $Matter $s $Trace $RepeatContext
                if ($v) { $any = $true }
            }
            return $any
        }

        'answered' {
            $r = Resolve-ConditionPath $Matter $Tree.path $Loaded $RepeatContext
            if (-not $r.present) {
                $Trace.Add("answered $($Tree.path) -> false (unanswered)")
                return $false
            }
            Assert-ResolvedType $Loaded $Tree.path $r.value

            if ($Loaded.Types.ContainsKey($Tree.path) -and $Loaded.Types[$Tree.path] -eq 'array') {
                throw [ConditionError]::new("ANSWERED on a collection path is not defined by the accepted Phase-4 model")
            }
            $Trace.Add("answered $($Tree.path) -> true")
            return $true
        }

        'equals' {
            $r = Resolve-ConditionPath $Matter $Tree.path $Loaded $RepeatContext
            if (-not $r.present) {
                throw [ConditionError]::new("CONDITION_UNRESOLVED: equals on '$($Tree.path)' has no answered operand")
            }
            Assert-ResolvedType $Loaded $Tree.path $r.value
            $Trace.Add("equals $($Tree.path) -> $($r.value) vs $($Tree.value)")

            $want = if ($Loaded.Types.ContainsKey($Tree.path)) { $Loaded.Types[$Tree.path] } else { $null }
            if ($want -eq 'boolean') { return ([bool]$r.value -eq [bool]$Tree.value) }
            if ($want -eq 'number' -or $want -eq 'integer') { return ([decimal]$r.value -eq [decimal]$Tree.value) }
            return ([string]$r.value -ceq [string]$Tree.value)
        }

        'not_equals' {
            $r = Resolve-ConditionPath $Matter $Tree.path $Loaded $RepeatContext
            if (-not $r.present) {
                throw [ConditionError]::new("CONDITION_UNRESOLVED: not_equals on '$($Tree.path)' has no answered operand")
            }
            Assert-ResolvedType $Loaded $Tree.path $r.value
            $Trace.Add("not_equals $($Tree.path) -> $($r.value) vs $($Tree.value)")

            $want = if ($Loaded.Types.ContainsKey($Tree.path)) { $Loaded.Types[$Tree.path] } else { $null }
            if ($want -eq 'boolean') { return ([bool]$r.value -ne [bool]$Tree.value) }
            if ($want -eq 'number' -or $want -eq 'integer') { return ([decimal]$r.value -ne [decimal]$Tree.value) }
            return ([string]$r.value -cne [string]$Tree.value)
        }

        'contains' {
            $r = Resolve-ConditionPath $Matter $Tree.path $Loaded $RepeatContext
            if (-not $r.present) {
                throw [ConditionError]::new("CONDITION_UNRESOLVED: contains on '$($Tree.path)' has no answered operand")
            }
            Assert-ResolvedType $Loaded $Tree.path $r.value
            $Trace.Add("contains $($Tree.path) ? $($Tree.value)")

            foreach ($item in @($r.value)) {
                if ($item -is [string] -and $Tree.value -is [string]) {
                    if ([string]$item -ceq [string]$Tree.value) { return $true }
                } elseif ($item -eq $Tree.value) {
                    return $true
                }
            }
            return $false
        }

        'greater_than' {
            $r = Resolve-ConditionPath $Matter $Tree.path $Loaded $RepeatContext
            if (-not $r.present) {
                throw [ConditionError]::new("CONDITION_UNRESOLVED: greater_than on '$($Tree.path)' has no answered operand")
            }
            Assert-ResolvedType $Loaded $Tree.path $r.value
            $want = if ($Loaded.Types.ContainsKey($Tree.path)) { $Loaded.Types[$Tree.path] } else { $null }
            if ($want -ne 'number' -and $want -ne 'integer') {
                throw [ConditionError]::new("greater_than requires a numeric path; '$($Tree.path)' is $want")
            }
            $Trace.Add("greater_than $($Tree.path) -> $($r.value) vs $($Tree.value)")
            return ([decimal]$r.value -gt [decimal]$Tree.value)
        }

        'less_than' {
            $r = Resolve-ConditionPath $Matter $Tree.path $Loaded $RepeatContext
            if (-not $r.present) {
                throw [ConditionError]::new("CONDITION_UNRESOLVED: less_than on '$($Tree.path)' has no answered operand")
            }
            Assert-ResolvedType $Loaded $Tree.path $r.value
            $want = if ($Loaded.Types.ContainsKey($Tree.path)) { $Loaded.Types[$Tree.path] } else { $null }
            if ($want -ne 'number' -and $want -ne 'integer') {
                throw [ConditionError]::new("less_than requires a numeric path; '$($Tree.path)' is $want")
            }
            $Trace.Add("less_than $($Tree.path) -> $($r.value) vs $($Tree.value)")
            return ([decimal]$r.value -lt [decimal]$Tree.value)
        }

        default {
            throw [ConditionError]::new("unknown operator '$($Tree.op)'")
        }
    }
}

# A derived value that should have been produced but is absent is ERROR, not FALSE.
function Test-DerivedAvailable {
    param($Loaded, $Matter, $Item, $RepeatContext)

    $missing = @()
    foreach ($d in (Opt $Item 'derived_dependencies')) {
        if (-not $Loaded.Calculations) { continue }

        $rule = $Loaded.Calculations.rules | Where-Object { $_.id -eq $d } | Select-Object -First 1
        if ($null -eq $rule) { throw [ConditionError]::new("unknown calculation '$d'") }

        $needed = @(@($rule.outputs) | Where-Object { @(AsList $Item.paths_consumed) -contains $_ })
        if ($needed.Count -eq 0) {
            throw [ConditionError]::new("$($Item.condition_id) declares '$d' but consumes none of its outputs")
        }

        foreach ($p in $needed) {
            $r = Resolve-ConditionPath $Matter $p $Loaded $RepeatContext
            if (-not $r.present) { $missing += "$p (from $d)" }
            else { Assert-ResolvedType $Loaded $p $r.value }
        }
    }

    if ($missing.Count -gt 0) {
        throw [ConditionError]::new(
            "CONDITION_UNRESOLVED: required derived value unavailable after its calculation should have run: " +
            ($missing -join ', ')
        )
    }
}

function Invoke-Condition {
    param(
        $Loaded,
        $Matter,
        [string]$ConditionId,
        [Nullable[int]]$RepeatIndex = $null
    )

    $c = $Loaded.Model.conditions | Where-Object { $_.condition_id -eq $ConditionId } | Select-Object -First 1
    if ($null -eq $c) { throw [ConditionError]::new("unknown condition '$ConditionId'") }

    $trace = New-Object System.Collections.Generic.List[string]
    $ctx = $null

    try {
        if ($c.evaluation_scope -eq 'repeat_item') {
            # Windows PowerShell 5.1 unwraps Nullable[int] parameters to either
            # $null or a plain Int32, so .HasValue/.Value are not portable here.
            if ($null -eq $RepeatIndex) {
                throw [ConditionError]::new("CONDITION_UNRESOLVED: $ConditionId requires a repeat item index")
            }
            $ctx = [pscustomobject]@{
                collection_path = [string]$c.repeat_collection
                index = [int]$RepeatIndex
            }
        } elseif ($null -ne $RepeatIndex) {
            # harmless but explicit: global conditions ignore an item index
            $trace.Add("global condition ignores repeat index $RepeatIndex")
        }

        Test-DerivedAvailable $Loaded $Matter $c $ctx
        $v = Test-ConditionTree $Loaded $Matter $c.expression $trace $ctx
        $st = if ($v) { 'TRUE' } else { 'FALSE' }

        return [pscustomobject]@{
            condition_id = $ConditionId
            status = $st
            repeat_index = $(if ($ctx) { $ctx.index } else { $null })
            paths_consumed = @(AsList $c.paths_consumed)
            trace = @($trace.ToArray())
            error = $null
        }
    } catch [ConditionError] {
        return [pscustomobject]@{
            condition_id = $ConditionId
            status = 'ERROR'
            repeat_index = $(if ($ctx) { $ctx.index } else { $null })
            paths_consumed = @(AsList $c.paths_consumed)
            trace = @($trace.ToArray())
            error = $_.Exception.Message
        }
    }
}

function Invoke-BranchChain {
    param($Loaded, $Matter, [string]$ChainId)

    $ch = $Loaded.Model.branch_chains | Where-Object { $_.chain_id -eq $ChainId } | Select-Object -First 1
    if ($null -eq $ch) { throw [ConditionError]::new("unknown chain '$ChainId'") }

    $evaluated = New-Object System.Collections.Generic.List[object]
    $trace = New-Object System.Collections.Generic.List[string]

    try {
        Test-DerivedAvailable $Loaded $Matter $ch $null

        foreach ($b in @(AsList $ch.branches)) {
            if ((Has $b 'is_else') -and [bool]$b.is_else) {
                $evaluated.Add([pscustomobject]@{ branch_id=$b.branch_id; status='ELSE'; selected=$true })
                return [pscustomobject]@{
                    chain_id=$ChainId; status='RESOLVED'; selected_branch=$b.branch_id
                    evaluated_conditions=@($evaluated.ToArray()); trace=@($trace.ToArray()); error=$null
                }
            }

            # Any unresolved or malformed earlier branch aborts; there is no fall-through on error.
            $v = Test-ConditionTree $Loaded $Matter $b.when $trace $null
            $st = if ($v) { 'TRUE' } else { 'FALSE' }
            $evaluated.Add([pscustomobject]@{ branch_id=$b.branch_id; status=$st; selected=$v })

            if ($v) {
                return [pscustomobject]@{
                    chain_id=$ChainId; status='RESOLVED'; selected_branch=$b.branch_id
                    evaluated_conditions=@($evaluated.ToArray()); trace=@($trace.ToArray()); error=$null
                }
            }
        }

        # A no-ELSE chain may cleanly select nothing only when every branch resolved FALSE.
        return [pscustomobject]@{
            chain_id=$ChainId; status='RESOLVED'; selected_branch=$null
            evaluated_conditions=@($evaluated.ToArray()); trace=@($trace.ToArray()); error=$null
        }
    } catch [ConditionError] {
        return [pscustomobject]@{
            chain_id=$ChainId; status='ERROR'; selected_branch=$null
            evaluated_conditions=@($evaluated.ToArray()); trace=@($trace.ToArray()); error=$_.Exception.Message
        }
    }
}
