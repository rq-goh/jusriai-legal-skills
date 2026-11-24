# F010 new-case test runner.
#
#   T1  Baseline regression: the unchanged baseline pilot still passes (DOCX validation 50/50).
#   T1b Phase 9 builder fixtures still pass (run-f010-fixtures.ps1).
#   T2  Synthetic new case (landed, tenanted, two purchasers, agent) generates a uniquely named
#       DOCX and validation report that pass, and the Word content matches the supplied matter.
#   T3  Negative cases must be REJECTED with the expected reason and must leave no DOCX behind:
#       missing mandatory inputs (all listed), schema violation, missing purchaser ID,
#       agent named without a rate, fractional rate, unknown top-level field.
#
# Usage (project root):
#   powershell -NoProfile -ExecutionPolicy Bypass -File evals\documents\f010-option-to-purchase\run-f010-new-case-tests.ps1
#
# Each pipeline run takes around a minute, so run it in the background if the shell times out.

Set-StrictMode -Version Latest
$ErrorActionPreference='Continue'

$here=Split-Path -Parent $MyInvocation.MyCommand.Path
$root=(Resolve-Path (Join-Path $here '..\..\..')).Path
$pilot=Join-Path $here 'pilot'
$drafts=Join-Path $root 'outputs\drafts'
$negDir=Join-Path $drafts 'pilot-work\new-case-negative'
$synMatter=Join-Path $here 'new-cases\syn-f010-landed-tenanted-pair.json'
$synMeta=Join-Path $here 'new-cases\syn-f010-landed-tenanted-pair.meta.json'
$enc=New-Object System.Text.UTF8Encoding($false)
New-Item -ItemType Directory -Force -Path $negDir | Out-Null

$script:pass=0; $script:fail=0
function Report([string]$id,[string]$name,[bool]$ok,[string]$detail=''){
    if($ok){$script:pass++; Write-Host ('[PASS] '+$id+' '+$name)}
    else{$script:fail++; Write-Host ('[FAIL] '+$id+' '+$name+$(if($detail){' -> '+$detail}else{''}))}
}
function Run-Ps([string[]]$psArgs){
    $out=& powershell -NoProfile -ExecutionPolicy Bypass -File @psArgs 2>&1 | Out-String
    return [pscustomobject]@{Exit=$LASTEXITCODE; Text=$out}
}

# Build a mutated copy of the synthetic matter for a negative case.
function New-Variant([string]$name,[scriptblock]$mutate){
    $m=[System.IO.File]::ReadAllText($synMatter,$enc)|ConvertFrom-Json
    & $mutate $m
    $p=Join-Path $negDir ($name+'.json')
    [System.IO.File]::WriteAllText($p,($m|ConvertTo-Json -Depth 20),$enc)
    return $p
}
function Docx-Count([string]$label){
    return @(Get-ChildItem -Path $drafts -Filter ('F010-'+$label+'-*.docx') -ErrorAction SilentlyContinue).Count
}

Write-Host ''
Write-Host '== T1 Baseline regression =='
$r=Run-Ps @((Join-Path $pilot 'run-f010-pilot.ps1'))
Report 'T1.1' 'baseline pilot exits 0' ($r.Exit -eq 0) ($r.Text.Split("`n")|Select-Object -Last 3|Out-String)
Report 'T1.2' 'baseline DOCX validation is 50 passed, 0 failed' ($r.Text -match 'VALIDATION 50 passed, 0 failed of 50')
Report 'T1.3' 'baseline golden equality holds' ($r.Text -match 'golden_equal=True')

$r=Run-Ps @((Join-Path $here 'run-f010-fixtures.ps1'))
Report 'T1b' 'Phase 9 builder fixtures: no FAIL lines and exit 0' (($r.Exit -eq 0) -and ($r.Text -notmatch '\[FAIL\]')) ($r.Text.Split("`n")|Select-Object -Last 3|Out-String)

