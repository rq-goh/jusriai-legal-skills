# Phase 5 mechanical assembly-model consistency checker.
#
# Cross-checks the machine assembly contract against its prose contract, matter schema,
# calculation registry, rendering primitives and renderer handoff. It does not parse document
# Markdown at runtime and does not implement a real document builder.

$ErrorActionPreference='Stop'
Set-StrictMode -Version 2.0

$here=Split-Path -Parent $MyInvocation.MyCommand.Path
$root=Split-Path -Parent (Split-Path -Parent $here)
$enc=New-Object System.Text.UTF8Encoding($false)

$asmPath=Join-Path $root 'knowledge\shared\generation\assembly-model.json'
$matterPath=Join-Path $root 'knowledge\shared\schemas\matter.schema.json'
$calcPath=Join-Path $root 'knowledge\shared\calculations\calculation.rules.json'
$condPath=Join-Path $root 'knowledge\shared\generation\condition-model.json'
$renderPath=Join-Path $root 'knowledge\shared\rendering\rendering-primitives.md'
$contractPath=Join-Path $root 'knowledge\shared\generation\assembly-contract.md'
$modelDocPath=Join-Path $root 'knowledge\shared\generation\document-assembly-model.md'
$rendererContractPath=Join-Path $root 'knowledge\shared\rendering\renderer-contract.md'

$asm=[System.IO.File]::ReadAllText($asmPath,$enc)|ConvertFrom-Json
$matter=[System.IO.File]::ReadAllText($matterPath,$enc)|ConvertFrom-Json
$calc=[System.IO.File]::ReadAllText($calcPath,$enc)|ConvertFrom-Json
$cond=[System.IO.File]::ReadAllText($condPath,$enc)|ConvertFrom-Json
$render=[System.IO.File]::ReadAllText($renderPath,$enc)
$contract=[System.IO.File]::ReadAllText($contractPath,$enc)
$modelDoc=[System.IO.File]::ReadAllText($modelDocPath,$enc)
$rendererContract=[System.IO.File]::ReadAllText($rendererContractPath,$enc)

$pass=0;$fail=0
function Ok($m){Write-Host ("  [PASS] {0}" -f $m);$script:pass++}
function Bad($m){Write-Host ("  [FAIL] {0}" -f $m);$script:fail++}
function Report($m,$ok,$d=''){if($ok){Ok $m}else{Bad ("{0}{1}" -f $m,$(if($d){" :: $d"}else{''}))}}
function Has($o,[string]$n){if($null -eq $o){return $false};return ($null -ne $o.PSObject.Properties[$n])}

Write-Host ''
Write-Host '========== PHASE 5 ASSEMBLY MODEL CONSISTENCY =========='

# Catalogue
$groups=@($asm.'x-catalogue'.groups.PSObject.Properties)
$kinds=@()
foreach($g in $groups){$kinds+=@($g.Value)}
$unique=@($kinds|Sort-Object -Unique)
Report 'catalogue declares exactly 11 groups' ($groups.Count -eq 11) "got $($groups.Count)"
Report 'catalogue resolves to exactly 19 unique runtime node kinds' ($unique.Count -eq 19) "got $($unique.Count)"
Report 'catalogue count metadata reconciles' ($asm.'x-catalogue'.catalogue_groups -eq 11 -and $asm.'x-catalogue'.kind_bearing_node_types -eq 19)

$expectedKinds=@('document','section','header','footer','paragraph','run','numbered_paragraph','numbering_definition','numbering_instance','table','row','cell','signature_block','manual_blank','inline_manual_blank','page_break','spacer','resolved_conditional','resolved_repeat')
Report 'all 19 expected runtime kinds are represented' (@(Compare-Object ($expectedKinds|Sort-Object) ($unique|Sort-Object)).Count -eq 0)

# Schema definitions for all kind-bearing nodes
$missingDefs=@($expectedKinds|Where-Object{-not (Has $asm.'$defs' $_)})
Report 'every runtime kind has a machine schema definition' ($missingDefs.Count -eq 0) ($missingDefs -join ',')

