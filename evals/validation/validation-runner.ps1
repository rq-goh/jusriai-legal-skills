# Phase 2 LOCAL REFERENCE VALIDATION RUNNER.
#
# This is a reference test harness for demonstrating validation.rules.json semantics on this
# machine. It is NOT the chosen production implementation language and no production decision
# follows from it.
#
# It is dot-sourced by run-validation-fixtures.ps1.
#
# Contract:
#   - loads canonical matter fixture JSON and validation.rules.json
#   - resolves canonical serialization paths, including repeat projections (x[].field)
#   - evaluates ONLY the operator set declared in the registry
#   - returns the language-neutral result shape defined in validation-contract.md §6
#   - lists ALL applicable failures for a phase, never one at a time
#   - fails closed on an unknown operator, an unaddressable path, or a malformed rule
#
# It must NOT: execute arbitrary strings, use Invoke-Expression, hard-code any individual
# VAL ID, or hold validation logic outside the registry. Behaviour that varies by rule is
# selected by declared registry fields (enforcement, phase, severity), never by rule identity.

Set-StrictMode -Version 2.0

class RegistryError : System.Exception {
    RegistryError([string]$m) : base($m) {}
}

function Import-ValidationRegistry {
    param([string]$RegistryPath, [string]$SchemaPath)

    $reg = Get-Content $RegistryPath -Raw | ConvertFrom-Json
    $sch = Get-Content $SchemaPath   -Raw | ConvertFrom-Json

    # Addressable path set, derived from the schema, so an unaddressable path can be
    # distinguished from a field that is merely unanswered.
    $paths = New-Object System.Collections.Generic.HashSet[string]
    $deref = {
        param($n)
        if ($null -ne $n -and $n.PSObject.Properties.Name -contains '$ref') {
            return $sch.'$defs'.($n.'$ref' -replace '^#/\$defs/', '')
        }
        return $n
    }
    $expand = $null
    $expand = {
        param($n, $p)
        $n = & $deref $n
        if ($null -eq $n) { return }
        if ($p) { [void]$paths.Add($p) }
        if ($n.type -eq 'array') {
            $it = & $deref $n.items
            if ($it -and $it.PSObject.Properties.Name -contains 'properties') {
                foreach ($q in $it.properties.PSObject.Properties) { & $expand $q.Value ($p + '[].' + $q.Name) }
            }
            return
        }
        if ($n.PSObject.Properties.Name -contains 'properties') {
            foreach ($q in $n.properties.PSObject.Properties) {
                & $expand $q.Value $(if ($p) { "$p.$($q.Name)" } else { $q.Name })
            }
        }
    }
    foreach ($q in $sch.properties.PSObject.Properties) { & $expand $q.Value $q.Name }

    foreach ($ns in $reg.context_namespaces.PSObject.Properties) {
        foreach ($cp in $ns.Value.paths.PSObject.Properties) { [void]$paths.Add($cp.Name) }
    }

    # Fail closed on a malformed registry before any fixture is evaluated.
    $ops  = @($reg.operators.PSObject.Properties.Name)
    $seen = New-Object System.Collections.Generic.HashSet[string]
    $need = @('id','name','scope','applies_to','phase','severity','classification','trigger','assertions',
              'field_dependencies','failure_category','user_message_purpose','source_refs','approved_rule_refs')

    $checkCond = $null
    $checkCond = {
        param($c, $who)
        if ($null -eq $c) { return }
        if ($c.PSObject.Properties.Name -notcontains 'op') { throw [RegistryError]::new("$who : condition has no 'op'") }
        if ($ops -notcontains $c.op) { throw [RegistryError]::new("$who : unknown operator '$($c.op)'") }
        if ($c.op -eq 'and') {
            if (@($c.conditions).Count -lt 2) { throw [RegistryError]::new("$who : 'and' needs at least two conditions") }
            foreach ($s in $c.conditions) { & $checkCond $s $who }
            return
        }
        if ($c.PSObject.Properties.Name -notcontains 'path') { throw [RegistryError]::new("$who : operator '$($c.op)' has no path") }
        foreach ($p in @($c.path, $(if ($c.PSObject.Properties.Name -contains 'other_path') { $c.other_path } else { $null }))) {
            if ($p -and -not $paths.Contains($p)) { throw [RegistryError]::new("$who : path '$p' is not addressable in matter.schema.json") }
        }
        if ($c.PSObject.Properties.Name -contains 'of') {
            foreach ($p in $c.of) { if (-not $paths.Contains($p)) { throw [RegistryError]::new("$who : path '$p' is not addressable in matter.schema.json") } }
        }
    }

    foreach ($rule in $reg.rules) {
        foreach ($k in $need) {
            if ($rule.PSObject.Properties.Name -notcontains $k) { throw [RegistryError]::new("rule '$($rule.id)' lacks required key '$k'") }
        }
        if (-not $seen.Add($rule.id)) { throw [RegistryError]::new("duplicate validation ID '$($rule.id)'") }
        if ($reg.phases.PSObject.Properties.Name -notcontains $rule.phase) { throw [RegistryError]::new("rule '$($rule.id)' has unknown phase '$($rule.phase)'") }
        foreach ($d in $rule.applies_to) {
            if ($reg.document_scopes -notcontains $d) { throw [RegistryError]::new("rule '$($rule.id)' applies to unknown document '$d'") }
        }
        foreach ($g in $rule.trigger.gating_fields) {
            if (-not $paths.Contains($g)) { throw [RegistryError]::new("rule '$($rule.id)' gating field '$g' is not addressable") }
        }
        & $checkCond $rule.trigger.condition $rule.id
        foreach ($a in $rule.assertions) {
            if ($a.PSObject.Properties.Name -notcontains 'id') { throw [RegistryError]::new("rule '$($rule.id)' has an assertion with no id") }
            & $checkCond $a.when      $a.id
            & $checkCond $a.condition $a.id
        }
    }

    return [pscustomobject]@{ Registry = $reg; Paths = $paths }
}

