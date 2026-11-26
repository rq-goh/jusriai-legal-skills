# Phase 9 F010 LOCAL REFERENCE BUILDER.
# PowerShell is NOT the chosen production implementation language.
# Legal wording is explicit F010 wording. No legacy template is executed.

Set-StrictMode -Version Latest
$ErrorActionPreference='Stop'

function F010-Has($o,[string]$n){
    if($null -eq $o){return $false}
    return ($null -ne $o.PSObject.Properties[$n])
}
function F010-Get($o,[string]$n){
    if(-not (F010-Has $o $n)){throw "INPUT_MISSING: '$n' is absent"}
    $v=$o.$n
    if($null -eq $v){throw "INPUT_MISSING: '$n' is null"}
    return $v
}
function F010-Flag($Conditions,[string]$id){
    if($null -eq $Conditions -or -not $Conditions.ContainsKey($id)){throw "CONDITION_UNRESOLVED: missing result '$id'"}
    return [bool]$Conditions[$id]
}
function F010-Branch($Branches,[string]$id){
    if($null -eq $Branches -or -not $Branches.ContainsKey($id)){throw "CONDITION_UNRESOLVED: missing branch result '$id'"}
    return [string]$Branches[$id]
}
function Expand-F010Unicode([string]$s){
    return $s.Replace('{RSQ}',[string][char]0x2019).
              Replace('{LSQ}',[string][char]0x2018).
              Replace('{LDQ}',[string][char]0x201C).
              Replace('{RDQ}',[string][char]0x201D).
              Replace('{ENDASH}',[string][char]0x2013).
              Replace('{EMDASH}',[string][char]0x2014).
              Replace('{NBSP}',[string][char]0x00A0)
}
function Convert-F010IntegerWords([long]$n){
    $ones=@('zero','one','two','three','four','five','six','seven','eight','nine','ten','eleven','twelve','thirteen','fourteen','fifteen','sixteen','seventeen','eighteen','nineteen')
    $tens=@('','','twenty','thirty','forty','fifty','sixty','seventy','eighty','ninety')
    function Under1000([int]$x){
        $parts=New-Object System.Collections.Generic.List[string]
        if($x -ge 100){$parts.Add($ones[[math]::Floor($x/100)]);$parts.Add('hundred');$x=$x%100}
        if($x -ge 20){$parts.Add($tens[[math]::Floor($x/10)]);if(($x%10)-gt 0){$parts.Add($ones[$x%10])}}
        elseif($x -gt 0){$parts.Add($ones[$x])}
        return $parts.ToArray()
    }
    if($n -eq 0){return 'Zero'}
    $parts=New-Object System.Collections.Generic.List[string]
    foreach($scale in @(1000000000,1000000,1000)){
        $name=$(if($scale -eq 1000000000){'billion'}elseif($scale -eq 1000000){'million'}else{'thousand'})
        if($n -ge $scale){
            foreach($p in @(Under1000 ([int][math]::Floor($n/$scale)))){$parts.Add($p)}
            $parts.Add($name);$n=$n%$scale
        }
    }
    foreach($p in @(Under1000 ([int]$n))){$parts.Add($p)}
    $raw=($parts.ToArray() -join ' ')
    return [System.Globalization.CultureInfo]::InvariantCulture.TextInfo.ToTitleCase($raw)
}
function Format-F010Money($v){
    return ([decimal]$v).ToString('#,##0.00',[System.Globalization.CultureInfo]::InvariantCulture)
}
function Convert-F010MoneyWords($v){
    $d=[decimal]$v
    $whole=[long][math]::Floor([double]$d)
    $cents=[int][math]::Round(([double]($d-$whole))*100,0,[MidpointRounding]::AwayFromZero)
    $s=(Convert-F010IntegerWords $whole)+' Dollar'+$(if($whole -eq 1){''}else{'s'})
    if($cents -gt 0){$s+=' and '+(Convert-F010IntegerWords $cents)+' Cent'+$(if($cents -eq 1){''}else{'s'})}
    return $s
}
function Format-F010Date([string]$iso){
    $d=[datetime]::ParseExact($iso,'yyyy-MM-dd',[System.Globalization.CultureInfo]::InvariantCulture)
    return $d.ToString('d MMMM yyyy',[System.Globalization.CultureInfo]::InvariantCulture)
}
function New-F010Trace{
    param([string]$BlockId,[string[]]$Fields=@(),[string[]]$Calcs=@(),[string[]]$Rens=@(),[string]$Condition=$null,[string[]]$Validations=@())
    $h=[ordered]@{
        document_id='F010';spec_block_id=$BlockId;canonical_fields=@($Fields);calculation_ids=@($Calcs);
        validation_ids=@($Validations);rendering_primitive_ids=@($Rens);wording_source='document_spec'
    }
    if($Condition){$h['condition_source']=$Condition}
    return [pscustomobject]$h
}
function New-F010Run{
    param([string]$BlockId,[int]$Order,[string]$Text,[string[]]$Fields=@(),[string[]]$Calcs=@(),[string[]]$Rens=@(),[string]$Condition=$null,[bool]$Bold=$false,[bool]$Italic=$false)
    $h=[ordered]@{kind='run';trace=(New-F010Trace -BlockId $BlockId -Fields $Fields -Calcs $Calcs -Rens $Rens -Condition $Condition);order=$Order;text=$Text}
    if($Bold){$h['bold']=$true};if($Italic){$h['italic']=$true}
    return [pscustomobject]$h
}
function New-F010Blank{
    param([string]$BlockId,[int]$Order,[string]$Style,[Nullable[int]]$Length=$null,[string[]]$Sources=@('matter.reference'),[string]$Reason='manual completion')
    $h=[ordered]@{
        kind='inline_manual_blank';trace=(New-F010Trace -BlockId $BlockId -Fields @() -Calcs @() -Rens @('REN-051'));order=$Order;
        blank_style=$Style;prohibited_to_populate=$true;prohibited_sources=@($Sources);reason=$Reason
    }
    if($null -ne $Length){$h['length']=[int]$Length}
    return [pscustomobject]$h
}
function New-F010Paragraph{
    param([string]$BlockId,[int]$Order,[object[]]$Runs,[string]$Style=$null,[string]$Alignment=$null,[string]$Condition=$null)
    $h=[ordered]@{kind='paragraph';trace=(New-F010Trace -BlockId $BlockId -Fields @() -Calcs @() -Rens @() -Condition $Condition);order=$Order;runs=@($Runs)}
    if($Style){$h['style']=$Style};if($Alignment){$h['alignment']=$Alignment}
    return [pscustomobject]$h
}
function New-F010Numbered{
    param([string]$BlockId,[int]$Order,[object[]]$Runs,[int]$Level=0,[string]$Instance='F010-NUM-MAIN',[string]$Style='ListNumber',[string]$Condition=$null)
    $h=[ordered]@{
        kind='numbered_paragraph';trace=(New-F010Trace -BlockId $BlockId -Fields @() -Calcs @() -Rens @() -Condition $Condition);order=$Order;runs=@($Runs);
        numbering_instance_id=$Instance;numbering_level=$Level
    }
    if($Style){$h['style']=$Style}
    return [pscustomobject]$h
}
function New-F010Spacer([string]$BlockId,[int]$Order,[int]$Count=1){
    return [pscustomobject][ordered]@{kind='spacer';trace=(New-F010Trace $BlockId);order=$Order;count=$Count}
}
function New-F010Conditional{
    param([string]$BlockId,[int]$Order,[string]$Condition,[bool]$Included,[object[]]$Blocks=$null)
    $h=[ordered]@{
        kind='resolved_conditional';trace=(New-F010Trace -BlockId $BlockId -Fields @() -Calcs @() -Rens @() -Condition $Condition);order=$Order;
        condition_source=$Condition;outcome=$(if($Included){'included'}else{'omitted'})
    }
    if($Included){$h['blocks']=@($Blocks)}
    return [pscustomobject]$h
}
function New-F010Cell{
    param([string]$BlockId,[int]$Order,[int]$Width,[object[]]$Blocks)
    return [pscustomobject][ordered]@{
        kind='cell';trace=(New-F010Trace $BlockId);order=$Order;width=$Width;
        borders=[pscustomobject][ordered]@{top='nil';bottom='nil';left='nil';right='nil'};blocks=@($Blocks)
    }
}
function New-F010Row([string]$BlockId,[int]$Order,[object[]]$Cells){
    return [pscustomobject][ordered]@{kind='row';trace=(New-F010Trace $BlockId);order=$Order;cells=@($Cells)}
}
function New-F010Table([string]$BlockId,[int]$Order,[int[]]$Widths,[object[]]$Rows){
    return [pscustomobject][ordered]@{
        kind='table';trace=(New-F010Trace $BlockId);order=$Order;column_widths=@($Widths);layout='fixed';rows=@($Rows)
    }
}
function New-F010Signature{
    param([string]$BlockId,[int]$Order,[int]$Index,[string]$Role,$Table,[string]$Condition)
    return [pscustomobject][ordered]@{
        kind='signature_block';trace=(New-F010Trace -BlockId $BlockId -Fields @() -Calcs @() -Rens @() -Condition $Condition);order=$Order;form='table';
        signer_index=$Index;signer_role=$Role;signing_space_lines=0;signature_rule=$false;keep_together=$true;blocks=@($Table)
    }
}
function New-F010Repeat([string]$BlockId,[int]$Order,[string]$Collection,[object[]]$Iterations){
    return [pscustomobject][ordered]@{
        kind='resolved_repeat';trace=(New-F010Trace $BlockId);order=$Order;collection_source=$Collection;iterations=@($Iterations)
    }
}
function New-F010SignatureTable{
    param([string]$BlockId,[int]$Index,[string]$Role,$Party,[bool]$Company)
    $prefix=$(if($Role -eq 'vendor'){'vendors.entries[]'}else{'purchasers.entries[]'})
    $widths=$(if($Role -eq 'vendor'){@(4354,4673)}else{@(4361,4252)})
    $rightLabel=$(if($Role -eq 'vendor'){'Signature of Vendor'}else{'Signature of Purchaser'})
    $noLabel=$(if($Role -eq 'vendor'){'NRIC / Passport No:'}else{'NRIC / Passport No'})
    $cid=$(if($Role -eq 'vendor'){'INL-F010-015'}else{'INL-F010-016'})
    [string[]]$sources=@(($prefix+'.name'),($prefix+'.id_number'))
    $c11=New-F010Cell ($BlockId+'-R1C1') 0 $widths[0] @(
        (New-F010Paragraph $BlockId 0 @((New-F010Blank $BlockId 0 'underscore_run' 23 $sources 'witness signature'))),
        (New-F010Paragraph $BlockId 1 @((New-F010Run $BlockId 0 'Signature of Witness')))
    )
    $c12=New-F010Cell ($BlockId+'-R1C2') 1 $widths[1] @(
        (New-F010Paragraph $BlockId 0 @((New-F010Blank $BlockId 0 'underscore_run' 22 $sources 'party signature'))),
        (New-F010Paragraph $BlockId 1 @((New-F010Run $BlockId 0 $rightLabel)))
    )
    $c21=New-F010Cell ($BlockId+'-R2C1') 0 $widths[0] @((New-F010Paragraph $BlockId 0 @((New-F010Run $BlockId 0 'Name:'))))
    $r=New-Object System.Collections.Generic.List[object]
    if($Company){
        $r.Add((New-F010Run $BlockId 0 'SIGNED By ' @() @() @() $cid))
        $r.Add((New-F010Blank $BlockId 1 'underscore_run' 22 @($prefix+'.name') 'authorised signatory name'))
        $r.Add((New-F010Run $BlockId 2 ' who is duly authorized to enter into this agreement on behalf of ' @() @() @() $cid))
        $r.Add((New-F010Run $BlockId 3 ([string]$Party.name).ToUpperInvariant() @($prefix+'.name') @() @('REN-015') $cid))
    }else{
        $r.Add((New-F010Run $BlockId 0 'Name: ' @() @() @() $cid))
        $r.Add((New-F010Run $BlockId 1 ([string]$Party.name).ToUpperInvariant() @($prefix+'.name') @() @('REN-015') $cid))
    }
    $c22=New-F010Cell ($BlockId+'-R2C2') 1 $widths[1] @((New-F010Paragraph $BlockId 0 $r.ToArray()))
    $c31=New-F010Cell ($BlockId+'-R3C1') 0 $widths[0] @((New-F010Paragraph $BlockId 0 @((New-F010Run $BlockId 0 $noLabel))))
    $c32=New-F010Cell ($BlockId+'-R3C2') 1 $widths[1] @(
        (New-F010Paragraph $BlockId 0 @((New-F010Blank $BlockId 0 'open_space' $null @($prefix+'.id_number') 'identity value remains manual')))
    )
    $t=New-F010Table $BlockId 0 $widths @(
        (New-F010Row ($BlockId+'-R1') 0 @($c11,$c12)),
        (New-F010Row ($BlockId+'-R2') 1 @($c21,$c22)),
        (New-F010Row ($BlockId+'-R3') 2 @($c31,$c32))
    )
    return New-F010Signature $BlockId 0 $Index $Role $t $cid
}

