# F055 assembly helpers

# Adapted from established F050 assembly primitives.

# No purchaser-specific document logic is included.

Set-StrictMode -Version Latest

$ErrorActionPreference = "Stop"

function F055-Has($o,[string]$n){
    if($null -eq $o){return $false}
    return ($null -ne $o.PSObject.Properties[$n])
}

function F055-Get($o,[string]$n){
    if(-not (F055-Has $o $n)){throw "INPUT_MISSING: '$n' is absent"}
    $v=$o.$n
    if($null -eq $v){throw "INPUT_MISSING: '$n' is null"}
    return $v
}

function F055-Flag($Conditions,[string]$id){
    if($null -eq $Conditions -or -not $Conditions.ContainsKey($id)){throw "CONDITION_UNRESOLVED: missing result '$id'"}
    return [bool]$Conditions[$id]
}

function New-F055Trace {
    param([string]$BlockId,[string[]]$Fields=@(),[string[]]$Calcs=@(),[string[]]$Rens=@(),[string]$Condition=$null)
    $h=[ordered]@{
        document_id='F055';spec_block_id=$BlockId;canonical_fields=@($Fields);calculation_ids=@($Calcs);
        validation_ids=@();rendering_primitive_ids=@($Rens);wording_source='document_spec'
    }
    if($Condition){$h['condition_source']=$Condition}
    return [pscustomobject]$h
}

function New-F055Run {
    param([string]$BlockId,[int]$Order,[string]$Text,[string[]]$Fields=@(),[string[]]$Calcs=@(),
          [string[]]$Rens=@(),[bool]$Bold=$false,[string]$Condition=$null)
    $h=[ordered]@{kind='run';trace=(New-F055Trace $BlockId $Fields $Calcs $Rens $Condition);order=$Order;text=$Text}
    if($Bold){$h['bold']=$true}
    return [pscustomobject]$h
}

function New-F055Paragraph {
    param([string]$BlockId,[int]$Order,[object[]]$Runs,[string[]]$Fields=@(),[string[]]$Calcs=@(),
          [string[]]$Rens=@(),[string]$Style=$null,[string]$Alignment=$null,$Tabs=$null,[string]$Condition=$null)
    $h=[ordered]@{kind='paragraph';trace=(New-F055Trace $BlockId $Fields $Calcs $Rens $Condition);order=$Order;runs=@($Runs)}
    if($Style){$h['style']=$Style}
    if($Alignment){$h['alignment']=$Alignment}
    if($null -ne $Tabs){$h['tab_stops']=$Tabs}
    return [pscustomobject]$h
}

function New-F055Conditional {
    param([string]$BlockId,[int]$Order,[string]$Condition,[bool]$Included,[object[]]$Blocks=$null,[string[]]$Fields=@())
    $h=[ordered]@{
        kind='resolved_conditional';trace=(New-F055Trace $BlockId $Fields @() @() $Condition);order=$Order;
        condition_source=$Condition;outcome=$(if($Included){'included'}else{'omitted'})
    }
    if($Included){$h['blocks']=@($Blocks)}
    return [pscustomobject]$h
}

function New-F055Border([bool]$On){
    if(-not $On){return 'nil'}
    return [pscustomobject][ordered]@{style='single';size=4;color='auto';space=0}
}

function New-F055CellBorders([bool]$Top=$false,[bool]$Bottom=$false){
    return [pscustomobject][ordered]@{
        top=(New-F055Border $Top);bottom=(New-F055Border $Bottom);left='nil';right='nil'
    }
}

function New-F055Cell {
    param([string]$BlockId,[int]$Order,[int]$Width,[object[]]$Blocks,[int]$GridSpan=1,[bool]$Top=$false,[bool]$Bottom=$false)
    $h=[ordered]@{
        kind='cell';trace=(New-F055Trace $BlockId);order=$Order;width=$Width;
        borders=(New-F055CellBorders $Top $Bottom);blocks=@($Blocks)
    }
    if($GridSpan -gt 1){$h['grid_span']=$GridSpan}
    return [pscustomobject]$h
}

function New-F055Row([string]$BlockId,[int]$Order,[object[]]$Cells){
    return [pscustomobject][ordered]@{kind='row';trace=(New-F055Trace $BlockId);order=$Order;cells=@($Cells)}
}

function New-F055EmptyParagraph([string]$BlockId){
    return New-F055Paragraph $BlockId 0 @()
}

function Format-F055Money($v){
    $ci=[System.Globalization.CultureInfo]::InvariantCulture
    return ([decimal]$v).ToString('#,##0.00',$ci)
}

function Format-F055Date([string]$iso){
    $ci=[System.Globalization.CultureInfo]::InvariantCulture
    $d=[datetime]::ParseExact($iso,'yyyy-MM-dd',$ci)
    return $d.ToString('d MMMM yyyy',$ci)
}

function New-F055MoneyParagraph {
    param([string]$BlockId,[int]$Order,[string]$Path,$Value,[string[]]$Calcs=@(),[int]$Column=3,
          [bool]$Bold=$false,[string]$Prefix='$ ',[string]$Condition=$null)
    $pos=$(if($Column -eq 2){5040}else{7020})
    $r0=New-F055Run $BlockId 0 $Prefix @($Path) $Calcs @('REN-004') $false $Condition
    $r1=New-F055Run $BlockId 1 (Format-F055Money $Value) @($Path) $Calcs @('REN-001') $Bold $Condition
    $tabs=@([pscustomobject][ordered]@{position=$pos;alignment='decimal';leader='none'})
    return New-F055Paragraph $BlockId $Order @($r0,$r1) @($Path) $Calcs @('REN-001','REN-004') $null 'right' $tabs $Condition
}

function New-F055Spacer([string]$BlockId,[int]$Order,[int]$Count=1){
    return [pscustomobject][ordered]@{kind='spacer';trace=(New-F055Trace $BlockId);order=$Order;count=$Count}
}