# Twelve checks
$checks=@($asm.'x-validation-checks')
$ids=@($checks|ForEach-Object{$_.id})
$expectedIds=1..12|ForEach-Object{'ASM-{0:D2}' -f $_}
Report 'ASM-01 through ASM-12 are each present exactly once' (@(Compare-Object $expectedIds ($ids|Sort-Object -Unique)).Count -eq 0 -and $ids.Count -eq 12)
$validCats=@('INPUT_MISSING','VALIDATION_FAILED','CALCULATION_BLOCKED','CONDITION_UNRESOLVED','DOCUMENT_CAPABILITY_EXCEEDED','SPEC_MAPPING_ERROR','ASSEMBLY_INCOMPLETE','RENDERER_FAILURE')
$badCats=@($checks|Where-Object{$validCats -notcontains $_.category}|ForEach-Object{$_.id})
Report 'all assembly failure categories belong to the engine error model' ($badCats.Count -eq 0) ($badCats -join ',')

# Document keys
$prod=@($asm.'x-document-keys'.production)
$test=@($asm.'x-document-keys'.test_only)
Report 'exactly five production document keys are declared' ($prod.Count -eq 5)
Report 'synthetic-assembly is the only test-only key' ($test.Count -eq 1 -and $test[0] -eq 'synthetic-assembly')
$docEnum=@($asm.'$defs'.document.properties.document_key.enum)
Report 'document_key enum is production + test-only keys exactly' (@(Compare-Object (($prod+$test)|Sort-Object) ($docEnum|Sort-Object)).Count -eq 0)

# Matter schema path inventory
$paths=New-Object System.Collections.Generic.HashSet[string]
$deref={
    param($n)
    if($null -eq $n){return $null}
    if(Has $n '$ref'){$k=$n.'$ref' -replace '^#/\$defs/','';return $matter.'$defs'.$k}
    return $n
}
$expand=$null
$expand={
    param($n,[string]$p)
    $n=&$deref $n;if($null -eq $n){return}
    if($p){[void]$paths.Add($p)}
    if((Has $n 'type') -and $n.type -eq 'array'){
        $it=&$deref $n.items
        if($it -and (Has $it 'properties')){foreach($q in $it.properties.PSObject.Properties){&$expand $q.Value ($p+'[].'+$q.Name)}}
        return
    }
    if(Has $n 'properties'){foreach($q in $n.properties.PSObject.Properties){&$expand $q.Value $(if($p){"$p.$($q.Name)"}else{$q.Name})}}
}
foreach($q in $matter.properties.PSObject.Properties){&$expand $q.Value $q.Name}

$badProh=New-Object System.Collections.Generic.List[string]
foreach($d in $asm.'x-document-prohibitions'.PSObject.Properties){
    $p=$d.Value
    foreach($x in @(if(Has $p 'forbidden_canonical_paths'){$p.forbidden_canonical_paths}else{@()})){
        if(-not $paths.Contains([string]$x)){$badProh.Add("$($d.Name):$x")}
    }
    foreach($x in @(if(Has $p 'forbidden_canonical_prefixes'){$p.forbidden_canonical_prefixes}else{@()})){
        $pre=[string]$x
        if(@($paths|Where-Object{$_ -eq $pre -or $_.StartsWith($pre+'.') -or $_.StartsWith($pre+'[]')}).Count -eq 0){$badProh.Add("$($d.Name):$pre")}
    }
    if(Has $p 'forbidden_canonical_value_matches'){
        foreach($q in $p.forbidden_canonical_value_matches.PSObject.Properties){if(-not $paths.Contains($q.Name)){$badProh.Add("$($d.Name):$($q.Name)")}}
    }
}
Report 'all document-prohibition canonical paths and prefixes resolve' ($badProh.Count -eq 0) ($badProh -join ',')