# ---------------------------------------------------------------- resolution ----

function Resolve-CanonicalPath {
    param($Matter, $Context, [string]$Path, $Known)

    if (-not $Known.Contains($Path)) { throw [RegistryError]::new("path '$Path' is not addressable in matter.schema.json") }

    $root = $Matter
    if ($Path -like 'request.*') { $root = $Context }

    # projection over a repeat: prefix[].field
    if ($Path.Contains('[]')) {
        $i = $Path.IndexOf('[].')
        $arrPath = $Path.Substring(0, $i)
        $leaf    = $Path.Substring($i + 3)
        $arr = Resolve-Plain $root $arrPath
        if (-not $arr.found) { return [pscustomobject]@{ kind = 'projection'; found = $false; items = @() } }
        $items = @()
        foreach ($e in @($arr.value)) {
            if ($null -ne $e -and $e.PSObject.Properties.Name -contains $leaf -and $null -ne $e.$leaf) {
                $items += [pscustomobject]@{ present = $true; value = $e.$leaf }
            } else {
                $items += [pscustomobject]@{ present = $false; value = $null }
            }
        }
        return [pscustomobject]@{ kind = 'projection'; found = $true; items = $items }
    }

    $r = Resolve-Plain $root $Path
    return [pscustomobject]@{ kind = 'scalar'; found = $r.found; value = $r.value }
}

function Resolve-Plain($node, [string]$path) {
    foreach ($seg in $path.Split('.')) {
        if ($null -eq $node) { return @{ found = $false; value = $null } }
        # Materialise the name list: under StrictMode, .Properties.Name throws on an object
        # with no properties, which is exactly what an emptied group deserialises to.
        $names = @($node.PSObject.Properties | ForEach-Object { $_.Name })
        if ($names -notcontains $seg) { return @{ found = $false; value = $null } }
        $node = $node.$seg
    }
    if ($null -eq $node) { return @{ found = $false; value = $null } }
    return @{ found = $true; value = $node }
}

