Set-StrictMode -Version Latest
$ErrorActionPreference='Stop'

function F050-Has($o,[string]$n){
    if($null -eq $o){return $false}
    return ($null -ne $o.PSObject.Properties[$n])
}
function F050-Get($o,[string]$n){
    if(-not (F050-Has $o $n)){throw "INPUT_MISSING: '$n' is absent"}
    $v=$o.$n
    if($null -eq $v){throw "INPUT_MISSING: '$n' is null"}
    return $v
}
function F050-Flag($Conditions,[string]$id){
    if($null -eq $Conditions -or -not $Conditions.ContainsKey($id)){throw "CONDITION_UNRESOLVED: missing result '$id'"}
    return [bool]$Conditions[$id]
}
function New-F050Trace {
    param([string]$BlockId,[string[]]$Fields=@(),[string[]]$Calcs=@(),[string[]]$Rens=@(),[string]$Condition=$null)
    $h=[ordered]@{
        document_id='F050';spec_block_id=$BlockId;canonical_fields=@($Fields);calculation_ids=@($Calcs);
        validation_ids=@();rendering_primitive_ids=@($Rens);wording_source='document_spec'
    }
    if($Condition){$h['condition_source']=$Condition}
    return [pscustomobject]$h
}
function New-F050Run {
    param([string]$BlockId,[int]$Order,[string]$Text,[string[]]$Fields=@(),[string[]]$Calcs=@(),
          [string[]]$Rens=@(),[bool]$Bold=$false,[string]$Condition=$null)
    $h=[ordered]@{kind='run';trace=(New-F050Trace $BlockId $Fields $Calcs $Rens $Condition);order=$Order;text=$Text}
    if($Bold){$h['bold']=$true}
    return [pscustomobject]$h
}
function New-F050Paragraph {
    param([string]$BlockId,[int]$Order,[object[]]$Runs,[string[]]$Fields=@(),[string[]]$Calcs=@(),
          [string[]]$Rens=@(),[string]$Style=$null,[string]$Alignment=$null,$Tabs=$null,[string]$Condition=$null)
    $h=[ordered]@{kind='paragraph';trace=(New-F050Trace $BlockId $Fields $Calcs $Rens $Condition);order=$Order;runs=@($Runs)}
    if($Style){$h['style']=$Style}
    if($Alignment){$h['alignment']=$Alignment}
    if($null -ne $Tabs){$h['tab_stops']=$Tabs}
    return [pscustomobject]$h
}
function New-F050Conditional {
    param([string]$BlockId,[int]$Order,[string]$Condition,[bool]$Included,[object[]]$Blocks=$null,[string[]]$Fields=@())
    $h=[ordered]@{
        kind='resolved_conditional';trace=(New-F050Trace $BlockId $Fields @() @() $Condition);order=$Order;
        condition_source=$Condition;outcome=$(if($Included){'included'}else{'omitted'})
    }
    if($Included){$h['blocks']=@($Blocks)}
    return [pscustomobject]$h
}
function New-F050Border([bool]$On){
    if(-not $On){return 'nil'}
    return [pscustomobject][ordered]@{style='single';size=4;color='auto';space=0}
}
function New-F050CellBorders([bool]$Top=$false,[bool]$Bottom=$false){
    return [pscustomobject][ordered]@{
        top=(New-F050Border $Top);bottom=(New-F050Border $Bottom);left='nil';right='nil'
    }
}
function New-F050Cell {
    param([string]$BlockId,[int]$Order,[int]$Width,[object[]]$Blocks,[int]$GridSpan=1,[bool]$Top=$false,[bool]$Bottom=$false)
    $h=[ordered]@{
        kind='cell';trace=(New-F050Trace $BlockId);order=$Order;width=$Width;
        borders=(New-F050CellBorders $Top $Bottom);blocks=@($Blocks)
    }
    if($GridSpan -gt 1){$h['grid_span']=$GridSpan}
    return [pscustomobject]$h
}
function New-F050Row([string]$BlockId,[int]$Order,[object[]]$Cells){
    return [pscustomobject][ordered]@{kind='row';trace=(New-F050Trace $BlockId);order=$Order;cells=@($Cells)}
}
function New-F050EmptyParagraph([string]$BlockId){
    return New-F050Paragraph $BlockId 0 @()
}
function Format-F050Money($v){
    $ci=[System.Globalization.CultureInfo]::InvariantCulture
    return ([decimal]$v).ToString('#,##0.00',$ci)
}
function Format-F050Date([string]$iso){
    $ci=[System.Globalization.CultureInfo]::InvariantCulture
    $d=[datetime]::ParseExact($iso,'yyyy-MM-dd',$ci)
    return $d.ToString('d MMMM yyyy',$ci)
}
function New-F050MoneyParagraph {
    param([string]$BlockId,[int]$Order,[string]$Path,$Value,[string[]]$Calcs=@(),[int]$Column=3,
          [bool]$Bold=$false,[string]$Prefix='$ ',[string]$Condition=$null)
    $pos=$(if($Column -eq 2){5040}else{7020})
    $r0=New-F050Run $BlockId 0 $Prefix @($Path) $Calcs @('REN-004') $false $Condition
    $r1=New-F050Run $BlockId 1 (Format-F050Money $Value) @($Path) $Calcs @('REN-001') $Bold $Condition
    $tabs=@([pscustomobject][ordered]@{position=$pos;alignment='decimal';leader='none'})
    return New-F050Paragraph $BlockId $Order @($r0,$r1) @($Path) $Calcs @('REN-001','REN-004') $null 'right' $tabs $Condition
}
function New-F050Spacer([string]$BlockId,[int]$Order,[int]$Count=1){
    return [pscustomobject][ordered]@{kind='spacer';trace=(New-F050Trace $BlockId);order=$Order;count=$Count}
}
function Get-F050Days($line){
    return ([int](F050-Get $line 'first_partial_numerator')+[int](F050-Get $line 'final_partial_numerator'))
}

