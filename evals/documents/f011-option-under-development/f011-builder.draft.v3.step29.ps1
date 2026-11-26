# Phase 7d F011 REFERENCE BUILDER, implementation draft.
# Wording source: legacy/document-families/f011-option-under-development/docx/f011.docx
# Source DOCX SHA256: 0d537527312fee7f423dee3140113f274bbb64ba32033c12382171a5b69c2d23
# This emits an assembly model, not a DOCX. Visual numbering verification is pending.
# The F010 builder is a STRUCTURE-only reference. No F010 wording is present.
# Phase 7d F011 LOCAL REFERENCE BUILDER.
# PowerShell is NOT the chosen production implementation language.
# Legal wording below is extracted from the F011 legacy DOCX. No legacy template is executed.

Set-StrictMode -Version Latest
$ErrorActionPreference='Stop'

function F011-Has($o,[string]$n){
    if($null -eq $o){return $false}
    return ($null -ne $o.PSObject.Properties[$n])
}
function F011-Get($o,[string]$n){
    if(-not (F011-Has $o $n)){throw "INPUT_MISSING: '$n' is absent"}
    $v=$o.$n
    if($null -eq $v){throw "INPUT_MISSING: '$n' is null"}
    return $v
}
function F011-Flag($Conditions,[string]$id){
    if($null -eq $Conditions -or -not $Conditions.ContainsKey($id)){throw "CONDITION_UNRESOLVED: missing result '$id'"}
    return [bool]$Conditions[$id]
}
function F011-Branch($Branches,[string]$id){
    if($null -eq $Branches -or -not $Branches.ContainsKey($id)){throw "CONDITION_UNRESOLVED: missing branch result '$id'"}
    return [string]$Branches[$id]
}
function Expand-F011Unicode([string]$s){
    return $s.Replace('{RSQ}',[string][char]0x2019).
              Replace('{LSQ}',[string][char]0x2018).
              Replace('{LDQ}',[string][char]0x201C).
              Replace('{RDQ}',[string][char]0x201D).
              Replace('{ENDASH}',[string][char]0x2013).
              Replace('{EMDASH}',[string][char]0x2014).
              Replace('{NBSP}',[string][char]0x00A0)
}
function Convert-F011IntegerWords([long]$n){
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
function Format-F011Money($v){
    return ([decimal]$v).ToString('#,##0.00',[System.Globalization.CultureInfo]::InvariantCulture)
}
function Convert-F011MoneyWords($v){
    $d=[decimal]$v
    $whole=[long][decimal]::Truncate($d)
    $cents=[int][decimal]::Round((($d-[decimal]$whole)*100),0,[MidpointRounding]::AwayFromZero)
    $s=(Convert-F011IntegerWords $whole)+' Dollar'+$(if($whole -eq 1){''}else{'s'})
    if($cents -gt 0){$s+=' and '+(Convert-F011IntegerWords $cents)+' Cent'+$(if($cents -eq 1){''}else{'s'})}
    return $s
}
function Format-F011Date([string]$iso){
    $d=[datetime]::ParseExact($iso,'yyyy-MM-dd',[System.Globalization.CultureInfo]::InvariantCulture)
    return $d.ToString('d MMMM yyyy',[System.Globalization.CultureInfo]::InvariantCulture)
}
function New-F011Trace{
    param([string]$BlockId,[string[]]$Fields=@(),[string[]]$Calcs=@(),[string[]]$Rens=@(),[string]$Condition=$null,[string[]]$Validations=@())
    $h=[ordered]@{
        document_id='F011';spec_block_id=$BlockId;canonical_fields=@($Fields);calculation_ids=@($Calcs);
        validation_ids=@($Validations);rendering_primitive_ids=@($Rens);wording_source='document_spec'
    }
    if($Condition){$h['condition_source']=$Condition}
    return [pscustomobject]$h
}
function New-F011Run{
    param([string]$BlockId,[int]$Order,[string]$Text,[string[]]$Fields=@(),[string[]]$Calcs=@(),[string[]]$Rens=@(),[string]$Condition=$null,[bool]$Bold=$false,[bool]$Italic=$false)
    $h=[ordered]@{kind='run';trace=(New-F011Trace -BlockId $BlockId -Fields $Fields -Calcs $Calcs -Rens $Rens -Condition $Condition);order=$Order;text=$Text}
    if($Bold){$h['bold']=$true};if($Italic){$h['italic']=$true}
    return [pscustomobject]$h
}
function New-F011Blank{
    param([string]$BlockId,[int]$Order,[string]$Style,[Nullable[int]]$Length=$null,[string[]]$Sources=@('matter.reference'),[string]$Reason='manual completion')
    $h=[ordered]@{
        kind='inline_manual_blank';trace=(New-F011Trace -BlockId $BlockId -Fields @() -Calcs @() -Rens @('REN-051'));order=$Order;
        blank_style=$Style;prohibited_to_populate=$true;prohibited_sources=@($Sources);reason=$Reason
    }
    if($null -ne $Length){$h['length']=[int]$Length}
    return [pscustomobject]$h
}
function New-F011Paragraph{
    param([string]$BlockId,[int]$Order,[object[]]$Runs,[string]$Style=$null,[string]$Alignment=$null,[string]$Condition=$null)
    $h=[ordered]@{kind='paragraph';trace=(New-F011Trace -BlockId $BlockId -Fields @() -Calcs @() -Rens @() -Condition $Condition);order=$Order;runs=@($Runs)}
    if($Style){$h['style']=$Style};if($Alignment){$h['alignment']=$Alignment}
    return [pscustomobject]$h
}
function New-F011Numbered{
    param([string]$BlockId,[int]$Order,[object[]]$Runs,[int]$Level=0,[string]$Instance='F011-NUM-MAIN',[string]$Style='ListNumber',[string]$Condition=$null)
    $h=[ordered]@{
        kind='numbered_paragraph';trace=(New-F011Trace -BlockId $BlockId -Fields @() -Calcs @() -Rens @() -Condition $Condition);order=$Order;runs=@($Runs);
        numbering_instance_id=$Instance;numbering_level=$Level
    }
    if($Style){$h['style']=$Style}
    return [pscustomobject]$h
}
function New-F011Spacer([string]$BlockId,[int]$Order,[int]$Count=1){
    return [pscustomobject][ordered]@{kind='spacer';trace=(New-F011Trace $BlockId);order=$Order;count=$Count}
}
function New-F011Conditional{
    param([string]$BlockId,[int]$Order,[string]$Condition,[bool]$Included,[object[]]$Blocks=$null)
    $h=[ordered]@{
        kind='resolved_conditional';trace=(New-F011Trace -BlockId $BlockId -Fields @() -Calcs @() -Rens @() -Condition $Condition);order=$Order;
        condition_source=$Condition;outcome=$(if($Included){'included'}else{'omitted'})
    }
    if($Included){$h['blocks']=@($Blocks)}
    return [pscustomobject]$h
}
function New-F011Cell{
    param([string]$BlockId,[int]$Order,[int]$Width,[object[]]$Blocks)
    return [pscustomobject][ordered]@{
        kind='cell';trace=(New-F011Trace $BlockId);order=$Order;width=$Width;
        borders=[pscustomobject][ordered]@{top='nil';bottom='nil';left='nil';right='nil'};blocks=@($Blocks)
    }
}
function New-F011Row([string]$BlockId,[int]$Order,[object[]]$Cells){
    return [pscustomobject][ordered]@{kind='row';trace=(New-F011Trace $BlockId);order=$Order;cells=@($Cells)}
}
function New-F011Table([string]$BlockId,[int]$Order,[int[]]$Widths,[object[]]$Rows){
    return [pscustomobject][ordered]@{
        kind='table';trace=(New-F011Trace $BlockId);order=$Order;column_widths=@($Widths);layout='fixed';rows=@($Rows)
    }
}
function New-F011Signature{
    param([string]$BlockId,[int]$Order,[int]$Index,[string]$Role,$Table,[string]$Condition)
    return [pscustomobject][ordered]@{
        kind='signature_block';trace=(New-F011Trace -BlockId $BlockId -Fields @() -Calcs @() -Rens @() -Condition $Condition);order=$Order;form='table';
        signer_index=$Index;signer_role=$Role;signing_space_lines=0;signature_rule=$false;keep_together=$true;blocks=@($Table)
    }
}
function New-F011Repeat([string]$BlockId,[int]$Order,[string]$Collection,[object[]]$Iterations){
    return [pscustomobject][ordered]@{
        kind='resolved_repeat';trace=(New-F011Trace $BlockId);order=$Order;collection_source=$Collection;iterations=@($Iterations)
    }
}

$script:F011Source=@{
    'S01'='O P T I O N'
    'S02'='TO:'
    'S04'='of «PurAdd» '
    'S05'='«IF NomineeType = "Yes"»AND / OR NOMINEE «END IF»(hereinafter«IF PurNumber > 1» together«END IF» called "the Purchaser")'
    'S06'='Property : «PropAdd:LIKE THIS»'
    'S07'='(hereinafter called "the Property")'
    'S09'='IN CONSIDERATION of the sum of Singapore Dollars «OptionAmt:Nine Dollars and Twelve Cents» ($«OptionAmt:9,999.00») only received by «IF VenNumber = 1»me«ELSE»us«END IF» from you this day,«IF VenNumber = 1» I«ELSE» We«END IF», «VENNAMECOMP» (hereinafter «IF VenNumber > 1»together«END IF» called "the Vendor") of «VenAdd» hereby make the following offer which remains open for acceptance in the matter hereinafter stated.'
    'S11'='«IF VenNumber = 1»I«ELSE»We«END IF» HEREBY offer to sell to you the Property upon the terms set out below.  The offer may be accepted by you signing at the portion of this Option marked "ACCEPTANCE COPY" and delivering the same duly signed together with «OptionPercentage:9999»% of the purchase price (“the Deposit”) less the Option money to «IF VenNumber = 1»my«ELSE»our«END IF» solicitor, «VenSolFirm» of «VenSolAdd» who are authorised to acknowledge receipt of the deposit if paid within «OptionPeriod:NINE» («OptionPeriod:9999») days from the date of this Option«IF OptionStakeholdingType = "Yes"» which amount will be held by «IF VenNumber = 1»my«ELSE»our«END IF» solicitors as stakeholders pending completion of the sale and purchase herein«END IF».'
    'S12'='TERMS OF SALE'
    'C02'='The sale is subject to the "Singapore Law Society''s Conditions of Sale 1999" insofar as the same are applicable to the sale by private treaty and are not varied by or inconsistent with the terms and conditions herein.'
    'C03'='The title will be in order and free from encumbrances on completion but the Purchaser shall not require the delivery or production of any deeds title or documents not in the Vendor’’s possession nor shall the Purchaser investigate or may any requisition or objection in respect thereof.'
    'C04'='The sale and purchase herein is by way of an assignment of all the Vendor’’s rights, title, estate and interest in and arising from the Sale and Purchase Agreement dated «DevSaleAgreementDate:15 June 1990» (hereinafter called “the Original Agreement”) entered into between «DevName» (hereinafter called “the Developer”) and the Vendor; and all the Vendor’’s rights title estate and interest of and in the Property; and all other benefits of the Original Agreement.  The Vendor shall, upon the Purchaser’’s request, obtain a fresh Sale and Purchase Agreement for the Property to be entered into between the Developer and the Purchaser.  All administrative fees and legal costs, including GST, for the fresh Sale and Purchase Agreement shall be borne by the Purchaser.  '
    'C05'='The purchase shall be completed at the office of the Vendor’’s solicitors or at such place as directed by the Vendor’’s solicitors on «IF ANSWERED(CompletionDateScheduled)»«CompletionDateScheduled»«ELSE»the day expiring «CompletionPeriod:9999» weeks from the date of the exercise of the Option«END IF»; and the balance of the purchase price, less the amount that is remaining unpaid to the Developer under the Original Agreement, shall be paid to the Vendor’’s solicitors or as directed by the Vendor’’s solicitors on completion.'
    'C06'='Any delay in the delivery or procurement of the fresh Sale and Purchase Agreement by the Developer or the Vendor which is caused by the Purchaser’’s refusal or failure to comply with the requirements imposed by the Developer for issuing the fresh Sale and Purchase Agreement or failure to return the fresh Sale and Purchase Agreement duly executed by the Purchaser at least seven (7) days before the date of completion shall not be a ground of delay or refusal to complete the sale and purchase herein PROVIDED THAT the fresh Sale and Purchase Agreement shall be forwarded to the Purchaser’’s Solicitors at least fourteen (14) days before the date of completion.'
    'C07'='The sale is subject to satisfactory replies being received by the Purchaser''s solicitors to the legal requisitions sent to the Government departments (including the Land Transport Authority – Rapid Transit System) and to satisfactory Road and Drainage Interpretation Plans. In the event any reply to these requisitions and/or the Road and Drainage Interpretation Pans are unsatisfactory, the Purchaser shall have the option to rescind the purchase herein; in which event all monies paid shall be refunded to the Purchaser free of interest. The Purchaser shall return to the Vendor all documents of title relating to the Property and shall withdraw or procure the withdrawal of all caveats (if any) registered against the Property by the Purchaser or by any other party in connection with the sale and purchase herein. Whereupon this Agreement and the sale and purchase herein shall be deemed to be cancelled and of no effect whatsoever; and save as aforesaid, neither party shall have any claim or demand against the other for costs, damages, compensation or otherwise whatsoever.'
    'C07-lead'='PROVIDED ALWAYS that, and without prejudice to the generality of the aforesaid:-'
    'C08'='The option money of Singapore Dollars «OptionAmt:Nine Dollars and Twelve Cents» only («OptionAmt:9,999.00») shall be treated as part payment towards the Deposit if validly exercised by the Purchaser within the stipulated period.'
    'C09'='If the Option is not validly exercised on or before the expiry date as hereby stipulated, the offer herein contained shall lapse and the Vendor shall be entitled to forfeit the option money paid hereunder; and neither party shall have any claim against the other whatsoever.'
    'C10'='The Property «IF PropVacancy = "No TOP"»will be delivered in accordance with, and is sold subject to, the terms contained in the Original Agreement entered into between the Vendor and the Developers. «ELSE IF PropVacancy = "Vacant"»is sold with vacant possession to be delivered on completion. «ELSE IF PropVacancy = "Tenanted"»is sold subject to the existing Tenancy between the Vendor and «TenantName» on the terms and conditions contained in the Tenancy Agreement dated «TenantAgreementDate» annexed hereto. The Vendor agrees to transfer the Security Deposit to the Purchaser on completion.«END IF»'
    'C11'='This Option will expire within «OptionPeriod:NINE» («OptionPeriod:9999») days from the date of the Option and will be null and void if not exercised within the said period.'
    'C12'='The sale and purchase of the Property is subject only to the terms and conditions herein expressly set out or incorporated and the Vendor shall not be bound by any other statement or representation made by or on behalf of the Vendor.'
    'C13'='The Vendor hereby confirms that the Vendor’’s solicitors, Messrs «VenSolFirm» have been appointed as the Vendor’’s agent for the collection of the balance of the purchase price and any other moneys due under this Option.  The Vendor acknowledges that payment to any mortgagee or chargee of the Property and payment to the Vendor’’s solicitors or payment as directed by the Vendor’’s solicitors shall constitute a full discharge of the payment obligations of the Purchaser.'
    'C14'='The Vendor agree to pay to «AgentName» a commission of «AgentCommissionRate:99»% of the sale price (together with GST due thereon, if payable) upon the completion of the sale and purchase herein and the Vendor’’s solicitors will accept this as the Vendor’’s irrevocable authority to retain the commission from the sale proceeds and to pay the same directly to «AgentName» on completion.'
    'C15'='The Vendor or his solicitors shall deliver to the Purchasers'' solicitors the following on completion:-'
    'C16'='There shall be no adjustment in the purchase price herein in the event that the area of the Property is found to be different on final survey.'
    'C17'='Copies of all architect''s certificates of completion of work under the Original Agreement, and receipts of payment of progress payments issued by the Developer will be furnished to the Purchaser''s solicitors at least three weeks before the date fixed for completion herein.'
    'C18'='The Vendor shall be liable for progress installments due to the Developer pursuant to notices issued by the Developer''s solicitors, if any, before the date fixed for completion herein.'
    'C19'='As the Property has not yet been included in the valuation list, the Vendor’’s Solicitors are hereby authorised to deduct a sum of Dollars «PropTaxDeduction:Nine Dollars and Twelve Cents» ($«PropTaxDeduction:9,999.00») from the balance of the sale proceeds on completion and to hold the same as stakeholders pending an assessment by the IRAS of the Property Tax payable in respect of the Property; and upon receipt of such notice, to make payment of Vendor’’s share of the property tax to the IRAS.'
    'C20'='The Purchaser warrants that the Purchaser is a Singapore citizen or is an "approved" person within the meaning of the provisions of the Residential Property Act who has obtained written approval from the Controller of Residential Property to purchase or acquire the Property'
    'C21'='Each party shall bear the stamp duty required to be paid by that party under the prevailing law in Singapore.'
    'C22'='In the event that the Vendor is not a resident for the purposes of the Income Tax Act (Cap 134), the Purchaser’’s solicitors shall be entitled to deduct a sum equivalent to fifteen per cent (15%) of the purchase price or any part thereof as may be payable by the Vendor for payment to the Comptroller of Income Tax.  For this purpose, the Vendor shall furnish the Purchaser with such information as may be reasonably necessary for the preparation and submission of the relevant forms to the Comptroller of income Tax.  Any amount deducted and paid to the Comptroller of Income Tax shall be treated as having discharged the Purchaser’’s obligations to pay such amount to the Vendor.'
    'C23'='The Vendor hereby acknowledges that any withholding tax on the deposit paid to the Comptroller of Income Tax is for the settlement of the tax liabilities of the Vendor.  Accordingly in the event the deposit is required to be refunded to the Purchaser consequent to the termination or rescission of this Agreement or otherwise, the Vendor’’s liability shall be to refund the deposit in full taking into account the withholding tax so paid to the Comptroller of Income Tax.'
    'C24'='The Vendor hereby warrants that no additions, alterations, extensions and/or renovation works were carried out on the Property that would put them in breach of their obligations under the Original Agreement; and if any works were undertaken, these were carried out with the approval of the Developer and the relevant authorities and all their terms and conditions have been or will be complied with by and at the Vendor’’s expense before the date of completion. The Vendor hereby agrees that in the event of any breach of this Warranty, the Purchaser may elect to rescind this Agreement by giving notice in writing thereof to the Vendor’’s solicitors whereupon the sale and purchase shall become null and void and the Vendor shall refund all moneys paid by the Purchaser hereunder but without any interest compensation or deduction whatsoever PROVIDED THAT such notice shall be given by the Purchaser before the date of completion.  Each party shall bear their own solicitors’’ costs in the matter and neither party shall have any claims whatsoever against the other for costs, damages or otherwise'
    'C25'='If required by the Purchaser, the Vendor shall permit the Purchaser or his servants and/or agents access to the Property once prior to completion during reasonable hours of the day and with prior appointment.'
    'C26'='Notwithstanding the completion of the sale and purchase herein the terms and conditions of this Agreement shall remain in full force and effect as between the Vendor and the Purchaser insofar as the same are not fulfilled and are capable of taking effect. The terms and conditions of this Agreement shall not merge in the Deed of Assignment of the Vendor’’s interest in the Property by the Vendor to the Purchaser on completion of the sale and purchase herein.'
    'X01'='IN WITNESS  «IF VenNumber = 1»I«ELSE»We«END IF» hereunto set «IF VenNumber = 1»my«ELSE»our«END IF» hands this          day of                        .'
    'A01'='ACCEPTANCE COPY'
    'A02'='PuRCHASE OF Property AT : «PropAdd:LIKE THIS»'
    'A03'='«IF PurNumber = 1»I«ELSE»We«END IF» «PURNAMECOMP» of «PurAdd» as «IF PurNumber = 1»Purchaser«ELSE»Purchasers«END IF» HEREBY ACCEPT your offer and agree to purchase the Property on the terms and conditions contained in this Option to Purchase.  '
    'A04'='We enclose our cheque for the balance of the Deposit amounting to $ «OptionExerciseAmt» in favour of _________________________.'
    'A05'='The solicitor acting for «IF PurNumber = 1»me«ELSE»us«END IF» in the purchase of the Property is ________________ of ______________________________________________.'
    'A06'='Dated this '
    'C01-a'='(a)GST on the option money  - when the Option is granted;'
    'C01-b'='(b)GST on the deposit  - upon exercise of the Option; and'
    'C01-c'='GST on the balance of the purchase price  - on the Completion Date.'
    'C07-1'='no reply to any legal requisition shall be deemed to be unsatisfactory unless the Vendor has refused or is not able to comply with the same;'
    'C07-2'='any reply from the Chief Planner, Planning Department and/or any other relevant authority which discloses that «IF PropFlatType = "Flat"»any part of the common property of the estate/development which the Property is comprised and/or any part the building in which the Property is comprised, and/or «END IF»any part of the Property is affected by a government gazette notification or intended government gazette notification or any approved road, back lane, drainage or other proposal or scheme and/or any other order or notice, whether in part or in whole, shall be deemed unsatisfactory UNLESS the reply or plan indicates that the Property will be affected by a road or drainage proposal or Government acquisition or scheme arising from a redevelopment of the Property and which has been incorporated in the current development; OR UNLESS the Road Interpretation Plan shows that the Property is affected by or marked with a line of road reserve classified as a Category 5 road;'
    'C07-3'='any reply showing that a notice or an order under Section 13, 23 and 24 of the Building Control Act and/or other similar provision has been served in respect of the Property or that the Property is under investigation for structural defects or problems shall be deemed unsatisfactory.'
    'C07-4'='any reply which discloses that the Property is affected by a notice or order which has not been complied with and which is incapable of being complied with by the Vendor or which the Vendor is unable or unwilling to comply with shall be deemed unsatisfactory.'
    'C07-5'='any reply from the Land Transport Authority – Rapid Transit System indicating that the Property «IF PropFlatType = "Flat"»and/or the building in which the Property is comprised «END IF»is affected by any MRT proposal scheme or safeguarded zone and which has not been incorporated in the current development shall be deemed unsatisfactory.'
    'C07-6'='any reply to legal requisitions not received by the date fixed for completion shall be deemed satisfactory.'
    'C15-1'='this Option (original);'
    'C15-2'='Statutory Declarations in the prescribed form duly sworn by the Vendor;'
    'C15-3'='Letter confirming that the Purchaser is the original purchaser of the Property;'
    'C15-4'='Contract or other evidence of acquisition of the Property by the Vendor;'
    'C15-5'='Deed of Assignment in favour of the Purchaser in respect of the Vendor’’s estate rights title interest and benefit in and relating to the Property under the Original Agreement;'
    'C15-6'='Letter of Authorisation to the Developer to credit to the Purchaser’’s account all monies paid to account of the original purchase price of the Property under the Original Agreement;'
    'C15-7'='Developer’’s confirmation that all progress payments that have fallen due under the Original Agreement have been paid by the Vendor and that there are no arrears of payment or interest due and owing to the Developer;'
    'C15-8'='Fresh Agreement for Sale and Purchase in favour of the Purchaser duly signed by the Developer;'
    'C15-9'='Withdrawal(s) of the Caveats notified against the Property by the Vendor and the Vendor’’s mortgagees / chargees (or any other party claiming under the Vendor);'
    'C15-10'='Discharge of the paramount mortgage (if applicable) together with the lodgement fees or the paramount mortgagee’’s agreement to execute a partial discharge of mortgage upon payment of the progress payment up to and including the progress payment due upon the issuance of the Temporary Occupation Licence.'
    'C01'='The sale price shall be Singapore Dollars «PropPrice:Nine Dollars and Twelve Cents» ($«PropPrice:9,999.00») «IF FurnitureIncluded = "Yes"»inclusive of the furniture and fixtures as set out in the Inventory annexed hereto.«END IF» '
    'C01-commercial'='The Purchaser shall pay to the Vendors the Goods and Services Tax ("GST") on the sale price at the prevailing rate chargeable under the Goods and Services Act 1993 at these times:-'
    'S03-table'='«PurName:LIKE THIS» («PurIDType» No. «PurID:LIKE THIS»)'
    'X02-vendor-name'='«IF VenType = "Individual"»Name:«ELSE»SIGNED By ______________________ who is duly authorized to enter into this agreement on behalf of «END IF»«VenName:LIKE THIS»'
    'A07-purchaser-name'='«IF PurType = "Individual"»Name:«ELSE»SIGNED By ______________________ who is duly authorized to enter into this agreement on behalf of «END IF»«PurName:LIKE THIS»'
    'X02-identity-label'='NRIC / Passport No: '
    'A07-identity-label'='NRIC / Passport No: '
}

# The source paragraphs above were copied from the F011 DOCX, not from F010.
# Fail closed if a token or a condition is unknown.
function F011-Path($Root,[string]$Path){
    $value=$Root
    foreach($part in $Path.Split('.')){$value=F011-Get $value $part}
    return $value
}
function Test-F011SourceCondition([string]$Expression,$Ctx){
    switch -Exact ($Expression.Trim()) {
        'NomineeType = "Yes"' { return (F011-Flag $Ctx.Conditions 'INL-F011-001') }
        'PurNumber > 1' { return (F011-Flag $Ctx.Conditions 'INL-F011-002') }
        'PurNumber = 1' { return (-not (F011-Flag $Ctx.Conditions 'INL-F011-002')) }
        'VenNumber = 1' { return (-not (F011-Flag $Ctx.Conditions 'INL-F011-003')) }
        'VenNumber > 1' { return (F011-Flag $Ctx.Conditions 'INL-F011-003') }
        'OptionStakeholdingType = "Yes"' { return (F011-Flag $Ctx.Conditions 'INL-F011-005') }
        'FurnitureIncluded = "Yes"' { return (F011-Flag $Ctx.Conditions 'INL-F011-006') }
        'PropType = "Commercial"' { return (F011-Flag $Ctx.Conditions 'COND-F011-001') }
        'ANSWERED(CompletionDateScheduled)' { return ((F011-Branch $Ctx.Branches 'CHAIN-F011-C-05') -eq 'date') }
        'PropFlatType = "Flat"' { return (F011-Flag $Ctx.Conditions 'INL-F011-007') }
        'PropVacancy = "No TOP"' { return ((F011-Branch $Ctx.Branches 'CHAIN-F011-C-10') -eq 'no_top') }
        'PropVacancy = "Vacant"' { return ((F011-Branch $Ctx.Branches 'CHAIN-F011-C-10') -eq 'vacant') }
        'PropVacancy = "Tenanted"' { return ((F011-Branch $Ctx.Branches 'CHAIN-F011-C-10') -eq 'tenanted') }
        'ANSWERED(AgentName)' { return (F011-Flag $Ctx.Conditions 'COND-F011-002') }
        'ANSWERED (AgentName)' { return (F011-Flag $Ctx.Conditions 'COND-F011-002') }
        'ANSWERED(PropTaxDeduction)' { return (F011-Flag $Ctx.Conditions 'COND-F011-003') }
        'PropFlatType = "Landed" AND PropType = "Residential"' { return (F011-Flag $Ctx.Conditions 'COND-F011-004') }
        'PropVacancy != "No TOP"' { return (F011-Flag $Ctx.Conditions 'COND-F011-005') }
        'VenType = "Individual"' { return ([string](F011-Get $Ctx.Party 'party_type') -eq 'individual') }
        'PurType = "Individual"' { return ([string](F011-Get $Ctx.Party 'party_type') -eq 'individual') }
        default { throw "CONDITION_UNRESOLVED: unsupported F011 condition '$Expression'" }
    }
}
function Convert-F011SourceToken([string]$Token,$Ctx){
    $m=$Ctx.Matter
    switch -Exact ($Token) {
        'PurName:LIKE THIS' { return ([string](F011-Get $Ctx.Party 'name')).ToUpperInvariant() }
        'PurIDType' { return [string](F011-Get $Ctx.Party 'id_type') }
        'PurID:LIKE THIS' { return ([string](F011-Get $Ctx.Party 'id_number')).ToUpperInvariant() }
        'VenName:LIKE THIS' { return ([string](F011-Get $Ctx.Party 'name')).ToUpperInvariant() }
        'PurAdd' { $arr=@(F011-Path $m 'purchasers.entries'); return [string]$arr[0].address }
        'VenAdd' { $arr=@(F011-Path $m 'vendors.entries'); return [string]$arr[0].address }
        'PropAdd:LIKE THIS' { return ([string](F011-Path $m 'property.address')).ToUpperInvariant() }
        'VENNAMECOMP' { return [string](F011-Path $m 'vendors.names_joined') }
        'PURNAMECOMP' { return [string](F011-Path $m 'purchasers.names_joined') }
        'OptionAmt:Nine Dollars and Twelve Cents' { return (Convert-F011MoneyWords (F011-Path $m 'option.fee_amount')) }
        'OptionAmt:9,999.00' { return (Format-F011Money (F011-Path $m 'option.fee_amount')) }
        'OptionPercentage:9999' { return [string][int](F011-Path $m 'deposit.percentage') }
        'VenSolFirm' { return [string](F011-Path $m 'solicitors.vendor.firm') }
        'VenSolAdd' { return [string](F011-Path $m 'solicitors.vendor.address') }
        'OptionPeriod:NINE' { return (Convert-F011IntegerWords ([long](F011-Path $m 'option.period_days'))).ToUpperInvariant() }
        'OptionPeriod:9999' { return [string](F011-Path $m 'option.period_days') }
        'PropPrice:Nine Dollars and Twelve Cents' { return (Convert-F011MoneyWords (F011-Path $m 'sale.price_amount')) }
        'PropPrice:9,999.00' { return (Format-F011Money (F011-Path $m 'sale.price_amount')) }
        'DevSaleAgreementDate:15 June 1990' { return (Format-F011Date ([string](F011-Path $m 'document_specific.f011.developer_agreement_date'))) }
        'DevName' { return [string](F011-Path $m 'document_specific.f011.developer_name') }
        'CompletionDateScheduled' { return (Format-F011Date ([string](F011-Path $m 'completion.scheduled_date'))) }
        'CompletionPeriod:9999' { return [string](F011-Path $m 'completion.period_weeks') }
        'TenantName' { return [string](F011-Path $m 'tenancy.tenant_name') }
        'TenantAgreementDate' { return (Format-F011Date ([string](F011-Path $m 'tenancy.agreement_date'))) }
        'AgentName' { return [string](F011-Path $m 'agent.name') }
        'AgentCommissionRate:99' { return [string][int](F011-Path $m 'agent.commission_rate_percent') }
        'PropTaxDeduction:Nine Dollars and Twelve Cents' { return (Convert-F011MoneyWords (F011-Path $m 'document_specific.f011.property_tax_stakeholding_amount')) }
        'PropTaxDeduction:9,999.00' { return (Format-F011Money (F011-Path $m 'document_specific.f011.property_tax_stakeholding_amount')) }
        'OptionExerciseAmt' { return (Format-F011Money (F011-Path $m 'deposit.amount_payable_on_exercise')) }
        default {throw "SPEC_MAPPING_ERROR: unknown F011 source merge token '$Token'"}
    }
}
function Resolve-F011Source([string]$Source,$Ctx){
    $pattern='«([^»]+)»'
    $tokens=[regex]::Matches($Source,$pattern)
    $builder=New-Object System.Text.StringBuilder
    $frames=New-Object 'System.Collections.Generic.List[object]'
    $active=$true
    $cursor=0
    foreach($t in $tokens){
        if($active -and $t.Index -gt $cursor){[void]$builder.Append($Source.Substring($cursor,$t.Index-$cursor))}
        $token=[string]$t.Groups[1].Value
        if($token.StartsWith('IF ')){
            $condition=Test-F011SourceCondition ($token.Substring(3)) $Ctx
            $frame=[pscustomobject]@{ parent=[bool]$active; matched=[bool]$condition; else_seen=$false }
            $frames.Add($frame)
            $active=[bool]($active -and $condition)
        }elseif($token.StartsWith('ELSE IF ')){
            if($frames.Count -eq 0){throw 'CONDITION_UNRESOLVED: ELSE IF without IF'}
            $frame=$frames[$frames.Count-1]
            if($frame.else_seen){throw 'CONDITION_UNRESOLVED: ELSE IF after ELSE'}
            $condition=Test-F011SourceCondition ($token.Substring(8)) $Ctx
            $active=[bool]($frame.parent -and (-not $frame.matched) -and $condition)
            if($condition){$frame.matched=$true}
        }elseif($token -eq 'ELSE'){
            if($frames.Count -eq 0){throw 'CONDITION_UNRESOLVED: ELSE without IF'}
            $frame=$frames[$frames.Count-1]
            if($frame.else_seen){throw 'CONDITION_UNRESOLVED: duplicate ELSE'}
            $active=[bool]($frame.parent -and (-not $frame.matched))
            $frame.matched=$true
            $frame.else_seen=$true
        }elseif($token -eq 'END IF'){
            if($frames.Count -eq 0){throw 'CONDITION_UNRESOLVED: END IF without IF'}
            $frame=$frames[$frames.Count-1]
            $frames.RemoveAt($frames.Count-1)
            $active=[bool]$frame.parent
        }elseif($token.StartsWith('ASK ')){
            # All ASK markers are interview metadata, never printable legal text.
        }elseif($token.StartsWith('REPEAT ') -or $token -eq 'END REPEAT'){
            throw "SPEC_MAPPING_ERROR: REPEAT marker must be resolved structurally: '$token'"
        }elseif($token -cin @('OPTIONEXERCISEAMT','OPTIONPERIOD','COMPLETIONDATE')){
            # These are computation triggers, never printed fields.
        }elseif($active){
            [void]$builder.Append((Convert-F011SourceToken $token $Ctx))
        }
        $cursor=$t.Index+$t.Length
    }
    if($frames.Count -gt 0){throw 'CONDITION_UNRESOLVED: unterminated IF in F011 source paragraph'}
    if($active -and $cursor -lt $Source.Length){[void]$builder.Append($Source.Substring($cursor))}
    return $builder.ToString()
}
function New-F011TextBlock([string]$Id,[string]$SourceKey,$Ctx,[bool]$Numbered=$false,[int]$Level=0,[string]$Instance='F011-NUM-LATE',[string]$Style=$null){
    if(-not $script:F011Source.ContainsKey($SourceKey)){throw "SPEC_MAPPING_ERROR: F011 source '$SourceKey' absent"}
    $text=Resolve-F011Source ([string]$script:F011Source[$SourceKey]) $Ctx
    $r=New-F011Run $Id 0 $text
    if($Numbered){return (New-F011Numbered $Id 0 @($r) $Level $Instance $(if($Style){$Style}else{'ListNumber'}))}
    return (New-F011Paragraph $Id 0 @($r) $Style)
}
function New-F011SignatureTable([string]$BlockId,[int]$Index,[string]$Role,$Party,[bool]$Company,$Ctx){
    $widths=$(if($Role -eq 'vendor'){@(4361,4678)}else{@(4361,4252)})
    $prefix=$(if($Role -eq 'vendor'){'vendors.entries[]'}else{'purchasers.entries[]'})
    $label=$(if($Role -eq 'vendor'){'Signature of Vendor'}else{'Signature of Purchaser'})
    $sourceName=$(if($Role -eq 'vendor'){'X02-vendor-name'}else{'A07-purchaser-name'})
    $idLabel=$(if($Role -eq 'vendor'){'X02-identity-label'}else{'A07-identity-label'})
    $context=[pscustomobject]@{Matter=$Ctx.Matter;Conditions=$Ctx.Conditions;Branches=$Ctx.Branches;Party=$Party}
    $r2=New-Object System.Collections.Generic.List[object]
    $original=[string]$script:F011Source[$sourceName]
    $targetToken=$(if($Role -eq 'vendor'){'«VenName:LIKE THIS»'}else{'«PurName:LIKE THIS»'})
    $name=([string](F011-Get $Party 'name')).ToUpperInvariant()
    if($Company){
        # Split the original complete source branch. Never parse an incomplete IF token.
        $needle='______________________'
        $companyPart=$original.Split(@('«ELSE»'),[System.StringSplitOptions]::None)[1].Split(@('«END IF»'),[System.StringSplitOptions]::None)[0]
        if($companyPart -notlike ('*'+$needle+'*')){throw 'SPEC_MAPPING_ERROR: missing corporate signature blank in F011 source'}
        $halves=$companyPart.Split(@($needle),[System.StringSplitOptions]::None)
        if($halves.Count -ne 2 -or -not $original.EndsWith($targetToken)){
            throw 'SPEC_MAPPING_ERROR: corporate signature source has changed'
        }
        $r2.Add((New-F011Run $BlockId 0 $halves[0]))
        $r2.Add((New-F011Blank $BlockId 1 'underscore_run' 22 @($prefix+'.name') 'manual corporate signatory'))
        $r2.Add((New-F011Run $BlockId 2 ($halves[1]+$name)))
    }else{
        # Text between the closing '»' of the IF token and '«ELSE»'. Splitting on '»' alone also cuts the ELSE token.
        $ifClose=$original.IndexOf('»')
        $elseAt=$original.IndexOf('«ELSE»')
        $individualPart=$original.Substring($ifClose+1,$elseAt-$ifClose-1)
        if($individualPart -ne 'Name:' -or -not $original.EndsWith($targetToken)){
            throw 'SPEC_MAPPING_ERROR: individual signature source has changed'
        }
        $r2.Add((New-F011Run $BlockId 0 ($individualPart+$name)))
    }
    $row1=New-F011Row $BlockId 0 @(
        (New-F011Cell $BlockId 0 $widths[0] @(
            (New-F011Paragraph $BlockId 0 @((New-F011Blank $BlockId 0 'underscore_run' 23 @($prefix+'.name') 'manual witness signature'))),
            (New-F011Paragraph $BlockId 1 @((New-F011Run $BlockId 0 'Signature of Witness')))
        )),
        (New-F011Cell $BlockId 1 $widths[1] @(
            (New-F011Paragraph $BlockId 0 @((New-F011Blank $BlockId 0 'underscore_run' 22 @($prefix+'.name') 'manual party signature'))),
            (New-F011Paragraph $BlockId 1 @((New-F011Run $BlockId 0 $label)))
        ))
    )
    $row2=New-F011Row $BlockId 1 @(
        (New-F011Cell $BlockId 0 $widths[0] @((New-F011Paragraph $BlockId 0 @((New-F011Run $BlockId 0 'Name:'))))),
        (New-F011Cell $BlockId 1 $widths[1] @((New-F011Paragraph $BlockId 0 $r2.ToArray())))
    )
    $row3=New-F011Row $BlockId 2 @(
        (New-F011Cell $BlockId 0 $widths[0] @((New-F011Paragraph $BlockId 0 @((New-F011Run $BlockId 0 $script:F011Source[$idLabel]))))),
        (New-F011Cell $BlockId 1 $widths[1] @((New-F011Paragraph $BlockId 0 @((New-F011Blank $BlockId 0 'open_space' $null @($prefix+'.id_number') 'manual identity number')))))
    )
    $table=New-F011Table $BlockId 0 $widths @($row1,$row2,$row3)
    return (New-F011Signature $BlockId 0 $Index $Role $table $(if($Role -eq 'vendor'){'INL-F011-011'}else{'INL-F011-012'}))
}
function Assert-F011ExpectedFlag($Conditions,[string]$Id,[bool]$Expected){
    $supplied=F011-Flag $Conditions $Id
    if($supplied -ne $Expected){throw "CONDITION_UNRESOLVED: '$Id' disagrees with canonical matter"}
}
function Build-F011Assembly{
    param($Matter,$Conditions,$Branches,[bool[]]$VendorCompanyFlags,[bool[]]$PurchaserCompanyFlags)
    $matterObj=F011-Get $Matter 'matter'
    if([string](F011-Get $matterObj 'workflow') -ne 'option_under_development'){
        throw 'DOCUMENT_CAPABILITY_EXCEEDED: F011 requires option_under_development'
    }
    $property=F011-Get $Matter 'property'
    $occ=[string](F011-Get $property 'occupancy')
    if($occ -notin @('no_top','vacant','tenanted')){throw "CONDITION_UNRESOLVED: F011 occupancy '$occ' has no branch"}
    # Developer identity and agreement date are unconditional required facts.
    [void](F011-Path $Matter 'document_specific.f011.developer_name')
    [void](F011-Path $Matter 'document_specific.f011.developer_agreement_date')
    $vs=@(F011-Path $Matter 'vendors.entries');$ps=@(F011-Path $Matter 'purchasers.entries')
    if($vs.Count -lt 1 -or $ps.Count -lt 1){throw 'INPUT_MISSING: F011 needs a vendor and a purchaser'}
    if($VendorCompanyFlags.Count -ne $vs.Count -or $PurchaserCompanyFlags.Count -ne $ps.Count){
        throw 'CONDITION_UNRESOLVED: signature repeat count mismatch'
    }
    foreach($i in 0..($vs.Count-1)){
        $type=[string](F011-Get $vs[$i] 'party_type')
        if($type -notin @('individual','company') -or ([bool]$VendorCompanyFlags[$i]) -ne ($type -eq 'company')){
            throw 'CONDITION_UNRESOLVED: vendor party_type mismatch'
        }
    }
    foreach($i in 0..($ps.Count-1)){
        $type=[string](F011-Get $ps[$i] 'party_type')
        if($type -notin @('individual','company') -or ([bool]$PurchaserCompanyFlags[$i]) -ne ($type -eq 'company')){
            throw 'CONDITION_UNRESOLVED: purchaser party_type mismatch'
        }
    }
    $pPlural=$ps.Count -gt 1; $vPlural=$vs.Count -gt 1
    if((F011-Has $Matter.vendors 'is_plural') -and ([bool]$Matter.vendors.is_plural -ne $vPlural)){throw 'SPEC_MAPPING_ERROR: vendor plural flag mismatch'}
    if((F011-Has $Matter.purchasers 'is_plural') -and ([bool]$Matter.purchasers.is_plural -ne $pPlural)){throw 'SPEC_MAPPING_ERROR: purchaser plural flag mismatch'}
    $option=F011-Get $Matter 'option';$stake=F011-Get $Matter 'stakeholder_monies'
    $f011=F011-Path $Matter 'document_specific.f011'
    $agentEnabled=(F011-Has $Matter 'agent') -and (F011-Has $Matter.agent 'name')
    $taxEnabled=(F011-Has $f011 'property_tax_stakeholding_amount')
    $commercial=[string](F011-Get $property 'use_type') -eq 'commercial'
    $landed=[string](F011-Get $property 'building_type') -eq 'landed'
    $flat=[string](F011-Get $property 'building_type') -eq 'flat'
    $vchecks=@{
        'COND-F011-001'=$commercial;'COND-F011-002'=$agentEnabled;'COND-F011-003'=$taxEnabled
        'COND-F011-004'=($landed -and -not $commercial);'COND-F011-005'=($occ -ne 'no_top')
        'INL-F011-001'=[bool](F011-Get $option 'nominee_permitted')
        'INL-F011-002'=$pPlural;'INL-F011-003'=$vPlural;'INL-F011-004'=$vPlural
        'INL-F011-005'=[bool](F011-Get $stake 'held_by_vendor_solicitors')
        'INL-F011-006'=[bool](F011-Get $option 'furniture_included')
        'INL-F011-007'=$flat;'INL-F011-008'=$vPlural;'INL-F011-009'=$pPlural
        'INL-F011-010'=$pPlural
    }
    foreach($id in $vchecks.Keys){Assert-F011ExpectedFlag $Conditions $id ([bool]$vchecks[$id])}
    $expectedC05=[string](F011-Path $Matter 'completion.period_input_side')
    if($expectedC05 -notin @('date','period')){throw 'CONDITION_UNRESOLVED: unsupported completion selector'}
    if((F011-Branch $Branches 'CHAIN-F011-C-05') -ne $expectedC05){throw 'CONDITION_UNRESOLVED: completion selector mismatch'}
    if((F011-Branch $Branches 'CHAIN-F011-C-10') -ne $occ){throw 'CONDITION_UNRESOLVED: occupancy selector mismatch'}
    if($agentEnabled){[void](F011-Path $Matter 'agent.commission_rate_percent')}
    if($occ -eq 'tenanted'){
        [void](F011-Path $Matter 'tenancy.tenant_name')
        [void](F011-Path $Matter 'tenancy.agreement_date')
    }
    $Ctx=[pscustomobject]@{Matter=$Matter;Conditions=$Conditions;Branches=$Branches;Party=$null}
    $blocks=New-Object System.Collections.Generic.List[object]
    function Emit($b){$b.order=$blocks.Count;$blocks.Add($b)}
    $sourceOrder=@('S01','S02','S03','S04','S05','S06','S07','S09','S11','S12',
       'C01','C02','C03','C04','C05','C06','C07','C08','C09','C10','C11','C12','C13','C14',
       'C15','C16','C17','C18','C19','C20','C21','C22','C23','C24','C25','C26',
       'X01','X02','A01','A02','A03','A04','A05','A06','A07')
    foreach($key in $sourceOrder){
        $blockId='F011-'+$key.Substring(0,1)+'-'+$key.Substring(1)
        if($key -match '^C\d\d$'){ $num=[int]$key.Substring(1) }
        switch -Exact ($key) {
            'S03' {
                $iterations=New-Object System.Collections.Generic.List[object]
                for($i=0;$i -lt $ps.Count;$i++){
                    $sub=[pscustomobject]@{Matter=$Matter;Conditions=$Conditions;Branches=$Branches;Party=$ps[$i]}
                    $txt=Resolve-F011Source ([string]$script:F011Source['S03-table']) $sub
                    $cell=New-F011Cell $blockId 0 6723 @((New-F011Paragraph $blockId 0 @((New-F011Run $blockId 0 $txt))))
                    $tab=New-F011Table $blockId 0 @(6723) @((New-F011Row $blockId 0 @($cell)))
                    $iterations.Add([pscustomobject]@{index=$i;blocks=@($tab)})
                }
                Emit (New-F011Repeat $blockId 0 'purchasers.entries' $iterations.ToArray())
            }
            'C01' {
                Emit (New-F011TextBlock $blockId 'C01' $Ctx $true 0 'F011-NUM-EARLY')
                if(F011-Flag $Conditions 'COND-F011-001'){
                    Emit (New-F011TextBlock $blockId 'C01-commercial' $Ctx $false 0 '' 'BodyText')
                    foreach($part in @('C01-a','C01-b')){Emit (New-F011TextBlock $blockId $part $Ctx)}
                    Emit (New-F011TextBlock $blockId 'C01-c' $Ctx $true 0 'F011-NUM-GST' 'BodyTextIndent3')
                }
            }
            'C07' {
                Emit (New-F011TextBlock $blockId 'C07' $Ctx $true 0 'F011-NUM-EARLY')
                Emit (New-F011TextBlock $blockId 'C07-lead' $Ctx $false 0 '' 'BodyText')
                foreach($n in 1..6){Emit (New-F011TextBlock $blockId ('C07-'+$n) $Ctx $true 1 'F011-NUM-LATE')}
            }
            'C15' {
                Emit (New-F011TextBlock $blockId 'C15' $Ctx $true 0 'F011-NUM-LATE')
                foreach($n in 1..10){Emit (New-F011TextBlock $blockId ('C15-'+$n) $Ctx $true 1 'F011-NUM-LATE')}
            }
            {$_ -in @('C14','C19','C20','C25')} {
                $conditionId=switch($key){'C14'{'COND-F011-002'} 'C19'{'COND-F011-003'} 'C20'{'COND-F011-004'} 'C25'{'COND-F011-005'}}
                $include=F011-Flag $Conditions $conditionId
                $children=$null
                if($include){$children=@((New-F011TextBlock $blockId $key $Ctx $true 0 'F011-NUM-LATE'))}
                Emit (New-F011Conditional $blockId 0 $conditionId $include $children)
            }
            'X01' {
                # The body source contains unpopulated day/month spaces.
                $raw=[string]$script:F011Source['X01']
                $head=(Resolve-F011Source ($raw.Substring(0,$raw.IndexOf('hands this'))+'hands this ') $Ctx)
                Emit (New-F011Paragraph $blockId 0 @(
                    (New-F011Run $blockId 0 $head),
                    (New-F011Blank $blockId 1 'open_space' $null @('option.date','completion.scheduled_date') 'manual execution day'),
                    (New-F011Run $blockId 2 ' day of '),
                    (New-F011Blank $blockId 3 'open_space' $null @('option.date','completion.scheduled_date') 'manual execution month'),
                    (New-F011Run $blockId 4 '.')
                ))
            }
            'X02' {
                $iterations=New-Object System.Collections.Generic.List[object]
                for($i=0;$i -lt $vs.Count;$i++){
                    $sig=New-F011SignatureTable $blockId $i 'vendor' $vs[$i] ([bool]$VendorCompanyFlags[$i]) $Ctx
                    $iterations.Add([pscustomobject]@{index=$i;blocks=@($sig)})
                }
                Emit (New-F011Repeat $blockId 0 'vendors.entries' $iterations.ToArray())
            }
            'A04' {
                $source=[string]$script:F011Source['A04']
                $blank='_________________________'
                if(-not $source.Contains($blank)){throw 'SPEC_MAPPING_ERROR: acceptance cheque blank missing'}
                $parts=$source -split [regex]::Escape($blank),2
                Emit (New-F011Paragraph $blockId 0 @(
                    (New-F011Run $blockId 0 (Resolve-F011Source $parts[0] $Ctx)),
                    (New-F011Blank $blockId 1 'underscore_run' 25 @('solicitors.vendor.firm') 'manual cheque payee'),
                    (New-F011Run $blockId 2 $parts[1])
                ))
            }
            'A05' {
                $source=[string]$script:F011Source['A05']
                $parts=$source -split '________________',2
                if($parts.Count -ne 2){throw 'SPEC_MAPPING_ERROR: acceptance solicitor blank missing'}
                $tail=$parts[1] -split '______________________________________________',2
                if($tail.Count -ne 2){throw 'SPEC_MAPPING_ERROR: acceptance solicitor address blank missing'}
                Emit (New-F011Paragraph $blockId 0 @(
                    (New-F011Run $blockId 0 (Resolve-F011Source $parts[0] $Ctx)),
                    (New-F011Blank $blockId 1 'underscore_run' 16 @('solicitors.purchaser.firm') 'manual purchaser solicitor name'),
                    (New-F011Run $blockId 2 $tail[0]),
                    (New-F011Blank $blockId 3 'underscore_run' 46 @('solicitors.purchaser.address') 'manual purchaser solicitor address'),
                    (New-F011Run $blockId 4 $tail[1])
                ))
            }
            'A06' {
                Emit (New-F011Paragraph $blockId 0 @(
                    (New-F011Run $blockId 0 'Dated this '),
                    (New-F011Blank $blockId 1 'open_space' $null @('option.date') 'manual acceptance day'),
                    (New-F011Run $blockId 2 ' day of '),
                    (New-F011Blank $blockId 3 'open_space' $null @('option.date') 'manual acceptance month'),
                    (New-F011Run $blockId 4 ' '),
                    (New-F011Blank $blockId 5 'open_space' $null @('option.date') 'manual acceptance year'),
                    (New-F011Run $blockId 6 '.')
                ))
            }
            'A07' {
                $iterations=New-Object System.Collections.Generic.List[object]
                for($i=0;$i -lt $ps.Count;$i++){
                    $sig=New-F011SignatureTable $blockId $i 'purchaser' $ps[$i] ([bool]$PurchaserCompanyFlags[$i]) $Ctx
                    $iterations.Add([pscustomobject]@{index=$i;blocks=@($sig)})
                }
                Emit (New-F011Repeat $blockId 0 'purchasers.entries' $iterations.ToArray())
            }
            default {
                if($key -match '^C\d\d$'){
                    $inst=$(if($num -le 7){'F011-NUM-EARLY'}else{'F011-NUM-LATE'})
                    Emit (New-F011TextBlock $blockId $key $Ctx $true 0 $inst)
                }else{
                    $style=$(if($key -eq 'S01'){'Title'}elseif($key -eq 'A01'){'Heading2'}else{'BodyText'})
                    Emit (New-F011TextBlock $blockId $key $Ctx $false 0 '' $style)
                }
            }
        }
    }
    $nDefs=New-Object System.Collections.Generic.List[object]
    $nInstances=New-Object System.Collections.Generic.List[object]
    $n=0
    foreach($item in @(
        @('F011-NDEF-EARLY','F011-NUM-EARLY','decimal','%1.',1,567,567),
        @('F011-NDEF-GST','F011-NUM-GST','lower_letter','(%1)',3,1444,735),
        @('F011-NDEF-LATE','F011-NUM-LATE','decimal','%1',7,360,360)
    )){
        $levels=New-Object System.Collections.Generic.List[object]
        $levels.Add([pscustomobject][ordered]@{
            level=0;format=$item[2];text_pattern=$item[3];start_at=$item[4];indent=$item[5];hanging_indent=$item[6];alignment='left'
        })
        if($n -eq 0){$levels.Add([pscustomobject][ordered]@{level=1;format='decimal';text_pattern='%1.%2.';start_at=1;indent=792;hanging_indent=225;alignment='left'})}
        if($n -eq 1){$levels.Add([pscustomobject][ordered]@{level=1;format='lower_letter';text_pattern='%2.';start_at=1;indent=1789;hanging_indent=360;alignment='left'})}
        if($n -eq 2){$levels.Add([pscustomobject][ordered]@{level=1;format='decimal';text_pattern='%1.%2';start_at=1;indent=1080;hanging_indent=360;alignment='left'})}
        $nDefs.Add([pscustomobject][ordered]@{kind='numbering_definition';trace=(New-F011Trace $item[0]);order=$n;definition_id=$item[0];levels=$levels.ToArray()})
        $nInstances.Add([pscustomobject][ordered]@{kind='numbering_instance';trace=(New-F011Trace $item[1]);order=$n;instance_id=$item[1];definition_id=$item[0];level_overrides=@()})
        $n++
    }
    $headerParagraph=New-F011Paragraph 'F011-HEADER' 0 @((New-F011Run 'F011-HEADER' 0 'PAGE')) 'Header'
    $header=[pscustomobject][ordered]@{kind='header';trace=(New-F011Trace 'F011-HEADER');order=0;blocks=@($headerParagraph);is_empty=$false}
    # The field code stays dynamic. Never emit a cached page number as text.
    $headerParagraph.runs=@([pscustomobject][ordered]@{kind='field';trace=(New-F011Trace 'F011-HEADER');order=0;field_type='PAGE';instruction='PAGE'})
    $footerParagraph=New-F011Paragraph 'F011-FOOTER' 0 @((New-F011Run 'F011-FOOTER' 0 'F011 Option for Property under Development ')) 'Footer'
    $footer=[pscustomobject][ordered]@{kind='footer';trace=(New-F011Trace 'F011-FOOTER');order=0;blocks=@($footerParagraph);is_empty=$false}
    $section=[pscustomobject][ordered]@{kind='section';trace=(New-F011Trace 'F011-SECTION-01');order=0;
        page_width=11907;page_height=16840;margin_top=1440;margin_bottom=1440;margin_left=1440;margin_right=1440;
        header_distance=720;footer_distance=720;header=$header;footer=$footer;blocks=$blocks.ToArray()}
    return [pscustomobject][ordered]@{kind='document';trace=(New-F011Trace 'F011-DOCUMENT');order=0;
        document_key='option-under-development';title='F011 Option for Property under Development';base_styles='legacy-f011-v1';spec_version='1.0.0';
        matter_ref=[string](F011-Get $matterObj 'reference');required_styles=@('Title','BodyText','BodyText2','BodyTextIndent2','BodyTextIndent3','ListNumber','Heading2','Header','Footer');
        numbering_definitions=$nDefs.ToArray();numbering_instances=$nInstances.ToArray();sections=@($section)}
}