# ----------------------------------------------------------------- operators ----
# One function, one operator. No operator may be added here without also being declared
# in the registry's operator table; Import-ValidationRegistry rejects anything else.

function Test-Condition {
    param($Cond, $Matter, $Context, $Known)

    if ($null -eq $Cond) { return $true }

    switch ($Cond.op) {
        'and' {
            foreach ($s in $Cond.conditions) {
                if (-not (Test-Condition $s $Matter $Context $Known)) { return $false }
            }
            return $true
        }
        'exists' {
            $r = Resolve-CanonicalPath $Matter $Context $Cond.path $Known
            if ($r.kind -eq 'projection') { return $r.found }
            return $r.found
        }
        'equals' {
            $a = Resolve-CanonicalPath $Matter $Context $Cond.path $Known
            if (-not $a.found) { return $false }
            if ($Cond.PSObject.Properties.Name -contains 'other_path') {
                $b = Resolve-CanonicalPath $Matter $Context $Cond.other_path $Known
                if (-not $b.found) { return $false }
                return (Compare-Scalar $a.value $b.value) -eq 0
            }
            return (Compare-Scalar $a.value $Cond.value) -eq 0
        }
        'in' {
            $a = Resolve-CanonicalPath $Matter $Context $Cond.path $Known
            if (-not $a.found) { return $false }
            return (@($Cond.values) -contains $a.value)
        }
        'contains' {
            $a = Resolve-CanonicalPath $Matter $Context $Cond.path $Known
            if (-not $a.found) { return $false }
            return (@($a.value) -contains $Cond.value)
        }
        'count_at_least' {
            $a = Resolve-CanonicalPath $Matter $Context $Cond.path $Known
            if (-not $a.found) { return ([int]$Cond.value -le 0) }
            return (@($a.value).Count -ge [int]$Cond.value)
        }
        'all_exist' {
            $a = Resolve-CanonicalPath $Matter $Context $Cond.path $Known
            if ($a.kind -ne 'projection') { throw [RegistryError]::new("all_exist requires a repeat projection, got '$($Cond.path)'") }
            if (-not $a.found) { return $true }
            foreach ($i in $a.items) { if (-not $i.present) { return $false } }
            return $true
        }
        'all_same' {
            $a = Resolve-CanonicalPath $Matter $Context $Cond.path $Known
            if ($a.kind -ne 'projection') { throw [RegistryError]::new("all_same requires a repeat projection, got '$($Cond.path)'") }
            if (-not $a.found) { return $true }
            $vals = @($a.items | Where-Object { $_.present } | ForEach-Object { $_.value })
            if ($vals.Count -lt 2) { return $true }
            foreach ($v in $vals) { if ((Compare-Scalar $v $vals[0]) -ne 0) { return $false } }
            return $true
        }
        'greater_than_or_equal' {
            $a = Resolve-CanonicalPath $Matter $Context $Cond.path $Known
            if (-not $a.found) { return $false }
            if ($Cond.PSObject.Properties.Name -contains 'other_path') {
                $b = Resolve-CanonicalPath $Matter $Context $Cond.other_path $Known
                if (-not $b.found) { return $false }
                return (Compare-Scalar $a.value $b.value) -ge 0
            }
            return (Compare-Scalar $a.value $Cond.value) -ge 0
        }
        'equals_sum' {
            $a = Resolve-CanonicalPath $Matter $Context $Cond.path $Known
            if (-not $a.found) { return $false }
            $sum = [decimal]0
            foreach ($p in $Cond.of) {
                $o = Resolve-CanonicalPath $Matter $Context $p $Known
                if (-not $o.found) { return $false }
                $sum += [decimal]$o.value
            }
            # TA-3: compare at two decimal places, half-up.
            $lhs = [math]::Round([decimal]$a.value, 2, [System.MidpointRounding]::AwayFromZero)
            $rhs = [math]::Round($sum,             2, [System.MidpointRounding]::AwayFromZero)
            return $lhs -eq $rhs
        }
        default { throw [RegistryError]::new("unknown operator '$($Cond.op)'") }
    }
}