function Build-F050Assembly {
    param($Matter,$Conditions)

    $matterObj=F050-Get $Matter 'matter'
    $ref=[string](F050-Get $matterObj 'reference')
    $property=F050-Get $Matter 'property'
    $sale=F050-Get $Matter 'sale'
    $deposit=F050-Get $Matter 'deposit'
    $gst=F050-Get $Matter 'gst'
    $app=F050-Get $Matter 'apportionments'
    $ca=F050-Get $Matter 'completion_account'
    $pca=F050-Get $ca 'purchaser'
    $mcst=F050-Get $Matter 'mcst'

    $gstOn=F050-Flag $Conditions 'COND-F050-001'
    $tenOn=F050-Flag $Conditions 'COND-F050-002'
    [void](F050-Flag $Conditions 'COND-F050-003')
    $mcstOn=F050-Flag $Conditions 'COND-F050-004'
    $ptMonthsOn=F050-Flag $Conditions 'INL-F050-001'
    $mMonthsOn=F050-Flag $Conditions 'INL-F050-002'

    $w=@(4428,2430,2385)
    $rows=New-Object System.Collections.Generic.List[object]

    $rows.Add((New-F050Row 'F050-R-01' 0 @(
        (New-F050Cell 'F050-R-01-C1' 0 $w[0] @((New-F050Paragraph 'F050-R-01' 0 @((New-F050Run 'F050-R-01' 0 'Sale Price'))))),
        (New-F050Cell 'F050-R-01-C2' 1 $w[1] @((New-F050EmptyParagraph 'F050-R-01-C2'))),
        (New-F050Cell 'F050-R-01-C3' 2 $w[2] @((New-F050MoneyParagraph 'F050-R-01' 0 'sale.price_amount' (F050-Get $sale 'price_amount') @() 3 $false '$')))
    )))

    $rows.Add((New-F050Row 'F050-R-02' 1 @(
        (New-F050Cell 'F050-R-02-C1' 0 $w[0] @((New-F050EmptyParagraph 'F050-R-02-C1'))),
        (New-F050Cell 'F050-R-02-C2' 1 $w[1] @((New-F050EmptyParagraph 'F050-R-02-C2'))),
        (New-F050Cell 'F050-R-02-C3' 2 $w[2] @((New-F050EmptyParagraph 'F050-R-02-C3')))
    )))

    $gstLabel=New-F050Paragraph 'F050-R-03' 0 @(
        (New-F050Run 'F050-R-03' 0 'ADD ' @() @() @() $true 'COND-F050-001'),
        (New-F050Run 'F050-R-03' 1 'GST payable on Commercial Property$' @() @() @() $false 'COND-F050-001')
    ) @('property.use_type') @() @() $null $null $null 'COND-F050-001'

    $gstAmount=$null
    if($gstOn){
        $gstAmount=New-F050MoneyParagraph 'F050-R-03' 0 'gst.amount' (F050-Get $gst 'amount') @('CALC-008') 3 $false '$' 'COND-F050-001'
    }

    $rows.Add((New-F050Row 'F050-R-03' 2 @(
        (New-F050Cell 'F050-R-03-C1' 0 $w[0] @(
            (New-F050Conditional 'F050-R-03' 0 'COND-F050-001' $gstOn $(if($gstOn){@($gstLabel)}else{$null}) @('property.use_type'))
        )),
        (New-F050Cell 'F050-R-03-C2' 1 $w[1] @((New-F050EmptyParagraph 'F050-R-03-C2'))),
        (New-F050Cell 'F050-R-03-C3' 2 $w[2] @(
            (New-F050Conditional 'F050-R-03' 0 'COND-F050-001' $gstOn $(if($gstOn){@($gstAmount)}else{$null}) @('property.use_type'))
        ))
    )))

    $rows.Add((New-F050Row 'F050-R-04' 3 @(
        (New-F050Cell 'F050-R-04-C1' 0 $w[0] @((New-F050Paragraph 'F050-R-04' 0 @((New-F050Run 'F050-R-04' 0 'LESS'))))),
        (New-F050Cell 'F050-R-04-C2' 1 $w[1] @((New-F050EmptyParagraph 'F050-R-04-C2'))),
        (New-F050Cell 'F050-R-04-C3' 2 $w[2] @((New-F050EmptyParagraph 'F050-R-04-C3')))
    )))

    $rows.Add((New-F050Row 'F050-R-05' 4 @(
        (New-F050Cell 'F050-R-05-C1' 0 $w[0] @(
            (New-F050Paragraph 'F050-R-05' 0 @((New-F050Run 'F050-R-05' 0 'Deposit Paid (Option Fee + Amount paid on exercise of Option)')))
        )),
        (New-F050Cell 'F050-R-05-C2' 1 $w[1] @(
            (New-F050MoneyParagraph 'F050-R-05' 0 'deposit.total_amount' (F050-Get $deposit 'total_amount') @('CALC-007') 2 $false '$ ')
        )),
        (New-F050Cell 'F050-R-05-C3' 2 $w[2] @((New-F050EmptyParagraph 'F050-R-05-C3')))
    )))

    $rows.Add((New-F050Row 'F050-R-06' 5 @(
        (New-F050Cell 'F050-R-06-C1' 0 $w[0] @((New-F050EmptyParagraph 'F050-R-06-C1'))),
        (New-F050Cell 'F050-R-06-C2' 1 $w[1] @((New-F050EmptyParagraph 'F050-R-06-C2'))),
        (New-F050Cell 'F050-R-06-C3' 2 $w[2] @((New-F050EmptyParagraph 'F050-R-06-C3')))
    )))

    $r7aLabel=$null;$r7bLabel=$null;$r7aAmt=$null;$r7bAmt=$null
    if($tenOn){
        $tenancy=F050-Get $Matter 'tenancy'
        $rent=F050-Get $app 'rent'
        $r7aLabel=New-F050Paragraph 'F050-R-07a' 0 @(
            (New-F050Run 'F050-R-07a' 0 'Transfer of Tenancy Deposit' @() @() @() $false 'COND-F050-002')
        ) @() @() @() $null $null $null 'COND-F050-002'
        $rentText='Apportionment of Rental from '+(Format-F050Date ([string](F050-Get $app 'start_date')))+' to '+(Format-F050Date ([string](F050-Get $rent 'end_date')))+' @ $'+(Format-F050Money (F050-Get $tenancy 'monthly_rent_amount'))+' per month'
        $r7bLabel=New-F050Paragraph 'F050-R-07b' 0 @(
            (New-F050Run 'F050-R-07b' 0 $rentText @(
                'apportionments.start_date','apportionments.rent.end_date','tenancy.monthly_rent_amount'
            ) @('CALC-009','CALC-010','CALC-011') @('REN-001','REN-004','REN-006') $false 'COND-F050-003')
        ) @() @() @() $null $null $null 'COND-F050-003'
        $r7aAmt=New-F050MoneyParagraph 'F050-R-07a' 0 'tenancy.security_deposit_amount' (F050-Get $tenancy 'security_deposit_amount') @() 2 $false '$ ' 'COND-F050-002'
        $r7bAmt=New-F050MoneyParagraph 'F050-R-07b' 0 'apportionments.rent.amount' (F050-Get $rent 'amount') @('CALC-013') 2 $false '$ ' 'COND-F050-003'
    }

    $rows.Add((New-F050Row 'F050-R-07' 6 @(
        (New-F050Cell 'F050-R-07-C1' 0 $w[0] @(
            (New-F050Conditional 'F050-R-07a' 0 'COND-F050-002' $tenOn $(if($tenOn){@($r7aLabel)}else{$null}) @('property.occupancy')),
            (New-F050Conditional 'F050-R-07b' 1 'COND-F050-003' $tenOn $(if($tenOn){@($r7bLabel)}else{$null}) @('property.occupancy'))
        ) 1 $false $true),
        (New-F050Cell 'F050-R-07-C2' 1 $w[1] @(
            (New-F050Conditional 'F050-R-07a' 0 'COND-F050-002' $tenOn $(if($tenOn){@($r7aAmt)}else{$null}) @('property.occupancy')),
            (New-F050Conditional 'F050-R-07b' 1 'COND-F050-003' $tenOn $(if($tenOn){@($r7bAmt)}else{$null}) @('property.occupancy'))
        ) 1 $false $true),
        (New-F050Cell 'F050-R-07-C3' 2 $w[2] @((New-F050EmptyParagraph 'F050-R-07-C3')) 1 $false $true)
    )))

    $rows.Add((New-F050Row 'F050-R-08' 7 @(
        (New-F050Cell 'F050-R-08-C1' 0 $w[0] @((New-F050EmptyParagraph 'F050-R-08-C1')) 1 $true $false),
        (New-F050Cell 'F050-R-08-C2' 1 $w[1] @((New-F050EmptyParagraph 'F050-R-08-C2')) 1 $true $false),
        (New-F050Cell 'F050-R-08-C3' 2 $w[2] @(
            (New-F050MoneyParagraph 'F050-R-08' 0 'completion_account.purchaser.price_less_credits' (F050-Get $pca 'price_less_credits') @('CALC-022') 3 $false '$ ')
        ) 1 $true $false)
    )))

    $rows.Add((New-F050Row 'F050-R-09' 8 @(
        (New-F050Cell 'F050-R-09-C1' 0 $w[0] @((New-F050Paragraph 'F050-R-09' 0 @((New-F050Run 'F050-R-09' 0 'ADD'))))),
        (New-F050Cell 'F050-R-09-C2' 1 $w[1] @((New-F050EmptyParagraph 'F050-R-09-C2'))),
        (New-F050Cell 'F050-R-09-C3' 2 $w[2] @((New-F050EmptyParagraph 'F050-R-09-C3')))
    )))

    $pt=F050-Get $app 'property_tax'
    $ptDays=Get-F050Days $pt
    $ptRuns=New-Object System.Collections.Generic.List[object]
    $ptRuns.Add((New-F050Run 'F050-R-10' 0 ('from '+(Format-F050Date ([string](F050-Get $app 'start_date')))+' to '+(Format-F050Date ([string](F050-Get $pt 'end_date')))+' (') @(
        'apportionments.start_date','apportionments.property_tax.end_date'
    ) @('CALC-009','CALC-010') @('REN-006')))
    $ri=1
    if($ptMonthsOn){
        $ptRuns.Add((New-F050Run 'F050-R-10' $ri (([string](F050-Get $pt 'whole_months'))+' months ') @(
            'apportionments.property_tax.whole_months'
        ) @('CALC-012') @() $false 'INL-F050-001'))
        $ri++
    }
    $rate=([decimal](F050-Get $property 'tax_rate_percent')).ToString('0.00',[System.Globalization.CultureInfo]::InvariantCulture)
    $suffix=([string]$ptDays)+' days) @  '+$rate+' % pa on IRAS Annual Value of $'+(Format-F050Money (F050-Get $property 'annual_value'))+' (at $'+(Format-F050Money (F050-Get $pt 'monthly_amount'))+' per month)'
    $ptRuns.Add((New-F050Run 'F050-R-10' $ri $suffix @(
        'apportionments.property_tax.first_partial_numerator',
        'apportionments.property_tax.final_partial_numerator',
        'property.tax_rate_percent','property.annual_value','apportionments.property_tax.monthly_amount'
    ) @('CALC-011','CALC-012') @('REN-001','REN-004','REN-005')))

    $ptLabel=@(
        (New-F050Paragraph 'F050-R-10' 0 @((New-F050Run 'F050-R-10' 0 'Apportionment of Property Tax'))),
        (New-F050Paragraph 'F050-R-10' 1 $ptRuns.ToArray() @(
            'apportionments.start_date','apportionments.property_tax.end_date',
            'apportionments.property_tax.whole_months',
            'apportionments.property_tax.first_partial_numerator',
            'apportionments.property_tax.final_partial_numerator',
            'property.tax_rate_percent','property.annual_value','apportionments.property_tax.monthly_amount'
        ) @('CALC-009','CALC-010','CALC-011','CALC-012') @('REN-001','REN-004','REN-005','REN-006'))
    )

    $rows.Add((New-F050Row 'F050-R-10' 9 @(
        (New-F050Cell 'F050-R-10-C1' 0 ($w[0]+$w[1]) $ptLabel 2),
        (New-F050Cell 'F050-R-10-C3' 1 $w[2] @(
            (New-F050MoneyParagraph 'F050-R-10' 0 'apportionments.property_tax.amount' (F050-Get $pt 'amount') @('CALC-014') 3 $false '$ ')
        ))
    )))

    $maintLabel=$null;$maintAmt=$null
    if($mcstOn){
        $mp=F050-Get $app 'maintenance'
        $mDays=Get-F050Days $mp
        $mRuns=New-Object System.Collections.Generic.List[object]
        $mRuns.Add((New-F050Run 'F050-R-11' 0 ('from '+(Format-F050Date ([string](F050-Get $app 'start_date')))+' to '+(Format-F050Date ([string](F050-Get $mp 'end_date')))+' (') @(
            'apportionments.start_date','apportionments.maintenance.end_date'
        ) @('CALC-009','CALC-010') @('REN-006') $false 'COND-F050-004'))
        $mi=1
        if($mMonthsOn){
            $mRuns.Add((New-F050Run 'F050-R-11' $mi (([string](F050-Get $mp 'whole_months'))+' months ') @(
                'apportionments.maintenance.whole_months'
            ) @('CALC-012') @() $false 'INL-F050-002'))
            $mi++
        }
        $ms=([string]$mDays)+' days) @ $'+(Format-F050Money (F050-Get $mcst 'monthly_maintenance_amount'))+' per month'
        $mRuns.Add((New-F050Run 'F050-R-11' $mi $ms @(
            'apportionments.maintenance.first_partial_numerator',
            'apportionments.maintenance.final_partial_numerator',
            'mcst.monthly_maintenance_amount'
        ) @('CALC-011','CALC-012') @('REN-001','REN-004') $false 'COND-F050-004'))
        $maintLabel=@(
            (New-F050Paragraph 'F050-R-11' 0 @(
                (New-F050Run 'F050-R-11' 0 'Apportionment of Maintenance Fees (including Sinking Fund)' @() @() @() $false 'COND-F050-004')
            ) @() @() @() $null $null $null 'COND-F050-004'),
            (New-F050Paragraph 'F050-R-11' 1 $mRuns.ToArray() @(
                'apportionments.start_date','apportionments.maintenance.end_date',
                'apportionments.maintenance.whole_months',
                'apportionments.maintenance.first_partial_numerator',
                'apportionments.maintenance.final_partial_numerator',
                'mcst.monthly_maintenance_amount'
            ) @('CALC-009','CALC-010','CALC-011','CALC-012') @('REN-001','REN-004','REN-006') $null $null $null 'COND-F050-004')
        )
        $maintAmt=New-F050MoneyParagraph 'F050-R-11' 0 'apportionments.maintenance.amount' (F050-Get $mp 'amount') @('CALC-015') 3 $false '$ ' 'COND-F050-004'
    }

    $rows.Add((New-F050Row 'F050-R-11' 10 @(
        (New-F050Cell 'F050-R-11-C1' 0 ($w[0]+$w[1]) @(
            (New-F050Conditional 'F050-R-11' 0 'COND-F050-004' $mcstOn $maintLabel @('mcst.subject_to_mcst'))
        ) 2 $false $true),
        (New-F050Cell 'F050-R-11-C3' 1 $w[2] @(
            (New-F050Conditional 'F050-R-11' 0 'COND-F050-004' $mcstOn $(if($mcstOn){@($maintAmt)}else{$null}) @('mcst.subject_to_mcst'))
        ) 1 $false $true)
    )))

    $rows.Add((New-F050Row 'F050-R-12' 11 @(
        (New-F050Cell 'F050-R-12-C1' 0 ($w[0]+$w[1]) @(
            (New-F050Paragraph 'F050-R-12' 0 @((New-F050Run 'F050-R-12' 0 'Balance payable by Purchaser on Completion')))
        ) 2 $true $true),
        (New-F050Cell 'F050-R-12-C3' 1 $w[2] @(
            (New-F050MoneyParagraph 'F050-R-12' 0 'completion_account.purchaser.balance_payable' (F050-Get $pca 'balance_payable') @('CALC-022') 3 $true '$ ')
        ) 1 $true $true)
    )))

    $table=[pscustomobject][ordered]@{
        kind='table';trace=(New-F050Trace 'F050-T-01');order=4;column_widths=$w;layout='fixed';
        default_borders=[pscustomobject][ordered]@{
            top=(New-F050Border $true);bottom=(New-F050Border $true);left=(New-F050Border $true);right=(New-F050Border $true)
        };
        rows=$rows.ToArray()
    }

    $header=[pscustomobject][ordered]@{
        kind='header';trace=(New-F050Trace 'F050-HEADER');order=0;blocks=@();is_empty=$true
    }
    $fr=New-F050Run 'F050-FOOTER' 0 'F050 - Completion Account to Purchaser' @() @() @('REN-040')
    $fp=New-F050Paragraph 'F050-FOOTER' 0 @($fr) @() @() @('REN-040') 'Footer'
    $footer=[pscustomobject][ordered]@{
        kind='footer';trace=(New-F050Trace 'F050-FOOTER' @() @() @('REN-040'));order=0;blocks=@($fp);is_empty=$false
    }

    $blocks=@(
        (New-F050Paragraph 'F050-H-01' 0 @((New-F050Run 'F050-H-01' 0 'COMPLETION ACCOUNT RELATING TO SALE OF')) @() @() @() 'Title'),
        (New-F050Paragraph 'F050-H-02' 1 @() @() @() @() 'Title'),
        (New-F050Paragraph 'F050-H-03' 2 @(
            (New-F050Run 'F050-H-03' 0 ([string](F050-Get $property 'address')) @('property.address'))
        ) @('property.address') @() @() 'Title'),
        (New-F050Spacer 'F050-H-04' 3 1),
        $table,
        (New-F050Spacer 'F050-Z-TRAILING' 5 1)
    )

    $section=[pscustomobject][ordered]@{
        kind='section';trace=(New-F050Trace 'F050-SECTION-01' @() @() @('REN-040'));order=0;
        page_width=11907;page_height=16840;margin_top=1440;margin_bottom=1440;margin_left=1440;margin_right=1440;
        header=$header;footer=$footer;blocks=$blocks
    }

    return [pscustomobject][ordered]@{
        kind='document';trace=(New-F050Trace 'F050-DOCUMENT');order=0;
        document_key='completion-account-purchaser';title='F050 - Completion Account to Purchaser';
        base_styles='legacy-f050-v1';spec_version='1.0.0';matter_ref=$ref;
        required_styles=@('Title','Header','Heading2','Heading3','Heading4','Footer');sections=@($section)
    }
}