$F010Static=@{
    'C02'=(Expand-F010Unicode 'The sale is subject to the "Singapore Law Society''s Conditions of Sale 1999" insofar as the same are applicable to the sale by private treaty and are not varied by or inconsistent with the terms and conditions herein.')
    'C03'=(Expand-F010Unicode 'The title will be in order and free from encumbrances on completion but the Purchaser shall not require the delivery or production of any deeds title or documents not in the Vendor{RSQ}s possession nor shall the Purchaser investigate or may any requisition or objection in respect thereof.')
    'C05'=(Expand-F010Unicode 'The Property is sold in its present state and condition on an {LDQ}as is where is{RDQ} basis and the Purchaser shall be deemed to have inspected and accepted the Property and to have full knowledge and notice of the actual state and condition of the Property as regards access repair light air road drainage and in all other respects and shall take the Property as it is and the Purchaser shall not make or raise any enquiry objection or requisition whatsoever in respect thereof.  The Purchaser shall accept the Property in the state and condition in which it shall be on completion of the sale and purchase herein and no warranty or representation on the part of the Vendor is given or is to be implied as to the area, suitability for any particular purpose, state, condition, quality or fitness of the Property whatsoever.')
    'C06LEAD'=(Expand-F010Unicode 'The sale is subject to satisfactory replies being received by the Purchaser''s solicitors to the legal requisitions sent by them to the various Government departments inclusive of the Land Transport Authority {ENDASH} Rapid Transit System, satisfactory Road and Drainage Interpretation Plans')
    'C06P'=(Expand-F010Unicode 'PROVIDED ALWAYS that and without prejudice to the generality of the aforesaid:-')
    'C06S1'=(Expand-F010Unicode 'no reply to legal requisitions shall be deemed to be unsatisfactory unless the Vendor has refused or is not able to comply with same;')
    'C06S3'=(Expand-F010Unicode 'any reply showing that a notice or an order under Section 13, 23 and 24 of the Building Control Act and/or other similar provision has been served in respect of the Property or that the Property is under investigation for structural defects or problems shall be deemed unsatisfactory;')
    'C06S4'=(Expand-F010Unicode 'any reply from the Comptroller of Property Tax, Ministry of the Environment, Land Transport Authority (Street Works), Sewerage Department or the Building & Construction Authority which discloses that the Property is affected by any notice or order which has not been complied with and which is incapable of being complied with by the Vendor or which the Vendor is unable or unwilling to comply with shall be deemed unsatisfactory.')
    'C06S6'=(Expand-F010Unicode 'any replies to legal requisitions not received by the date fixed for completion shall be deemed satisfactory.')
    'C08'=(Expand-F010Unicode 'Without prejudice to Condition 6 of the Singapore Law Society''s Conditions of Sale 1999 all payments owing to the Management Corporation or recoverable by the Management Corporation relating to the period up to and including the scheduled date of completion shall be complied with by the Vendor and at the expense of the Vendor including expenses relating to the refurbishment of the common property or the addition of any common property approved after the date hereof Provided Always That if any levies are imposed pursuant to resolutions passed prior to the scheduled date of completion herein but the sums levied are payable by regular periodic contributions (not in one lump sum) extending beyond the date fixed for completion herein then such sums shall be apportioned so that all contributions payable to the Management Corporation down to and including the date of completion shall be borne by the Vendor but all other contributions falling due after the date of completion shall be paid by the Purchaser.')
    'C09'=(Expand-F010Unicode 'The Purchaser warrants that the Purchaser is a Singapore citizen or is an "approved" person within the meaning of the provisions of the Residential Property Act who has obtained written approval from the Controller of Residential Property to purchase or acquire the Property.')
    'C11'=(Expand-F010Unicode 'If the Option is not validly exercised on or before the date hereby stipulated, the offer herein contained shall lapse and the option money paid hereunder shall be forfeited and neither party shall have any claim against the other whatsoever.')
    'C14'=(Expand-F010Unicode 'The sale and purchase of the Property shall be upon the terms and conditions herein expressly set out or incorporated and the Vendor shall not be bound by any other statement or representation made by or on behalf of the Vendor.')
    'C17'=(Expand-F010Unicode 'The Vendor or his solicitors shall deliver to the Purchasers'' solicitors the following items at least 14 days before completion:-')
    'C17A'=(Expand-F010Unicode 'this Option (original);')
    'C17B'=(Expand-F010Unicode 'Statutory Declarations in the prescribed form duly sworn by the Vendor;')
    'C17C'=(Expand-F010Unicode 'Letter confirming that the Purchaser is the original purchaser of the Property;')
    'C17D'=(Expand-F010Unicode 'Contract or other evidence of acquisition of the Property by the Vendor.')
    'C18'=(Expand-F010Unicode 'Each party shall bear the stamp duty required to be paid by that party under the prevailing law in Singapore.')
    'C19'=(Expand-F010Unicode 'In the event that the Vendor is not a resident for the purposes of the Income Tax Act (Cap 134), the Purchaser{RSQ}s solicitors shall be entitled to deduct a sum equivalent to fifteen per cent (15%) of the purchase price or any part thereof as may be payable by the Vendor for payment to the Comptroller of Income Tax.  For this purpose, the Vendor shall furnish the Purchaser with such information as may be reasonably necessary for the preparation and submission of the relevant forms to the Comptroller of income Tax.  Any amount deducted and paid to the Comptroller of Income Tax shall be treated as having discharged the Purchaser{RSQ}s obligations to pay such amount to the Vendor.')
    'C20'=(Expand-F010Unicode 'The Vendor hereby acknowledges that any withholding tax on the deposit paid to the Comptroller of Income Tax is for the settlement of the tax liabilities of the Vendor.  Accordingly in the event the deposit is required to be refunded to the Purchaser consequent to the termination or rescission of this Agreement or otherwise, the Vendor{RSQ}s liability shall be to refund the deposit in full without any deduction to take into account the withholding tax so paid to the Comptroller of Income Tax.')
    'C21'=(Expand-F010Unicode 'If required by the Purchaser, the Vendor shall give any valuer appointed by the Purchaser access to the Property once prior to completion during reasonable hours of the day and with prior appointment.')
    'C22'=(Expand-F010Unicode 'The Vendor hereby warrants that if there are any additions, alterations, extensions and/or renovation works carried out on the Property, these were carried out with the approval of the relevant authorities and all their terms and conditions have been or will be complied with by and at the Vendor{RSQ}s own expense before the date of completion and the Vendor hereby agrees that in the event of any breach of this Warranty the Purchaser may elect to rescind this Agreement by giving notice in writing thereof to the Vendor{RSQ}s solicitors whereupon the sale and purchase shall become null and void and the Vendor shall refund all moneys paid by the Purchaser hereunder but without any interest compensation or deduction whatsoever PROVIDED THAT such notice shall be given by the Purchaser before the date of completion.  Each party shall bear their own solicitors{RSQ} costs in the matter and neither party shall have any claims whatsoever against the other for costs, damages or otherwise.')
    'C23'=(Expand-F010Unicode 'Notwithstanding the completion of the sale and purchase herein the terms and conditions of this Agreement shall remain in full force and effect as between the Vendor and the Purchaser insofar as the same are not fulfilled and are capable of taking effect. The terms and conditions of this Agreement shall not merge in the Transfer of the Property by the Vendor to the Purchaser on completion of the sale and purchase herein.')
}

