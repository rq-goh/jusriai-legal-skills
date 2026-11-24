# Phase 5 LOCAL REFERENCE ASSEMBLY EVALUATOR.
#
# PowerShell is NOT the chosen production implementation language.
# This harness validates the renderer-independent assembly contract, the twelve ASM checks,
# deterministic renderer handoff, and canonical JSON serialisation.
#
# No document builder or legal wording lives here.

Set-StrictMode -Version 2.0

function Has($o, [string]$n) {
    if ($null -eq $o) { return $false }
    return ($null -ne $o.PSObject.Properties[$n])
}
function Arr($v) {
    if ($null -eq $v) { return @() }
    return @($v)
}
function Json-Kind($v) {
    if ($null -eq $v) { return 'null' }
    if ($v -is [bool]) { return 'boolean' }
    if ($v -is [string]) { return 'string' }
    if ($v -is [byte] -or $v -is [sbyte] -or $v -is [int16] -or $v -is [uint16] -or
        $v -is [int32] -or $v -is [uint32] -or $v -is [int64] -or $v -is [uint64] -or
        $v -is [single] -or $v -is [double] -or $v -is [decimal]) { return 'number' }
    if ($v -is [System.Array] -or $v -is [System.Collections.IList]) { return 'array' }
    return 'object'
}
function Strict-Equal($a,$b) {
    $ka=Json-Kind $a; $kb=Json-Kind $b
    if ($ka -ne $kb) {
        if ($ka -eq 'number' -and $kb -eq 'number') { return ([decimal]$a -eq [decimal]$b) }
        return $false
    }
    if ($ka -eq 'number') { return ([decimal]$a -eq [decimal]$b) }
    return ($a -ceq $b)
}

function Import-AssemblyModel {
    param(
        [string]$ModelPath,
        [string]$MatterSchemaPath,
        [string]$CalculationRegistryPath
    )
    $enc=New-Object System.Text.UTF8Encoding($false)
    $mod=[System.IO.File]::ReadAllText($ModelPath,$enc)|ConvertFrom-Json
    $sch=[System.IO.File]::ReadAllText($MatterSchemaPath,$enc)|ConvertFrom-Json
    $cal=[System.IO.File]::ReadAllText($CalculationRegistryPath,$enc)|ConvertFrom-Json

    $paths=New-Object System.Collections.Generic.HashSet[string]
    $roles=@{}
    $legacy=New-Object System.Collections.Generic.HashSet[string]

    $deref={
        param($n)
        if($null -eq $n){return $null}
        if(Has $n '$ref'){
            $k=[string]$n.'$ref' -replace '^#/\$defs/',''
            if(-not (Has $sch.'$defs' $k)){throw "matter schema references unknown definition '$k'"}
            return $sch.'$defs'.$k
        }
        return $n
    }
    $expand=$null
    $expand={
        param($n,[string]$p,$inheritedRole)
        $raw=$n; $n=&$deref $n
        if($null -eq $n){return}
        $role=$inheritedRole
        if(Has $raw 'x-role'){$role=[string]$raw.'x-role'}
        elseif(Has $n 'x-role'){$role=[string]$n.'x-role'}
        if($p){
            [void]$paths.Add($p)
            if($role){$roles[$p]=$role}
        }
        foreach($src in @($raw,$n)){
            if(Has $src 'x-legacy-fields'){
                foreach($a in @($src.'x-legacy-fields')){[void]$legacy.Add([string]$a)}
            }
        }
        if((Has $n 'type') -and $n.type -eq 'array'){
            $it=&$deref $n.items
            if($it -and (Has $it 'properties')){
                foreach($q in $it.properties.PSObject.Properties){
                    &$expand $q.Value ($p+'[].'+$q.Name) $role
                }
            }
            return
        }
        if(Has $n 'properties'){
            foreach($q in $n.properties.PSObject.Properties){
                $np=$(if($p){"$p.$($q.Name)"}else{$q.Name})
                &$expand $q.Value $np $role
            }
        }
    }
    foreach($q in $sch.properties.PSObject.Properties){&$expand $q.Value $q.Name $null}

    $producers=@{}; $calcIds=@{}
    foreach($r in @($cal.rules)){
        $calcIds[[string]$r.id]=$true
        foreach($o in @($r.outputs)){
            if(-not $producers.ContainsKey([string]$o)){$producers[[string]$o]=@()}
            $producers[[string]$o]=@($producers[[string]$o])+@([string]$r.id)
        }
    }

    return [pscustomobject]@{
        Model=$mod; MatterSchema=$sch; CalculationRegistry=$cal
        Paths=$paths; Roles=$roles; Legacy=$legacy; Producers=$producers; CalcIds=$calcIds
        MoneyPrimitives=@('REN-001','REN-002','REN-003','REN-004','REN-009')
    }
}

# ------------------------------- JSON Schema subset used by assembly-model.json ----

function Resolve-AssemblySchemaRef($root,[string]$ref){
    if($ref -notmatch '^#/\$defs/'){throw "unsupported assembly schema ref '$ref'"}
    $k=$ref -replace '^#/\$defs/',''
    if(-not (Has $root.'$defs' $k)){throw "unknown assembly schema definition '$k'"}
    return $root.'$defs'.$k
}

