# Phase 5 assembly fixture runner.
#
# LOCAL REFERENCE TEST HARNESS ONLY. PowerShell is not the production implementation language.
# Fixture bodies are resolved assembly JSON. Matter data, expected check and builder order manifest
# live in sidecars.

$ErrorActionPreference='Stop'
Set-StrictMode -Version 2.0

$here=Split-Path -Parent $MyInvocation.MyCommand.Path
$root=Split-Path -Parent (Split-Path -Parent $here)
$enc=New-Object System.Text.UTF8Encoding($false)

. (Join-Path $here 'assembly-runner.ps1')

$modelPath=Join-Path $root 'knowledge\shared\generation\assembly-model.json'
$matterSchemaPath=Join-Path $root 'knowledge\shared\schemas\matter.schema.json'
$calcPath=Join-Path $root 'knowledge\shared\calculations\calculation.rules.json'

$pass=0;$fail=0
function Ok($m){Write-Host ("  [PASS] {0}" -f $m);$script:pass++}
function Bad($m){Write-Host ("  [FAIL] {0}" -f $m);$script:fail++}
function HasP($o,[string]$n){if($null -eq $o){return $false};return ($null -ne $o.PSObject.Properties[$n])}

Write-Host ''
Write-Host '========== PHASE 5 ASSEMBLY FIXTURES =========='
$L=Import-AssemblyModel -ModelPath $modelPath -MatterSchemaPath $matterSchemaPath -CalculationRegistryPath $calcPath
Write-Host ("Model loaded: {0} ASM checks, {1} runtime kinds, {2} production document keys" -f `
    @($L.Model.'x-validation-checks').Count,$L.Model.'x-catalogue'.kind_bearing_node_types,@($L.Model.'x-document-keys'.production).Count)

function Get-Fixtures($dir){
    Get-ChildItem (Join-Path $here $dir) -Filter *.json |
        Where-Object{$_.Name -notlike '*.meta.json'} |
        Sort-Object Name
}

function Invoke-Fixture($file,[string]$expectedDir){
    $side=$file.FullName -replace '\.json$','.meta.json'
    if(-not (Test-Path $side)){Bad "$($file.Name): missing sidecar";return}
    $meta=[System.IO.File]::ReadAllText($side,$enc)|ConvertFrom-Json
    $issues=@()
    if($meta.expected -ne $expectedDir){$issues+="sidecar expected='$($meta.expected)' but directory implies '$expectedDir'"}
    if($meta.fixture -ne $file.Name){$issues+='sidecar fixture name mismatch'}
    if(-not (HasP $meta 'matter')){$issues+='sidecar has no matter'}
    if(-not (HasP $meta 'order_manifest')){$issues+='sidecar has no order_manifest'}
    if(-not $meta.purpose){$issues+='sidecar has no purpose'}
    if($expectedDir -eq 'invalid' -and -not (HasP $meta 'expected_check')){$issues+='invalid sidecar has no expected_check'}
    if($issues.Count -gt 0){Bad ("{0}: {1}" -f $file.Name,($issues -join '; '));return}

    $doc=[System.IO.File]::ReadAllText($file.FullName,$enc)|ConvertFrom-Json
    $r=Test-Assembly -Loaded $L -Document $doc -Matter $meta.matter -OrderManifest @($meta.order_manifest)

    if($expectedDir -eq 'valid'){
        if($r.ok){Ok ("{0}  [{1} blocks]" -f $file.Name,@($r.manifest).Count)}
        else{$detail=((@($r.failures)|ForEach-Object{"$($_.check_id): $($_.message)"}) -join ' | ');Bad ("{0}: unexpected {1}" -f $file.Name,$detail)}
    } else {
        $ids=@($r.failures|ForEach-Object{$_.check_id})
        if(-not $r.ok -and $ids -contains [string]$meta.expected_check){
            Ok ("{0} -> {1}" -f $file.Name,$meta.expected_check)
        } else {
            Bad ("{0}: expected {1}, got [{2}]" -f $file.Name,$meta.expected_check,($ids -join ','))
        }
    }
}

Write-Host ''
Write-Host '-- VALID fixtures'
foreach($f in Get-Fixtures 'valid'){Invoke-Fixture $f 'valid'}

Write-Host ''
Write-Host '-- INVALID fixtures'
foreach($f in Get-Fixtures 'invalid'){Invoke-Fixture $f 'invalid'}

# ---------------------------------------------------------------- behavioural proofs

Write-Host ''
Write-Host '-- BEHAVIOURAL PROOFS'

$deepPath=Join-Path $here 'valid\v01-deep-synthetic.json'
$deepMetaPath=Join-Path $here 'valid\v01-deep-synthetic.meta.json'
$deep=[System.IO.File]::ReadAllText($deepPath,$enc)|ConvertFrom-Json
$deepMeta=[System.IO.File]::ReadAllText($deepMetaPath,$enc)|ConvertFrom-Json

$before=$deep|ConvertTo-Json -Compress -Depth 100
$renderer=Emit-RendererContract $deep
$after=$deep|ConvertTo-Json -Compress -Depth 100
if($before -ceq $after){Ok 'renderer emission is pure and does not mutate the assembly'}else{Bad 'renderer emission mutated the source assembly'}

function Find-Key($v,[string]$name){
    $hits=New-Object System.Collections.Generic.List[string]
    $walk=$null
    $walk={
        param($x,[string]$p)
        if($null -eq $x){return}
        $k=Json-Kind $x
        if($k -eq 'array'){$i=0;foreach($y in @($x)){&$walk $y "$p[$i]";$i++};return}
        if($k -ne 'object'){return}
        foreach($q in $x.PSObject.Properties){
            if($q.Name -eq $name){$hits.Add("$p.$name")}
            &$walk $q.Value "$p.$($q.Name)"
        }
    }
    &$walk $v '$'
    return $hits.ToArray()
}

if(@(Find-Key $renderer 'trace').Count -eq 0 -and @(Find-Key $renderer 'order').Count -eq 0){
    Ok 'renderer handoff strips trace and order recursively'
}else{Bad 'renderer handoff leaked trace or order'}

if(-not (HasP $renderer 'spec_version') -and -not (HasP $renderer 'matter_ref') -and
   (HasP $renderer 'metadata') -and $renderer.metadata.spec_version -eq 'phase5-test' -and
   $renderer.metadata.generation_contract_version -eq '1.0.0' -and $renderer.metadata.matter_reference -eq 'SYN-001'){
    Ok 'document-only spec_version and matter_ref move into renderer metadata'
}else{Bad 'renderer metadata transform is incorrect'}

$renNodes=@(Get-AssemblyNodeRecords $renderer)
$num=@($renNodes|Where-Object{$_.Node.kind -eq 'paragraph' -and (HasP $_.Node 'numbering')})
if($num.Count -eq 1 -and $num[0].Node.numbering.instance_id -eq 'main-1' -and [int]$num[0].Node.numbering.level -eq 0 -and
   -not (HasP $num[0].Node 'numbering_instance_id')){
    Ok 'numbered_paragraph becomes renderer paragraph + numbering reference'
}else{Bad 'numbered_paragraph renderer transform is incorrect'}

$mb=@($renNodes|Where-Object{$_.Node.kind -eq 'manual_blank'})
if($mb.Count -eq 1 -and -not (HasP $mb[0].Node 'prohibited_sources') -and $mb[0].Node.prohibited_to_populate){
    Ok 'manual_blank strips engine-only prohibited_sources but keeps hard prohibition'
}else{Bad 'manual_blank renderer transform is incorrect'}

$inlinePath=Join-Path $here 'valid\v05-inline-manual-blank.json'
$inline=[System.IO.File]::ReadAllText($inlinePath,$enc)|ConvertFrom-Json
$inlineRenderer=Emit-RendererContract $inline
$inlineNodes=@(Get-AssemblyNodeRecords $inlineRenderer|Where-Object{$_.Node.kind -eq 'inline_manual_blank'})
if($inlineNodes.Count -eq 1 -and -not (HasP $inlineNodes[0].Node 'prohibited_sources') -and $inlineNodes[0].Node.prohibited_to_populate){
    Ok 'inline_manual_blank strips engine-only prohibited_sources but remains inline'
}else{Bad 'inline_manual_blank renderer transform is incorrect'}

$sig=@($renNodes|Where-Object{$_.Node.kind -eq 'signature_block'})
if($sig.Count -eq 1 -and -not (HasP $sig[0].Node 'signer_role')){Ok 'signature_block strips assembly-only signer_role'}
else{Bad 'signature_block leaked signer_role'}

$paragraphWithId=@($renNodes|Where-Object{$_.Node.kind -eq 'paragraph' -and (HasP $_.Node 'id')})
$tableWithId=@($renNodes|Where-Object{$_.Node.kind -eq 'table' -and (HasP $_.Node 'id')})
$rowWithId=@($renNodes|Where-Object{$_.Node.kind -eq 'row' -and (HasP $_.Node 'id')})
if($paragraphWithId.Count -gt 0 -and $tableWithId.Count -eq 1 -and $rowWithId.Count -eq 1){
    Ok 'spec block IDs are copied to renderer id only on supported node kinds'
}else{Bad 'renderer id handoff is incomplete'}

$j1=ConvertTo-CanonicalAssemblyJson $L $deep
$j2=ConvertTo-CanonicalAssemblyJson $L $deep
if($j1 -ceq $j2){Ok 'canonical assembly serialisation is byte-deterministic within the reference harness'}
else{Bad 'canonical assembly serialisation is not deterministic'}
if($j1.Contains("`r")){Bad 'canonical assembly serialisation contains CR characters'}else{Ok 'canonical assembly serialisation uses LF newlines only'}
if($j1.EndsWith("`n")){Ok 'canonical assembly serialisation ends with one LF'}else{Bad 'canonical assembly serialisation lacks final LF'}
$lines=$j1 -split "`n"
if($lines.Count -gt 2 -and $lines[1].StartsWith('  "')){Ok 'canonical assembly serialisation uses two-space indentation'}
else{Bad 'canonical assembly serialisation does not use two-space indentation'}

# Repeat context proof
$deepResult=Test-Assembly -Loaded $L -Document $deep -Matter $deepMeta.matter -OrderManifest @($deepMeta.order_manifest)
if($deepResult.ok){Ok 'wildcard trace vendors.entries[].name resolves independently for both repeat iterations'}
else{Bad 'deep repeat fixture no longer validates'}

# Document-specific ASM-12 controls beyond fixture coverage
function Run-Control($doc,$matter,$manifest,[string]$want,[string]$label){
    $r=Test-Assembly -Loaded $L -Document $doc -Matter $matter -OrderManifest $manifest
    if(@($r.failures|ForEach-Object{$_.check_id}) -contains $want){Ok $label}else{Bad $label}
}

$baseDoc=[System.IO.File]::ReadAllText((Join-Path $here 'valid\v02-minimal-synthetic.json'),$enc)|ConvertFrom-Json

# F010 no_top value is banned even when no no_top content is traced.
$f010=$baseDoc|ConvertTo-Json -Depth 100|ConvertFrom-Json
$f010.document_key='option-to-purchase';$f010.trace.document_id='F010';$f010.title='F010 control'
foreach($rec in @(Get-AssemblyNodeRecords $f010)){$rec.Node.trace.document_id='F010'}
$m010=[pscustomobject]@{schema_version='1.0.0';property=[pscustomobject]@{occupancy='no_top'}}
Run-Control $f010 $m010 @('SYN-P-01') 'ASM-12' 'ASM-12 rejects F010 when canonical occupancy is no_top'

# F050 must not consume vendor-account field.
$f050=$baseDoc|ConvertTo-Json -Depth 100|ConvertFrom-Json
$f050.document_key='completion-account-purchaser';$f050.trace.document_id='F050';$f050.title='F050 control'
foreach($rec in @(Get-AssemblyNodeRecords $f050)){$rec.Node.trace.document_id='F050'}
$f050.sections[0].blocks[0].trace.canonical_fields=@('completion_account.vendor.net_proceeds')
$f050.sections[0].blocks[0].trace.calculation_ids=@('CALC-021')
$m050=[pscustomobject]@{schema_version='1.0.0';completion_account=[pscustomobject]@{vendor=[pscustomobject]@{net_proceeds=100}}}
Run-Control $f050 $m050 @('SYN-P-01') 'ASM-12' 'ASM-12 rejects vendor-account data in F050'

# F055 must not print F050 whole-month decomposition.
$f055=$baseDoc|ConvertTo-Json -Depth 100|ConvertFrom-Json
$f055.document_key='completion-account-vendor';$f055.trace.document_id='F055';$f055.title='F055 control'
foreach($rec in @(Get-AssemblyNodeRecords $f055)){$rec.Node.trace.document_id='F055'}
$f055.sections[0].blocks[0].trace.canonical_fields=@('apportionments.property_tax.whole_months')
$f055.sections[0].blocks[0].trace.calculation_ids=@('CALC-012')
$m055=[pscustomobject]@{schema_version='1.0.0';apportionments=[pscustomobject]@{property_tax=[pscustomobject]@{whole_months=1}}}
Run-Control $f055 $m055 @('SYN-P-01') 'ASM-12' 'ASM-12 rejects F050 month decomposition in F055'

Write-Host ''
Write-Host ("TOTAL: {0} checks, {1} passed, {2} failed" -f ($pass+$fail),$pass,$fail)
Write-Host 'SCOPE: local reference harness; PowerShell is not the production implementation language.'
if($fail -gt 0){exit 1}
