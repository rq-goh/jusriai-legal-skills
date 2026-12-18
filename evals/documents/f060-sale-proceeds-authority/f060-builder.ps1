Set-StrictMode -Version Latest
$ErrorActionPreference='Stop'

function F060-Has($o,[string]$n){
    if($null -eq $o){return $false}
    return ($null -ne $o.PSObject.Properties[$n])
}
function F060-Get($o,[string]$n){
    if(-not (F060-Has $o $n)){throw "INPUT_MISSING: '$n' is absent"}
    $v=$o.$n
    if($null -eq $v){throw "INPUT_MISSING: '$n' is null"}
    if($v -is [string] -and $v.Length -eq 0){throw "INPUT_MISSING: '$n' is empty"}
    return $v
}
function New-F060Trace {
    param([string]$BlockId,[string[]]$Fields=@(),[string[]]$Calcs=@(),[string[]]$Rens=@(),[string[]]$Vals=@())
    return [pscustomobject][ordered]@{
        document_id='F060';spec_block_id=$BlockId;canonical_fields=@($Fields);calculation_ids=@($Calcs);
        validation_ids=@($Vals);rendering_primitive_ids=@($Rens);wording_source='document_spec'
    }
}
function New-F060Run {
    param([string]$BlockId,[int]$Order,[string]$Text,[string[]]$Fields=@(),[string[]]$Calcs=@(),[string[]]$Rens=@(),[bool]$Bold=$false,[bool]$Preserve=$false)
    $h=[ordered]@{kind='run';trace=(New-F060Trace -BlockId $BlockId -Fields $Fields -Calcs $Calcs -Rens $Rens);order=$Order;text=$Text}
    if($Bold){$h['bold']=$true};if($Preserve){$h['preserve_verbatim']=$true};return [pscustomobject]$h
}
function New-F060Paragraph {
    param([string]$BlockId,[int]$Order,[object[]]$Runs,[string[]]$Fields=@(),[string[]]$Calcs=@(),[string[]]$Rens=@(),[string]$Style=$null,[string]$Alignment=$null,$Borders=$null)
    $h=[ordered]@{kind='paragraph';trace=(New-F060Trace -BlockId $BlockId -Fields $Fields -Calcs $Calcs -Rens $Rens);order=$Order;runs=@($Runs)}
    if($Style){$h['style']=$Style};if($Alignment){$h['alignment']=$Alignment};if($null -ne $Borders){$h['borders']=$Borders};return [pscustomobject]$h
}
function New-F060Spacer {
    param([string]$BlockId,[int]$Order,[int]$Count)
    return [pscustomobject][ordered]@{kind='spacer';trace=(New-F060Trace -BlockId $BlockId -Rens @('REN-031'));order=$Order;count=$Count}
}
function New-F060ManualBlank {
    param([string]$BlockId,[int]$Order,[string]$Label,[string]$BlankStyle,[int]$Length=0,[bool]$Prohibited=$false,[string[]]$ProhibitedSources=@(),[string]$Reason=$null,[string]$BoundValue=$null)
    if($Prohibited -and -not [string]::IsNullOrEmpty($BoundValue)){throw "SPEC_MAPPING_ERROR: '$BlockId' is a hard-prohibited F060 manual blank and cannot receive a bound value"}
    $rens=$(if($Prohibited){@('REN-014')}else{@('REN-012')})
    $h=[ordered]@{kind='manual_blank';trace=(New-F060Trace -BlockId $BlockId -Rens $rens);order=$Order;label=$Label;blank_style=$BlankStyle;prohibited_to_populate=$Prohibited}
    if($BlankStyle -eq 'underscore_run'){$h['length']=$Length}
    if($Prohibited){$h['prohibited_sources']=@($ProhibitedSources);$h['reason']=$(if($Reason){$Reason}else{'F060 payment and banking details are completed manually and must never be populated by automation.'})}
    return [pscustomobject]$h
}
function Format-F060Date([string]$IsoDate){
    $ci=[System.Globalization.CultureInfo]::InvariantCulture
    $d=[datetime]::ParseExact($IsoDate,'yyyy-MM-dd',$ci)
    return $d.ToString('d MMMM yyyy',$ci)
}
function New-F060BannerBorders {
    return [pscustomobject][ordered]@{
        top=[pscustomobject][ordered]@{style='thinThickSmallGap';size=24;color='auto';space=1}
        bottom=[pscustomobject][ordered]@{style='thickThinSmallGap';size=24;color='auto';space=0}
    }
}
function Build-F060Assembly {
    param($Matter)
    if($null -eq $Matter){throw 'INPUT_MISSING: matter is required'}
    $matterObj=F060-Get $Matter 'matter';$matterRef=[string](F060-Get $matterObj 'reference')
    $vendorsObj=F060-Get $Matter 'vendors';$vendors=@(F060-Get $vendorsObj 'entries')
    if($vendors.Count -lt 1){throw 'INPUT_MISSING: vendors.entries requires at least one vendor'}
    $joined=[string](F060-Get $vendorsObj 'names_joined')
    foreach($v in $vendors){[void](F060-Get $v 'name');[void](F060-Get $v 'address')}
    $property=F060-Get $Matter 'property';$propertyAddress=[string](F060-Get $property 'address')
    $completion=F060-Get $Matter 'completion';$completionDate=[string](F060-Get $completion 'scheduled_date')
    $solicitors=F060-Get $Matter 'solicitors';$vendorSol=F060-Get $solicitors 'vendor'
    $solFirm=[string](F060-Get $vendorSol 'firm');$solAddress=[string](F060-Get $vendorSol 'address');$solContact=[string](F060-Get $vendorSol 'contact_name')
    $firstAddress=[string](F060-Get $vendors[0] 'address');$enDash=[char]0x2013

    $blocks=New-Object System.Collections.Generic.List[object];$o=0
    $r=New-F060Run -BlockId 'F060-H-01' -Order 0 -Text $joined -Fields @('vendors.names_joined') -Calcs @('CALC-024') -Rens @('REN-016','REN-028','REN-039') -Bold $true
    $blocks.Add((New-F060Paragraph -BlockId 'F060-H-01' -Order $o -Runs @($r) -Fields @('vendors.names_joined') -Calcs @('CALC-024') -Rens @('REN-016','REN-028','REN-039') -Alignment 'center' -Borders (New-F060BannerBorders)));$o++
    $r=New-F060Run -BlockId 'F060-H-02' -Order 0 -Text $firstAddress -Fields @('vendors.entries[0].address') -Rens @('REN-020','REN-022','REN-024','REN-028','REN-039') -Bold $true -Preserve $true
    $blocks.Add((New-F060Paragraph -BlockId 'F060-H-02' -Order $o -Runs @($r) -Fields @('vendors.entries[0].address') -Rens @('REN-020','REN-022','REN-024','REN-028','REN-039') -Alignment 'center' -Borders (New-F060BannerBorders)));$o++
    $blocks.Add((New-F060Spacer 'F060-Z-01' $o 2));$o++
    $blocks.Add((New-F060ManualBlank -BlockId 'F060-L-01' -Order $o -Label 'Date: ' -BlankStyle 'open_space'));$o++
    $blocks.Add((New-F060Spacer 'F060-Z-02' $o 1));$o++
    $r=New-F060Run -BlockId 'F060-L-03' -Order 0 -Text $solFirm -Fields @('solicitors.vendor.firm');$blocks.Add((New-F060Paragraph -BlockId 'F060-L-03' -Order $o -Runs @($r) -Fields @('solicitors.vendor.firm') -Alignment 'left'));$o++
    $r=New-F060Run -BlockId 'F060-L-04' -Order 0 -Text $solAddress -Fields @('solicitors.vendor.address') -Rens @('REN-020','REN-022') -Preserve $true;$blocks.Add((New-F060Paragraph -BlockId 'F060-L-04' -Order $o -Runs @($r) -Fields @('solicitors.vendor.address') -Rens @('REN-020','REN-022') -Alignment 'left'));$o++
    $blocks.Add((New-F060Spacer 'F060-Z-03' $o 1));$o++
    $r=New-F060Run -BlockId 'F060-L-06' -Order 0 -Text ('Attention To : '+$solContact.ToUpperInvariant()) -Fields @('solicitors.vendor.contact_name') -Rens @('REN-015');$blocks.Add((New-F060Paragraph -BlockId 'F060-L-06' -Order $o -Runs @($r) -Fields @('solicitors.vendor.contact_name') -Rens @('REN-015')));$o++
    $blocks.Add((New-F060Spacer 'F060-Z-04' $o 1));$o++
    $r=New-F060Run -BlockId 'F060-L-08' -Order 0 -Text 'Dear Sirs';$blocks.Add((New-F060Paragraph -BlockId 'F060-L-08' -Order $o -Runs @($r)));$o++
    $blocks.Add((New-F060Spacer 'F060-Z-05' $o 1));$o++
    $r=New-F060Run -BlockId 'F060-S-01' -Order 0 -Text 'AUTHORISATION FOR PAYMENT OF SALE PROCEEDS FROM ' -Rens @('REN-028') -Bold $true -Preserve $true;$blocks.Add((New-F060Paragraph -BlockId 'F060-S-01' -Order $o -Runs @($r) -Rens @('REN-028')));$o++
    $r=New-F060Run -BlockId 'F060-S-02' -Order 0 -Text ('SALE OF '+$propertyAddress.ToUpperInvariant()) -Fields @('property.address') -Rens @('REN-015','REN-022','REN-028') -Bold $true -Preserve $true;$blocks.Add((New-F060Paragraph -BlockId 'F060-S-02' -Order $o -Runs @($r) -Fields @('property.address') -Rens @('REN-015','REN-022','REN-028')));$o++
    $blocks.Add((New-F060Spacer 'F060-Z-06' $o 1));$o++
    $body1='We refer to the completion of the sale of our Property scheduled to take place on '+(Format-F060Date $completionDate)+'.';$r=New-F060Run -BlockId 'F060-B-01' -Order 0 -Text $body1 -Fields @('completion.scheduled_date') -Rens @('REN-006','REN-018');$blocks.Add((New-F060Paragraph -BlockId 'F060-B-01' -Order $o -Runs @($r) -Fields @('completion.scheduled_date') -Rens @('REN-006','REN-018')));$o++
    $blocks.Add((New-F060Spacer 'F060-Z-07' $o 1));$o++
    $r=New-F060Run -BlockId 'F060-B-02' -Order 0 -Text 'We hereby instruct and authorise you to pay the balance of the sale proceeds into the following bank account -';$blocks.Add((New-F060Paragraph -BlockId 'F060-B-02' -Order $o -Runs @($r)));$o++
    $blocks.Add((New-F060Spacer 'F060-Z-08' $o 1));$o++
    $blocks.Add((New-F060ManualBlank -BlockId 'F060-P-01' -Order $o -Label 'Name of Bank: ' -BlankStyle 'underscore_run' -Length 57 -Prohibited $true -ProhibitedSources @('loan_redemptions.entries[].mortgagee_name')));$o++
    $blocks.Add((New-F060Spacer 'F060-Z-09' $o 1));$o++
    $blocks.Add((New-F060ManualBlank -BlockId 'F060-P-02' -Order $o -Label 'Name of Account Holder: ' -BlankStyle 'underscore_run' -Length 48 -Prohibited $true -ProhibitedSources @('vendors.entries[].name','vendors.names_joined')));$o++
    $blocks.Add((New-F060Spacer 'F060-Z-10' $o 1));$o++
    $blocks.Add((New-F060ManualBlank -BlockId 'F060-P-03' -Order $o -Label 'Bank Account No: ' -BlankStyle 'underscore_run' -Length 54 -Prohibited $true -ProhibitedSources @('loan_redemptions.entries[].mortgagee_rcb_no','loan_redemptions.entries[].mortgagee_file_reference')));$o++
    $blocks.Add((New-F060Spacer 'F060-Z-11' $o 1));$o++
    $r=New-F060Run -BlockId 'F060-B-03' -Order 0 -Text 'OR';$blocks.Add((New-F060Paragraph -BlockId 'F060-B-03' -Order $o -Runs @($r) -Style 'Heading2'));$o++
    $blocks.Add((New-F060Spacer 'F060-Z-12' $o 1));$o++
    $r=New-F060Run -BlockId 'F060-B-04' -Order 0 -Text 'We hereby instruct and authorise the payment of the balance sale proceeds by cheque made payable to -';$blocks.Add((New-F060Paragraph -BlockId 'F060-B-04' -Order $o -Runs @($r)));$o++
    $blocks.Add((New-F060Spacer 'F060-Z-13' $o 1));$o++
    $blocks.Add((New-F060ManualBlank -BlockId 'F060-P-04' -Order $o -Label 'Name on Cheque: ' -BlankStyle 'underscore_run' -Length 53 -Prohibited $true -ProhibitedSources @('vendors.entries[].name','vendors.names_joined')));$o++
    $blocks.Add((New-F060Spacer 'F060-Z-14' $o 1));$o++
    $r=New-F060Run -BlockId 'F060-B-05' -Order 0 -Text ('And the person authorised to collect the cheque from your office is '+[string]$enDash+' ') -Preserve $true;$blocks.Add((New-F060Paragraph -BlockId 'F060-B-05' -Order $o -Runs @($r)));$o++
    $blocks.Add((New-F060Spacer 'F060-Z-15' $o 1));$o++
    $blocks.Add((New-F060ManualBlank -BlockId 'F060-P-05' -Order $o -Label 'Name of Person Collecting Cheque: ' -BlankStyle 'underscore_run' -Length 40 -Prohibited $true -ProhibitedSources @('vendors.entries[].name','purchasers.entries[].name','solicitors.vendor.contact_name','solicitors.purchaser.contact_name','agent.name')));$o++
    $blocks.Add((New-F060Spacer 'F060-Z-16' $o 2));$o++
    $r=New-F060Run -BlockId 'F060-B-06' -Order 0 -Text 'Thank You,';$blocks.Add((New-F060Paragraph -BlockId 'F060-B-06' -Order $o -Runs @($r)));$o++
    $blocks.Add((New-F060Spacer 'F060-Z-17' $o 1));$o++

    $iterations=New-Object System.Collections.Generic.List[object]
    for($i=0;$i -lt $vendors.Count;$i++){
        $name=[string](F060-Get $vendors[$i] 'name')
        $nameRun=New-F060Run -BlockId 'F060-X-01' -Order 0 -Text $name -Fields @('vendors.entries[].name') -Rens @('REN-023','REN-025')
        $namePara=New-F060Paragraph -BlockId 'F060-X-01' -Order 0 -Runs @($nameRun) -Fields @('vendors.entries[].name') -Rens @('REN-023','REN-025')
        $sig=[pscustomobject][ordered]@{kind='signature_block';trace=(New-F060Trace -BlockId 'F060-X-01' -Fields @('vendors.entries[].name') -Rens @('REN-023','REN-025'));order=0;form='paragraphs';signer_index=$i;signer_role='vendor';signing_space_lines=3;signature_rule=$false;blocks=@($namePara)}
        $iterations.Add([pscustomobject][ordered]@{index=$i;blocks=@($sig)})
    }
    $blocks.Add([pscustomobject][ordered]@{kind='resolved_repeat';trace=(New-F060Trace -BlockId 'F060-X-01' -Fields @('vendors.entries') -Rens @('REN-023','REN-025'));order=$o;collection_source='vendors.entries';iterations=$iterations.ToArray()})

    $footerText='F060 '+[string]$enDash+' Letter of Authority to Vendors Solicitors (regarding payment of sale proceeds)'
    $footerRun=New-F060Run -BlockId 'F060-FOOTER' -Order 0 -Text $footerText -Rens @('REN-040')
    $footerPara=New-F060Paragraph -BlockId 'F060-FOOTER' -Order 0 -Runs @($footerRun) -Rens @('REN-040') -Style 'Footer'
    $footer=[pscustomobject][ordered]@{kind='footer';trace=(New-F060Trace -BlockId 'F060-FOOTER' -Rens @('REN-040'));order=0;blocks=@($footerPara);is_empty=$false}
    $section=[pscustomobject][ordered]@{kind='section';trace=(New-F060Trace -BlockId 'F060-SECTION-01' -Rens @('REN-040'));order=0;page_width=11909;page_height=16834;margin_top=1440;margin_bottom=1440;margin_left=1728;margin_right=1728;footer=$footer;blocks=$blocks.ToArray()}
    return [pscustomobject][ordered]@{kind='document';trace=(New-F060Trace -BlockId 'F060-DOCUMENT');order=0;document_key='sale-proceeds-authority';title="F060 - Client's Authority for payment of sale proceeds";base_styles='legacy-f060-v1';spec_version='1.0.0';matter_ref=$matterRef;required_styles=@('Normal','Heading2','Footer');sections=@($section)}
}