$calcIds=@($calc.rules|ForEach-Object{$_.id})
$badCalc=New-Object System.Collections.Generic.List[string]
foreach($d in $asm.'x-document-prohibitions'.PSObject.Properties){
    foreach($x in @(if(Has $d.Value 'forbidden_calculation_ids'){$d.Value.forbidden_calculation_ids}else{@()})){
        if($calcIds -notcontains [string]$x){$badCalc.Add("$($d.Name):$x")}
    }
}
Report 'all prohibited calculation IDs exist in calculation.rules.json' ($badCalc.Count -eq 0) ($badCalc -join ',')
Report 'F060 leaves CALC-024 as the sole allowed calculation provenance' (
    @($asm.'x-document-prohibitions'.F060.forbidden_calculation_ids).Count -eq ($calcIds.Count-1) -and
    @($asm.'x-document-prohibitions'.F060.forbidden_calculation_ids) -notcontains 'CALC-024'
)

# Links to Phase 4 and renderer primitives
Report 'assembly model points to the machine condition model' ($asm.'x-condition-model' -eq 'knowledge/shared/generation/condition-model.json')
Report 'condition model exists and still contains zero F060 content conditions' (
    @($cond.conditions|Where-Object{$_.document -eq 'F060'}).Count -eq 0 -and
    @($cond.branch_chains|Where-Object{$_.document -eq 'F060'}).Count -eq 0
)
$money=@('REN-001','REN-002','REN-003','REN-004','REN-009')
$missingMoney=@($money|Where-Object{$render -notmatch [regex]::Escape($_)})
Report 'all five money-trace rendering primitives exist' ($missingMoney.Count -eq 0) ($missingMoney -join ',')

# Contract text anchors: these are drift guards, not executable runtime parsing.
Report 'assembly contract documents the 19 node kinds' ($contract -match '19 runtime node kinds')
Report 'assembly contract documents ASM-01 through ASM-12' ($contract -match 'ASM-01' -and $contract -match 'ASM-12')
Report 'document-assembly prose distinguishes eleven catalogue groups from runtime kinds' ($modelDoc -match 'eleven catalogue groups' -and $modelDoc -match '19')
Report 'renderer contract includes tab_before' ($rendererContract -match 'tab_before')
Report 'renderer contract defines resolved_conditional and resolved_repeat as audit wrappers' ($rendererContract -match 'resolved_conditional' -and $rendererContract -match 'resolved_repeat')

# Handoff metadata
$emit=$asm.'x-contract-emission'
Report 'renderer handoff strips trace and order everywhere' (@(Compare-Object @('order','trace') (@($emit.strip_everywhere)|Sort-Object)).Count -eq 0)
Report 'numbered_paragraph handoff maps to paragraph numbering reference' (
    $emit.numbered_paragraph.kind -eq 'paragraph' -and
    $emit.numbered_paragraph.move.numbering_instance_id -eq 'numbering.instance_id' -and
    $emit.numbered_paragraph.move.numbering_level -eq 'numbering.level'
)
Report 'manual-blank safety source list is assembly-only' (@($emit.manual_blank_strip) -contains 'prohibited_sources')
Report 'inline-manual-blank safety source list is assembly-only' (@($emit.inline_manual_blank_strip) -contains 'prohibited_sources')
Report 'signature signer_role is assembly-only' (@($emit.signature_block_strip) -contains 'signer_role')

# No real builder in Phase 5
$builderCandidates=@(
    (Join-Path $root 'knowledge\shared\generation\builders')
    (Join-Path $root 'evals\documents\builders')
)
Report 'Phase 5 introduces no production document builder' (@($builderCandidates|Where-Object{Test-Path $_}).Count -eq 0)

Write-Host ''
Write-Host ("catalogue groups: {0}   runtime kinds: {1}   ASM checks: {2}   production keys: {3}" -f $groups.Count,$unique.Count,$checks.Count,$prod.Count)
if($fail -eq 0){Write-Host '';Write-Host 'RESULT: all consistency checks passed'}
else{Write-Host '';Write-Host ("RESULT: {0} consistency check(s) failed" -f $fail);exit 1}