function Test-AssemblySchemaValue {
    param($Value,$Schema,[string]$Path,$RootSchema)
    $errors=New-Object System.Collections.Generic.List[string]
    if($null -eq $Schema){return @("schema missing at $Path")}

    if(Has $Schema '$ref'){
        $target=Resolve-AssemblySchemaRef $RootSchema ([string]$Schema.'$ref')
        return @(& Test-AssemblySchemaValue $Value $target $Path $RootSchema)
    }

    if(Has $Schema 'oneOf'){
        $ok=0
        foreach($branch in @($Schema.oneOf)){
            $e=@(& Test-AssemblySchemaValue $Value $branch $Path $RootSchema)
            if($e.Count -eq 0){$ok++}
        }
        if($ok -ne 1){$errors.Add("${Path}: expected exactly one oneOf branch, matched $ok")}
        return $errors.ToArray()
    }

    if(Has $Schema 'type'){
        $want=[string]$Schema.type; $got=Json-Kind $Value
        $typeOk=$false
        switch($want){
            'object' {$typeOk=($got -eq 'object')}
            'array' {$typeOk=($got -eq 'array')}
            'string' {$typeOk=($got -eq 'string')}
            'boolean' {$typeOk=($got -eq 'boolean')}
            'number' {$typeOk=($got -eq 'number')}
            'integer' {
                if($got -eq 'number'){
                    try{$typeOk=([decimal]$Value -eq [decimal]([math]::Truncate([double]$Value)))}catch{$typeOk=$false}
                }
            }
        }
        if(-not $typeOk){
            $errors.Add("${Path}: expected type '$want', got '$got'")
            return $errors.ToArray()
        }
    }

    if(Has $Schema 'const'){
        if(-not (Strict-Equal $Value $Schema.const)){$errors.Add("${Path}: value does not match const")}
    }
    if(Has $Schema 'enum'){
        $matched=$false
        foreach($v in @($Schema.enum)){if(Strict-Equal $Value $v){$matched=$true;break}}
        if(-not $matched){$errors.Add("${Path}: value is outside enum")}
    }

    $kind=Json-Kind $Value
    if($kind -eq 'string'){
        if((Has $Schema 'minLength') -and $Value.Length -lt [int]$Schema.minLength){$errors.Add("${Path}: string shorter than minLength")}
        if((Has $Schema 'pattern') -and $Value -notmatch [string]$Schema.pattern){$errors.Add("${Path}: string does not match pattern")}
    }
    if($kind -eq 'number'){
        if((Has $Schema 'minimum') -and [decimal]$Value -lt [decimal]$Schema.minimum){$errors.Add("${Path}: number below minimum")}
        if((Has $Schema 'exclusiveMinimum') -and [decimal]$Value -le [decimal]$Schema.exclusiveMinimum){$errors.Add("${Path}: number not above exclusiveMinimum")}
    }

    if($kind -eq 'array'){
        $items=@($Value)
        if((Has $Schema 'minItems') -and $items.Count -lt [int]$Schema.minItems){$errors.Add("${Path}: array shorter than minItems")}
        if((Has $Schema 'maxItems') -and $items.Count -gt [int]$Schema.maxItems){$errors.Add("${Path}: array longer than maxItems")}
        if((Has $Schema 'uniqueItems') -and $Schema.uniqueItems){
            $seen=@{}
            foreach($v in $items){
                $key=($v|ConvertTo-Json -Compress -Depth 30)
                if($seen.ContainsKey($key)){$errors.Add("${Path}: array items are not unique");break}
                $seen[$key]=$true
            }
        }
        if(Has $Schema 'items'){
            for($i=0;$i -lt $items.Count;$i++){
                foreach($e in @(& Test-AssemblySchemaValue $items[$i] $Schema.items "$Path[$i]" $RootSchema)){$errors.Add($e)}
            }
        }
    }

    if($kind -eq 'object'){
        if(Has $Schema 'required'){
            foreach($n in @($Schema.required)){
                if(-not (Has $Value ([string]$n))){$errors.Add("${Path}: missing required property '$n'")}
            }
        }
        if((Has $Schema 'additionalProperties') -and $Schema.additionalProperties -eq $false -and (Has $Schema 'properties')){
            $allowed=@($Schema.properties.PSObject.Properties|ForEach-Object{$_.Name})
            foreach($p in $Value.PSObject.Properties){
                if($allowed -notcontains $p.Name){$errors.Add("${Path}: unknown property '$($p.Name)'")}
            }
        }
        if(Has $Schema 'properties'){
            foreach($p in $Schema.properties.PSObject.Properties){
                if(Has $Value $p.Name){
                    $v=$Value.($p.Name)
                    if($null -eq $v){$errors.Add("$Path.$($p.Name): optional/required values may not be null")}
                    else{foreach($e in @(& Test-AssemblySchemaValue $v $p.Value "$Path.$($p.Name)" $RootSchema)){$errors.Add($e)}}
                }
            }
        }
    }

    if(Has $Schema 'allOf'){
        foreach($sub in @($Schema.allOf)){
            foreach($e in @(& Test-AssemblySchemaValue $Value $sub $Path $RootSchema)){$errors.Add($e)}
        }
    }
    if(Has $Schema 'if'){
        $ifErr=@(& Test-AssemblySchemaValue $Value $Schema.if $Path $RootSchema)
        if($ifErr.Count -eq 0 -and (Has $Schema 'then')){
            foreach($e in @(& Test-AssemblySchemaValue $Value $Schema.then $Path $RootSchema)){$errors.Add($e)}
        } elseif($ifErr.Count -gt 0 -and (Has $Schema 'else')){
            foreach($e in @(& Test-AssemblySchemaValue $Value $Schema.else $Path $RootSchema)){$errors.Add($e)}
        }
    }
    if(Has $Schema 'not'){
        $notErr=@(& Test-AssemblySchemaValue $Value $Schema.not $Path $RootSchema)
        if($notErr.Count -eq 0){$errors.Add("${Path}: value matches prohibited schema")}
    }
    return $errors.ToArray()
}

