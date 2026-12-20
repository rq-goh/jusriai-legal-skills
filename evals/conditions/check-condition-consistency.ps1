# Phase 4 mechanical condition-model consistency checker.
#
# Cross-checks:
#   - condition-model.json
#   - matter.schema.json
#   - calculation.rules.json
#   - the five accepted document specifications
#
# It deliberately does NOT read F010v2 or F050a.
# Requires zero errors.

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version 2.0

$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$root = Split-Path -Parent (Split-Path -Parent $here)
$enc  = New-Object System.Text.UTF8Encoding($false)

$modPath = Join-Path $root 'knowledge\shared\generation\condition-model.json'
$schPath = Join-Path $root 'knowledge\shared\schemas\matter.schema.json'
$calPath = Join-Path $root 'knowledge\shared\calculations\calculation.rules.json'
$valPath = Join-Path $root 'knowledge\shared\validation\validation.rules.json'

$mod = [System.IO.File]::ReadAllText($modPath,$enc) | ConvertFrom-Json
$sch = [System.IO.File]::ReadAllText($schPath,$enc) | ConvertFrom-Json
$cal = [System.IO.File]::ReadAllText($calPath,$enc) | ConvertFrom-Json
$val = [System.IO.File]::ReadAllText($valPath,$enc) | ConvertFrom-Json

$pass=0; $fail=0
function Ok($m)  { Write-Host ("  [PASS] {0}" -f $m); $script:pass++ }
function Bad($m) { Write-Host ("  [FAIL] {0}" -f $m); $script:fail++ }
function Report($m,$ok,$detail='') {
    if ($ok) { Ok $m } else { Bad ("{0}{1}" -f $m,$(if($detail){" :: $detail"}else{''})) }
}
function Has($o,[string]$n) {
    if ($null -eq $o) { return $false }
    return (@($o.PSObject.Properties | ForEach-Object {$_.Name}) -contains $n)
}
function Arr($v) { if ($null -eq $v) { return @() }; return @($v) }

function Get-Kind($v) {
    if ($null -eq $v) { return 'null' }
    if ($v -is [bool]) { return 'boolean' }
    if ($v -is [string]) { return 'string' }
    if ($v -is [byte] -or $v -is [sbyte] -or $v -is [int16] -or $v -is [uint16] -or
        $v -is [int32] -or $v -is [uint32] -or $v -is [int64] -or $v -is [uint64] -or
        $v -is [single] -or $v -is [double] -or $v -is [decimal]) { return 'number' }
    if ($v -is [System.Array] -or $v -is [System.Collections.IList]) { return 'array' }
    return 'object'
}
function Type-OK($v,[string]$want) {
    $got=Get-Kind $v
    if ($want -eq 'integer') {
        if ($got -ne 'number') { return $false }
        try { return ([decimal]$v -eq [decimal]([math]::Truncate([double]$v))) } catch { return $false }
    }
    return ($got -eq $want)
}

Write-Host ''
Write-Host '========== PHASE 4 CONDITION MODEL CONSISTENCY =========='

# ------------------------------------------------------------ schema metadata ----

$paths = New-Object System.Collections.Generic.HashSet[string]
$types=@{}; $itemTypes=@{}; $enums=@{}; $roles=@{}
$legacy = New-Object System.Collections.Generic.HashSet[string]

$deref = {
    param($n)
    if ($null -eq $n) { return $null }
    if (Has $n '$ref') {
        $k=$n.'$ref' -replace '^#/\$defs/',''
        return $sch.'$defs'.$k
    }
    return $n
}
$expand=$null
$expand={
    param($n,[string]$p,$inherited)
    $raw=$n; $n=&$deref $n
    if ($null -eq $n) { return }
    $role=$inherited
    if (Has $raw 'x-role') {$role=$raw.'x-role'} elseif (Has $n 'x-role') {$role=$n.'x-role'}
    if ($p) {
        [void]$paths.Add($p)
        if (Has $n 'type') {$types[$p]=[string]$n.type}
        if (Has $n 'enum') {$enums[$p]=@($n.enum)}
        if ($role) {$roles[$p]=[string]$role}
    }
    if (Has $raw 'x-legacy-fields') {
        foreach ($a in @($raw.'x-legacy-fields')) { [void]$legacy.Add([string]$a) }
    }
    if (Has $n 'x-legacy-fields') {
        foreach ($a in @($n.'x-legacy-fields')) { [void]$legacy.Add([string]$a) }
    }
    if ((Has $n 'type') -and $n.type -eq 'array') {
        $it=&$deref $n.items
        if ($it) {
            if (Has $it 'type') {$itemTypes[$p]=[string]$it.type}
            if (Has $it 'enum') {$enums[$p]=@($it.enum)}
            if (Has $it 'properties') {
                foreach($q in $it.properties.PSObject.Properties) {&$expand $q.Value ($p+'[].'+$q.Name) $role}
            }
        }
        return
    }
    if (Has $n 'properties') {
        foreach($q in $n.properties.PSObject.Properties) {
            & $expand $q.Value $(if($p){"$p.$($q.Name)"}else{$q.Name}) $role
        }
    }
}
foreach($q in $sch.properties.PSObject.Properties){&$expand $q.Value $q.Name $null}

