Set-StrictMode -Version Latest
$ErrorActionPreference='Stop'
$here=Split-Path -Parent $MyInvocation.MyCommand.Path
$root=(Resolve-Path (Join-Path $here '..\..\..')).Path
$enc=New-Object System.Text.UTF8Encoding($false)
. (Join-Path $root 'evals\assembly\assembly-runner.ps1')
. (Join-Path $here 'f060-builder.ps1')
function ReadJson([string]$p){return [System.IO.File]::ReadAllText($p,$enc)|ConvertFrom-Json}
function ReadText([string]$p){return [System.IO.File]::ReadAllText($p,$enc)}
$loaded=Import-AssemblyModel -ModelPath (Join-Path $root 'knowledge\shared\generation\assembly-model.json') -MatterSchemaPath (Join-Path $root 'knowledge\shared\schemas\matter.schema.json') -CalculationRegistryPath (Join-Path $root 'knowledge\shared\calculations\calculation.rules.json')
$pass=0;$fail=0
function Report([string]$name,[bool]$ok,[string]$detail=''){if($ok){$script:pass++;Write-Host ("  [PASS] "+$name)}else{$script:fail++;Write-Host ("  [FAIL] "+$name+$(if($detail){"  -> "+$detail}else{''}))}}
function PrintedText($doc){$parts=New-Object System.Collections.Generic.List[string];foreach($rec in @(Get-AssemblyNodeRecords $doc)){if($rec.Node.kind -eq 'run'){$parts.Add([string]$rec.Node.text)}};return ($parts.ToArray() -join "`n")}
Write-Host '';Write-Host '========== PHASE 6 F060 BUILDER FIXTURES ==========';Write-Host 'Reference builder: F060 -> resolved assembly JSON';Write-Host ''
$cases=@('single-vendor','multiple-vendors','manual-blanks-leakage-trap')
Write-Host '-- GOLDEN ASSEMBLY CASES'
foreach($stem in $cases){
    $matter=ReadJson (Join-Path $here ("valid\"+$stem+".json"));$meta=ReadJson (Join-Path $here ("valid\"+$stem+".meta.json"))
    try{$doc=Build-F060Assembly $matter;$res=Test-Assembly -Loaded $loaded -Document $doc -Matter $matter -OrderManifest @($meta.order_manifest);if(-not $res.ok){Report $stem $false ((@($res.failures)|ForEach-Object{$_.check_id+': '+$_.message}) -join ' | ');continue};$actual=ConvertTo-CanonicalAssemblyJson $loaded $doc;$gold=ReadText (Join-Path $here ("goldens\"+$stem+".golden.json"));Report ($stem+': generic ASM-01..12') $true;Report ($stem+': canonical assembly equals independent golden') ($actual -ceq $gold)}catch{Report $stem $false $_.Exception.Message}
}
Write-Host '';Write-Host '-- F060-SPECIFIC BEHAVIOURAL PROOFS'
$single=ReadJson (Join-Path $here 'valid\single-vendor.json');$sd=Build-F060Assembly $single;$body=@($sd.sections[0].blocks)
Report 'exactly 38 top-level body blocks are emitted' ($body.Count -eq 38)
$manifest=ReadJson (Join-Path $root 'knowledge\documents\f060-sale-proceeds-authority\f060-block-manifest.json')
Report 'body block IDs match accepted source order' ((@($body|ForEach-Object{$_.trace.spec_block_id}) -join ',') -eq (@($manifest.top_level_block_order) -join ','))
Report 'single-vendor copy preserves fixed plural We/our wording' ((PrintedText $sd).Contains('We refer to the completion of the sale of our Property'))
Report 'F060-H-02 consumes concrete vendor index 0' (@($body|Where-Object{$_.trace.spec_block_id -eq 'F060-H-02'})[0].trace.canonical_fields[0] -ceq 'vendors.entries[0].address')
Report 'open Date blank is deliberate and not hard-prohibited' ((@($body|Where-Object{$_.trace.spec_block_id -eq 'F060-L-01'})[0].prohibited_to_populate) -eq $false)
$multi=ReadJson (Join-Path $here 'valid\multiple-vendors.json');$md=Build-F060Assembly $multi;$mb=@($md.sections[0].blocks);$head=@($mb|Where-Object{$_.trace.spec_block_id -eq 'F060-H-01'})[0];$addr=@($mb|Where-Object{$_.trace.spec_block_id -eq 'F060-H-02'})[0];$rep=@($mb|Where-Object{$_.kind -eq 'resolved_repeat' -and $_.trace.spec_block_id -eq 'F060-X-01'})[0]
Report 'multiple-vendor header uses supplied CALC-024 joined names' ([string]$head.runs[0].text -ceq [string]$multi.vendors.names_joined)
Report 'multiple-vendor sender address is first-entry-only' ([string]$addr.runs[0].text -ceq [string]$multi.vendors.entries[0].address)
Report 'signature repeat count equals vendor count' (@($rep.iterations).Count -eq @($multi.vendors.entries).Count)
$names=@();foreach($it in @($rep.iterations)){$names += [string]$it.blocks[0].blocks[0].runs[0].text};Report 'signature names preserve source order' (($names -join '|') -ceq ((@($multi.vendors.entries)|ForEach-Object{$_.name}) -join '|'))
$leak=ReadJson (Join-Path $here 'valid\manual-blanks-leakage-trap.json');$ld=Build-F060Assembly $leak;$printed=PrintedText $ld;$planted=@('PLANTED BANK NAME','PLANTED ACCOUNT 9988','PLANTED FILE REF','PLANTED COLLECTING PERSON','PLANTED CHEQUE PAYEE','888888.88','54321.09','345678.9','17777.77','44444.44');$hits=@($planted|Where-Object{$printed.Contains($_)});Report 'rich F055/CPF/loan/agent values do not leak into printed F060 text' ($hits.Count -eq 0) ($hits -join ', ')
$payment=@(Get-AssemblyNodeRecords $ld|Where-Object{$_.Node.kind -eq 'manual_blank' -and $_.Node.trace.spec_block_id -match '^F060-P-0[1-5]$'}|ForEach-Object{$_.Node});Report 'exactly five hard-prohibited payment blanks are emitted' (($payment.Count -eq 5) -and (@($payment|Where-Object{-not $_.prohibited_to_populate}).Count -eq 0));Report 'payment blanks carry no canonical bound field trace' (@($payment|Where-Object{@($_.trace.canonical_fields).Count -ne 0}).Count -eq 0)
$calcHits=New-Object System.Collections.Generic.HashSet[string];$moneyHit=$false;foreach($rec in @(Get-AssemblyNodeRecords $ld)){foreach($cid in @($rec.Node.trace.calculation_ids)){[void]$calcHits.Add([string]$cid)};if(@($rec.Node.trace.rendering_primitive_ids|Where-Object{@('REN-001','REN-002','REN-003','REN-004','REN-009') -contains [string]$_}).Count -gt 0){$moneyHit=$true}};Report 'CALC-024 is the only calculation provenance in F060' (($calcHits.Count -eq 1) -and $calcHits.Contains('CALC-024'));Report 'no money rendering primitive appears anywhere in F060' (-not $moneyHit)
Write-Host '';Write-Host '-- FAIL-CLOSED BUILDER CONTROLS'
$missing=ReadJson (Join-Path $here 'valid\single-vendor.json');$missing.vendors.PSObject.Properties.Remove('names_joined');try{[void](Build-F060Assembly $missing);Report 'missing CALC-024 joined names blocks generation' $false 'builder unexpectedly succeeded'}catch{Report 'missing CALC-024 joined names blocks generation' ($_.Exception.Message -match '^INPUT_MISSING:')}
try{[void](New-F060ManualBlank -BlockId 'F060-P-01' -Order 0 -Label 'Name of Bank: ' -BlankStyle 'underscore_run' -Length 57 -Prohibited $true -ProhibitedSources @('loan_redemptions.entries[].mortgagee_name') -BoundValue 'DO NOT PRINT');Report 'hard-prohibited payment blank rejects a bound value' $false 'guard unexpectedly accepted a value'}catch{Report 'hard-prohibited payment blank rejects a bound value' ($_.Exception.Message -match '^SPEC_MAPPING_ERROR:')}
$short=ReadJson (Join-Path $here 'valid\single-vendor.json');$short.vendors.entries=@();try{[void](Build-F060Assembly $short);Report 'empty vendor collection blocks generation' $false 'builder unexpectedly succeeded'}catch{Report 'empty vendor collection blocks generation' ($_.Exception.Message -match '^INPUT_MISSING:')}
Write-Host '';Write-Host ("TOTAL: {0} checks, {1} passed, {2} failed" -f ($pass+$fail),$pass,$fail);Write-Host 'SCOPE: local reference harness; PowerShell is not the production implementation language.';if($fail -gt 0){exit 1}