# -------------------------------------------------------------- traversal/path ----

function Get-AssemblyNodeRecords($Document){
    $list=New-Object System.Collections.Generic.List[object]
    $walk=$null
    $walk={
        param($n,[string]$repeatCollection,$repeatIndex,[bool]$isBlock)
        if($null -eq $n -or -not (Has $n 'kind')){return}
        $list.Add([pscustomobject]@{Node=$n;RepeatCollection=$repeatCollection;RepeatIndex=$repeatIndex;IsBlock=$isBlock})
        switch([string]$n.kind){
            'document' {
                foreach($x in @(if(Has $n 'numbering_definitions'){$n.numbering_definitions}else{@()})){&$walk $x $repeatCollection $repeatIndex $false}
                foreach($x in @(if(Has $n 'numbering_instances'){$n.numbering_instances}else{@()})){&$walk $x $repeatCollection $repeatIndex $false}
                foreach($x in @($n.sections)){&$walk $x $repeatCollection $repeatIndex $false}
            }
            'section' {
                if(Has $n 'header'){&$walk $n.header $repeatCollection $repeatIndex $false}
                if(Has $n 'footer'){&$walk $n.footer $repeatCollection $repeatIndex $false}
                foreach($x in @($n.blocks)){&$walk $x $repeatCollection $repeatIndex $true}
            }
            {$_ -eq 'header' -or $_ -eq 'footer'} {
                foreach($x in @($n.blocks)){&$walk $x $repeatCollection $repeatIndex $true}
            }
            {$_ -eq 'paragraph' -or $_ -eq 'numbered_paragraph'} {
                foreach($x in @($n.runs)){&$walk $x $repeatCollection $repeatIndex $false}
            }
            'table' { foreach($x in @($n.rows)){&$walk $x $repeatCollection $repeatIndex $false} }
            'row' { foreach($x in @($n.cells)){&$walk $x $repeatCollection $repeatIndex $false} }
            'cell' { foreach($x in @($n.blocks)){&$walk $x $repeatCollection $repeatIndex $true} }
            'signature_block' { foreach($x in @($n.blocks)){&$walk $x $repeatCollection $repeatIndex $true} }
            'resolved_conditional' {
                if($n.outcome -eq 'included' -and (Has $n 'blocks')){
                    foreach($x in @($n.blocks)){&$walk $x $repeatCollection $repeatIndex $true}
                }
            }
            'resolved_repeat' {
                foreach($it in @($n.iterations)){
                    foreach($x in @($it.blocks)){&$walk $x ([string]$n.collection_source) ([int]$it.index) $true}
                }
            }
        }
    }
    &$walk $Document $null $null $false
    return $list.ToArray()
}

function Normalize-MatterPath([string]$Path){
    if(-not $Path){return $Path}
    return [regex]::Replace($Path,'\[[0-9]+\]','[]')
}

function Resolve-MatterPath($Matter,[string]$Path,[string]$RepeatCollection,$RepeatIndex){
    $cur=$Matter
    $parts=@($Path -split '\.')
    foreach($part0 in $parts){
        if(-not $part0){continue}
        $part=[string]$part0

        if($part -match '^([A-Za-z_][A-Za-z0-9_]*)\[\]$'){
            $name=[string]$Matches[1]
            if($null -eq $cur -or -not (Has $cur $name)){
                return [pscustomobject]@{Found=$false;Value=$null;Error="path '$Path' is absent"}
            }
            $arr=@($cur.$name)
            $prefix=$Path.Substring(0,$Path.IndexOf('[]'))
            if($RepeatCollection -ne $prefix -or $null -eq $RepeatIndex){
                return [pscustomobject]@{Found=$false;Value=$null;Error="wildcard path '$Path' has no compatible repeat context"}
            }
            $idx=[int]$RepeatIndex
            if($idx -lt 0 -or $idx -ge $arr.Count){
                return [pscustomobject]@{Found=$false;Value=$null;Error="repeat index $idx out of range for '$prefix'"}
            }
            $cur=$arr[$idx]
            continue
        }

        if($part -match '^([A-Za-z_][A-Za-z0-9_]*)\[([0-9]+)\]$'){
            $name=[string]$Matches[1]
            $idx=[int]$Matches[2]
            if($null -eq $cur -or -not (Has $cur $name)){
                return [pscustomobject]@{Found=$false;Value=$null;Error="path '$Path' is absent"}
            }
            $arr=@($cur.$name)
            if($idx -lt 0 -or $idx -ge $arr.Count){
                return [pscustomobject]@{Found=$false;Value=$null;Error="index $idx out of range for '$name'"}
            }
            $cur=$arr[$idx]
            continue
        }

        if($null -eq $cur -or -not (Has $cur $part)){
            return [pscustomobject]@{Found=$false;Value=$null;Error="path '$Path' is absent"}
        }
        $cur=$cur.$part
        if($null -eq $cur){
            return [pscustomobject]@{Found=$false;Value=$null;Error="path '$Path' is null"}
        }
    }
    return [pscustomobject]@{Found=$true;Value=$cur;Error=$null}
}

function Test-ContiguousOrders($items,[string]$label){
    $err=New-Object System.Collections.Generic.List[string]
    $a=@($items)
    for($i=0;$i -lt $a.Count;$i++){
        if(-not (Has $a[$i] 'order') -or [int]$a[$i].order -ne $i){$err.Add("$label order must be 0..n-1; item $i has '$($a[$i].order)'")}
    }
    return $err.ToArray()
}