$producers=@{}
foreach($r in $cal.rules){
    foreach($o in @($r.outputs)){
        if(-not $producers.ContainsKey($o)){$producers[$o]=@()}
        $producers[$o]=@($producers[$o])+@($r.id)
    }
}
$calcIds=@($cal.rules|ForEach-Object{$_.id})

# --------------------------------------------------------------- tree helpers ----

function Tree-Paths($t) {
    $out=New-Object System.Collections.Generic.List[string]
    $walk=$null
    $walk={
        param($n)
        if($null -eq $n){return}
        if((Has $n 'op') -and @('and','or') -contains $n.op){
            foreach($s in @($n.conditions)){&$walk $s}
        } elseif(Has $n 'path'){
            if(-not $out.Contains([string]$n.path)){$out.Add([string]$n.path)}
        }
    }
    &$walk $t
    return @($out.ToArray())
}
function Tree-Ops($t) {
    $out=New-Object System.Collections.Generic.List[string]
    $walk=$null
    $walk={
        param($n)
        if($null -eq $n){return}
        if(Has $n 'op'){$out.Add([string]$n.op)}
        if((Has $n 'op') -and @('and','or') -contains $n.op){foreach($s in @($n.conditions)){&$walk $s}}
    }
    &$walk $t
    return @($out.ToArray())
}

$declOps=@($mod.operators.PSObject.Properties.Name)
$usedOps=New-Object System.Collections.Generic.HashSet[string]
$treeIssues=@()
function Check-Tree($t,[string]$who) {
    if($null -eq $t){$script:treeIssues+="$who null tree";return}
    if(-not (Has $t 'op')){$script:treeIssues+="$who missing op";return}
    [void]$usedOps.Add([string]$t.op)
    if($declOps -notcontains $t.op){$script:treeIssues+="$who undeclared op $($t.op)";return}
    if(@('and','or') -contains $t.op){
        if(@($t.conditions).Count -lt 2){$script:treeIssues+="$who $($t.op) arity <2"}
        foreach($s in @($t.conditions)){Check-Tree $s $who}
        return
    }
    if(-not (Has $t 'path')){$script:treeIssues+="$who $($t.op) missing path";return}
    if(-not $paths.Contains([string]$t.path)){$script:treeIssues+="$who unknown path $($t.path)";return}
    if($t.op -eq 'answered'){
        if($types.ContainsKey($t.path) -and $types[$t.path] -eq 'array'){$script:treeIssues+="$who ANSWERED on collection path is undefined in v1.0"}
        return
    }
    if(-not (Has $t 'value')){$script:treeIssues+="$who $($t.op) missing value";return}

    $want=$null
    if($t.op -eq 'contains'){
        if(-not $types.ContainsKey($t.path) -or $types[$t.path] -ne 'array'){$script:treeIssues+="$who contains on non-array $($t.path)"}
        if($itemTypes.ContainsKey($t.path)){$want=$itemTypes[$t.path]}
        elseif($enums.ContainsKey($t.path)-and @($enums[$t.path]).Count -gt 0){$want=Get-Kind (@($enums[$t.path])[0])}
    } else {
        if($types.ContainsKey($t.path)){$want=$types[$t.path]}
    }
    if($want -and -not (Type-OK $t.value $want)){$script:treeIssues+="$who literal type $(Get-Kind $t.value) != $want for $($t.path)"}

    if($enums.ContainsKey($t.path)){
        $ok=$false
        foreach($e in @($enums[$t.path])){
            if((Get-Kind $e) -ne (Get-Kind $t.value)){continue}
            if($e -is [string]){if([string]$e -ceq [string]$t.value){$ok=$true;break}}
            elseif($e -eq $t.value){$ok=$true;break}
        }
        if(-not $ok){$script:treeIssues+="$who invalid enum literal '$($t.value)' for $($t.path)"}
    }
}

