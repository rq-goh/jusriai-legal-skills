# F010 end-to-end pilot driver.
#
# Runs the EXISTING Phase 9 F010 builder (../f010-builder.ps1) and the existing
# assembly / condition / validation harnesses for one synthetic matter, then emits:
#   1. the canonical assembly JSON (compared byte-for-byte with the golden when one exists);
#   2. the renderer-contract JSON (Emit-RendererContract), the handoff to the DOCX renderer;
#   3. a validation/assembly report JSON.
#
# No builder, wording, condition or golden is modified here.

param(
    [Parameter(Mandatory=$true)][string]$Stem,
    [Parameter(Mandatory=$true)][string]$OutDir,
    # New-case mode: an explicit matter JSON (and optionally its expected block manifest).
    # When omitted, the fixture under valid\<Stem>.json is used, exactly as before.
    [string]$MatterPath='',
    [string]$MetaPath=''
)
Set-StrictMode -Version Latest
$ErrorActionPreference='Stop'

$here=Split-Path -Parent $MyInvocation.MyCommand.Path
$f010Dir=Split-Path -Parent $here
$root=(Resolve-Path (Join-Path $here '..\..\..\..')).Path
$enc=New-Object System.Text.UTF8Encoding($false)

. (Join-Path $root 'evals\assembly\assembly-runner.ps1')
. (Join-Path $root 'evals\conditions\condition-runner.ps1')
. (Join-Path $root 'evals\validation\validation-runner.ps1')
. (Join-Path $f010Dir 'f010-builder.ps1')

function ReadJson([string]$p){return [System.IO.File]::ReadAllText($p,$enc)|ConvertFrom-Json}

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

# Same condition resolution as run-f010-fixtures.ps1.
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

