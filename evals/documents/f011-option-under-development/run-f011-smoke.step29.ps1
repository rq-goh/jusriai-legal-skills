# Phase 7d F011 synthetic smoke test. Does not modify Google Drive or goldens.
# Run from a PowerShell 5.1+ terminal with the F011 draft builder alongside this file.
Set-StrictMode -Version Latest
$ErrorActionPreference='Stop'
$builder=Join-Path $PSScriptRoot 'f011-builder.draft.v3.step29.ps1'
$source=Join-Path $PSScriptRoot 'synthetic-f011-base.json'
if(-not (Test-Path -LiteralPath $builder)){throw 'Missing f011-builder.draft.v3.step29.ps1'}
if(-not (Test-Path -LiteralPath $source)){throw 'Missing synthetic-f011-base.json'}
. $builder

function Make-F011Synthetic([string]$Scenario){
    $m=Get-Content -LiteralPath $source -Raw -Encoding UTF8 | ConvertFrom-Json
    # Derived reference values are confirmed from this single synthetic input.
    $expiry=[datetime]::ParseExact($m.option.expiry_date,'yyyy-MM-dd',[System.Globalization.CultureInfo]::InvariantCulture)
    $start=[datetime]::ParseExact($m.option.date,'yyyy-MM-dd',[System.Globalization.CultureInfo]::InvariantCulture)
    $days=[int]($expiry-$start).TotalDays
    $m.option | Add-Member -NotePropertyName period_days -NotePropertyValue $days
    $percent=([decimal]$m.deposit.total_amount/[decimal]$m.sale.price_amount)*100
    $m.deposit | Add-Member -NotePropertyName percentage -NotePropertyValue $percent
    $vnames=@($m.vendors.entries | ForEach-Object { [string]$_.name })
    $pnames=@($m.purchasers.entries | ForEach-Object { [string]$_.name })
    $m.vendors | Add-Member -NotePropertyName names_joined -NotePropertyValue ($vnames -join ' and ')
    $m.purchasers | Add-Member -NotePropertyName names_joined -NotePropertyValue ($pnames -join ' and ')
    $m.vendors | Add-Member -NotePropertyName is_plural -NotePropertyValue $false
    $m.purchasers | Add-Member -NotePropertyName is_plural -NotePropertyValue $false
    switch($Scenario){
       'no_top' { }
       'vacant' { $m.property.occupancy='vacant' }
       'tenanted' {
           $m.property.occupancy='tenanted'
           $m | Add-Member -NotePropertyName tenancy -NotePropertyValue ([pscustomobject]@{tenant_name='Synthetic Tenant';agreement_date='2026-02-01'})
       }
       'commercial_agent' {
           $m.property.occupancy='vacant';$m.property.use_type='commercial'
           $m | Add-Member -NotePropertyName agent -NotePropertyValue ([pscustomobject]@{name='Synthetic Agent';commission_rate_percent=1})
       }
       'corporate_multiple' {
           $m.property.occupancy='vacant';$m.property.building_type='landed'
           $secondVendor=($m.vendors.entries[0] | ConvertTo-Json -Depth 10 | ConvertFrom-Json)
           $secondVendor.name='Synthetic Second Vendor'
           $m.vendors.entries=@($m.vendors.entries)+@($secondVendor)
           $secondPurchaser=($m.purchasers.entries[0] | ConvertTo-Json -Depth 10 | ConvertFrom-Json)
           $secondPurchaser.name='Synthetic Second Purchaser'
           $m.purchasers.entries=@($m.purchasers.entries)+@($secondPurchaser)
           $m.vendors.is_plural=$true;$m.purchasers.is_plural=$true
           $m.vendors.names_joined='Example Vendor Two and Synthetic Second Vendor'
           $m.purchasers.names_joined='Example Purchaser Two and Synthetic Second Purchaser'
           $m.document_specific.f011 | Add-Member -NotePropertyName property_tax_stakeholding_amount -NotePropertyValue 0
       }
       default {throw "Unknown scenario $Scenario"}
    }
    return $m
}
function Make-F011Conditions($m){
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
function Extract-F011Runs($Node){
    $out=New-Object System.Collections.Generic.List[string]
    if($null -eq $Node){return ''}
    if($Node -is [array]){foreach($v in $Node){$out.Add((Extract-F011Runs $v))};return ($out -join ' ')}
    if($Node -is [pscustomobject]){
        if($null -ne $Node.PSObject.Properties['kind'] -and $Node.kind -eq 'run' -and $null -ne $Node.text){$out.Add([string]$Node.text)}
        foreach($p in $Node.PSObject.Properties){
            if($p.Name -in @('runs','blocks','iterations','rows','cells','sections')){$out.Add((Extract-F011Runs $p.Value))}
        }
    }
    return ($out -join '')
}

$passed=0
foreach($scenario in @('no_top','vacant','tenanted','commercial_agent','corporate_multiple')){
    try{
        $m=Make-F011Synthetic $scenario
        $flags=Make-F011Conditions $m
        $branches=@{'CHAIN-F011-C-05'=[string]$m.completion.period_input_side;'CHAIN-F011-C-10'=[string]$m.property.occupancy}
        $vf=@($m.vendors.entries | ForEach-Object { $_.party_type -eq 'company' })
        $pf=@($m.purchasers.entries | ForEach-Object { $_.party_type -eq 'company' })
        $result=Build-F011Assembly -Matter $m -Conditions $flags -Branches $branches -VendorCompanyFlags $vf -PurchaserCompanyFlags $pf
        if($result.document_key -ne 'option-under-development'){throw 'Incorrect document key'}
        if($result.numbering_definitions.Count -ne 3){throw 'Expected three numbering definitions'}
        $runs=Extract-F011Runs $result
        if($runs -notmatch 'Original Agreement'){throw 'Original Agreement wording missing'}
        if($runs -match '«|»'){throw 'Unresolved merge token'}
        if($scenario -eq 'no_top' -and $runs -match 'once prior to completion during reasonable hours'){throw 'No TOP incorrectly permits access'}
        if($scenario -eq 'tenanted' -and $runs -notmatch 'Synthetic Tenant'){throw 'Tenancy branch missing'}
        if($scenario -eq 'commercial_agent' -and $runs -notmatch 'Synthetic Agent'){throw 'Agent branch missing'}
        if($scenario -eq 'corporate_multiple' -and $runs -notmatch 'stakeholders pending an assessment'){throw 'Zero tax stakeholding incorrectly excluded'}
        Write-Output "CASE $scenario : PASS"
        $passed++
    }catch{
        Write-Output "CASE $scenario : FAIL"
        Write-Output ("DETAIL: "+$_.Exception.Message)
    }
}
Write-Output "F011 SMOKE TEST: $passed / 5 PASS"
if($passed -ne 5){exit 1}
