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
Write-Host '========== PHASE 7 F050 BUILDER CONSISTENCY =========='

$man=ReadJson (Join-Path $root 'knowledge\documents\f050-purchaser-completion-account\f050-block-manifest.json')
$asm=ReadJson (Join-Path $root 'knowledge\shared\generation\assembly-model.json')
$cond=ReadJson (Join-Path $root 'knowledge\shared\generation\condition-model.json')
$calc=ReadJson (Join-Path $root 'knowledge\shared\calculations\calculation.rules.json')
$bp=Join-Path $root 'evals\documents\f050-purchaser-completion-account\f050-builder.ps1'
$bt=[System.IO.File]::ReadAllText($bp,$enc)

Report 'manifest uses completion-account-purchaser document key' ([string]$man.document_key -eq 'completion-account-purchaser')
Report 'manifest declares one 12-row table' (($man.source_table_count -eq 1) -and ($man.source_table_row_count -eq 12))
Report 'table grid widths are exactly 4428 / 2430 / 2385' ((@($man.table.column_widths) -join ',') -eq '4428,2430,2385')
Report 'physical row 7 contains both R-07a and R-07b' ((@($man.table.physical_rows[6].logical_ids) -join ',') -eq 'F050-R-07a,F050-R-07b')
Report 'rows 10-12 use merged label cells' ((@($man.table.merged_label_rows) -join ',') -eq '10,11,12')
Report 'deduction and running amount columns remain distinct' (($man.table.deduction_amount_column -eq 2) -and ($man.table.running_amount_column -eq 3))
Report 'empty legacy header is recorded' ($man.header.present -and $man.header.is_empty)
Report 'exact F050 footer is recorded' ([string]$man.footer.text -eq 'F050 - Completion Account to Purchaser')

$want=@('COND-F050-001','COND-F050-002','COND-F050-003','COND-F050-004','INL-F050-001','INL-F050-002')
$have=@($cond.conditions|Where-Object{$_.document -eq 'F050'}|ForEach-Object{$_.condition_id}|Sort-Object)
Report 'machine condition model contains exactly the six F050 conditions' (($have -join ',') -eq (($want|Sort-Object) -join ','))
Report 'manifest block conditions match machine model' ((@($man.condition_inventory.block_conditions) -join ',') -eq 'COND-F050-001,COND-F050-002,COND-F050-003,COND-F050-004')
Report 'manifest inline conditions match machine model' ((@($man.condition_inventory.inline_conditions) -join ',') -eq 'INL-F050-001,INL-F050-002')

$calcIds=@($calc.rules|ForEach-Object{$_.id})
$missing=@($man.calculation_ids_printed_or_used|Where-Object{$calcIds -notcontains $_})
Report 'all F050 printed/used calculation IDs exist' ($missing.Count -eq 0) ($missing -join ', ')
Report 'vendor-account CALC-016..021 are explicitly prohibited' ((@($man.prohibited_account_calculation_ids) -join ',') -eq 'CALC-016,CALC-017,CALC-018,CALC-019,CALC-020,CALC-021')
Report 'assembly model prohibits vendor-account paths in F050' ((@($asm.'x-document-prohibitions'.F050.forbidden_canonical_prefixes) -contains 'completion_account.vendor') -and (@($asm.'x-document-prohibitions'.F050.forbidden_canonical_prefixes) -contains 'cpf_refunds'))

$must=@(
 'F050-R-01','F050-R-03','F050-R-05','F050-R-07a','F050-R-07b','F050-R-08','F050-R-10','F050-R-11','F050-R-12',
 'COND-F050-001','COND-F050-004','INL-F050-001','INL-F050-002','CALC-022','REN-001','REN-004','REN-005','REN-006'
)
$miss=@($must|Where-Object{-not $bt.Contains($_)})
Report 'builder contains all critical row/condition/calc/rendering tokens' ($miss.Count -eq 0) ($miss -join ', ')
Report 'builder preserves the stray dollar sign in the GST label' ($bt.Contains('GST payable on Commercial Property$'))
Report 'builder preserves F050 deposit wording' ($bt.Contains('Deposit Paid (Option Fee + Amount paid on exercise of Option)'))
Report 'builder does not contain F055 deposit wording' (-not $bt.Contains('Deposit (Option fee + fee paid on exercise of option)'))

$legacy=@('PropAdd','PROPDEPOSIT','PropTaxApportion','MaintenanceApportion','PurCompletionTotal','SALESLESSRENTETC','ASK Property Details')
$legacyHits=@($legacy|Where-Object{$bt.Contains($_)})
Report 'builder contains no executable legacy HotDocs field/ASK names' ($legacyHits.Count -eq 0) ($legacyHits -join ', ')
Report 'builder source is ASCII-only for Windows PowerShell 5.1 safety' (@($bt.ToCharArray()|Where-Object{[int]$_ -gt 127}).Count -eq 0)

Write-Host ''
Write-Host ("TOTAL: {0} checks, {1} passed, {2} failed" -f ($pass+$fail),$pass,$fail)
if($fail -gt 0){exit 1}