# -------------------------------------------------------- IDs, paths, operators ----

$ids=@()
foreach($c in $mod.conditions){$ids+=[string]$c.condition_id;Check-Tree $c.expression $c.condition_id}
foreach($ch in $mod.branch_chains){
    $ids+=[string]$ch.chain_id
    foreach($b in @($ch.branches)){if((Has $b 'when') -and $null -ne $b.when){Check-Tree $b.when $b.branch_id}}
}

$dups=@($ids|Group-Object|Where-Object{$_.Count -gt 1}|ForEach-Object{$_.Name})
Report 'condition IDs and chain IDs are globally unique' ($dups.Count -eq 0) ($dups -join ', ')
Report 'all typed condition trees are schema-valid' ($treeIssues.Count -eq 0) ($treeIssues -join ' | ')

$capabilityOnly=@($mod.operators.PSObject.Properties | Where-Object {
    (Has $_.Value 'capability_only') -and [bool]$_.Value.capability_only
} | ForEach-Object { $_.Name })
$unused=@($declOps|Where-Object{-not $usedOps.Contains($_) -and $capabilityOnly -notcontains $_})
$undeclared=@($usedOps|Where-Object{$declOps -notcontains $_})

# Accepted VAL-S20 explicitly requires '<' and OR even though no current document condition consumes them.
$s20=@($val.rules|Where-Object{$_.id -eq 'VAL-S20'})
$capIssues=@()
if($s20.Count -ne 1){$capIssues+='VAL-S20 not found exactly once'}
else{
    $gap=[string]$s20[0].declarative_gap
    if($capabilityOnly -notcontains 'less_than' -or $gap -notmatch '<'){$capIssues+='less_than capability does not trace to VAL-S20'}
    if($capabilityOnly -notcontains 'or' -or $gap -notmatch '\bOR\b'){$capIssues+='or capability does not trace to VAL-S20'}
}
foreach($op in $capabilityOnly){
    if($op -notin @('less_than','or')){$capIssues+="unexpected capability-only operator $op"}
}
Report ("operator catalogue is closed: {0} total, {1} document-used, {2} VAL-S20 capability-only" -f $declOps.Count,$usedOps.Count,$capabilityOnly.Count) `
       ($unused.Count -eq 0 -and $undeclared.Count -eq 0 -and $capIssues.Count -eq 0) `
       ("unused=[$($unused -join ',')] undeclared=[$($undeclared -join ',')] capability=[$($capIssues -join '; ')]")

# paths_consumed must be exactly the expression paths
$pathIssues=@()
foreach($c in $mod.conditions){
    $actual=@(Tree-Paths $c.expression|Sort-Object -Unique)
    $decl=@($c.paths_consumed|Sort-Object -Unique)
    if(($actual -join "`n") -cne ($decl -join "`n")){$pathIssues+="$($c.condition_id): tree=[$($actual -join ',')] declared=[$($decl -join ',')]"}
}
foreach($ch in $mod.branch_chains){
    $a=@()
    foreach($b in @($ch.branches)){if($null -ne $b.when){$a+=@(Tree-Paths $b.when)}}
    $actual=@($a|Sort-Object -Unique);$decl=@($ch.paths_consumed|Sort-Object -Unique)
    if(($actual -join "`n") -cne ($decl -join "`n")){$pathIssues+="$($ch.chain_id): tree=[$($actual -join ',')] declared=[$($decl -join ',')]"}
}
Report 'paths_consumed exactly matches executable expression paths' ($pathIssues.Count -eq 0) ($pathIssues -join ' | ')

# ------------------------------------------------------------- scope checking ----

