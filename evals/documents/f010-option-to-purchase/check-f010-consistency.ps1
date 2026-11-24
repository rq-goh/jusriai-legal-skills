# Phase 9 F010 reference-builder consistency checker.
Set-StrictMode -Version Latest
$ErrorActionPreference='Stop'

$here=Split-Path -Parent $MyInvocation.MyCommand.Path
$root=(Resolve-Path (Join-Path $here '..\..\..')).Path
$enc=New-Object System.Text.UTF8Encoding($false)

function ReadJson([string]$p){return [System.IO.File]::ReadAllText($p,$enc)|ConvertFrom-Json}
$pass=0;$fail=0
function Report([string]$name,[bool]$ok,[string]$detail=''){
    if($ok){$script:pass++;Write-Host ('  [PASS] '+$name)}
    else{$script:fail++;Write-Host ('  [FAIL] '+$name+$(if($detail){'  ('+$detail+')'}else{''}))}
}

Write-Host ''
Write-Host '========== PHASE 9 F010 BUILDER CONSISTENCY =========='

$man=ReadJson (Join-Path $root 'knowledge\documents\f010-option-to-purchase\f010-block-manifest.json')
$asm=ReadJson (Join-Path $root 'knowledge\shared\generation\assembly-model.json')
$cond=ReadJson (Join-Path $root 'knowledge\shared\generation\condition-model.json')
$calc=ReadJson (Join-Path $root 'knowledge\shared\calculations\calculation.rules.json')
$bp=Join-Path $here 'f010-builder.ps1'
$bt=[System.IO.File]::ReadAllText($bp,$enc)

Report 'manifest uses option-to-purchase document key' ([string]$man.document_key -eq 'option-to-purchase')
Report 'f010v2 is explicitly excluded' ([string]$man.excluded_source_family -eq 'f010v2')
Report 'F011 is recorded as mutually exclusive' ([string]$man.mutually_exclusive_document -eq 'F011')
Report 'source has 165 body paragraphs and seven tables' (($man.source_body_paragraph_count -eq 165) -and ($man.source_table_count -eq 7))
Report 'exactly three legal source tables are retained' (($man.included_source_table_count -eq 3) -and ($man.excluded_scaffolding_table_count -eq 4))
Report 'F010 has no header and exact footer' ((-not $man.header.present) -and ([string]$man.footer.text -eq 'F010 Option To Purchase'))
Report 'main numbering preserves two levels from legacy numId 30' (($man.numbering.main_terms.legacy_num_id -eq 30) -and (@($man.numbering.main_terms.levels).Count -eq 2))
Report 'GST list preserves legacy numId 32 and start at 3' (($man.numbering.gst_schedule_c.legacy_num_id -eq 32) -and ($man.numbering.gst_schedule_c.levels[0].start -eq 3))
Report 'clause numbering is explicitly prohibited from hardcoding' ([bool]$man.numbering.hardcoded_clause_numbers_prohibited)

$f010Conds=@($cond.conditions|Where-Object{$_.document -eq 'F010'}|ForEach-Object{$_.condition_id}|Sort-Object)
$f010Chains=@($cond.branch_chains|Where-Object{$_.document -eq 'F010'}|ForEach-Object{$_.chain_id}|Sort-Object)
Report 'machine condition model contains exactly twenty F010 conditions' ($f010Conds.Count -eq 20)
Report 'manifest condition inventory matches the twenty machine conditions' (($f010Conds -join ',') -eq ((@($man.condition_inventory.conditions)|Sort-Object) -join ','))
Report 'machine condition model contains exactly two F010 branch chains' (($f010Chains -join ',') -eq 'CHAIN-F010-C-04,CHAIN-F010-C-12')
Report 'manifest branch-chain inventory matches the machine model' (($f010Chains -join ',') -eq ((@($man.condition_inventory.branch_chains)|Sort-Object) -join ','))