function Get-OrderErrors($Document){
    $err=New-Object System.Collections.Generic.List[string]
    $walk=$null
    $walk={
        param($n)
        if($null -eq $n -or -not (Has $n 'kind')){return}
        switch([string]$n.kind){
            'document' {
                if(Has $n 'numbering_definitions'){foreach($e in @(Test-ContiguousOrders $n.numbering_definitions 'numbering_definitions')){$err.Add($e)}}
                if(Has $n 'numbering_instances'){foreach($e in @(Test-ContiguousOrders $n.numbering_instances 'numbering_instances')){$err.Add($e)}}
                foreach($e in @(Test-ContiguousOrders $n.sections 'sections')){$err.Add($e)}
                foreach($x in @(if(Has $n 'numbering_definitions'){$n.numbering_definitions}else{@()})){&$walk $x}
                foreach($x in @(if(Has $n 'numbering_instances'){$n.numbering_instances}else{@()})){&$walk $x}
                foreach($x in @($n.sections)){&$walk $x}
            }
            'section' {
                if(Has $n 'header'){&$walk $n.header}; if(Has $n 'footer'){&$walk $n.footer}
                foreach($e in @(Test-ContiguousOrders $n.blocks 'section.blocks')){$err.Add($e)}
                foreach($x in @($n.blocks)){&$walk $x}
            }
            {$_ -eq 'header' -or $_ -eq 'footer'} {
                foreach($e in @(Test-ContiguousOrders $n.blocks "$($n.kind).blocks")){$err.Add($e)}
                foreach($x in @($n.blocks)){&$walk $x}
            }
            {$_ -eq 'paragraph' -or $_ -eq 'numbered_paragraph'} {
                foreach($e in @(Test-ContiguousOrders $n.runs "$($n.kind).runs")){$err.Add($e)}
                foreach($x in @($n.runs)){&$walk $x}
            }
            'table' {
                foreach($e in @(Test-ContiguousOrders $n.rows 'table.rows')){$err.Add($e)}
                foreach($x in @($n.rows)){&$walk $x}
            }
            'row' {
                foreach($e in @(Test-ContiguousOrders $n.cells 'row.cells')){$err.Add($e)}
                foreach($x in @($n.cells)){&$walk $x}
            }
            {$_ -eq 'cell' -or $_ -eq 'signature_block'} {
                foreach($e in @(Test-ContiguousOrders $n.blocks "$($n.kind).blocks")){$err.Add($e)}
                foreach($x in @($n.blocks)){&$walk $x}
            }
            'resolved_conditional' {
                if($n.outcome -eq 'included' -and (Has $n 'blocks')){
                    foreach($e in @(Test-ContiguousOrders $n.blocks 'resolved_conditional.blocks')){$err.Add($e)}
                    foreach($x in @($n.blocks)){&$walk $x}
                }
            }
            'resolved_repeat' {
                $its=@($n.iterations)
                for($i=0;$i -lt $its.Count;$i++){
                    if([int]$its[$i].index -ne $i){$err.Add("repeat iterations must be indexed 0..n-1")}
                    foreach($e in @(Test-ContiguousOrders $its[$i].blocks "repeat[$i].blocks")){$err.Add($e)}
                    foreach($x in @($its[$i].blocks)){&$walk $x}
                }
            }
        }
    }
    &$walk $Document
    return $err.ToArray()
}

function Get-BlockManifest($Document){
    $out=New-Object System.Collections.Generic.List[string]
    $walk=$null
    $walk={
        param($b)
        if($null -eq $b){return}
        if($b.kind -eq 'resolved_conditional' -and $b.outcome -eq 'omitted'){return}
        $out.Add([string]$b.trace.spec_block_id)
        switch([string]$b.kind){
            'table' {
                foreach($r in @($b.rows)){foreach($c in @($r.cells)){foreach($x in @($c.blocks)){&$walk $x}}}
            }
            'cell' {foreach($x in @($b.blocks)){&$walk $x}}
            'signature_block' {foreach($x in @($b.blocks)){&$walk $x}}
            'resolved_conditional' {if($b.outcome -eq 'included'){foreach($x in @($b.blocks)){&$walk $x}}}
            'resolved_repeat' {foreach($it in @($b.iterations)){foreach($x in @($it.blocks)){&$walk $x}}}
        }
    }
    foreach($s in @($Document.sections)){
        if(Has $s 'header'){foreach($b in @($s.header.blocks)){&$walk $b}}
        if(Has $s 'footer'){foreach($b in @($s.footer.blocks)){&$walk $b}}
        foreach($b in @($s.blocks)){&$walk $b}
    }
    return $out.ToArray()
}

function Scan-ExecutableKeys($v,[string]$path){
    $out=New-Object System.Collections.Generic.List[string]
    $banned=@('if','else','else_if','when','predicate','expression','op','conditions','branches')
    $walk=$null
    $walk={
        param($x,[string]$p)
        if($null -eq $x){return}
        $k=Json-Kind $x
        if($k -eq 'array'){
            $i=0; foreach($y in @($x)){&$walk $y "$p[$i]";$i++}; return
        }
        if($k -ne 'object'){return}
        foreach($q in $x.PSObject.Properties){
            if($banned -contains $q.Name){$out.Add("$p.$($q.Name)")}
            &$walk $q.Value "$p.$($q.Name)"
        }
    }
    &$walk $v $path
    return $out.ToArray()
}

# ----------------------------------------------------------- twelve ASM checks ----