$scopeIssues=@()
foreach($c in $mod.conditions){
    if(@('global','repeat_item') -notcontains $c.evaluation_scope){$scopeIssues+="$($c.condition_id): bad scope $($c.evaluation_scope)";continue}
    $ps=@(Tree-Paths $c.expression)
    if($c.evaluation_scope -eq 'global'){
        foreach($p in $ps){if($p.Contains('[]')){$scopeIssues+="$($c.condition_id): global path $p"}}
    } else {
        if(-not (Has $c 'repeat_collection')){$scopeIssues+="$($c.condition_id): repeat_item missing repeat_collection";continue}
        $rp=[string]$c.repeat_collection
        if(-not $paths.Contains($rp) -or -not $types.ContainsKey($rp) -or $types[$rp] -ne 'array'){
            $scopeIssues+="$($c.condition_id): invalid repeat_collection $rp"
        }
        foreach($p in $ps){
            $prefix=[string]$c.repeat_collection+'[].'
            if(-not $p.StartsWith($prefix,[System.StringComparison]::Ordinal)){$scopeIssues+="$($c.condition_id): $p outside $($c.repeat_collection)"}
        }
    }
}
foreach($ch in $mod.branch_chains){if($ch.evaluation_scope -ne 'global'){$scopeIssues+="$($ch.chain_id): chain must be global"}}
Report 'global and repeat-item evaluation scopes are explicit and coherent' ($scopeIssues.Count -eq 0) ($scopeIssues -join ' | ')

# ------------------------------------------------------- derived dependencies ----

$depIssues=@()
foreach($c in $mod.conditions){
    $derivedPaths=@(Tree-Paths $c.expression|Where-Object{$roles.ContainsKey($_)-and $roles[$_] -eq 'derived'}|Sort-Object -Unique)
    $want=@()
    foreach($p in $derivedPaths){
        if(-not $producers.ContainsKey($p)){$depIssues+="$($c.condition_id): derived path $p has no producer"}
        else{$want+=@($producers[$p])}
    }
    $want=@($want|Sort-Object -Unique)
    $got=@($(if(Has $c 'derived_dependencies'){$c.derived_dependencies}else{@()})|Sort-Object -Unique)
    if(($want -join "`n") -cne ($got -join "`n")){$depIssues+="$($c.condition_id): expected deps [$($want -join ',')] got [$($got -join ',')]"}
}
foreach($ch in $mod.branch_chains){
    $derivedPaths=@()
    foreach($b in @($ch.branches)){if($null -ne $b.when){$derivedPaths+=@(Tree-Paths $b.when|Where-Object{$roles.ContainsKey($_)-and $roles[$_] -eq 'derived'})}}
    if(@($derivedPaths).Count -gt 0){$depIssues+="$($ch.chain_id): branch chain consumes derived path(s) but chain dependency support is not declared"}
}
Report 'derived_dependencies exactly matches derived paths consumed by each condition' ($depIssues.Count -eq 0) ($depIssues -join ' | ')

# ---------------------------------------------------------- branch-chain shape ----

$chainIssues=@()
foreach($ch in $mod.branch_chains){
    $seen=New-Object System.Collections.Generic.HashSet[string]
    $else=0
    $br=@($ch.branches)
    for($i=0;$i -lt $br.Count;$i++){
        $b=$br[$i]
        if(-not $seen.Add([string]$b.branch_id)){$chainIssues+="$($ch.chain_id): duplicate $($b.branch_id)"}
        $isElse=((Has $b 'is_else')-and [bool]$b.is_else)
        if($isElse){
            $else++
            if($i -ne $br.Count-1){$chainIssues+="$($ch.chain_id): ELSE not last"}
            if((Has $b 'when')-and $null -ne $b.when){$chainIssues+="$($ch.chain_id): ELSE carries condition"}
        } elseif(-not (Has $b 'when')-or $null -eq $b.when){
            $chainIssues+="$($ch.chain_id): non-ELSE missing condition"
        }
    }
    if($else -gt 1){$chainIssues+="$($ch.chain_id): multiple ELSE"}
    if([bool]$ch.has_else -and $else -ne 1){$chainIssues+="$($ch.chain_id): has_else true but ELSE count $else"}
    if(-not [bool]$ch.has_else -and $else -ne 0){$chainIssues+="$($ch.chain_id): has_else false but ELSE count $else"}
}
Report ("all {0} branch chains are structurally deterministic" -f @($mod.branch_chains).Count) ($chainIssues.Count -eq 0) ($chainIssues -join ' | ')

# ------------------------------------------------------- document-spec coverage ----
# The checker reads only the five accepted document specs. It does not parse legacy HotDocs syntax at runtime.

