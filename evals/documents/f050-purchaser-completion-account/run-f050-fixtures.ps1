Set-StrictMode -Version Latest
$ErrorActionPreference='Stop'
$here=Split-Path -Parent $MyInvocation.MyCommand.Path
$root=(Resolve-Path (Join-Path $here '..\..\..')).Path
$enc=New-Object System.Text.UTF8Encoding($false)

. (Join-Path $root 'evals\assembly\assembly-runner.ps1')
. (Join-Path $root 'evals\conditions\condition-runner.ps1')
. (Join-Path $here 'f050-builder.ps1')

function ReadJson([string]$p){return [System.IO.File]::ReadAllText($p,$enc)|ConvertFrom-Json}
function ReadText([string]$p){return [System.IO.File]::ReadAllText($p,$enc)}

$asm=Import-AssemblyModel `
    -ModelPath (Join-Path $root 'knowledge\shared\generation\assembly-model.json') `
    -MatterSchemaPath (Join-Path $root 'knowledge\shared\schemas\matter.schema.json') `
    -CalculationRegistryPath (Join-Path $root 'knowledge\shared\calculations\calculation.rules.json')

$cm=Import-ConditionModel `
    -ModelPath (Join-Path $root 'knowledge\shared\generation\condition-model.json') `
    -SchemaPath (Join-Path $root 'knowledge\shared\schemas\matter.schema.json') `
    -CalculationRegistryPath (Join-Path $root 'knowledge\shared\calculations\calculation.rules.json')

$pass=0;$fail=0
function Report([string]$name,[bool]$ok,[string]$detail=''){
    if($ok){$script:pass++;Write-Host ('  [PASS] '+$name)}
    else{$script:fail++;Write-Host ('  [FAIL] '+$name+$(if($detail){' -> '+$detail}else{''}))}
}
function Get-F050ConditionMap($matter){
    $h=@{}
    foreach($id in @('COND-F050-001','COND-F050-002','COND-F050-003','COND-F050-004','INL-F050-001','INL-F050-002')){
        $r=Invoke-Condition -Loaded $cm -Matter $matter -ConditionId $id
        if($r.status -eq 'ERROR'){throw "CONDITION_UNRESOLVED: $id -> $($r.error)"}
        $h[$id]=($r.status -eq 'TRUE')
    }
    return $h
}
function PrintedText($doc){
    $parts=New-Object System.Collections.Generic.List[string]
    foreach($rec in @(Get-AssemblyNodeRecords $doc)){
        if($rec.Node.kind -eq 'run'){$parts.Add([string]$rec.Node.text)}
    }
    return ($parts.ToArray() -join "`n")
}
function Get-F050Table($doc){
    return @($doc.sections[0].blocks|Where-Object{$_.kind -eq 'table'})[0]
}

Write-Host ''
Write-Host '========== PHASE 7 F050 BUILDER FIXTURES =========='
Write-Host ''

$cases=@(
 'residential-vacant-no-mcst',
 'commercial-vacant',
 'tenanted',
 'mcst-month-breakdown',
 'full-complexity-leakage-trap'
)