if($MatterPath){
    $matterPath=(Resolve-Path $MatterPath).Path
    $metaPath=if($MetaPath){(Resolve-Path $MetaPath).Path}else{''}
}else{
    $matterPath=Join-Path $f010Dir ('valid\'+$Stem+'.json')
    $metaPath=Join-Path $f010Dir ('valid\'+$Stem+'.meta.json')
}
$goldenPath=Join-Path $f010Dir ('goldens\'+$Stem+'.golden.json')
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null

$matter=ReadJson $matterPath
$meta=$null
if($metaPath -and (Test-Path $metaPath)){$meta=ReadJson $metaPath}
$report=[ordered]@{stem=$Stem;steps=@()}

# 0. Mandatory-input gate (existing registry: document_requirements + either/or groups +
#    INPUT_MISSING assertions). Every missing input is listed in one response; nothing is
#    inferred or defaulted.
$mi=Get-MissingInputs -Loaded $vr -Matter $matter -Document 'F010' -Phase 'PRE_CALC'
$report.missing_inputs=[ordered]@{complete=[bool]$mi.complete; missing=@($mi.missing|ForEach-Object{[string]$_.path})}
if(-not $mi.complete){
    $lines=@($mi.missing|ForEach-Object{'  - '+[string]$_.path+': '+[string]$_.message})
    throw ("MISSING_INPUTS: "+@($mi.missing).Count+" mandatory input(s) absent; nothing was generated.`n"+($lines -join "`n"))
}

# 0b. Precision gate. The F010 builder prints percentages as whole numbers ([int] cast), so a
#     fractional rate would be rounded silently in the legal wording. Refuse it instead.
$precisionIssues=New-Object System.Collections.Generic.List[string]
if($matter.PSObject.Properties['deposit'] -and $matter.deposit.PSObject.Properties['percentage']){
    $p=[double]$matter.deposit.percentage
    if([math]::Floor($p) -ne $p){$precisionIssues.Add("deposit.percentage $p is not a whole number; F010 prints whole percentages and would round it")}
}
if($matter.PSObject.Properties['agent'] -and $matter.agent.PSObject.Properties['commission_rate_percent']){
    $p=[double]$matter.agent.commission_rate_percent
    if([math]::Floor($p) -ne $p){$precisionIssues.Add("agent.commission_rate_percent $p is not a whole number; F010 prints whole percentages and would round it")}
}
$report.precision_gate=[ordered]@{ok=($precisionIssues.Count -eq 0); issues=@($precisionIssues.ToArray())}
if($precisionIssues.Count -gt 0){throw ("PRECISION_UNSUPPORTED: nothing generated.`n"+(@($precisionIssues|ForEach-Object{'  - '+$_}) -join "`n"))}

# 1. Validation (pre-calculation), existing F010 validation registry.
$v=Invoke-Validation -Loaded $vr -Matter $matter -Document 'F010' -Phase 'PRE_CALC'
$vFail=@($v.failures)
$report.validation_pre_calc=[ordered]@{ok=($vFail.Count -eq 0); failures=@($vFail|ForEach-Object{[string]$_.validation_id})}
if($vFail.Count -gt 0){
    $lines=@($vFail|ForEach-Object{'  - '+[string]$_.validation_id+': '+[string]$_.message})
    throw ("VALIDATION_FAILED: "+($report.validation_pre_calc.failures -join ', ')+"`n"+($lines -join "`n"))
}

# 1b. Calculations: existing Phase 3 engine, run in its own process (helper names differ).
$calcPath=Join-Path $OutDir ($Stem+'.calculation-report.json')
$calcOut=& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $here 'calc-f010-matter.ps1') -MatterPath $matterPath -OutPath $calcPath
if($LASTEXITCODE -ne 0){throw "CALCULATION_FAILED: see $calcPath"}
$calcSummary=ReadJson $calcPath
$report.calculations=[ordered]@{passed=[bool]$calcSummary.passed; trace_records=[int]$calcSummary.trace_records; disagreements=@($calcSummary.disagreements)}

# 2. Conditions + builder.
$r=Resolve-F010Conditions $matter
$doc=Build-F010Assembly $matter $r.Global $r.Branches $r.VendorCompany $r.PurchaserCompany

# 3. Generic assembly checks ASM-01..12. ASM-07 compares against an INDEPENDENT expected
#    manifest when one is supplied (fixture meta or new-case meta). Without one, the manifest
#    is only self-consistent, and the report says so rather than claiming an independent check.
$independentManifest=($null -ne $meta)
$expectedManifest=if($independentManifest){@($meta.order_manifest)}else{@(Get-BlockManifest $doc)}
$a=Test-Assembly -Loaded $asm -Document $doc -Matter $matter -OrderManifest $expectedManifest
$report.order_manifest_independent=$independentManifest
$report.assembly_asm_checks=[ordered]@{ok=[bool]$a.ok; failures=@($a.failures|ForEach-Object{[string]$_.check_id+': '+$_.message})}
if(-not $a.ok){throw "ASSEMBLY_FAILED: $($report.assembly_asm_checks.failures -join ' | ')"}

# 4. Canonical assembly JSON + independent golden comparison (if present).
$canonical=ConvertTo-CanonicalAssemblyJson $asm $doc
[System.IO.File]::WriteAllText((Join-Path $OutDir ($Stem+'.assembly.json')),$canonical,$enc)
if(Test-Path $goldenPath){
    $goldObj=ReadJson $goldenPath
    $gold=ConvertTo-CanonicalAssemblyJson $asm $goldObj
    $report.golden_equal=[ordered]@{checked=$true; equal=[bool]($canonical -ceq $gold)}
} else {
    $report.golden_equal=[ordered]@{checked=$false}
}

# 5. Renderer-contract payload (the handoff consumed by the DOCX renderer).
$contract=Emit-RendererContract $doc
$contractJson=$contract|ConvertTo-Json -Depth 100
[System.IO.File]::WriteAllText((Join-Path $OutDir ($Stem+'.renderer-contract.json')),$contractJson,$enc)

$report.ok=$true
$reportPath=Join-Path $OutDir ($Stem+'.pipeline-report.json')
[System.IO.File]::WriteAllText($reportPath,($report|ConvertTo-Json -Depth 20),$enc)
$goldenStatus=$(if($report.golden_equal.checked){[string]$report.golden_equal.equal}else{'not-checked'})
Write-Host ('PILOT_OK stem='+$Stem+' golden_equal='+$goldenStatus+' out='+$OutDir)