$specs=[ordered]@{
    'F010'='knowledge\documents\f010-option-to-purchase\document-spec.md'
    'F011'='knowledge\documents\f011-option-under-development\document-spec.md'
    'F050'='knowledge\documents\f050-purchaser-completion-account\document-spec.md'
    'F055'='knowledge\documents\f055-vendor-completion-account\document-spec.md'
    'F060'='knowledge\documents\f060-sale-proceeds-authority\document-spec.md'
}

function Split-Row([string]$line){
    $s=$line.Trim()
    if(-not $s.StartsWith('|')){return @()}
    $s=$s.Trim('|')
    return @($s -split '\|'|ForEach-Object{$_.Trim()})
}
function Canonicalise-SpecPath([string]$p){
    $p=$p.Trim()
    $p=$p -replace '^vendors\[\]','vendors.entries[]'
    $p=$p -replace '^purchasers\[\]','purchasers.entries[]'
    $p=$p -replace '^cpf_refunds\[\]','cpf_refunds.entries[]'
    $p=$p -replace '^loan_redemptions\[\]','loan_redemptions.entries[]'
    return $p
}
function Backtick-Paths([string]$text){
    $out=@()
    foreach($m in [regex]::Matches($text,'`([^`]+)`')){
        $candidate=Canonicalise-SpecPath $m.Groups[1].Value
        # strip a simple textual comparison suffix if it was captured inside the backticks
        $candidate=($candidate -split '\s*(?:=|!=)\s*')[0].Trim()
        if($paths.Contains($candidate)){$out+=$candidate}
    }
    return @($out|Sort-Object -Unique)
}
function Read-ConditionRows([string]$file){
    $lines=[System.IO.File]::ReadAllLines($file,$enc)
    $rows=@()
    for($i=0;$i -lt $lines.Count;$i++){
        if(-not $lines[$i].StartsWith('|')){continue}
        $h=Split-Row $lines[$i]
        $idIx=[array]::IndexOf($h,'ID')
        $condIx=[array]::IndexOf($h,'Condition')
        if($idIx -lt 0 -or $condIx -lt 0){continue}
        $canonIx=[array]::IndexOf($h,'Canonical fields')
        if($canonIx -lt 0){$canonIx=[array]::IndexOf($h,'Canonical input(s)')}
        $rendIx=[array]::IndexOf($h,'Rendering notes')
        if($rendIx -lt 0){$rendIx=[array]::IndexOf($h,'Rendering')}
        $j=$i+2
        while($j -lt $lines.Count -and $lines[$j].StartsWith('|')){
            $c=Split-Row $lines[$j]
            if($c.Count -eq $h.Count){
                $rows+=[pscustomobject]@{
                    ID=$c[$idIx]; Condition=$c[$condIx]
                    Canonical=$(if($canonIx -ge 0){$c[$canonIx]}else{''})
                    Rendering=$(if($rendIx -ge 0){$c[$rendIx]}else{''})
                }
            }
            $j++
        }
        $i=$j-1
    }
    return @($rows)
}

$coverageIssues=@()
$allSpecBlocks=@{}
$controlledByDoc=@{}

