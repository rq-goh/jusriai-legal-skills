Set-StrictMode -Version Latest
$ErrorActionPreference='Stop'
$here=Split-Path -Parent $MyInvocation.MyCommand.Path
$root=(Resolve-Path (Join-Path $here '..\..\..')).Path
$enc=New-Object System.Text.UTF8Encoding($false)
function ReadJson([string]$p){return [System.IO.File]::ReadAllText($p,$enc)|ConvertFrom-Json}
function HasP($o,[string]$n){if($null -eq $o){return $false};return ($null -ne $o.PSObject.Properties[$n])}
$pass=0;$fail=0
function Report([string]$name,[bool]$ok,[string]$detail=''){if($ok){$script:pass++;Write-Host ("  [PASS] "+$name)}else{$script:fail++;Write-Host ("  [FAIL] "+$name+$(if($detail){"  ("+$detail+")"}else{''}))}}
Write-Host '';Write-Host '========== PHASE 6 F060 BUILDER CONSISTENCY =========='
$manifest=ReadJson (Join-Path $root 'knowledge\documents\f060-sale-proceeds-authority\f060-block-manifest.json')
$asm=ReadJson (Join-Path $root 'knowledge\shared\generation\assembly-model.json')
$cond=ReadJson (Join-Path $root 'knowledge\shared\generation\condition-model.json')
$calc=ReadJson (Join-Path $root 'knowledge\shared\calculations\calculation.rules.json')
$builderPath=Join-Path $root 'evals\documents\f060-sale-proceeds-authority\f060-builder.ps1';$builderText=[System.IO.File]::ReadAllText($builderPath,$enc)
$ids=@($manifest.top_level_block_order)
Report 'manifest declares exactly 38 unique F060 body blocks' (($ids.Count -eq 38) -and (@($ids|Select-Object -Unique).Count -eq 38))
Report 'manifest declares exactly 17 spacer blocks' (@($manifest.spacer_counts.PSObject.Properties).Count -eq 17)
$emptyCount=0;foreach($p in $manifest.spacer_counts.PSObject.Properties){$emptyCount += [int]$p.Value};Report 'spacer manifest preserves 19 source empty paragraphs' ($emptyCount -eq 19)
Report 'manual-completion inventory reconciles to 8 items' (@($manifest.manual_completion_inventory).Count -eq 8)
Report 'exactly 6 items are assembly manual_blank nodes' (@($manifest.manual_completion_inventory|Where-Object{$_.assembly_kind -eq 'manual_blank'}).Count -eq 6)
Report 'exactly 5 payment blanks are hard-prohibited' ([int]$manifest.prohibited_manual_blank_count -eq 5)
$f060p=$asm.'x-document-prohibitions'.F060;$hard=@($f060p.hard_prohibited_manual_blank_ids)
Report 'assembly model hard-prohibits exactly F060-P-01 to F060-P-05' (($hard -join ',') -eq 'F060-P-01,F060-P-02,F060-P-03,F060-P-04,F060-P-05')
Report 'assembly model separately allows the open F060-L-01 date blank' ((@($f060p.allowed_unbound_manual_blank_ids) -join ',') -eq 'F060-L-01')
Report 'assembly model version is 1.2.0' ([string]$asm.'x-registry-version' -eq '1.2.0')
Report 'paragraph border space is per edge' ((HasP $asm.'$defs'.border.oneOf[1].properties 'space') -and -not (HasP $asm.'$defs'.paragraph_borders.properties 'space'))
Report 'F060 still has zero content conditions' ((@($cond.conditions|Where-Object{$_.document -eq 'F060'}).Count -eq 0) -and (@($cond.branch_chains|Where-Object{$_.document -eq 'F060'}).Count -eq 0))
$calcIds=@($calc.rules|ForEach-Object{[string]$_.id});Report 'CALC-024 exists' ($calcIds -contains 'CALC-024')
Report 'manifest allows CALC-024 as the only F060 output calculation' ((@($manifest.calculation_ids_allowed_in_output) -join ',') -eq 'CALC-024')
$requiredTokens=@('F060-H-01','F060-H-02','F060-L-01','F060-P-01','F060-P-02','F060-P-03','F060-P-04','F060-P-05','F060-X-01','vendors.entries[0].address','CALC-024','REN-006','REN-014','REN-023','REN-025','REN-039','REN-040');$missing=@($requiredTokens|Where-Object{-not $builderText.Contains($_)});Report 'builder contains all required production block/path/primitive tokens' ($missing.Count -eq 0) ($missing -join ', ')
$forbidden=@('PropAdd','VenSolFirm','VenSolAdd','VenSolName','VENAMECOMP','VENNAMECOMP');$legacyHits=@($forbidden|Where-Object{$builderText.Contains($_)});Report 'builder contains no executable legacy HotDocs field names' ($legacyHits.Count -eq 0) ($legacyHits -join ', ')
Report 'builder source is ASCII-only for Windows PowerShell 5.1 safety' (@($builderText.ToCharArray()|Where-Object{[int]$_ -gt 127}).Count -eq 0)
Report 'builder constructs en dash from Unicode code point rather than a source literal' ($builderText.Contains('[char]0x2013'))
Write-Host '';Write-Host ("TOTAL: {0} checks, {1} passed, {2} failed" -f ($pass+$fail),$pass,$fail);if($fail -gt 0){exit 1}