function Compare-Scalar($a, $b) {
    if ($a -is [bool] -or $b -is [bool]) {
        if ([bool]$a -eq [bool]$b) { return 0 } else { return 1 }
    }
    if (($a -is [string]) -and ($b -is [string])) { return [string]::CompareOrdinal($a, $b) }
    if (($a -is [string]) -xor ($b -is [string])) { return 1 }   # kind mismatch: never equal, never ordered
    $da = [decimal]$a; $db = [decimal]$b
    if ($da -lt $db) { return -1 } elseif ($da -gt $db) { return 1 } else { return 0 }
}

# -------------------------------------------------------------------- runner ----

function Invoke-Validation {
    # AvailableCalculations: the CALC IDs whose outputs are present. Only meaningful for the
    # CALC_DEPENDENT stage, where a rule is eligible exactly when every ID in its declared
    # depends_on_calculations is available. Phase 2 supplies this synthetically; the engine
    # will supply it from the real calculation graph. No formula is evaluated here.
    param($Loaded, $Matter, [string]$Document, [string]$Phase, [string[]]$AvailableCalculations = @())

    $reg   = $Loaded.Registry
    $known = $Loaded.Paths
    $ctx   = [pscustomobject]@{ request = [pscustomobject]@{ document = $Document } }
    $failures = New-Object System.Collections.Generic.List[object]
    $deferred = New-Object System.Collections.Generic.List[object]

    try {
        # The rule that owns unresolved-gate reporting is identified by its declared
        # enforcement kind, never by its ID. Resolved inside the guard so a registry that
        # lacks it fails closed with a result, rather than throwing out of the runner.
        $gateOwner = @($reg.rules | Where-Object { $_.enforcement -eq 'evaluation_order' })
        if ($gateOwner.Count -ne 1) { throw [RegistryError]::new("expected exactly one rule with enforcement 'evaluation_order', found $($gateOwner.Count)") }
        $gateOwner = $gateOwner[0]

        foreach ($rule in $reg.rules) {
            if ($rule.applies_to -notcontains $Document) { continue }
            if ($rule.phase -ne $Phase -and $rule.phase -ne 'ALL_PHASES') { continue }
            if ($rule.severity -eq 'none') { continue }          # standing exclusion: never fails
            if (@($rule.assertions).Count -eq 0) { continue }    # nothing declaratively assertable

            # 0. dependency scheduling — a CALC_DEPENDENT rule is eligible only once every
            #    calculation it declares has produced its output. Until then it is DEFERRED,
            #    not skipped: the calculations it gates must not proceed either.
            if ($rule.phase -eq 'CALC_DEPENDENT') {
                $pending = @($rule.depends_on_calculations | Where-Object { $AvailableCalculations -notcontains $_ })
                if ($pending.Count -gt 0) {
                    $deferred.Add([pscustomobject]@{
                        validation_id       = $rule.id
                        awaiting            = $pending
                        blocks_calculations = @($rule.blocks_calculations)
                    })
                    continue
                }
            }

            # 1. gating first — an unanswered gate means requiredness cannot be determined
            $gateUnresolved = $false
            foreach ($g in $rule.trigger.gating_fields) {
                $r = Resolve-CanonicalPath $Matter $ctx $g $known
                if (-not $r.found) {
                    $gateUnresolved = $true
                    $failures.Add([pscustomobject]@{
                        validation_id = $gateOwner.id
                        assertion_id  = $null
                        category      = $gateOwner.failure_category
                        document      = $Document
                        phase         = $Phase
                        paths         = @($g)
                        message       = "Cannot determine what $Document requires: the gating field '$g' is unanswered. It decides whether $($rule.id) applies."
                        gated_rule    = $rule.id
                        source        = @{ rule = $gateOwner.id; source_refs = $gateOwner.source_refs; approved_rule_refs = $gateOwner.approved_rule_refs }
                    })
                }
            }
            if ($gateUnresolved) { continue }   # inactive branch: do not demand its fields

            # 2. trigger — an inactive rule contributes nothing
            if (-not (Test-Condition $rule.trigger.condition $Matter $ctx $known)) { continue }

            # 3. assertions — collect every failure, never stop at the first
            foreach ($a in $rule.assertions) {
                if (-not (Test-Condition $a.when $Matter $ctx $known)) { continue }
                if (Test-Condition $a.condition $Matter $ctx $known) { continue }
                $cat = if ($a.PSObject.Properties.Name -contains 'failure_category' -and $a.failure_category) { $a.failure_category } else { $rule.failure_category }
                $failures.Add([pscustomobject]@{
                    validation_id = $rule.id
                    assertion_id  = $a.id
                    category      = $cat
                    document      = $Document
                    phase         = $Phase
                    paths         = @($a.paths)
                    message       = $a.message
                    gated_rule    = $null
                    source        = @{ rule = $rule.id; source_refs = $rule.source_refs; approved_rule_refs = $rule.approved_rule_refs }
                })
            }
        }
    }
    catch [RegistryError] {
        # Fail closed: a malformed registry or unaddressable path is never a pass.
        return [pscustomobject]@{
            valid    = $false
            document = $Document
            phase    = $Phase
            deferred = @()
            blocked_calculations = @()
            failures = @([pscustomobject]@{
                validation_id = $null
                assertion_id  = $null
                category      = 'CONDITION_UNRESOLVED'
                document      = $Document
                phase         = $Phase
                paths         = @()
                message       = "Registry error: $($_.Exception.Message)"
                gated_rule    = $null
                source        = @{ rule = $null; source_refs = @(); approved_rule_refs = @() }
            })
        }
    }

    # A calculation is blocked if a rule that gates it failed, or is still deferred awaiting
    # its own dependencies. Either way the graph must not run past it.
    $blocked = New-Object System.Collections.Generic.List[string]
    foreach ($f in $failures) {
        $rule = $reg.rules | Where-Object { $_.id -eq $f.validation_id } | Select-Object -First 1
        if ($rule -and $rule.PSObject.Properties.Name -contains 'blocks_calculations') {
            foreach ($c in $rule.blocks_calculations) { if ($c -and -not $blocked.Contains($c)) { $blocked.Add($c) } }
        }
    }
    foreach ($d in $deferred) {
        foreach ($c in $d.blocks_calculations) { if (-not $blocked.Contains($c)) { $blocked.Add($c) } }
    }

    return [pscustomobject]@{
        valid                = ($failures.Count -eq 0)
        document             = $Document
        phase                = $Phase
        failures             = @($failures.ToArray())
        deferred             = @($deferred.ToArray())
        blocked_calculations = @($blocked.ToArray())
    }
}