foreach($doc in $specs.Keys){
    $specPath=Join-Path $root $specs[$doc]
    $specText=[System.IO.File]::ReadAllText($specPath,$enc)
    $rows=Read-ConditionRows $specPath
    $allSpecBlocks[$doc]=@($rows|ForEach-Object{$_.ID})
    $controlled=@()

    # F050 §12 contains a presentation-level IF that is intentionally outside the row's
    # Condition column: whole_months is printed only when X > 0 for R10 and R11.
    $f050MonthGate=($doc -eq 'F050' -and
                    $specText -match 'Printed \*\*only when X > 0\*\*' -and
                    $specText -match 'ApportionPeriodMonth > 0')

    foreach($r in $rows){
        $cond=[string]$r.Condition
        $rend=[string]$r.Rendering
        $low=($cond+' '+$rend).ToLowerInvariant()

        $expected=New-Object System.Collections.Generic.HashSet[string]
        foreach($p in @(Backtick-Paths $cond)){[void]$expected.Add($p)}

        # "number agreement" is driven by the is_plural canonical field named in the row.
        if($cond.ToLowerInvariant().Contains('number agreement')){
            foreach($p in @(Backtick-Paths $r.Canonical)){
                if($p -like '*.is_plural'){[void]$expected.Add($p)}
            }
        }

        # Signature-table party-type branches are documented in Rendering notes, not Condition.
        if($rend.ToLowerInvariant().Contains('inline branch on')){
            foreach($p in @(Backtick-Paths $rend)){if($p -like '*.party_type'){[void]$expected.Add($p)}}
        }

        # F050 §12 presentation gate. The row table points to §12 rather than repeating the IF.
        if($f050MonthGate -and $r.ID -eq 'F050-R-10'){[void]$expected.Add('apportionments.property_tax.whole_months')}
        if($f050MonthGate -and $r.ID -eq 'F050-R-11'){[void]$expected.Add('apportionments.maintenance.whole_months')}

        $isControlled=($expected.Count -gt 0 -or
                       $cond.ToLowerInvariant().Contains('inline branch') -or
                       $cond.ToLowerInvariant().Contains('three-way'))

        if(-not $isControlled){continue}
        $controlled+=$r.ID

        $mapped=@($mod.conditions|Where-Object{$_.document -eq $doc -and $_.document_spec_block_id -eq $r.ID})
        $chains=@($mod.branch_chains|Where-Object{$_.document -eq $doc -and $_.document_spec_block_id -eq $r.ID})
        if($mapped.Count+$chains.Count -eq 0){
            $coverageIssues+="$doc $($r.ID): controlled block has no condition mapping"
            continue
        }

        $actual=New-Object System.Collections.Generic.HashSet[string]
        foreach($c in $mapped){foreach($p in @(Tree-Paths $c.expression)){[void]$actual.Add($p)}}
        foreach($ch in $chains){foreach($b in @($ch.branches)){if($null -ne $b.when){foreach($p in @(Tree-Paths $b.when)){[void]$actual.Add($p)}}}}

        foreach($p in $expected){if(-not $actual.Contains($p)){$coverageIssues+="$doc $($r.ID): missing predicate path $p"}}
        foreach($p in $actual){if(-not $expected.Contains($p)){$coverageIssues+="$doc $($r.ID): registry adds predicate path $p not evidenced by the spec row"}}

        if(($cond.ToLowerInvariant().Contains('inline branch') -or $cond.ToLowerInvariant().Contains('three-way') -or
            $cond.ToLowerInvariant().Contains(' else')) -and $chains.Count -eq 0){
            $coverageIssues+="$doc $($r.ID): branching prose has no branch-chain object"
        }
    }
    $controlledByDoc[$doc]=@($controlled|Sort-Object -Unique)
}

# Every registry mapping must point back to a real block in the relevant accepted spec.
foreach($c in $mod.conditions){
    if($allSpecBlocks[$c.document] -notcontains $c.document_spec_block_id){$coverageIssues+="$($c.condition_id): unknown spec block $($c.document_spec_block_id)"}
}
foreach($ch in $mod.branch_chains){
    if($allSpecBlocks[$ch.document] -notcontains $ch.document_spec_block_id){$coverageIssues+="$($ch.chain_id): unknown spec block $($ch.document_spec_block_id)"}
}

Report 'every condition-controlled accepted spec block is mapped, including signature item branches' `
       ($coverageIssues.Count -eq 0) ($coverageIssues -join ' | ')

# F060 is explicitly unconditional.
$f060N=@($mod.conditions|Where-Object{$_.document -eq 'F060'}).Count+@($mod.branch_chains|Where-Object{$_.document -eq 'F060'}).Count
Report 'F060 has zero executable content conditions' ($f060N -eq 0) "count=$f060N"

# F050 §12 must remain the source of the numeric presentation gate.
$f050Text=[System.IO.File]::ReadAllText((Join-Path $root $specs['F050']),$enc)
Report 'F050 §12 explicitly preserves the whole_months > 0 presentation gate' `
       ($f050Text -match 'Printed \*\*only when X > 0\*\*' -and $f050Text -match 'ApportionPeriodMonth > 0')