function Test-Assembly {
    param($Loaded,$Document,$Matter,[string[]]$OrderManifest)

    $failures=New-Object System.Collections.Generic.List[object]
    function AddFail([string]$id,[string]$category,[string]$message){
        $failures.Add([pscustomobject]@{check_id=$id;category=$category;message=$message})
    }

    # ASM-01
    $documentSchema = $Loaded.Model.'$defs'.document
    $schemaErr = @(Test-AssemblySchemaValue -Value $Document -Schema $documentSchema -Path '$' -RootSchema $Loaded.Model)
    $orderErr = @(Get-OrderErrors $Document)
    if($schemaErr.Count -gt 0 -or $orderErr.Count -gt 0){
        AddFail 'ASM-01' 'ASSEMBLY_INCOMPLETE' ((@($schemaErr)+@($orderErr) | Select-Object -First 8) -join '; ')
    }

    $records=@(Get-AssemblyNodeRecords $Document)

    # ASM-02
    $exec=@(Scan-ExecutableKeys $Document '$')
    if($exec.Count -gt 0){AddFail 'ASM-02' 'ASSEMBLY_INCOMPLETE' ("unresolved executable keys: "+($exec -join ', '))}

    # ASM-03
    $legacyErr=New-Object System.Collections.Generic.List[string]
    foreach($rec in $records){
        $n=$rec.Node
        if($n.kind -eq 'run'){
            $printed = [string]$n.text
            $hotdocsOpen = [char]0x00AB
            $hotdocsClose = [char]0x00BB
            if($printed.Contains([string]$hotdocsOpen) -and $printed.Contains([string]$hotdocsClose)){
                $legacyErr.Add("HotDocs token in printed run")
            }
        }
        foreach($p in @($n.trace.canonical_fields)){
            $pn=Normalize-MatterPath ([string]$p)
            if($Loaded.Legacy.Contains([string]$p)){$legacyErr.Add("legacy alias '$p' used as canonical path")}
            elseif(-not $Loaded.Paths.Contains($pn)){$legacyErr.Add("unaddressable canonical trace path '$p'")}
        }
    }
    if($legacyErr.Count -gt 0){AddFail 'ASM-03' 'SPEC_MAPPING_ERROR' (($legacyErr|Select-Object -Unique) -join '; ')}

    # ASM-04 and ASM-05
    $inputErr=New-Object System.Collections.Generic.List[string]
    $derivedErr=New-Object System.Collections.Generic.List[string]
    foreach($rec in $records){
        $n=$rec.Node
        $fields=@($n.trace.canonical_fields)
        foreach($p0 in $fields){
            $p=[string]$p0
            $pn=Normalize-MatterPath $p
            if(-not $Loaded.Paths.Contains($pn)){continue}
            $role=$(if($Loaded.Roles.ContainsKey($pn)){[string]$Loaded.Roles[$pn]}else{''})
            $r=Resolve-MatterPath $Matter $p $rec.RepeatCollection $rec.RepeatIndex
            if($role -eq 'input' -and -not $r.Found){$inputErr.Add("${p}: $($r.Error)")}
            elseif($role -eq 'derived' -and -not $r.Found){$derivedErr.Add("${p}: $($r.Error)")}
            elseif($role -eq 'input-or-derived' -and -not $r.Found){
                if(@($n.trace.calculation_ids).Count -gt 0){$derivedErr.Add("${p}: $($r.Error)")}else{$inputErr.Add("${p}: $($r.Error)")}
            }
            if($role -eq 'derived' -and $r.Found){
                $prod=@($(if($Loaded.Producers.ContainsKey($pn)){$Loaded.Producers[$pn]}else{@()}))
                $named=@($n.trace.calculation_ids)
                if($prod.Count -gt 0 -and @($prod|Where-Object{$named -contains $_}).Count -eq 0){
                    $derivedErr.Add("$p has no producing CALC provenance")
                }
            }
        }
        foreach($cid0 in @($n.trace.calculation_ids)){
            $cid=[string]$cid0
            if(-not $Loaded.CalcIds.ContainsKey($cid)){$derivedErr.Add("unknown calculation '$cid'");continue}
            if($cid -ne 'CALC-018'){
                $outs=@($(($Loaded.CalculationRegistry.rules|Where-Object{$_.id -eq $cid}|Select-Object -First 1).outputs))
                $matched=$false
                foreach($f in $fields){
                    $fn=Normalize-MatterPath ([string]$f)
                    if($outs -contains $fn){$matched=$true;break}
                }
                if(-not $matched){$derivedErr.Add("$cid does not produce any consumed derived path on block '$($n.trace.spec_block_id)'")}
            }
        }
    }
    if($inputErr.Count -gt 0){AddFail 'ASM-04' 'INPUT_MISSING' (($inputErr|Select-Object -Unique) -join '; ')}
    if($derivedErr.Count -gt 0){AddFail 'ASM-05' 'CALCULATION_BLOCKED' (($derivedErr|Select-Object -Unique) -join '; ')}

    # ASM-06
    $blankErr=New-Object System.Collections.Generic.List[string]
    foreach($rec in $records){
        $n=$rec.Node
        if(@('manual_blank','inline_manual_blank') -notcontains [string]$n.kind){continue}
        if(-not (Has $n 'prohibited_to_populate')){$blankErr.Add("manual blank lacks prohibition flag")}
        if($n.prohibited_to_populate){
            if(-not (Has $n 'prohibited_sources') -or @($n.prohibited_sources).Count -eq 0){$blankErr.Add("prohibited manual blank lacks prohibited_sources")}
            else{
                foreach($p in @($n.prohibited_sources)){
                    $pn=Normalize-MatterPath ([string]$p)
                    if(-not $Loaded.Paths.Contains($pn)){$blankErr.Add("manual blank prohibited source '$p' is not canonical")}
                }
            }
        }
    }
    if($blankErr.Count -gt 0){AddFail 'ASM-06' 'ASSEMBLY_INCOMPLETE' (($blankErr|Select-Object -Unique) -join '; ')}

    # ASM-07
    $actual=@(Get-BlockManifest $Document)
    $expected=@($OrderManifest)
    $same=($actual.Count -eq $expected.Count)
    if($same){for($i=0;$i -lt $actual.Count;$i++){if($actual[$i] -cne $expected[$i]){$same=$false;break}}}
    if(-not $same){AddFail 'ASM-07' 'ASSEMBLY_INCOMPLETE' ("block manifest mismatch; actual=["+($actual -join ',')+"] expected=["+($expected -join ',')+"]")}

    # ASM-08
    $repeatErr=New-Object System.Collections.Generic.List[string]
    foreach($rec in $records){
        $n=$rec.Node
        if($n.kind -eq 'resolved_repeat'){
            $r=Resolve-MatterPath $Matter ([string]$n.collection_source) $null $null
            if(-not $r.Found -or (Json-Kind $r.Value) -ne 'array'){$repeatErr.Add("repeat collection '$($n.collection_source)' does not resolve to an array")}
            else{
                $src=@($r.Value); $its=@($n.iterations)
                if($src.Count -ne $its.Count){$repeatErr.Add("repeat '$($n.collection_source)' has $($its.Count) iterations for $($src.Count) source entries")}
                for($i=0;$i -lt $its.Count;$i++){if([int]$its[$i].index -ne $i){$repeatErr.Add("repeat indices are not 0..n-1");break}}
            }
        }
        foreach($p0 in @($n.trace.canonical_fields)){
            $p=[string]$p0
            if($p.Contains('[]')){
                $prefix=$p.Substring(0,$p.IndexOf('[]'))
                if($rec.RepeatCollection -ne $prefix -or $null -eq $rec.RepeatIndex){$repeatErr.Add("wildcard trace '$p' lies outside compatible repeat context")}
            }
        }
    }
    if($repeatErr.Count -gt 0){AddFail 'ASM-08' 'ASSEMBLY_INCOMPLETE' (($repeatErr|Select-Object -Unique) -join '; ')}

    # ASM-09
    $numErr=New-Object System.Collections.Generic.List[string]
    $defs=@{}; $inst=@{}
    foreach($d in @(if(Has $Document 'numbering_definitions'){$Document.numbering_definitions}else{@()})){
        $id=[string]$d.definition_id
        if($defs.ContainsKey($id)){$numErr.Add("duplicate numbering definition '$id'")}else{$defs[$id]=$d}
        $seen=@{}
        foreach($l in @($d.levels)){if($seen.ContainsKey([string]$l.level)){$numErr.Add("duplicate level $($l.level) in '$id'")}else{$seen[[string]$l.level]=$true}}
    }
    foreach($i in @(if(Has $Document 'numbering_instances'){$Document.numbering_instances}else{@()})){
        $id=[string]$i.instance_id
        if($inst.ContainsKey($id)){$numErr.Add("duplicate numbering instance '$id'")}else{$inst[$id]=$i}
        if(-not $defs.ContainsKey([string]$i.definition_id)){$numErr.Add("instance '$id' names missing definition '$($i.definition_id)'")}
        else{
            $levels=@($defs[[string]$i.definition_id].levels|ForEach-Object{[int]$_.level})
            foreach($o in @($i.level_overrides)){if($levels -notcontains [int]$o.level){$numErr.Add("instance '$id' overrides missing level $($o.level)")}}
        }
    }
    foreach($rec in $records){
        $n=$rec.Node
        if($n.kind -ne 'numbered_paragraph'){continue}
        $iid=[string]$n.numbering_instance_id
        if(-not $inst.ContainsKey($iid)){$numErr.Add("numbered paragraph names missing instance '$iid'")}
        else{
            $did=[string]$inst[$iid].definition_id
            if($defs.ContainsKey($did)){
                $levels=@($defs[$did].levels|ForEach-Object{[int]$_.level})
                if($levels -notcontains [int]$n.numbering_level){$numErr.Add("numbered paragraph level $($n.numbering_level) is not defined")}
            }
        }
    }
    if($numErr.Count -gt 0){AddFail 'ASM-09' 'SPEC_MAPPING_ERROR' (($numErr|Select-Object -Unique) -join '; ')}

    # ASM-10
    $moneyErr=New-Object System.Collections.Generic.List[string]
    foreach($rec in $records){
        $n=$rec.Node
        $isMoney=@($n.trace.rendering_primitive_ids|Where-Object{$Loaded.MoneyPrimitives -contains [string]$_}).Count -gt 0
        if(-not $isMoney){continue}
        $fields=@($n.trace.canonical_fields)
        if($fields.Count -eq 0){$moneyErr.Add("money-bearing block '$($n.trace.spec_block_id)' has no canonical field trace");continue}
        foreach($p0 in $fields){
            $p=[string]$p0
            $pn=Normalize-MatterPath $p
            if($Loaded.Roles.ContainsKey($pn) -and $Loaded.Roles[$pn] -eq 'derived'){
                $prod=@($(if($Loaded.Producers.ContainsKey($pn)){$Loaded.Producers[$pn]}else{@()}))
                if($prod.Count -gt 0 -and @($prod|Where-Object{@($n.trace.calculation_ids) -contains $_}).Count -eq 0){
                    $moneyErr.Add("derived money '$p' lacks producer calculation provenance")
                }
            }
        }
    }
    if($moneyErr.Count -gt 0){AddFail 'ASM-10' 'ASSEMBLY_INCOMPLETE' (($moneyErr|Select-Object -Unique) -join '; ')}

    # ASM-11
    $tokens=New-Object System.Collections.Generic.HashSet[string]
    foreach($rec in $records){
        $t=$rec.Node.trace
        foreach($x in @($t.spec_block_id)+@($t.canonical_fields)+@($t.calculation_ids)+@($t.validation_ids)+@($t.rendering_primitive_ids)){
            if($x){[void]$tokens.Add([string]$x)}
        }
        foreach($n in @('fragment_id','condition_source')){if((Has $t $n) -and $t.$n){[void]$tokens.Add([string]$t.$n)}}
    }
    $leaks=New-Object System.Collections.Generic.List[string]
    foreach($rec in $records){
        if($rec.Node.kind -ne 'run'){continue}
        $txt=[string]$rec.Node.text
        foreach($tok in $tokens){if($tok.Length -gt 0 -and $txt.Contains($tok)){$leaks.Add("'$tok' in printed run");break}}
    }
    if($leaks.Count -gt 0){AddFail 'ASM-11' 'ASSEMBLY_INCOMPLETE' (($leaks|Select-Object -Unique) -join '; ')}

    # ASM-12
    $keyToDoc=@{
        'option-to-purchase'='F010'; 'option-under-development'='F011';
        'completion-account-purchaser'='F050'; 'completion-account-vendor'='F055';
        'sale-proceeds-authority'='F060'
    }
    if($keyToDoc.ContainsKey([string]$Document.document_key)){
        $docId=$keyToDoc[[string]$Document.document_key]
        $proh=$Loaded.Model.'x-document-prohibitions'.PSObject.Properties[$docId].Value
        $docErr=New-Object System.Collections.Generic.List[string]
        foreach($rec in $records){
            $n=$rec.Node
            if(@($proh.forbidden_trace_document_ids) -contains [string]$n.trace.document_id){$docErr.Add("foreign trace document '$($n.trace.document_id)'")}
            foreach($p0 in @($n.trace.canonical_fields)){
                $p=[string]$p0
                foreach($pre in @(if(Has $proh 'forbidden_canonical_prefixes'){$proh.forbidden_canonical_prefixes}else{@()})){
                    if($p -eq [string]$pre -or $p.StartsWith(([string]$pre)+'.') -or $p.StartsWith(([string]$pre)+'[]')){$docErr.Add("forbidden canonical prefix '$pre' used by '$p'")}
                }
                if((Has $proh 'forbidden_canonical_paths') -and @($proh.forbidden_canonical_paths) -contains $p){$docErr.Add("forbidden canonical path '$p'")}
            }
            foreach($cid in @($n.trace.calculation_ids)){
                if((Has $proh 'forbidden_calculation_ids') -and @($proh.forbidden_calculation_ids) -contains [string]$cid){$docErr.Add("forbidden calculation '$cid'")}
            }
            if((Has $proh 'forbid_money_trace') -and $proh.forbid_money_trace){
                if(@($n.trace.rendering_primitive_ids|Where-Object{$Loaded.MoneyPrimitives -contains [string]$_}).Count -gt 0){$docErr.Add("money-bearing trace is prohibited")}
            }
            if($docId -eq 'F060' -and $n.kind -eq 'manual_blank'){
                $hard=@($(if(Has $proh 'hard_prohibited_manual_blank_ids'){$proh.hard_prohibited_manual_blank_ids}else{@()}))
                if($hard -contains [string]$n.trace.spec_block_id){
                    if(-not $n.prohibited_to_populate){$docErr.Add("F060 hard-prohibited manual blank '$($n.trace.spec_block_id)' is not protected")}
                }
            }
        }
        if(Has $proh 'forbidden_canonical_value_matches'){
            foreach($q in $proh.forbidden_canonical_value_matches.PSObject.Properties){
                $r=Resolve-MatterPath $Matter $q.Name $null $null
                if($r.Found -and @($q.Value) -contains $r.Value){$docErr.Add("forbidden matter value '$($q.Name)=$($r.Value)'")}
            }
        }
        if($docErr.Count -gt 0){AddFail 'ASM-12' 'DOCUMENT_CAPABILITY_EXCEEDED' (($docErr|Select-Object -Unique) -join '; ')}
    }

    return [pscustomobject]@{
        ok=($failures.Count -eq 0)
        failures=$failures.ToArray()
        manifest=@(Get-BlockManifest $Document)
    }
}