# ------------------------------------------------------- baseline requirements ----
# The document_requirements section answers "which canonical inputs does this document need
# before any conditional rule applies?" without parsing Markdown. Missing-input detection is
# baseline absence PLUS failed active assertions — never a rule's field_dependencies, which
# is documentation metadata and is deliberately not consulted here.

function Get-BaselinePaths {
    param($Loaded, [string]$Document)
    $req = $Loaded.Registry.document_requirements.$Document
    if ($null -eq $req) { throw [RegistryError]::new("no document_requirements entry for '$Document'") }
    $out = New-Object System.Collections.Generic.List[object]
    foreach ($e in $req.unconditional) {
        $out.Add([pscustomobject]@{ path = $e.path; role = $e.role; kind = 'unconditional'; group = $null })
    }
    foreach ($g in $req.either_of) {
        $out.Add([pscustomobject]@{ path = $null; role = 'input-or-derived'; kind = 'either_of'; group = $g })
    }
    return , @($out.ToArray())
}

function Get-MissingInputs {
    param($Loaded, $Matter, [string]$Document, [string]$Phase = 'PRE_CALC', [string[]]$AvailableCalculations = @())

    $known = $Loaded.Paths
    $ctx   = [pscustomobject]@{ request = [pscustomobject]@{ document = $Document } }
    $req   = $Loaded.Registry.document_requirements.$Document
    $items = New-Object System.Collections.Generic.List[object]

    # 1. baseline: unconditional entries that are absent
    foreach ($e in $req.unconditional) {

        # Step 29D.7D: honour the declared deposit alternative
        # for completion accounts at the PRE_CALC input boundary.
        if (
            $Phase -eq 'PRE_CALC' -and
            $Document -in @('F050', 'F055') -and
            $e.path -eq 'deposit.total_amount' -and
            $e.role -eq 'input-or-derived' -and
            @($e.alternatives) -contains 'deposit.percentage'
        ) {
            $side = Resolve-CanonicalPath `
                $Matter $ctx 'deposit.input_side' $known

            $requiredPath = $null
            $missingMessage = $null

            if (-not $side.found) {
                $requiredPath = 'deposit.input_side'
                $missingMessage = 'Declare whether the contractual deposit was entered as an amount or percentage.'
            }
            else {
                switch -CaseSensitive ($Matter.deposit.input_side) {
                    'amount' {
                        $requiredPath = 'deposit.total_amount'
                    }
                    'percentage' {
                        $requiredPath = 'deposit.percentage'
                    }
                    default {
                        $requiredPath = 'deposit.input_side'
                        $missingMessage = 'Invalid deposit input side. Select amount or percentage.'
                    }
                }
            }

            if ($null -ne $missingMessage) {
                $items.Add([pscustomobject]@{
                    path = $requiredPath
                    role = 'input'
                    origin = 'baseline'
                    validation_id = $null
                    message = $missingMessage
                })
            }
            else {
                $answer = Resolve-CanonicalPath `
                    $Matter $ctx $requiredPath $known

                if (-not $answer.found) {
                    $items.Add([pscustomobject]@{
                        path = $requiredPath
                        role = 'input'
                        origin = 'baseline'
                        validation_id = $null
                        message = "$Document requires $requiredPath because it is the declared deposit input side."
                    })
                }
            }

            continue
        }
        $r = Resolve-CanonicalPath $Matter $ctx $e.path $known
        $present = if ($r.kind -eq 'projection') { $r.found -and (@($r.items | Where-Object { -not $_.present }).Count -eq 0) } else { $r.found }
        if (-not $present) {
            $items.Add([pscustomobject]@{ path = $e.path; role = $e.role; origin = 'baseline'; validation_id = $null; message = "$Document requires $($e.path) ($($e.used_by))." })
        }
    }
    # 2. baseline either/or groups: satisfied when any one side is present
    foreach ($g in $req.either_of) {
        $any = $false
        foreach ($p in $g.paths) { if ((Resolve-CanonicalPath $Matter $ctx $p $known).found) { $any = $true } }
        if (-not $any) {
            $items.Add([pscustomobject]@{ path = ($g.paths -join ' | '); role = 'input-or-derived'; origin = 'baseline'; validation_id = $null; message = "$Document requires one of $($g.paths -join ' or '), selected by $($g.selected_by)." })
        }
    }
    # 3. conditional: paths named by assertions that actually failed
    $res = Invoke-Validation -Loaded $Loaded -Matter $Matter -Document $Document -Phase $Phase -AvailableCalculations $AvailableCalculations
    foreach ($f in $res.failures) {
        if ($f.category -ne 'INPUT_MISSING') { continue }
        foreach ($p in $f.paths) {
            if (@($items | Where-Object { $_.path -eq $p }).Count -gt 0) { continue }
            $items.Add([pscustomobject]@{ path = $p; role = 'input'; origin = 'conditional'; validation_id = $f.validation_id; message = $f.message })
        }
    }

    return [pscustomobject]@{
        document = $Document
        phase    = $Phase
        complete = ($items.Count -eq 0)
        missing  = @($items.ToArray())
    }
}
