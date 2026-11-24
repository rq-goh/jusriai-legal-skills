# F011 assembly generation and ASM-01..12 for the five valid preflight cases (Step 27).
# Parameterised: -ModelPath selects the assembly model (shared = baseline evidence,
# isolated proposed = Step 27 compatibility test). Writes to an isolated folder only.
# Approved shared schema, goldens, F010 and the original F011 source are not written.
#
# Usage (project root):
#   powershell -NoProfile -ExecutionPolicy Bypass -File evals\documents\f011-option-under-development\run-f011-assembly.step29.ps1 `
#       -ModelPath evals\documents\f011-option-under-development\compatibility\assembly-model.f011-step27.proposed.json `
#       -OutDir outputs\drafts\f011-step29-assembly -Label proposed
param(
    [string]$ModelPath = '',
    [string]$OutDir = '',
    [string]$Label = 'shared'
)
Set-StrictMode -Version Latest
$ErrorActionPreference='Stop'

$here=Split-Path -Parent $MyInvocation.MyCommand.Path
$root=(Resolve-Path (Join-Path $here '..\..\..')).Path
$enc=New-Object System.Text.UTF8Encoding($false)
if(-not $OutDir){ $OutDir=Join-Path $root 'outputs\drafts\f011-step29-assembly' }
if(-not $ModelPath){ $ModelPath=Join-Path $root 'knowledge\shared\generation\assembly-model.json' }
$fixtureDir=Join-Path $here 'preflight\fixtures\valid'
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null

. (Join-Path $root 'evals\assembly\assembly-runner.ps1')
. (Join-Path $here 'f011-builder.draft.v3.step29.ps1')