Write-Host '-- GOLDEN ASSEMBLY CASES'
foreach($stem in $cases){
    try{
        $matter=ReadJson (Join-Path $here ('valid\'+$stem+'.json'))
        $meta=ReadJson (Join-Path $here ('valid\'+$stem+'.meta.json'))
        $flags=Get-F050ConditionMap $matter
        $doc=Build-F050Assembly $matter $flags
        $res=Test-Assembly -Loaded $asm -Document $doc -Matter $matter -OrderManifest @($meta.order_manifest)
        if(-not $res.ok){
            Report $stem $false ((@($res.failures)|ForEach-Object{$_.check_id+': '+$_.message}) -join ' | ')
            continue
        }
        $actual=ConvertTo-CanonicalAssemblyJson $asm $doc
        $gold=ReadText (Join-Path $here ('goldens\'+$stem+'.golden.json'))
        Report ($stem+': generic ASM-01..12') $true
        Report ($stem+': canonical assembly equals independent golden') ($actual -ceq $gold)
    }catch{
        Report $stem $false $_.Exception.Message
    }
}

Write-Host ''
Write-Host '-- F050-SPECIFIC BEHAVIOURAL PROOFS'

$resMatter=ReadJson (Join-Path $here 'valid\residential-vacant-no-mcst.json')
$resDoc=Build-F050Assembly $resMatter (Get-F050ConditionMap $resMatter)
$tbl=Get-F050Table $resDoc
Report 'exactly one table is emitted' (@($resDoc.sections[0].blocks|Where-Object{$_.kind -eq 'table'}).Count -eq 1)
Report 'table contains exactly 12 physical rows' (@($tbl.rows).Count -eq 12)
Report 'column widths remain 4428 / 2430 / 2385' ((@($tbl.column_widths) -join ',') -eq '4428,2430,2385')
Report 'rows 10-12 use 2+1 cell geometry' ((@($tbl.rows[9].cells).Count -eq 2) -and (@($tbl.rows[10].cells).Count -eq 2) -and (@($tbl.rows[11].cells).Count -eq 2))
Report 'residential case retains empty GST physical row' ([string]$tbl.rows[2].cells[0].blocks[0].outcome -eq 'omitted')
Report 'vacant case retains empty tenancy physical row' (([string]$tbl.rows[6].cells[0].blocks[0].outcome -eq 'omitted') -and ([string]$tbl.rows[6].cells[0].blocks[1].outcome -eq 'omitted'))
Report 'no-MCST case retains empty maintenance physical row' ([string]$tbl.rows[10].cells[0].blocks[0].outcome -eq 'omitted')
Report 'property-tax row remains populated when all optional gates are off' (@($tbl.rows[9].cells[0].blocks).Count -gt 0)

$com=ReadJson (Join-Path $here 'valid\commercial-vacant.json')
$comDoc=Build-F050Assembly $com (Get-F050ConditionMap $com)
$ct=PrintedText $comDoc
Report 'commercial case includes GST row' ($ct.Contains('GST payable on Commercial Property$'))
Report 'GST label preserves stray dollar sign' ($ct.Contains('Commercial Property$'))
Report 'standalone LESS marker is present' ($ct.Contains('LESS'))
Report 'standalone ADD marker is present' ($ct.Contains('ADD'))

$ten=ReadJson (Join-Path $here 'valid\tenanted.json')
$tenDoc=Build-F050Assembly $ten (Get-F050ConditionMap $ten)
$tt=Get-F050Table $tenDoc
Report 'tenancy deposit and rent share physical row 7' ((@($tt.rows[6].cells[0].blocks).Count -eq 2) -and (@($tt.rows[6].cells[1].blocks).Count -eq 2))
Report 'both tenancy conditions are included in tenanted case' (([string]$tt.rows[6].cells[0].blocks[0].outcome -eq 'included') -and ([string]$tt.rows[6].cells[0].blocks[1].outcome -eq 'included'))
Report 'rent prints in deduction column 2 while column 3 stays blank' ((PrintedText $tenDoc).Contains('3,000.00') -and @($tt.rows[6].cells[2].blocks).Count -eq 1)

$mm=ReadJson (Join-Path $here 'valid\mcst-month-breakdown.json')
$mmDoc=Build-F050Assembly $mm (Get-F050ConditionMap $mm)
$mtext=PrintedText $mmDoc
Report 'property-tax whole-month fragment prints when > 0' ($mtext.Contains('3 months '))
Report 'maintenance whole-month fragment prints when > 0' ($mtext.Contains('2 months '))
Report 'property-tax percentage prints to two decimals' ($mtext.Contains('10.00 % pa'))

$full=ReadJson (Join-Path $here 'valid\full-complexity-leakage-trap.json')
$fullDoc=Build-F050Assembly $full (Get-F050ConditionMap $full)
$ftext=PrintedText $fullDoc
$planted=@(
 'PLANTED BANK NAME','PLANTED RCB 9988','PLANTED FILE REF','PLANTED AGENT NAME',
 '4321.10','54321.09','345678.9','17777.77','44444.44','123456.78','98765.43'
)
$hits=@($planted|Where-Object{$ftext.Contains($_)})
Report 'vendor-account/CPF/loan/agent/stakeholding traps do not print' ($hits.Count -eq 0) ($hits -join ', ')

$badCalc=New-Object System.Collections.Generic.HashSet[string]
foreach($rec in @(Get-AssemblyNodeRecords $fullDoc)){
    foreach($cid in @($rec.Node.trace.calculation_ids)){
        if(@('CALC-016','CALC-017','CALC-018','CALC-019','CALC-020','CALC-021') -contains [string]$cid){
            [void]$badCalc.Add([string]$cid)
        }
    }
}
Report 'vendor-account calculations CALC-016..021 never appear in F050 trace' ($badCalc.Count -eq 0)

$sale=[decimal]$full.sale.price_amount
$gst=[decimal]$full.gst.amount
$dep=[decimal]$full.deposit.total_amount
$td=[decimal]$full.tenancy.security_deposit_amount
$rent=[decimal]$full.apportionments.rent.amount
$pt=[decimal]$full.apportionments.property_tax.amount
$maint=[decimal]$full.apportionments.maintenance.amount
$sub=$sale+$gst-$dep-$td-$rent
$final=$sub+$pt+$maint
Report 'full-complexity subtotal reconciles to CALC-022 value' ($sub -eq [decimal]$full.completion_account.purchaser.price_less_credits)
Report 'full-complexity final balance reconciles to CALC-022 value' ($final -eq [decimal]$full.completion_account.purchaser.balance_payable)

Write-Host ''
Write-Host '-- FAIL-CLOSED BUILDER CONTROLS'

try{
    [void](Build-F050Assembly $resMatter @{})
    Report 'missing condition results block generation' $false 'builder unexpectedly succeeded'
}catch{
    Report 'missing condition results block generation' ($_.Exception.Message -match '^CONDITION_UNRESOLVED:')
}

$bad=ReadJson (Join-Path $here 'valid\residential-vacant-no-mcst.json')
$bad.apportionments.property_tax.PSObject.Properties.Remove('amount')
try{
    [void](Build-F050Assembly $bad (Get-F050ConditionMap $bad))
    Report 'missing derived property-tax amount blocks generation' $false 'builder unexpectedly succeeded'
}catch{
    Report 'missing derived property-tax amount blocks generation' ($_.Exception.Message -match '^INPUT_MISSING:')
}

Write-Host ''
Write-Host ("TOTAL: {0} checks, {1} passed, {2} failed" -f ($pass+$fail),$pass,$fail)
Write-Host 'SCOPE: local reference harness; PowerShell is not the production implementation language.'
if($fail -gt 0){exit 1}
