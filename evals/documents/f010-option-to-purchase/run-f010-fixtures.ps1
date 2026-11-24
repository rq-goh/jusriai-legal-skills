# Phase 9 F010 builder fixture runner.
param([switch]$FailFast)
Set-StrictMode -Version Latest
$ErrorActionPreference='Stop'

$here=Split-Path -Parent $MyInvocation.MyCommand.Path
$root=(Resolve-Path (Join-Path $here '..\..\..')).Path
$enc=New-Object System.Text.UTF8Encoding($false)

. (Join-Path $root 'evals\assembly\assembly-runner.ps1')
. (Join-Path $root 'evals\conditions\condition-runner.ps1')
. (Join-Path $root 'evals\validation\validation-runner.ps1')
. (Join-Path $here 'f010-builder.ps1')

function ReadJson([string]$p){return [System.IO.File]::ReadAllText($p,$enc)|ConvertFrom-Json}
function ReadText([string]$p){return [System.IO.File]::ReadAllText($p,$enc)}
function HasP($o,[string]$n){if($null -eq $o){return $false};return ($null -ne $o.PSObject.Properties[$n])}

$asm=Import-AssemblyModel `
    -ModelPath (Join-Path $root 'knowledge\shared\generation\assembly-model.json') `
    -MatterSchemaPath (Join-Path $root 'knowledge\shared\schemas\matter.schema.json') `
    -CalculationRegistryPath (Join-Path $root 'knowledge\shared\calculations\calculation.rules.json')

$cm=Import-ConditionModel `
    -ModelPath (Join-Path $root 'knowledge\shared\generation\condition-model.json') `
    -SchemaPath (Join-Path $root 'knowledge\shared\schemas\matter.schema.json') `
    -CalculationRegistryPath (Join-Path $root 'knowledge\shared\calculations\calculation.rules.json')

$vr=Import-ValidationRegistry `
    -RegistryPath (Join-Path $root 'knowledge\shared\validation\validation.rules.json') `
    -SchemaPath (Join-Path $root 'knowledge\shared\schemas\matter.schema.json')

$pass=0;$fail=0
function Report([string]$name,[bool]$ok,[string]$detail=''){
    if($ok){$script:pass++;Write-Host ('  [PASS] '+$name)}
    else{$script:fail++;Write-Host ('  [FAIL] '+$name+$(if($detail){' -> '+$detail}else{''}))}
}