# ---------------------------------------------------------- renderer handoff ----

function Convert-RendererNode($v){
    if($null -eq $v){return $null}
    $kind=Json-Kind $v
    if($kind -eq 'array'){
        $a=@(); foreach($x in @($v)){$a+=,(Convert-RendererNode $x)}; return ,$a
    }
    if($kind -ne 'object'){return $v}

    $out=[ordered]@{}
    $nodeKind=$(if(Has $v 'kind'){[string]$v.kind}else{$null})
    $trace=$(if(Has $v 'trace'){$v.trace}else{$null})

    if($nodeKind -eq 'numbered_paragraph'){$out['kind']='paragraph'}
    elseif($nodeKind){$out['kind']=$nodeKind}

    if($nodeKind -and @('paragraph','numbered_paragraph','table','row') -contains $nodeKind -and $trace -and (Has $trace 'spec_block_id')){
        $out['id']=[string]$trace.spec_block_id
    }

    foreach($p in $v.PSObject.Properties){
        $n=$p.Name
        if(@('kind','trace','order') -contains $n){continue}
        if($nodeKind -eq 'document' -and @('spec_version','matter_ref') -contains $n){continue}
        if($nodeKind -eq 'numbered_paragraph' -and @('numbering_instance_id','numbering_level') -contains $n){continue}
        if(@('manual_blank','inline_manual_blank') -contains $nodeKind -and $n -eq 'prohibited_sources'){continue}
        if($nodeKind -eq 'signature_block' -and $n -eq 'signer_role'){continue}
        $cv=Convert-RendererNode $p.Value
        $out[$n]=$cv
    }
    if($nodeKind -eq 'numbered_paragraph'){
        $out['numbering']=[ordered]@{instance_id=[string]$v.numbering_instance_id;level=[int]$v.numbering_level}
    }
    if($nodeKind -eq 'document'){
        $out['metadata']=[ordered]@{
            spec_version=[string]$v.spec_version
            generation_contract_version='1.0.0'
            matter_reference=[string]$v.matter_ref
        }
    }
    return [pscustomobject]$out
}