Report 'assembly model is version 1.2.0' ([string]$asm.'x-registry-version' -eq '1.2.0')
Report 'assembly catalogue declares nineteen runtime node kinds' ($asm.'x-catalogue'.kind_bearing_node_types -eq 19)
Report 'inline_manual_blank is in the manual-blank catalogue group' (@($asm.'x-catalogue'.groups.manual_blank) -contains 'inline_manual_blank')
Report 'paragraph runs admit inline_manual_blank' ([string]$asm.'$defs'.paragraph.properties.runs.items.oneOf[1].'$ref' -eq '#/$defs/inline_manual_blank')
Report 'numbered paragraph runs admit inline_manual_blank' ([string]$asm.'$defs'.numbered_paragraph.properties.runs.items.oneOf[1].'$ref' -eq '#/$defs/inline_manual_blank')

$calcIds=@($calc.rules|ForEach-Object{$_.id})
$missing=@($man.calculation_ids_printed_or_used|Where-Object{$calcIds -notcontains $_})
Report 'all F010 printed/used calculation IDs exist' ($missing.Count -eq 0) ($missing -join ', ')
$c18=$calc.rules|Where-Object{$_.id -eq 'CALC-018'}|Select-Object -First 1
Report 'CALC-018 remains no-derivation' (@($c18.outputs).Count -eq 0)

Report 'AMR-023 keeps sale-price sentence unconditional and unique' (($man.accepted_control_flow_fix.sale_price_sentence -eq 'always exactly once') -and ($man.accepted_control_flow_fix.commercial_gst_schedule -eq 'condition COND-F010-001 only'))
Report 'three F010 repeat families are explicit in the manifest' (@($man.repeat_inventory).Count -eq 3)
Report 'acceptance lead preserves six source blank paragraphs' ($man.acceptance_lead_spacer.count -eq 6)
Report 'manual completion is represented by inline_manual_blank' (@($man.manual_blank_inventory|Where-Object{$_.representation -ne 'inline_manual_blank'}).Count -eq 0)
Report 'all manual blanks are prohibited from autofill by policy' ([bool]$man.manual_blank_prohibited_to_autofill)

$must=@(
 'F010-S-01','F010-S-14','F010-C-01','F010-C-06','F010-C-12','F010-C-16','F010-X-01','F010-X-02',
 'F010-A-04','F010-A-05','F010-A-06','F010-A-07',
 'F010-NUM-MAIN','F010-NUM-GST','inline_manual_blank','REN-051',
 'COND-F010-001','COND-F010-004','CHAIN-F010-C-04','CHAIN-F010-C-12','INL-F010-015','INL-F010-016',
 'CALC-023','CALC-024','CALC-025','CALC-006'
)
$miss=@($must|Where-Object{-not $bt.Contains($_)})
Report 'builder contains critical F010 block/condition/numbering/calc tokens' ($miss.Count -eq 0) ($miss -join ', ')
Report 'builder contains no CALC-018 provenance' (-not $bt.Contains("'CALC-018'"))
Report 'builder contains no f010v2 reference' (-not $bt.ToLowerInvariant().Contains('f010v2'))
Report 'builder contains no F011 legal-source reference' (-not $bt.Contains('F011-'))
Report 'builder preserves mixed-case acceptance subject literal' ($bt.Contains('PuRCHASE OF Property AT : '))
Report 'builder source is ASCII-only for Windows PowerShell 5.1 safety' (@($bt.ToCharArray()|Where-Object{[int]$_ -gt 127}).Count -eq 0)
Report 'builder constructs non-ASCII punctuation from code points/placeholders' ($bt.Contains('[char]0x2019') -and $bt.Contains('[char]0x2013'))

$validCount=@(Get-ChildItem (Join-Path $here 'valid') -Filter '*.json'|Where-Object{$_.Name -notlike '*.meta.json'}).Count
$goldCount=@(Get-ChildItem (Join-Path $here 'goldens') -Filter '*.golden.json').Count
$invalidCount=@(Get-ChildItem (Join-Path $here 'invalid') -Filter '*.json'|Where-Object{$_.Name -notlike '*.meta.json'}).Count
Report 'six valid matters and six independent goldens exist' (($validCount -eq 6) -and ($goldCount -eq 6))
Report 'four fail-closed F010 matters exist' ($invalidCount -eq 4)

Write-Host ''
Write-Host ("TOTAL: {0} checks, {1} passed, {2} failed" -f ($pass+$fail),$pass,$fail)
if($fail -gt 0){exit 1}