function Resolve-F010Conditions($matter){
    $global=@{}
    foreach($c in @($cm.Model.conditions|Where-Object{$_.document -eq 'F010' -and $_.evaluation_scope -eq 'global'})){
        $r=Invoke-Condition -Loaded $cm -Matter $matter -ConditionId ([string]$c.condition_id)
        if($r.status -eq 'ERROR'){throw "CONDITION_UNRESOLVED: $($c.condition_id) -> $($r.error)"}
        $global[[string]$c.condition_id]=($r.status -eq 'TRUE')
    }
    $v=@()
    $ventries=@($matter.vendors.entries)
    for($i=0;$i -lt $ventries.Count;$i++){
        $r=Invoke-Condition -Loaded $cm -Matter $matter -ConditionId 'INL-F010-015' -RepeatIndex $i
        if($r.status -eq 'ERROR'){throw "CONDITION_UNRESOLVED: INL-F010-015[$i] -> $($r.error)"}
        $v+=($r.status -eq 'TRUE')
    }
    $p=@()
    $pentries=@($matter.purchasers.entries)
    for($i=0;$i -lt $pentries.Count;$i++){
        $r=Invoke-Condition -Loaded $cm -Matter $matter -ConditionId 'INL-F010-016' -RepeatIndex $i
        if($r.status -eq 'ERROR'){throw "CONDITION_UNRESOLVED: INL-F010-016[$i] -> $($r.error)"}
        $p+=($r.status -eq 'TRUE')
    }
    $branches=@{}
    foreach($id in @('CHAIN-F010-C-04','CHAIN-F010-C-12')){
        $r=Invoke-BranchChain -Loaded $cm -Matter $matter -ChainId $id
        if($r.status -eq 'ERROR'){throw "CONDITION_UNRESOLVED: $id -> $($r.error)"}
        $branches[$id]=[string]$r.selected_branch
    }
    return [pscustomobject]@{Global=$global;Branches=$branches;VendorCompany=[bool[]]$v;PurchaserCompany=[bool[]]$p}
}
function PrintedText($doc){
    $parts=New-Object System.Collections.Generic.List[string]
    foreach($rec in @(Get-AssemblyNodeRecords $doc)){
        if($rec.Node.kind -eq 'run'){$parts.Add([string]$rec.Node.text)}
    }
    return ($parts.ToArray() -join "`n")
}
function CountText($doc,[string]$needle){
    $n=0
    foreach($rec in @(Get-AssemblyNodeRecords $doc)){
        if($rec.Node.kind -eq 'run'){
            $txt=[string]$rec.Node.text
            $pos=0
            while(($idx=$txt.IndexOf($needle,$pos,[StringComparison]::Ordinal)) -ge 0){$n++;$pos=$idx+$needle.Length}
        }
    }
    return $n
}
function BuildCase([string]$stem){
    $matter=ReadJson (Join-Path $here ('valid\'+$stem+'.json'))
    $r=Resolve-F010Conditions $matter
    $doc=Build-F010Assembly $matter $r.Global $r.Branches $r.VendorCompany $r.PurchaserCompany
    return [pscustomobject]@{Matter=$matter;Resolution=$r;Document=$doc}
}
function ValidationHas($matter,[string]$id){
    $r=Invoke-Validation -Loaded $vr -Matter $matter -Document 'F010' -Phase 'PRE_CALC'
    return (@($r.failures|ForEach-Object{$_.validation_id}) -contains $id)
}

Write-Host ''
Write-Host '========== PHASE 9 F010 BUILDER FIXTURES =========='
Write-Host ''

$cases=@(
 'baseline-residential-vacant-single',
 'commercial-furniture',
 'flat-mcst-multiple-parties-stakeholding',
 'landed-residential-agent',
 'tenanted-fixed-completion',
 'corporate-multiple-parties-full-leakage-trap'
)

Write-Host '-- GOLDEN ASSEMBLY CASES'
foreach($stem in $cases){
    try{
        $case=BuildCase $stem
        $meta=ReadJson (Join-Path $here ('valid\'+$stem+'.meta.json'))
        $a=Test-Assembly -Loaded $asm -Document $case.Document -Matter $case.Matter -OrderManifest @($meta.order_manifest)
        if(-not $a.ok){
            Report ($stem+': generic ASM-01..12') $false ((@($a.failures)|ForEach-Object{$_.check_id+': '+$_.message}) -join ' | ')
            if($FailFast){
                Write-Host 'FAIL-FAST: stopped after first failing golden case.'
                return
            }
            continue
        }
        Report ($stem+': generic ASM-01..12') $true
        $actual=ConvertTo-CanonicalAssemblyJson $asm $case.Document

        # The golden remains independently constructed.
        # Normalise only its JSON property order through the same shared
        # assembly serializer before byte-for-byte comparison.
        $goldObj=ReadJson (Join-Path $here ('goldens\'+$stem+'.golden.json'))
        $gold=ConvertTo-CanonicalAssemblyJson $asm $goldObj
        $goldenEqual = ($actual -ceq $gold)
        Report ($stem+': canonical assembly equals independent golden') $goldenEqual

        if((-not $goldenEqual) -and $FailFast){

            $actualLines = @($actual -split "`r?`n")
            $goldLines   = @($gold   -split "`r?`n")

            $max = [Math]::Max($actualLines.Count, $goldLines.Count)
            $first = -1

            for($di = 0; $di -lt $max; $di++){
                $a = if($di -lt $actualLines.Count){$actualLines[$di]}else{'<END OF ACTUAL>'}
                $g = if($di -lt $goldLines.Count){$goldLines[$di]}else{'<END OF GOLDEN>'}

                if($a -cne $g){
                    $first = $di
                    break
                }
            }

            if($first -ge 0){
                Write-Host ''
                Write-Host ('FIRST DIFFERENCE AT LINE ' + ($first + 1))
                Write-Host '----------------------------------------'

                $from = [Math]::Max(0, $first - 2)
                $to   = [Math]::Min($max - 1, $first + 2)

                for($di = $from; $di -le $to; $di++){

                    $a = if($di -lt $actualLines.Count){$actualLines[$di]}else{'<END OF ACTUAL>'}
                    $g = if($di -lt $goldLines.Count){$goldLines[$di]}else{'<END OF GOLDEN>'}

                    Write-Host ('LINE ' + ($di + 1))
                    Write-Host ('ACTUAL : ' + $a)
                    Write-Host ('GOLDEN : ' + $g)
                    Write-Host ''
                }
            }

            Write-Host ('Actual line count : ' + $actualLines.Count)
            Write-Host ('Golden line count : ' + $goldLines.Count)
            Write-Host ''
            Write-Host 'FAIL-FAST: stopped after first golden mismatch.'
            return
        }
    }catch{
        Report $stem $false $_.Exception.Message

        if($FailFast){
            Write-Host 'FAIL-FAST: stopped after first exception.'
            return
        }
    }
}

Write-Host ''
Write-Host '-- F010-SPECIFIC BEHAVIOURAL PROOFS'

$base=BuildCase 'baseline-residential-vacant-single'
$doc=$base.Document
$records=@(Get-AssemblyNodeRecords $doc)
Report 'F010 emits exactly one section and no header part' ((@($doc.sections).Count -eq 1) -and -not (HasP $doc.sections[0] 'header'))
Report 'footer remains exact' ((PrintedText $doc).Contains('F010 Option To Purchase'))
Report 'two numbering definitions and two numbering instances are emitted' ((@($doc.numbering_definitions).Count -eq 2) -and (@($doc.numbering_instances).Count -eq 2))
$mainDef=@($doc.numbering_definitions|Where-Object{$_.definition_id -eq 'F010-NDEF-MAIN'})[0]
$gstDef=@($doc.numbering_definitions|Where-Object{$_.definition_id -eq 'F010-NDEF-GST'})[0]
Report 'main numbering starts at 1 with level 0 and level 1' (($mainDef.levels[0].start_at -eq 1) -and ($mainDef.levels[1].start_at -eq 1))
Report 'GST numbering is lower-letter and starts at 3' (($gstDef.levels[0].format -eq 'lower_letter') -and ($gstDef.levels[0].start_at -eq 3))
$mainL1=@($records|Where-Object{$_.Node.kind -eq 'numbered_paragraph' -and $_.Node.numbering_instance_id -eq 'F010-NUM-MAIN' -and $_.Node.numbering_level -eq 1})
Report 'F010-C-06 has exactly six level-1 requisition subitems' ($mainL1.Count -eq 6)
$baseGst=@($records|Where-Object{$_.Node.kind -eq 'numbered_paragraph' -and $_.Node.numbering_instance_id -eq 'F010-NUM-GST'})
Report 'residential baseline emits no GST schedule numbered item' ($baseGst.Count -eq 0)

$com=BuildCase 'commercial-furniture'
$ct=PrintedText $com.Document
$crec=@(Get-AssemblyNodeRecords $com.Document)
$gstItems=@($crec|Where-Object{$_.Node.kind -eq 'numbered_paragraph' -and $_.Node.numbering_instance_id -eq 'F010-NUM-GST'})
Report 'commercial case emits one GST (c) numbered item' ($gstItems.Count -eq 1)
Report 'AMR-023 sale-price sentence appears exactly once for commercial property' ((CountText $com.Document 'The sale price shall be Singapore Dollars') -eq 1)
Report 'commercial GST introduction appears exactly once' ((CountText $com.Document 'The Purchaser shall pay to the Vendors the Goods and Services Tax') -eq 1)
Report 'commercial furniture phrase is included' ($ct.Contains('inclusive of the furniture and fixtures as set out in the Inventory annexed hereto.'))

$multi=BuildCase 'flat-mcst-multiple-parties-stakeholding'
$mrec=@(Get-AssemblyNodeRecords $multi.Document)
$s04=@($mrec|Where-Object{$_.Node.kind -eq 'resolved_repeat' -and $_.Node.trace.spec_block_id -eq 'F010-S-04'})[0].Node
$x02=@($mrec|Where-Object{$_.Node.kind -eq 'resolved_repeat' -and $_.Node.trace.spec_block_id -eq 'F010-X-02'})[0].Node
$a07=@($mrec|Where-Object{$_.Node.kind -eq 'resolved_repeat' -and $_.Node.trace.spec_block_id -eq 'F010-A-07'})[0].Node
Report 'purchaser recital repeat count matches purchasers collection' (@($s04.iterations).Count -eq @($multi.Matter.purchasers.entries).Count)
Report 'vendor signature repeat count matches vendors collection' (@($x02.iterations).Count -eq @($multi.Matter.vendors.entries).Count)
Report 'purchaser signature repeat count matches purchasers collection' (@($a07.iterations).Count -eq @($multi.Matter.purchasers.entries).Count)
Report 'MCST numbered clause is included when subject_to_mcst is true' ((PrintedText $multi.Document).Contains('Without prejudice to Condition 6'))
Report 'stakeholding phrase is included without changing deposit mechanics' ((PrintedText $multi.Document).Contains('held by our solicitors as stakeholders'))

$land=BuildCase 'landed-residential-agent'
$lt=PrintedText $land.Document
Report 'landed residential matter includes Residential Property Act warranty' ($lt.Contains('Residential Property Act'))
Report 'agent clause prints agent name and rate' ($lt.Contains('Prime Property Agency') -and $lt.Contains('2% of the sale price'))
Report 'agent commission amount is never a F010 trace field' (@(Get-AssemblyNodeRecords $land.Document|Where-Object{@($_.Node.trace.canonical_fields) -contains 'agent.commission_amount'}).Count -eq 0)

$ten=BuildCase 'tenanted-fixed-completion'
$tt=PrintedText $ten.Document
Report 'tenanted branch prints tenant and prose agreement date' ($tt.Contains('Tenant One Pte Ltd') -and $tt.Contains('15 November 2025'))
Report 'fixed completion branch prints the scheduled date' ($tt.Contains('15 November 2026'))
Report 'fixed completion branch does not print N-weeks wording' (-not $tt.Contains('weeks from the date of the exercise of the Option'))

$full=BuildCase 'corporate-multiple-parties-full-leakage-trap'
$ft=PrintedText $full.Document
$frec=@(Get-AssemblyNodeRecords $full.Document)
$iblanks=@($frec|Where-Object{$_.Node.kind -eq 'inline_manual_blank'})
Report 'full matter includes company execution wording' ($ft.Contains('SIGNED By ') -and $ft.Contains('who is duly authorized to enter into this agreement on behalf of'))
Report 'all inline manual blanks keep hard no-autofill protection' ($iblanks.Count -gt 0 -and @($iblanks|Where-Object{-not $_.Node.prohibited_to_populate}).Count -eq 0)
Report 'acceptance date does not preserve obsolete 200-dot stub' (-not $ft.Contains('200 .'))
Report 'mixed-case PuRCHASE literal is preserved' ($ft.Contains('PuRCHASE OF Property AT : '))
Report 'purchaser solicitor matter values do not populate A05 blanks' (-not $ft.Contains('PLANTED PURCHASER SOLICITOR LLP') -and -not $ft.Contains('PLANTED PURCHASER SOLICITOR ADDRESS'))
Report 'F011 developer trap does not print' (-not $ft.Contains('PLANTED F011 DEVELOPER'))
Report 'completion-account trap values do not print' (-not $ft.Contains('111,111.11') -and -not $ft.Contains('444,444.44'))
Report 'agent commission amount trap does not print' (-not $ft.Contains('77,777.77'))
$xtext=(@($frec|Where-Object{$_.Node.kind -eq 'run' -and $_.Node.trace.spec_block_id -eq 'F010-X-02'}|ForEach-Object{$_.Node.text}) -join "`n")
$atext=(@($frec|Where-Object{$_.Node.kind -eq 'run' -and $_.Node.trace.spec_block_id -eq 'F010-A-07'}|ForEach-Object{$_.Node.text}) -join "`n")
Report 'vendor identity numbers remain manual in X02' (-not $xtext.Contains('201800001A'))
Report 'purchaser identity numbers are not reused in A07 signatures' (-not $atext.Contains('202012345N') -and -not $atext.Contains('E12345678'))
Report 'acceptance lead is a six-paragraph spacer' (@($frec|Where-Object{$_.Node.kind -eq 'spacer' -and $_.Node.trace.spec_block_id -eq 'F010-Z-ACCEPTANCE-LEAD' -and $_.Node.count -eq 6}).Count -eq 1)

Write-Host ''
Write-Host '-- SHARED ASSEMBLY 1.2 REGRESSION'
$inline=ReadJson (Join-Path $root 'evals\assembly\valid\v05-inline-manual-blank.json')
$inlineMeta=ReadJson (Join-Path $root 'evals\assembly\valid\v05-inline-manual-blank.meta.json')
$ir=Test-Assembly -Loaded $asm -Document $inline -Matter $inlineMeta.matter -OrderManifest @($inlineMeta.order_manifest)
Report 'inline_manual_blank generic valid fixture passes ASM-01..12' $ir.ok
$renderer=Emit-RendererContract $inline
$rin=@(Get-AssemblyNodeRecords $renderer|Where-Object{$_.Node.kind -eq 'inline_manual_blank'})
Report 'renderer keeps inline blank but strips prohibited_sources' ($rin.Count -eq 1 -and -not (HasP $rin[0].Node 'prohibited_sources') -and $rin[0].Node.prohibited_to_populate)

Write-Host ''
Write-Host '-- FAIL-CLOSED VALIDATION AND BUILDER CONTROLS'

$bad=ReadJson (Join-Path $here 'invalid\under-development-block.json')
Report 'under-development matter fails VAL-S01' (ValidationHas $bad 'VAL-S01')
try{
    $r=Resolve-F010Conditions $bad
    [void](Build-F010Assembly $bad $r.Global $r.Branches $r.VendorCompany $r.PurchaserCompany)
    Report 'builder refuses under-development workflow' $false 'builder unexpectedly succeeded'
}catch{Report 'builder refuses under-development workflow' ($_.Exception.Message -match '^DOCUMENT_CAPABILITY_EXCEEDED:')}

$bad=ReadJson (Join-Path $here 'invalid\no-top-block.json')
Report 'no_top matter fails VAL-S10' (ValidationHas $bad 'VAL-S10')
try{
    $r=Resolve-F010Conditions $bad
    [void](Build-F010Assembly $bad $r.Global $r.Branches $r.VendorCompany $r.PurchaserCompany)
    Report 'builder independently refuses no_top' $false 'builder unexpectedly succeeded'
}catch{Report 'builder independently refuses no_top' ($_.Exception.Message -match '^DOCUMENT_CAPABILITY_EXCEEDED:')}

$bad=ReadJson (Join-Path $here 'invalid\agent-missing-rate.json')
Report 'named agent without rate fails VAL-S19' (ValidationHas $bad 'VAL-S19')
try{
    $r=Resolve-F010Conditions $bad
    [void](Build-F010Assembly $bad $r.Global $r.Branches $r.VendorCompany $r.PurchaserCompany)
    Report 'builder fails closed when active agent rate is missing' $false 'builder unexpectedly succeeded'
}catch{Report 'builder fails closed when active agent rate is missing' ($_.Exception.Message -match '^INPUT_MISSING:')}

$bad=ReadJson (Join-Path $here 'invalid\tenanted-missing-agreement-date.json')
Report 'tenanted missing agreement date fails VAL-S13' (ValidationHas $bad 'VAL-S13')
try{
    $r=Resolve-F010Conditions $bad
    [void](Build-F010Assembly $bad $r.Global $r.Branches $r.VendorCompany $r.PurchaserCompany)
    Report 'builder fails closed when active tenancy date is missing' $false 'builder unexpectedly succeeded'
}catch{Report 'builder fails closed when active tenancy date is missing' ($_.Exception.Message -match '^INPUT_MISSING:')}

Write-Host ''
Write-Host ("TOTAL: {0} checks, {1} passed, {2} failed" -f ($pass+$fail),$pass,$fail)
Write-Host 'SCOPE: local reference harness; PowerShell is not the production implementation language.'
if($fail -gt 0){exit 1}