function Emit-RendererContract($Document){
    return Convert-RendererNode $Document
}

function Format-CompactJson([string]$compact){
    $sb=New-Object System.Text.StringBuilder
    $indent=0; $inString=$false; $escape=$false
    for($i=0;$i -lt $compact.Length;$i++){
        $c=$compact[$i]
        if($inString){
            [void]$sb.Append($c)
            if($escape){$escape=$false}
            elseif($c -eq '\'){$escape=$true}
            elseif($c -eq '"'){$inString=$false}
            continue
        }
        if($c -eq '"'){$inString=$true;[void]$sb.Append($c);continue}
        switch($c){
            '{' {[void]$sb.Append('{');$indent++;[void]$sb.Append("`n"+(' '*(2*$indent)))}
            '[' {[void]$sb.Append('[');$indent++;[void]$sb.Append("`n"+(' '*(2*$indent)))}
            '}' {$indent--; if($sb.Length -gt 0 -and $sb[$sb.Length-1] -eq ' '){ } ; [void]$sb.Append("`n"+(' '*(2*$indent))+'}')}
            ']' {$indent--; [void]$sb.Append("`n"+(' '*(2*$indent))+']')}
            ',' {[void]$sb.Append(",`n"+(' '*(2*$indent)))}
            ':' {[void]$sb.Append(': ')}
            default {[void]$sb.Append($c)}
        }
    }
    $s=$sb.ToString()
    # collapse the newline inserted for empty arrays/objects
    $s=$s -replace '\{\s*\}','{}'
    $s=$s -replace '\[\s*\]','[]'
    return ($s.TrimEnd()+"`n")
}

function Resolve-CanonicalSchema($Schema,$Value,$RootSchema){
    if($null -eq $Schema){return $null}
    if(Has $Schema '$ref'){return Resolve-AssemblySchemaRef $RootSchema ([string]$Schema.'$ref')}
    if(Has $Schema 'oneOf'){
        $kind=$(if((Json-Kind $Value) -eq 'object' -and (Has $Value 'kind')){[string]$Value.kind}else{$null})
        foreach($b in @($Schema.oneOf)){
            $x=Resolve-CanonicalSchema $b $Value $RootSchema
            if($kind -and $x -and (Has $x 'properties') -and (Has $x.properties 'kind') -and
               (Has $x.properties.kind 'const') -and $x.properties.kind.const -eq $kind){return $x}
        }
        # Border and other value unions: choose the first branch whose declared type/const fits.
        foreach($b in @($Schema.oneOf)){
            $x=Resolve-CanonicalSchema $b $Value $RootSchema
            if($x -and (Has $x 'const') -and (Strict-Equal $Value $x.const)){return $x}
            if($x -and (Has $x 'type')){
                $k=Json-Kind $Value
                if(($x.type -eq $k) -or ($x.type -eq 'integer' -and $k -eq 'number')){return $x}
            }
        }
        return $Schema
    }
    return $Schema
}

function Convert-CanonicalValue($Value,$Schema,$RootSchema){
    if($null -eq $Value){return $null}
    $Schema=Resolve-CanonicalSchema $Schema $Value $RootSchema
    $kind=Json-Kind $Value
    if($kind -eq 'array'){
        $items=@()
        $itemSchema=$(if($Schema -and (Has $Schema 'items')){$Schema.items}else{$null})
        foreach($x in @($Value)){$items+=,(Convert-CanonicalValue $x $itemSchema $RootSchema)}
        return ,$items
    }
    if($kind -ne 'object'){return $Value}

    $out=[ordered]@{}
    $done=New-Object System.Collections.Generic.HashSet[string]
    if($Schema -and (Has $Schema 'properties')){
        foreach($q in $Schema.properties.PSObject.Properties){
            if(Has $Value $q.Name){
                $out[$q.Name]=Convert-CanonicalValue $Value.($q.Name) $q.Value $RootSchema
                [void]$done.Add($q.Name)
            }
        }
    }
    foreach($name in @($Value.PSObject.Properties|ForEach-Object{$_.Name}|Where-Object{-not $done.Contains($_)}|Sort-Object)){
        $out[$name]=Convert-CanonicalValue $Value.$name $null $RootSchema
    }
    return [pscustomobject]$out
}

function ConvertTo-CanonicalAssemblyJson($Loaded,$Document){
    $ordered=Convert-CanonicalValue $Document $Loaded.Model.'$defs'.document $Loaded.Model
    $compact=$ordered|ConvertTo-Json -Compress -Depth 100
    return Format-CompactJson $compact
}