$asm=Import-AssemblyModel `
    -ModelPath $ModelPath `
    -MatterSchemaPath (Join-Path $root 'knowledge\shared\schemas\matter.schema.json') `
    -CalculationRegistryPath (Join-Path $root 'knowledge\shared\calculations\calculation.rules.json')

# Derived presentation/arithmetic fields (same rules as run-f011-assembly.v2.ps1). Added only when
# absent; a supplied value that disagrees fails the case.
function Join-F011Names([string[]]$n){
    if($n.Count -eq 1){return $n[0]}
    return (($n[0..($n.Count-2)]) -join ', ')+' and '+$n[$n.Count-1]
}
function Set-F011Derived($m){
    $added=New-Object System.Collections.Generic.List[string]
    foreach($grp in @('vendors','purchasers')){
        $names=@($m.$grp.entries|ForEach-Object{[string]$_.name})
        $joined=Join-F011Names $names
        if($m.$grp.PSObject.Properties['names_joined']){
            if([string]$m.$grp.names_joined -cne $joined){throw "DERIVED_DISAGREES: $grp.names_joined"}
        }else{ $m.$grp | Add-Member -NotePropertyName names_joined -NotePropertyValue $joined; $added.Add("$grp.names_joined") }
        $plural=($names.Count -gt 1)
        if($m.$grp.PSObject.Properties['is_plural']){
            if([bool]$m.$grp.is_plural -ne $plural){throw "DERIVED_DISAGREES: $grp.is_plural"}
        }else{ $m.$grp | Add-Member -NotePropertyName is_plural -NotePropertyValue $plural; $added.Add("$grp.is_plural") }
    }
    $inv=[System.Globalization.CultureInfo]::InvariantCulture
    $start=[datetime]::ParseExact([string]$m.option.date,'yyyy-MM-dd',$inv)
    $expiry=[datetime]::ParseExact([string]$m.option.expiry_date,'yyyy-MM-dd',$inv)
    $days=[int]($expiry-$start).TotalDays
    if($m.option.PSObject.Properties['period_days']){
        if([int]$m.option.period_days -ne $days){throw "DERIVED_DISAGREES: option.period_days"}
    }else{ $m.option | Add-Member -NotePropertyName period_days -NotePropertyValue $days; $added.Add('option.period_days') }
    $pct=([decimal]$m.deposit.total_amount/[decimal]$m.sale.price_amount)*100
    if($m.deposit.PSObject.Properties['percentage']){
        if([math]::Abs([decimal]$m.deposit.percentage-$pct) -gt 0.0001){throw "DERIVED_DISAGREES: deposit.percentage"}
    }else{ $m.deposit | Add-Member -NotePropertyName percentage -NotePropertyValue $pct; $added.Add('deposit.percentage') }
    $pay=[decimal]$m.deposit.total_amount-[decimal]$m.option.fee_amount
    if($m.deposit.PSObject.Properties['amount_payable_on_exercise']){
        if([decimal]$m.deposit.amount_payable_on_exercise -ne $pay){throw "DERIVED_DISAGREES: deposit.amount_payable_on_exercise"}
    }else{ $m.deposit | Add-Member -NotePropertyName amount_payable_on_exercise -NotePropertyValue $pay; $added.Add('deposit.amount_payable_on_exercise') }
    return ,$added.ToArray()
}

function Get-F011Flags($m){
    $v=@($m.vendors.entries).Count -gt 1
    $p=@($m.purchasers.entries).Count -gt 1
    $commercial=$m.property.use_type -eq 'commercial'
    $landed=$m.property.building_type -eq 'landed'
    $flat=$m.property.building_type -eq 'flat'
    $hasAgent=$null -ne $m.PSObject.Properties['agent'] -and $null -ne $m.agent.PSObject.Properties['name']
    $hasTax=$null -ne $m.document_specific.f011.PSObject.Properties['property_tax_stakeholding_amount']
    return @{
        'COND-F011-001'=$commercial;'COND-F011-002'=$hasAgent;'COND-F011-003'=$hasTax
        'COND-F011-004'=($landed -and -not $commercial);'COND-F011-005'=($m.property.occupancy -ne 'no_top')
        'INL-F011-001'=[bool]$m.option.nominee_permitted
        'INL-F011-002'=$p;'INL-F011-003'=$v;'INL-F011-004'=$v
        'INL-F011-005'=[bool]$m.stakeholder_monies.held_by_vendor_solicitors
        'INL-F011-006'=[bool]$m.option.furniture_included
        'INL-F011-007'=$flat;'INL-F011-008'=$v;'INL-F011-009'=$p;'INL-F011-010'=$p
    }
}

# Distinct spec ids of MAIN clauses: numbered paragraphs at level 0 in any numbering instance
# other than the separate GST schedule, found recursively (conditional and repeat blocks included).
function Get-MainClauseIds($node,[System.Collections.Generic.HashSet[string]]$set){
    if($node -is [System.Collections.IList]){ foreach($x in $node){ Get-MainClauseIds $x $set }; return }
    if($node -is [pscustomobject]){
        if($node.PSObject.Properties['kind'] -and $node.kind -eq 'numbered_paragraph' -and
           $node.PSObject.Properties['numbering_instance_id'] -and $node.numbering_instance_id -ne 'F011-NUM-GST' -and
           [int]$node.numbering_level -eq 0){
            [void]$set.Add([string]$node.trace.spec_block_id)
        }
        foreach($p in $node.PSObject.Properties){
            if($p.Value -is [System.Collections.IList] -or $p.Value -is [pscustomobject]){ Get-MainClauseIds $p.Value $set }
        }
    }
}

$asmChecks=@('ASM-01','ASM-02','ASM-03','ASM-04','ASM-05','ASM-06','ASM-07','ASM-08','ASM-09','ASM-10','ASM-11','ASM-12')
$report=New-Object System.Collections.Generic.List[object]
$files=@(Get-ChildItem -Path $fixtureDir -Filter '*.json' | Sort-Object Name)
foreach($f in $files){
    $id=[System.IO.Path]::GetFileNameWithoutExtension($f.Name)
    $row=[ordered]@{case=$id;model=$Label;built=$false;main_clauses_distinct=$null;asm=$null;derived_added=@();error=''}
    try{
        $m=[System.IO.File]::ReadAllText($f.FullName,$enc)|ConvertFrom-Json
        $row.derived_added=@(Set-F011Derived $m)
        $flags=Get-F011Flags $m
        $branches=@{'CHAIN-F011-C-05'=[string]$m.completion.period_input_side;'CHAIN-F011-C-10'=[string]$m.property.occupancy}
        $vf=[bool[]]@($m.vendors.entries|ForEach-Object{ $_.party_type -eq 'company' })
        $pf=[bool[]]@($m.purchasers.entries|ForEach-Object{ $_.party_type -eq 'company' })
        $doc=Build-F011Assembly -Matter $m -Conditions $flags -Branches $branches -VendorCompanyFlags $vf -PurchaserCompanyFlags $pf
        $row.built=$true
        $json=ConvertTo-CanonicalAssemblyJson $asm $doc
        [System.IO.File]::WriteAllText((Join-Path $OutDir ($id+'.assembly.json')),$json,$enc)
        $set=New-Object System.Collections.Generic.HashSet[string]
        Get-MainClauseIds $doc $set
        $row.main_clauses_distinct=$set.Count
        # Shared generic ASM-01..12. ASM-07 is NOT evaluated here against the builder's own output:
        # it is replaced by the independent collapsed-order check in f011_step27_checks.py.
        $a=Test-Assembly -Loaded $asm -Document $doc -Matter $m -OrderManifest @(Get-BlockManifest $doc)
        $asmRes=[ordered]@{}
        foreach($c in $asmChecks){
            $hits=@($a.failures|Where-Object{ [string]$_.check_id -eq $c })
            if($c -eq 'ASM-07'){ $asmRes[$c]=[ordered]@{status='REPLACED';detail='self-derived manifest not used; see f011_step27_checks.py'} }
            elseif($hits.Count -gt 0){ $asmRes[$c]=[ordered]@{status='FAIL';detail=(($hits|ForEach-Object{[string]$_.message}) -join ' | ')} }
            else{ $asmRes[$c]=[ordered]@{status='PASS';detail=''} }
        }
        $row.asm=$asmRes
    }catch{
        $row.error=$_.Exception.Message
    }
    $report.Add([pscustomobject]$row)
    Write-Host ($Label+' '+$id+' built='+$row.built+' main_clauses='+$row.main_clauses_distinct+' error='+$row.error)
}
$reportPath=Join-Path $OutDir ('f011-step29-asm-report-'+$Label+'.json')
[System.IO.File]::WriteAllText($reportPath,($report|ConvertTo-Json -Depth 10),$enc)
Write-Host ('REPORT='+$reportPath)