function Build-F010Assembly{
    param($Matter,$Conditions,$Branches,[bool[]]$VendorCompanyFlags,[bool[]]$PurchaserCompanyFlags)

    $matterObj=F010-Get $Matter 'matter';$property=F010-Get $Matter 'property'
    if([string](F010-Get $matterObj 'workflow') -ne 'option_completed'){throw 'DOCUMENT_CAPABILITY_EXCEEDED: F010 requires option_completed'}
    if([string](F010-Get $property 'occupancy') -eq 'no_top'){throw 'DOCUMENT_CAPABILITY_EXCEEDED: F010 cannot render no_top'}

    $vendors=F010-Get $Matter 'vendors';$purchasers=F010-Get $Matter 'purchasers'
    $ventries=@(F010-Get $vendors 'entries');$pentries=@(F010-Get $purchasers 'entries')
    if($VendorCompanyFlags.Count -ne $ventries.Count){throw 'CONDITION_UNRESOLVED: vendor repeat condition count mismatch'}
    if($PurchaserCompanyFlags.Count -ne $pentries.Count){throw 'CONDITION_UNRESOLVED: purchaser repeat condition count mismatch'}

    foreach($id in @(
        'COND-F010-001','COND-F010-002','COND-F010-003','COND-F010-004',
        'INL-F010-001','INL-F010-002','INL-F010-003','INL-F010-004','INL-F010-005','INL-F010-006',
        'INL-F010-007','INL-F010-008','INL-F010-009','INL-F010-010','INL-F010-011','INL-F010-012',
        'INL-F010-013','INL-F010-014'
    )){[void](F010-Flag $Conditions $id)}
    $branchC04=F010-Branch $Branches 'CHAIN-F010-C-04'
    $branchC12=F010-Branch $Branches 'CHAIN-F010-C-12'

    $sale=F010-Get $Matter 'sale';$option=F010-Get $Matter 'option';$deposit=F010-Get $Matter 'deposit'
    $completion=F010-Get $Matter 'completion';$stake=F010-Get $Matter 'stakeholder_monies';$mcst=F010-Get $Matter 'mcst'
    $sol=F010-Get (F010-Get $Matter 'solicitors') 'vendor'

    $vPlural=[bool](F010-Get $vendors 'is_plural');$pPlural=[bool](F010-Get $purchasers 'is_plural')
    $IWe=$(if($vPlural){'We'}else{'I'});$meus=$(if($vPlural){'us'}else{'me'});$myour=$(if($vPlural){'our'}else{'my'})
    $ptIWe=$(if($pPlural){'We'}else{'I'});$ptmeus=$(if($pPlural){'us'}else{'me'});$ptPurch=$(if($pPlural){'Purchasers'}else{'Purchaser'})
    $vtogether=$(if($vPlural){' together'}else{''})

    $blocks=New-Object System.Collections.Generic.List[object]
    function AddBlock($b){$b.order=$blocks.Count;$blocks.Add($b)}

    AddBlock (New-F010Paragraph 'F010-S-01' 0 @((New-F010Run 'F010-S-01' 0 'O P T I O N')) 'Title' 'center')
    AddBlock (New-F010Paragraph 'F010-S-02' 0 @((New-F010Run 'F010-S-02' 0 'TO :')) 'BodyText')
    AddBlock (New-F010Paragraph 'F010-S-03' 0 @(
        (New-F010Run 'F010-S-03' 0 ([string](F010-Get $purchasers 'names_joined')) @('purchasers.names_joined') @('CALC-024') @('REN-016'))
    ) 'BodyText')

    $pit=New-Object System.Collections.Generic.List[object]
    for($i=0;$i -lt $pentries.Count;$i++){
        $p=$pentries[$i]
        $txt=([string]$p.name).ToUpperInvariant()+' ('+[string]$p.id_type+' No. '+([string]$p.id_number).ToUpperInvariant()+')'
        $pp=New-F010Paragraph 'F010-S-04' 0 @(
            (New-F010Run 'F010-S-04' 0 $txt @('purchasers.entries[].name','purchasers.entries[].id_type','purchasers.entries[].id_number') @() @('REN-015','REN-019'))
        )
        $tb=New-F010Table 'F010-S-04' 0 @(6723) @(
            (New-F010Row 'F010-S-04-R1' 0 @((New-F010Cell 'F010-S-04-C1' 0 6723 @($pp))))
        )
        $pit.Add([pscustomobject][ordered]@{index=$i;blocks=@($tb)})
    }
    AddBlock (New-F010Repeat 'F010-S-04' 0 'purchasers.entries' $pit.ToArray())
    AddBlock (New-F010Paragraph 'F010-S-05' 0 @(
        (New-F010Run 'F010-S-05' 0 (' of '+[string]$pentries[0].address) @('purchasers.entries[0].address') @() @('REN-020'))
    ))

    $s6=New-Object System.Collections.Generic.List[object]
    if(F010-Flag $Conditions 'INL-F010-001'){$s6.Add((New-F010Run 'F010-S-06' $s6.Count 'AND / OR NOMINEE ' @('option.nominee_permitted') @() @() 'INL-F010-001'))}
    $s6.Add((New-F010Run 'F010-S-06' $s6.Count '(hereinafter'))
    if(F010-Flag $Conditions 'INL-F010-002'){$s6.Add((New-F010Run 'F010-S-06' $s6.Count ' together' @('purchasers.is_plural') @('CALC-023') @('REN-017') 'INL-F010-002'))}
    $s6.Add((New-F010Run 'F010-S-06' $s6.Count ' called "the Purchaser")'))
    AddBlock (New-F010Paragraph 'F010-S-06' 0 $s6.ToArray())

    AddBlock (New-F010Paragraph 'F010-S-07' 0 @(
        (New-F010Run 'F010-S-07' 0 ('Property : '+([string](F010-Get $property 'address')).ToUpperInvariant()) @('property.address') @() @('REN-015'))
    ))
    AddBlock (New-F010Paragraph 'F010-S-10' 0 @(
        (New-F010Run 'F010-S-10' 0 ([string](F010-Get $property 'address')).ToUpperInvariant() @('property.address') @() @('REN-015'))
    ))

    $s12='IN CONSIDERATION of the sum of Singapore Dollars '+(Convert-F010MoneyWords (F010-Get $option 'fee_amount'))+
        ' ($'+(Format-F010Money (F010-Get $option 'fee_amount'))+') received by '+$meus+' from you this day, '+$IWe+', '+
        [string](F010-Get $vendors 'names_joined')+' (hereinafter'+$vtogether+' called "the Vendor") of '+
        [string](F010-Get $vendors 'addresses_joined')+' hereby make the following offer which remains open for acceptance in the matter hereinafter stated.'
    AddBlock (New-F010Paragraph 'F010-S-12' 0 @(
        (New-F010Run 'F010-S-12' 0 $s12 @('option.fee_amount','vendors.is_plural','vendors.names_joined','vendors.addresses_joined') @('CALC-023','CALC-024','CALC-025') @('REN-001','REN-002','REN-003','REN-004','REN-016','REN-017','REN-021') 'INL-F010-003')
    ))

    $s14=$IWe+' HEREBY offer to sell to you the Property upon the terms set out below. The offer may be accepted by you signing at the portion of this Option marked "ACCEPTANCE COPY" and delivering the same duly signed together with '+
        ([int](F010-Get $deposit 'percentage'))+'% of the purchase price (the Deposit) less the Option money to '+$myour+' solicitor, '+
        [string](F010-Get $sol 'firm')+' of '+[string](F010-Get $sol 'address')+' who are authorised to acknowledge receipt of the deposit if paid within '+
        (Convert-F010IntegerWords ([long](F010-Get $option 'period_days'))).ToUpperInvariant()+' ('+[int](F010-Get $option 'period_days')+
        ') days from the date of this Option'
    $s14runs=New-Object System.Collections.Generic.List[object]
    $s14runs.Add((New-F010Run 'F010-S-14' 0 $s14 @('vendors.is_plural','deposit.percentage','solicitors.vendor.firm','solicitors.vendor.address','option.period_days') @('CALC-023') @('REN-005','REN-008','REN-017') 'INL-F010-005'))
    if(F010-Flag $Conditions 'INL-F010-004'){
        $s14runs.Add((New-F010Run 'F010-S-14' 1 (' which amount is to be held by '+$myour+' solicitors as stakeholders pending completion of the sale and purchase herein') @('stakeholder_monies.held_by_vendor_solicitors','vendors.is_plural') @('CALC-023') @('REN-017') 'INL-F010-004'))
    }
    $s14runs.Add((New-F010Run 'F010-S-14' $s14runs.Count '.'))
    AddBlock (New-F010Paragraph 'F010-S-14' 0 $s14runs.ToArray())
    AddBlock (New-F010Paragraph 'F010-S-16' 0 @((New-F010Run 'F010-S-16' 0 'TERMS OF SALE')) 'Heading2')

    $c1=New-Object System.Collections.Generic.List[object]
    $c1.Add((New-F010Run 'F010-C-01' 0 ('The sale price shall be Singapore Dollars '+(Convert-F010MoneyWords (F010-Get $sale 'price_amount'))+' ($'+(Format-F010Money (F010-Get $sale 'price_amount'))+') ') @('sale.price_amount') @() @('REN-001','REN-002','REN-003','REN-004')))
    if(F010-Flag $Conditions 'INL-F010-006'){
        $c1.Add((New-F010Run 'F010-C-01' $c1.Count 'inclusive of the furniture and fixtures as set out in the Inventory annexed hereto.' @('option.furniture_included') @() @() 'INL-F010-006'))
    }
    if(F010-Flag $Conditions 'COND-F010-001'){
        $c1.Add((New-F010Run 'F010-C-01' $c1.Count ' The Purchaser shall pay to the Vendors the Goods and Services Tax ("GST") on the sale price at the prevailing rate chargeable under the Goods and Services Act 1993 at these times:-' @('property.use_type') @() @() 'COND-F010-001'))
    }
    AddBlock (New-F010Numbered 'F010-C-01' 0 $c1.ToArray())
    $gst=@(
        (New-F010Paragraph 'F010-C-01' 0 @((New-F010Run 'F010-C-01' 0 "(a)`tGST on the option money  - when the Option is granted;")) 'BodyTextIndent3'),
        (New-F010Paragraph 'F010-C-01' 1 @((New-F010Run 'F010-C-01' 0 "(b)`tGST on the deposit  - upon exercise of the Option; and")) 'BodyTextIndent3'),
        (New-F010Numbered 'F010-C-01' 2 @((New-F010Run 'F010-C-01' 0 'GST on the balance of the purchase price  - on the Completion Date.')) 0 'F010-NUM-GST' 'ListNumber')
    )
    AddBlock (New-F010Conditional 'F010-C-01' 0 'COND-F010-001' (F010-Flag $Conditions 'COND-F010-001') $gst)

    AddBlock (New-F010Numbered 'F010-C-02' 0 @((New-F010Run 'F010-C-02' 0 $F010Static.C02)))
    AddBlock (New-F010Numbered 'F010-C-03' 0 @((New-F010Run 'F010-C-03' 0 $F010Static.C03)))

    if($branchC04 -eq 'F010-C-04.fixed_date'){
        $ending=Format-F010Date ([string](F010-Get $completion 'scheduled_date'))
        $fields=@('vendors.is_plural','completion.scheduled_date')
    }elseif($branchC04 -eq 'F010-C-04.n_weeks'){
        $ending='the day expiring '+[int](F010-Get $completion 'period_weeks')+' weeks from the date of the exercise of the Option'
        $fields=@('vendors.is_plural','completion.period_weeks')
    }else{throw "CONDITION_UNRESOLVED: unexpected C04 branch '$branchC04'"}
    $c4='The purchase shall be completed at the office of '+$myour+' solicitors or at such place as directed by '+$myour+' solicitors on '+$ending+'.'
    AddBlock (New-F010Numbered 'F010-C-04' 0 @((New-F010Run 'F010-C-04' 0 $c4 $fields @('CALC-023') @('REN-006','REN-017') 'CHAIN-F010-C-04')))

    AddBlock (New-F010Numbered 'F010-C-05' 0 @((New-F010Run 'F010-C-05' 0 $F010Static.C05)))

    $flat=([string](F010-Get $property 'building_type') -eq 'flat')
    $lead=$F010Static.C06LEAD+$(if($flat){' and a satisfactory reply from the Management Corporation (if applicable)'}else{''})+
        ' and in the event of any of the replies to such requisitions and interpretation plans being unsatisfactory, the Purchaser shall have the option to rescind the purchase herein, in which event all monies paid herein shall be refunded to the Purchaser free of interest and the Purchaser shall return to the Vendor all documents of title relating to the Property and shall withdraw or procure the withdrawal of all caveats (if any) registered against the Property by the Purchaser or by any other party in connection with the sale and purchase herein and thereafter this Agreement and the sale and purchase herein shall be deemed to be cancelled and of no effect whatsoever and save as aforesaid neither party shall have any claim or demand against the other for costs, damages, compensation or otherwise whatsoever .'
    AddBlock (New-F010Numbered 'F010-C-06' 0 @((New-F010Run 'F010-C-06' 0 $lead @('property.building_type') @() @() 'INL-F010-007')))
    AddBlock (New-F010Paragraph 'F010-C-06' 0 @((New-F010Run 'F010-C-06' 0 $F010Static.C06P)) 'BodyTextIndent3')
    $sub2='any reply from the Chief Planner, Planning Department and/or any other relevant department or authority which discloses that '+
        $(if($flat){'any part of the common property of the estate/development which the Property is comprised and/or the building in which the Property is comprised and/or '}else{''})+
        'any part of the Property is affected by a government gazette notification or intended government gazette notification or any approved road, back lane, drainage or other proposal or scheme and/or any other order or notice, whether in part or in whole, shall be deemed unsatisfactory UNLESS the reply or plan indicates that the Property will be affected by a road or drainage proposal or Government acquisition or scheme arising from a redevelopment of the Property and which has been incorporated in the current development; OR UNLESS the Road Interpretation Plan shows that the Property is affected by or marked with a line of road reserve classified as a Category 5 road;'
    $sub5='any reply from the Land Transport Authority '+[string][char]0x2013+' Rapid Transit System indicating that the Property '+
        $(if($flat){'and/or the building in which the Property is comprised '}else{''})+
        'is affected by any MRT proposal scheme or safeguarded zone shall be deemed unsatisfactory.'
    $subs=@($F010Static.C06S1,$sub2,$F010Static.C06S3,$F010Static.C06S4,$sub5,$F010Static.C06S6)
    for($j=0;$j -lt $subs.Count;$j++){

        if($j -eq 1 -or $j -eq 4){

            $subRun = New-F010Run `
                -BlockId 'F010-C-06' `
                -Order 0 `
                -Text $subs[$j] `
                -Fields @('property.building_type') `
                -Calcs @() `
                -Rens @() `
                -Condition 'INL-F010-007'

        }else{

            $subRun = New-F010Run `
                -BlockId 'F010-C-06' `
                -Order 0 `
                -Text $subs[$j]
        }

        AddBlock (
            New-F010Numbered `
                -BlockId 'F010-C-06' `
                -Order 0 `
                -Runs @($subRun) `
                -Level 1 `
                -Instance 'F010-NUM-MAIN' `
                -Style 'ListBullet2'
        )
    }
    $c7='This Agreement is conditional upon there being no acquisition or notice of intended acquisition by the government or any other competent authority affecting any part of '+
        $(if($flat){'the common property and/or any part of '}else{''})+'the Property '+
        $(if($flat){'and/or the building in which the Property is comprised '}else{''})+'before the date scheduled for completion.'
    AddBlock (New-F010Numbered 'F010-C-07' 0 @((New-F010Run 'F010-C-07' 0 $c7 @('property.building_type') @() @() 'INL-F010-008')))

    AddBlock (New-F010Conditional 'F010-C-08' 0 'COND-F010-002' (F010-Flag $Conditions 'COND-F010-002') @(
        (New-F010Numbered 'F010-C-08' 0 @((New-F010Run 'F010-C-08' 0 $F010Static.C08)))
    ))
    AddBlock (New-F010Conditional 'F010-C-09' 0 'COND-F010-003' (F010-Flag $Conditions 'COND-F010-003') @(
        (New-F010Numbered 'F010-C-09' 0 @((New-F010Run 'F010-C-09' 0 $F010Static.C09)))
    ))

    $c10='The option money of Singapore Dollars '+(Convert-F010MoneyWords (F010-Get $option 'fee_amount'))+' only ($'+
        (Format-F010Money (F010-Get $option 'fee_amount'))+') shall be treated as part payment towards the Deposit (comprising '+
        [int](F010-Get $deposit 'percentage')+'% of the purchase price) to be paid by the Vendor on exercise of this Option as aforesaid if validly exercised by the Purchaser within the stipulated period.'
    AddBlock (New-F010Numbered 'F010-C-10' 0 @(
        (New-F010Run 'F010-C-10' 0 $c10 @('option.fee_amount','deposit.percentage') @() @('REN-001','REN-002','REN-003','REN-004','REN-005'))
    ))
    AddBlock (New-F010Numbered 'F010-C-11' 0 @((New-F010Run 'F010-C-11' 0 $F010Static.C11)))

    if($branchC12 -eq 'F010-C-12.vacant'){
        $c12='The Property is sold with vacant possession to be delivered on completion of the sale and purchase herein. '
        $c12fields=@('property.occupancy')
    }elseif($branchC12 -eq 'F010-C-12.tenanted'){
        $ten=F010-Get $Matter 'tenancy'
        $c12='The Property is sold subject to the tenancy made between the Vendor and '+[string](F010-Get $ten 'tenant_name')+
            ' on the terms and conditions contained in the Tenancy Agreement dated '+(Format-F010Date ([string](F010-Get $ten 'agreement_date')))+
            ' annexed hereto to be delivered on completion of the sale and purchase herein. The Vendor agrees to transfer the Security Deposit to the Purchaser on completion. '
        $c12fields=@('property.occupancy','tenancy.tenant_name','tenancy.agreement_date')
    }else{throw "CONDITION_UNRESOLVED: unexpected C12 branch '$branchC12'"}
    AddBlock (New-F010Numbered 'F010-C-12' 0 @((New-F010Run 'F010-C-12' 0 $c12 $c12fields @() @('REN-006') 'CHAIN-F010-C-12')))

    $c13='This Option will expire within '+(Convert-F010IntegerWords ([long](F010-Get $option 'period_days'))).ToUpperInvariant()+
        ' ('+[int](F010-Get $option 'period_days')+') days from the date of this Option and will be null and void if not exercised within the said period.'
    AddBlock (New-F010Numbered 'F010-C-13' 0 @((New-F010Run 'F010-C-13' 0 $c13 @('option.period_days') @() @('REN-008'))))
    AddBlock (New-F010Numbered 'F010-C-14' 0 @((New-F010Run 'F010-C-14' 0 $F010Static.C14)))

    $c15=$IWe+' hereby confirm that '+$myour+' solicitors, Messrs '+[string](F010-Get $sol 'firm')+' have been appointed as '+
        $myour+' agent for the collection of the balance of the purchase price and any other moneys due under this Option. '+$IWe+
        ' acknowledge that payment to any mortgagee or chargee of the Property and payment to '+$myour+' solicitors or payment as directed by '+
        $myour+' solicitors shall constitute a full discharge of the payment obligations of the purchaser to '+$meus+'.'
    AddBlock (New-F010Numbered 'F010-C-15' 0 @((New-F010Run 'F010-C-15' 0 $c15 @('vendors.is_plural','solicitors.vendor.firm') @('CALC-023') @('REN-017') 'INL-F010-009')))

    $agentOn=F010-Flag $Conditions 'COND-F010-004'
    $agentPara=$null
    if($agentOn){
        $agent=F010-Get $Matter 'agent'
        $c16=$IWe+' agree to pay to '+[string](F010-Get $agent 'name')+' a commission of '+[int](F010-Get $agent 'commission_rate_percent')+
            '% of the sale price (together with GST due thereon, if payable) upon the completion of the sale and purchase herein and '+$myour+
            ' solicitors will accept this as '+$myour+' irrevocable authority to retain the commission from the sale proceeds and to pay the same directly to '+
            [string](F010-Get $agent 'name')+' on completion.'
        $agentPara=New-F010Numbered 'F010-C-16' 0 @(
            (New-F010Run 'F010-C-16' 0 $c16 @('vendors.is_plural','agent.name','agent.commission_rate_percent') @('CALC-023') @('REN-005','REN-017') 'INL-F010-010')
        )
    }
    AddBlock (New-F010Conditional 'F010-C-16' 0 'COND-F010-004' $agentOn $(if($agentOn){@($agentPara)}else{$null}))

    AddBlock (New-F010Numbered 'F010-C-17' 0 @((New-F010Run 'F010-C-17' 0 $F010Static.C17)))
    foreach($k in @('C17A','C17B','C17C','C17D')){
        AddBlock (New-F010Paragraph 'F010-C-17' 0 @((New-F010Run 'F010-C-17' 0 $F010Static[$k])) 'BodyTextIndent3')
    }
    foreach($n in 18..23){
        $key='C'+[string]$n
        AddBlock (New-F010Numbered ('F010-C-'+$n.ToString('00')) 0 @((New-F010Run ('F010-C-'+$n.ToString('00')) 0 $F010Static[$key])))
    }

    $dateSources=@('option.date','option.exercise_date','completion.scheduled_date')
    AddBlock (New-F010Paragraph 'F010-X-01' 0 @(
        (New-F010Run 'F010-X-01' 0 ('IN  WITNESS  '+$IWe+' do hereunto set '+$myour+' hands this ') @('vendors.is_plural') @('CALC-023') @('REN-017') 'INL-F010-014'),
        (New-F010Blank 'F010-X-01' 1 'open_space' $null $dateSources 'manual execution day'),
        (New-F010Run 'F010-X-01' 2 ' day of '),
        (New-F010Blank 'F010-X-01' 3 'open_space' $null $dateSources 'manual execution month')
    ))

    $vit=New-Object System.Collections.Generic.List[object]
    for($i=0;$i -lt $ventries.Count;$i++){
        $sb=New-F010SignatureTable 'F010-X-02' $i 'vendor' $ventries[$i] ([bool]$VendorCompanyFlags[$i])
        $vit.Add([pscustomobject][ordered]@{index=$i;blocks=@($sb)})
    }
    AddBlock (New-F010Repeat 'F010-X-02' 0 'vendors.entries' $vit.ToArray())

    AddBlock (New-F010Spacer 'F010-Z-ACCEPTANCE-LEAD' 0 6)
    AddBlock (New-F010Paragraph 'F010-A-01' 0 @((New-F010Run 'F010-A-01' 0 'ACCEPTANCE COPY')) 'Heading2')
    AddBlock (New-F010Paragraph 'F010-A-02' 0 @(
        (New-F010Run 'F010-A-02' 0 ('PuRCHASE OF Property AT : '+([string](F010-Get $property 'address')).ToUpperInvariant()) @('property.address') @() @('REN-015'))
    ))
    $a3=$ptIWe+' '+[string](F010-Get $purchasers 'names_joined')+' of '+[string]$pentries[0].address+' as '+$ptPurch+
        ' HEREBY ACCEPT your offer and agree to purchase the Property on the terms and conditions contained in this Option to Purchase.  '
    AddBlock (New-F010Paragraph 'F010-A-03' 0 @(
        (New-F010Run 'F010-A-03' 0 $a3 @('purchasers.is_plural','purchasers.names_joined','purchasers.entries[0].address') @('CALC-023','CALC-024') @('REN-016','REN-017','REN-020') 'INL-F010-012')
    ))

    AddBlock (New-F010Paragraph 'F010-A-04' 0 @(
        (New-F010Run 'F010-A-04' 0 'We enclose our cheque for the balance of the Deposit amounting to $ '),
        (New-F010Run 'F010-A-04' 1 (Format-F010Money (F010-Get $deposit 'amount_payable_on_exercise')) @('deposit.amount_payable_on_exercise') @('CALC-006') @('REN-001','REN-004')),
        (New-F010Run 'F010-A-04' 2 ' in favour of '),
        (New-F010Blank 'F010-A-04' 3 'underscore_run' 25 @('solicitors.vendor.firm','vendors.names_joined') 'manual cheque payee')
    ))

    AddBlock (New-F010Paragraph 'F010-A-05' 0 @(
        (New-F010Run 'F010-A-05' 0 ('The solicitor acting for '+$ptmeus+' in the purchase of the Property is ') @('purchasers.is_plural') @('CALC-023') @('REN-017') 'INL-F010-013'),
        (New-F010Blank 'F010-A-05' 1 'underscore_run' 13 @('solicitors.purchaser.firm') 'manual purchaser solicitor name'),
        (New-F010Run 'F010-A-05' 2 ' of '),
        (New-F010Blank 'F010-A-05' 3 'underscore_run' 46 @('solicitors.purchaser.address') 'manual purchaser solicitor address'),
        (New-F010Run 'F010-A-05' 4 '.')
    ))

    AddBlock (New-F010Paragraph 'F010-A-06' 0 @(
        (New-F010Run 'F010-A-06' 0 'Dated this '),
        (New-F010Blank 'F010-A-06' 1 'open_space' $null $dateSources 'manual acceptance day'),
        (New-F010Run 'F010-A-06' 2 ' day of '),
        (New-F010Blank 'F010-A-06' 3 'open_space' $null $dateSources 'manual acceptance month'),
        (New-F010Run 'F010-A-06' 4 ' '),
        (New-F010Blank 'F010-A-06' 5 'open_space' $null $dateSources 'manual acceptance year'),
        (New-F010Run 'F010-A-06' 6 '.')
    ))

    $ait=New-Object System.Collections.Generic.List[object]
    for($i=0;$i -lt $pentries.Count;$i++){
        $sb=New-F010SignatureTable 'F010-A-07' $i 'purchaser' $pentries[$i] ([bool]$PurchaserCompanyFlags[$i])
        $ait.Add([pscustomobject][ordered]@{index=$i;blocks=@($sb)})
    }
    AddBlock (New-F010Repeat 'F010-A-07' 0 'purchasers.entries' $ait.ToArray())

    $ndefs=@(
        [pscustomobject][ordered]@{
            kind='numbering_definition';trace=(New-F010Trace 'F010-NDEF-MAIN');order=0;definition_id='F010-NDEF-MAIN';
            levels=@(
                [pscustomobject][ordered]@{level=0;format='decimal';text_pattern='%1.';start_at=1;indent=709;hanging_indent=567;alignment='left'},
                [pscustomobject][ordered]@{level=1;format='decimal';text_pattern='%1.%2.';start_at=1;indent=792;hanging_indent=225;alignment='left'}
            )
        },
        [pscustomobject][ordered]@{
            kind='numbering_definition';trace=(New-F010Trace 'F010-NDEF-GST');order=1;definition_id='F010-NDEF-GST';
            levels=@([pscustomobject][ordered]@{level=0;format='lower_letter';text_pattern='(%1)';start_at=3;indent=1444;hanging_indent=735;alignment='left'})
        }
    )
    $ninst=@(
        [pscustomobject][ordered]@{kind='numbering_instance';trace=(New-F010Trace 'F010-NUM-MAIN');order=0;instance_id='F010-NUM-MAIN';definition_id='F010-NDEF-MAIN';level_overrides=@()},
        [pscustomobject][ordered]@{kind='numbering_instance';trace=(New-F010Trace 'F010-NUM-GST');order=1;instance_id='F010-NUM-GST';definition_id='F010-NDEF-GST';level_overrides=@()}
    )
    $fp=New-F010Paragraph 'F010-FOOTER' 0 @((New-F010Run 'F010-FOOTER' 0 'F010 Option To Purchase')) 'Footer'
    $footer=[pscustomobject][ordered]@{kind='footer';trace=(New-F010Trace 'F010-FOOTER');order=0;blocks=@($fp);is_empty=$false}
    $section=[pscustomobject][ordered]@{
        kind='section';trace=(New-F010Trace 'F010-SECTION-01');order=0;
        page_width=11907;page_height=16840;margin_top=1440;margin_bottom=1440;margin_left=1440;margin_right=1440;
        footer=$footer;blocks=$blocks.ToArray()
    }
    return [pscustomobject][ordered]@{
        kind='document';trace=(New-F010Trace 'F010-DOCUMENT');order=0;document_key='option-to-purchase';
        title='F010 Option To Purchase';base_styles='legacy-f010-v1';spec_version='1.0.0';matter_ref=[string](F010-Get $matterObj 'reference');
        required_styles=@('Title','BodyText','BodyText2','BodyTextIndent3','ListNumber','ListBullet2','Heading2','Footer');
        numbering_definitions=$ndefs;numbering_instances=$ninst;sections=@($section)
    }
}
