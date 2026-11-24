# F010 end-to-end pilot: matter -> schema gate -> mandatory-input gate -> validation -> calculations
# -> F010 builder -> assembly (ASM-01..12, golden) -> renderer contract -> DOCX (based on the
# original template) -> DOCX validation.
#
# Usage (from the project root):
#   Baseline fixture (unchanged behaviour):
#     powershell -NoProfile -ExecutionPolicy Bypass -File evals\documents\f010-option-to-purchase\pilot\run-f010-pilot.ps1
#   New case from a supplied matter JSON (uniquely named outputs):
#     powershell -NoProfile -ExecutionPolicy Bypass -File evals\documents\f010-option-to-purchase\pilot\run-f010-pilot.ps1 `
#         -MatterPath evals\documents\f010-option-to-purchase\new-cases\syn-f010-landed-tenanted-pair.json `
#         -MetaPath   evals\documents\f010-option-to-purchase\new-cases\syn-f010-landed-tenanted-pair.meta.json `
#         -Label      SYN-LANDED-TENANTED-PAIR
#
# Outputs (outputs\drafts):
#   baseline:  F010-pilot-baseline.docx, F010-pilot-validation-report.md / .json
#   new case:  F010-<Label>-<yyyyMMdd-HHmmss>.docx, and matching -validation-report.md / .json
#   pilot-work\                               intermediate assembly, contract and pipeline reports
param(
    [string]$Stem='baseline-residential-vacant-single',
    [string]$DocxName='F010-pilot-baseline.docx',
    [string]$MatterPath='',
    [string]$MetaPath='',
    [string]$Label='',
    # Optional exact DOCX file name for a new case (no timestamp). Never overwrites.
    [string]$OutputName=''
)
Set-StrictMode -Version Latest
$ErrorActionPreference='Stop'

$here=Split-Path -Parent $MyInvocation.MyCommand.Path
$root=(Resolve-Path (Join-Path $here '..\..\..\..')).Path
$drafts=Join-Path $root 'outputs\drafts'
$work=Join-Path $drafts 'pilot-work'
$template=Join-Path $root 'legacy\document-families\f010-option-to-purchase\docx\f010.docx'
$py='python'

if($MatterPath){
    if(-not $Label){ throw 'NEW_CASE: -Label is required when -MatterPath is given' }
    if(-not (Test-Path $MatterPath)){ throw "NEW_CASE: matter file not found: $MatterPath" }
    $safeLabel=($Label -replace '[^A-Za-z0-9]+','-').Trim('-')
    if(-not $safeLabel){ throw 'NEW_CASE: -Label must contain letters or digits' }

    Write-Host '== 0. Canonical schema gate (matter.schema.json, Draft 2020-12, all errors listed) =='
    $schemaOut=& $py (Join-Path $here 'validate_matter_schema.py') --matter $MatterPath
    $schemaExit=$LASTEXITCODE
    $schemaOut | ForEach-Object { Write-Host $_ }
    if($schemaExit -ne 0){ throw 'SCHEMA_GATE_FAILED: matter does not conform to matter.schema.json; nothing generated' }

    if($OutputName){
        if($OutputName -notmatch '^[A-Za-z0-9._-]+\.docx$'){ throw "NEW_CASE: -OutputName must be a plain .docx file name: $OutputName" }
        $Stem=[System.IO.Path]::GetFileNameWithoutExtension($OutputName)
        $DocxName=$OutputName
    }else{
        $stamp=Get-Date -Format 'yyyyMMdd-HHmmss'
        $Stem=('F010-'+$safeLabel+'-'+$stamp)
        $DocxName=$Stem+'.docx'
    }
    # Never overwrite an earlier generated document: a name collision fails instead.
    if(Test-Path (Join-Path (Join-Path (Resolve-Path (Join-Path $here '..\..\..\..')).Path 'outputs\drafts') $DocxName)){
        throw "OUTPUT_EXISTS: $DocxName already exists; choose another -Label or wait a second"
    }
}
$reportBase=$(if($MatterPath){$Stem+'-validation-report'}else{'F010-pilot-validation-report'})

Write-Host '== 1. Builder pipeline (mandatory inputs, validation, calculations, F010 builder, ASM checks, golden) =='
$buildArgs=@{Stem=$Stem;OutDir=$work}
if($MatterPath){ $buildArgs['MatterPath']=$MatterPath }
if($MetaPath){ $buildArgs['MetaPath']=$MetaPath }
& (Join-Path $here 'build-f010-pilot.ps1') @buildArgs
if($LASTEXITCODE -ne 0){ throw 'builder pipeline failed' }
$contract=Join-Path $work ($Stem+'.renderer-contract.json')

Write-Host '== 2. Renderer adapter: renderer contract -> DOCX (template-based) =='
$docx=Join-Path $drafts $DocxName
& $py (Join-Path $here 'render_f010_docx.py') --contract $contract --template $template --out $docx --log (Join-Path $work ($Stem+'.render-log.json'))
if($LASTEXITCODE -ne 0){ throw 'DOCX render failed' }

Write-Host '== 3. DOCX validation report =='
$reportMd=Join-Path $drafts ($reportBase+'.md')
$reportJson=Join-Path $drafts ($reportBase+'.json')
& $py (Join-Path $here 'validate_f010_docx.py') --contract $contract --docx $docx --template $template --report-json $reportJson --report-md $reportMd --scenario $Stem
$v=$LASTEXITCODE
Write-Host ('DOCX='+$docx)
Write-Host ('REPORT='+$reportMd)
if($v -ne 0){ throw 'DOCX validation failed; see report' }

if($MatterPath){
    Write-Host '== 4. New-case content assertions (the Word file checked against the supplied matter) =='
    $contentJson=Join-Path $drafts ($Stem+'-content-report.json')
    & $py (Join-Path $here 'assert_new_case_docx.py') --docx $docx --matter $MatterPath --report-json $contentJson
    if($LASTEXITCODE -ne 0){ throw 'NEW-CASE CONTENT ASSERTIONS FAILED; see output' }
    Write-Host ('CONTENT_REPORT='+$contentJson)
}
Write-Host 'F010 PILOT COMPLETE'