Write-Host ''
Write-Host '== T2 Synthetic new case =='
$r=Run-Ps @((Join-Path $pilot 'run-f010-pilot.ps1'),'-MatterPath',$synMatter,'-MetaPath',$synMeta,'-Label','SYN-LANDED-TENANTED-PAIR')
Report 'T2.1' 'new-case pipeline exits 0' ($r.Exit -eq 0) ($r.Text.Split("`n")|Select-Object -Last 6|Out-String)
$docxLine=[regex]::Match($r.Text,'DOCX=(.+)').Groups[1].Value.Trim()
$repLine=[regex]::Match($r.Text,'REPORT=(.+)').Groups[1].Value.Trim()
$contentLine=[regex]::Match($r.Text,'CONTENT_REPORT=(.+)').Groups[1].Value.Trim()
Report 'T2.2' 'uniquely named DOCX written (F010-SYN-LANDED-TENANTED-PAIR-<stamp>.docx)' (($docxLine -match 'F010-SYN-LANDED-TENANTED-PAIR-\d{8}-\d{6}\.docx$') -and (Test-Path $docxLine)) $docxLine
$repJson=[regex]::Replace($repLine,'\.md$','.json')
if(Test-Path $repJson){
    $rep=[System.IO.File]::ReadAllText($repJson,$enc)|ConvertFrom-Json
    Report 'T2.3' 'DOCX validation report: 50 checks, 0 failed' (([int]$rep.checks_total -eq 50) -and ([int]$rep.checks_failed -eq 0)) ("total="+$rep.checks_total+" failed="+$rep.checks_failed)
    Report 'T2.4' 'validation report names the synthetic scenario' ([string]$rep.scenario -like 'F010-SYN-LANDED-TENANTED-PAIR-*')
}else{ Report 'T2.3' 'DOCX validation report written' $false $repLine }
if(Test-Path $contentLine){
    $cr=[System.IO.File]::ReadAllText($contentLine,$enc)|ConvertFrom-Json
    Report 'T2.5' 'content assertions against the supplied matter: 0 failed' ([int]$cr.checks_failed -eq 0) ("passed="+$cr.checks_passed+" failed="+$cr.checks_failed)
}else{ Report 'T2.5' 'content assertions report written' $false $contentLine }
$stemName=[System.IO.Path]::GetFileNameWithoutExtension($docxLine)
$pipeRep=Join-Path $drafts ('pilot-work\'+$stemName+'.pipeline-report.json')
if(Test-Path $pipeRep){
    $pr=[System.IO.File]::ReadAllText($pipeRep,$enc)|ConvertFrom-Json
    Report 'T2.6' 'ASM-07 checked against an independent new-case manifest' ([bool]$pr.order_manifest_independent -and [bool]$pr.assembly_asm_checks.ok) ("independent="+$pr.order_manifest_independent)
    Report 'T2.7' 'mandatory-input gate complete and precision gate passed' ([bool]$pr.missing_inputs.complete -and [bool]$pr.precision_gate.ok)
}else{ Report 'T2.6' 'pipeline report written' $false $pipeRep }

Write-Host ''
Write-Host '== T2b Source case F010-INTERLACE-2026-001 (fictional parties on a real listing) =='
$intMatter=Join-Path $here 'new-cases\src-f010-interlace-2026-001.json'
$intMeta=Join-Path $here 'new-cases\src-f010-interlace-2026-001.meta.json'
# Remove only this test's own earlier regression artefacts so the run is repeatable.
Get-ChildItem -Path $drafts -Filter 'F010-INTERLACE-2026-001-regression*' -ErrorAction SilentlyContinue | Remove-Item -Force
$r=Run-Ps @((Join-Path $pilot 'run-f010-pilot.ps1'),'-MatterPath',$intMatter,'-MetaPath',$intMeta,'-Label','INTERLACE-2026-001','-OutputName','F010-INTERLACE-2026-001-regression.docx')
Report 'T2b.1' 'Interlace case pipeline exits 0' ($r.Exit -eq 0) ($r.Text.Split("`n")|Select-Object -Last 6|Out-String)
$ivRep=Join-Path $drafts 'F010-INTERLACE-2026-001-regression-validation-report.json'
$ivCon=Join-Path $drafts 'F010-INTERLACE-2026-001-regression-content-report.json'
if(Test-Path $ivRep){ $iv=[System.IO.File]::ReadAllText($ivRep,$enc)|ConvertFrom-Json; Report 'T2b.2' 'Interlace DOCX validation: 50 checks, 0 failed' (([int]$iv.checks_total -eq 50) -and ([int]$iv.checks_failed -eq 0)) ("total="+$iv.checks_total+" failed="+$iv.checks_failed) } else { Report 'T2b.2' 'Interlace validation report written' $false }
if(Test-Path $ivCon){ $ic=[System.IO.File]::ReadAllText($ivCon,$enc)|ConvertFrom-Json; Report 'T2b.3' 'Interlace content assertions: 0 failed' ([int]$ic.checks_failed -eq 0) ("passed="+$ic.checks_passed+" failed="+$ic.checks_failed) } else { Report 'T2b.3' 'Interlace content report written' $false }

Write-Host ''
Write-Host '== T3 Negative cases (must be rejected, no DOCX produced) =='

# T3.1 missing mandatory inputs: both removed fields must be listed in one response.
$p=New-Variant 'missing-two-inputs' { param($m) $m.sale.PSObject.Properties.Remove('price_amount'); $m.option.PSObject.Properties.Remove('fee_amount') }
$r=Run-Ps @((Join-Path $pilot 'run-f010-pilot.ps1'),'-MatterPath',$p,'-MetaPath',$synMeta,'-Label','NEG-MISSING')
Report 'T3.1a' 'missing mandatory inputs: run rejected' ($r.Exit -ne 0)
Report 'T3.1b' 'missing mandatory inputs: MISSING_INPUTS lists sale.price_amount' ($r.Text -match 'MISSING_INPUTS' -and $r.Text -match 'sale\.price_amount') $r.Text
Report 'T3.1c' 'missing mandatory inputs: MISSING_INPUTS lists option.fee_amount too (all listed)' ($r.Text -match 'option\.fee_amount') $r.Text
Report 'T3.1d' 'missing mandatory inputs: no DOCX produced' ((Docx-Count 'NEG-MISSING') -eq 0)

# T3.2 schema violation: enum outside the option set.
$p=New-Variant 'schema-enum' { param($m) $m.property.building_type='condo' }
$r=Run-Ps @((Join-Path $pilot 'run-f010-pilot.ps1'),'-MatterPath',$p,'-MetaPath',$synMeta,'-Label','NEG-SCHEMA-ENUM')
Report 'T3.2a' 'schema enum violation: rejected at the schema gate' (($r.Exit -ne 0) -and ($r.Text -match 'SCHEMA_FAILED') -and ($r.Text -match 'building_type')) $r.Text
Report 'T3.2b' 'schema enum violation: no DOCX produced' ((Docx-Count 'NEG-SCHEMA-ENUM') -eq 0)

# T3.3 missing purchaser identity number (schema-required).
$p=New-Variant 'missing-purchaser-id' { param($m) $m.purchasers.entries[0].PSObject.Properties.Remove('id_number') }
$r=Run-Ps @((Join-Path $pilot 'run-f010-pilot.ps1'),'-MatterPath',$p,'-MetaPath',$synMeta,'-Label','NEG-PURCHASER-ID')
Report 'T3.3a' 'missing purchaser ID: rejected' (($r.Exit -ne 0) -and ($r.Text -match 'SCHEMA_FAILED') -and ($r.Text -match 'id_number')) $r.Text
Report 'T3.3b' 'missing purchaser ID: no DOCX produced' ((Docx-Count 'NEG-PURCHASER-ID') -eq 0)

# T3.4 agent named without a commission rate.
$p=New-Variant 'agent-without-rate' { param($m) $m.agent.PSObject.Properties.Remove('commission_rate_percent') }
$r=Run-Ps @((Join-Path $pilot 'run-f010-pilot.ps1'),'-MatterPath',$p,'-MetaPath',$synMeta,'-Label','NEG-AGENT-RATE')
Report 'T3.4a' 'agent without rate: rejected (not invented)' (($r.Exit -ne 0) -and ($r.Text -match 'MISSING_INPUTS|VALIDATION_FAILED|commission_rate')) $r.Text
Report 'T3.4b' 'agent without rate: no DOCX produced' ((Docx-Count 'NEG-AGENT-RATE') -eq 0)

# T3.5 fractional commission rate (builder would otherwise round it silently).
$p=New-Variant 'fractional-rate' { param($m) $m.agent.commission_rate_percent=2.5 }
$r=Run-Ps @((Join-Path $pilot 'run-f010-pilot.ps1'),'-MatterPath',$p,'-MetaPath',$synMeta,'-Label','NEG-PRECISION')
Report 'T3.5a' 'fractional rate: rejected by precision gate' (($r.Exit -ne 0) -and ($r.Text -match 'PRECISION_UNSUPPORTED')) $r.Text
Report 'T3.5b' 'fractional rate: no DOCX produced' ((Docx-Count 'NEG-PRECISION') -eq 0)

# T3.6 unknown top-level field (no silent extra data).
$p=New-Variant 'unknown-field' { param($m) $m | Add-Member -NotePropertyName 'legal_advice' -NotePropertyValue 'x' }
$r=Run-Ps @((Join-Path $pilot 'run-f010-pilot.ps1'),'-MatterPath',$p,'-MetaPath',$synMeta,'-Label','NEG-EXTRA-FIELD')
Report 'T3.6a' 'unknown field: rejected by schema (additionalProperties)' (($r.Exit -ne 0) -and ($r.Text -match 'SCHEMA_FAILED')) $r.Text
Report 'T3.6b' 'unknown field: no DOCX produced' ((Docx-Count 'NEG-EXTRA-FIELD') -eq 0)

Write-Host ''
Write-Host ("TOTAL: {0} checks, {1} passed, {2} failed" -f ($script:pass+$script:fail),$script:pass,$script:fail)
if($script:fail -gt 0){ exit 1 }
exit 0