# Parent-gated inline variants must point to a block-inclusion condition in the same document/block.
$parentIssues=@()
foreach($c in $mod.conditions){
    if(Has $c 'parent_condition_id'){
        $p=@($mod.conditions|Where-Object{$_.condition_id -eq $c.parent_condition_id})
        if($p.Count -ne 1){$parentIssues+="$($c.condition_id): parent $($c.parent_condition_id) not unique";continue}
        if($p[0].document -ne $c.document -or $p[0].document_spec_block_id -ne $c.document_spec_block_id){
            $parentIssues+="$($c.condition_id): parent is not on the same document/block"
        }
        if($p[0].kind -ne 'block_inclusion'){$parentIssues+="$($c.condition_id): parent is not block_inclusion"}
    }
}
Report 'parent_condition_id references are valid and block-local' ($parentIssues.Count -eq 0) ($parentIssues -join ' | ')

# ------------------------------------------------------- F011 required features ----

$f011NE=@($mod.conditions|Where-Object{$_.document -eq 'F011' -and $_.expression.op -eq 'not_equals'})
$f011C10=@($mod.branch_chains|Where-Object{$_.chain_id -eq 'CHAIN-F011-C-10'})
Report 'F011 != is represented as typed not_equals' ($f011NE.Count -ge 1)
Report 'F011 chained ELSE IF is represented as an ordered branch chain' `
       ($f011C10.Count -eq 1 -and @($f011C10[0].branches).Count -eq 3 -and -not [bool]$f011C10[0].has_else)

# ----------------------------------------------------------- legacy-name guard ----

$legacyExec=@()
foreach($c in $mod.conditions){foreach($p in @(Tree-Paths $c.expression)){if($legacy.Contains($p)){$legacyExec+="$($c.condition_id):$p"}}}
foreach($ch in $mod.branch_chains){foreach($b in @($ch.branches)){if($null -ne $b.when){foreach($p in @(Tree-Paths $b.when)){if($legacy.Contains($p)){$legacyExec+="$($ch.chain_id):$p"}}}}}
Report 'no legacy field name is executable at runtime' ($legacyExec.Count -eq 0) ($legacyExec -join ', ')

# ------------------------------------------------------- document count metadata ----

$countIssues=@()
foreach($doc in @('F010','F011','F050','F055','F060')){
    $d=$mod.documents.$doc
    $block=@($mod.conditions|Where-Object{$_.document -eq $doc -and $_.kind -eq 'block_inclusion'}).Count
    $inline=@($mod.conditions|Where-Object{$_.document -eq $doc -and $_.kind -eq 'inline_variant'}).Count
    $item=@($mod.conditions|Where-Object{$_.document -eq $doc -and $_.evaluation_scope -eq 'repeat_item'}).Count
    $chains=@($mod.branch_chains|Where-Object{$_.document -eq $doc}).Count
    if([int]$d.block_conditions -ne $block){$countIssues+="$doc block metadata $($d.block_conditions) != $block"}
    if([int]$d.inline_variants -ne $inline){$countIssues+="$doc inline metadata $($d.inline_variants) != $inline"}
    if([int]$d.repeat_item_variants -ne $item){$countIssues+="$doc item metadata $($d.repeat_item_variants) != $item"}
    if([int]$d.branch_chains -ne $chains){$countIssues+="$doc chain metadata $($d.branch_chains) != $chains"}
}
Report 'document summary counts reconcile to registry objects' ($countIssues.Count -eq 0) ($countIssues -join ' | ')

# ----------------------------------------------------------- final summary ----

Write-Host ''
Write-Host '-- INVENTORY'
foreach($doc in @('F010','F011','F050','F055','F060')){
    $n=@($mod.conditions|Where-Object{$_.document -eq $doc}).Count
    $b=@($mod.branch_chains|Where-Object{$_.document -eq $doc}).Count
    Write-Host ("  {0}: {1} condition IDs + {2} branch chain(s)" -f $doc,$n,$b)
}
$uniquePaths=@()
foreach($c in $mod.conditions){$uniquePaths+=@(Tree-Paths $c.expression)}
foreach($ch in $mod.branch_chains){foreach($b in @($ch.branches)){if($null -ne $b.when){$uniquePaths+=@(Tree-Paths $b.when)}}}
$uniquePaths=@($uniquePaths|Sort-Object -Unique)
Write-Host ("  Unique canonical paths consumed: {0}" -f $uniquePaths.Count)
Write-Host ("  Derived-dependent conditions: {0}" -f @($mod.conditions|Where-Object{Has $_ 'derived_dependencies'}).Count)

Write-Host ''
Write-Host ("TOTAL: {0} checks, {1} passed, {2} failed" -f ($pass+$fail),$pass,$fail)
if($fail -gt 0){exit 1}else{exit 0}
