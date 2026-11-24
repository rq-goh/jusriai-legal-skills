# Runs the existing Phase 3 calculation engine on one F010 matter in its own process, so its
# helper functions do not collide with the builder/condition/validation harnesses.
# Writes a JSON summary: ok, succeeded rules, conflicts, and per-output agreement with the entered matter.
param([Parameter(Mandatory=$true)][string]$MatterPath,[Parameter(Mandatory=$true)][string]$OutPath)
Set-StrictMode -Version Latest
$ErrorActionPreference='Stop'
$here=Split-Path -Parent $MyInvocation.MyCommand.Path
$root=(Resolve-Path (Join-Path $here '..\..\..\..')).Path
$enc=New-Object System.Text.UTF8Encoding($false)
. (Join-Path $root 'evals\calculations\calculation-runner.ps1')
$L=Import-CalculationRegistry `
    -RegistryPath (Join-Path $root 'knowledge\shared\calculations\calculation.rules.json') `
    -SchemaPath (Join-Path $root 'knowledge\shared\schemas\matter.schema.json') `
    -ValidationRegistryPath (Join-Path $root 'knowledge\shared\validation\validation.rules.json')
$matter=[System.IO.File]::ReadAllText($MatterPath,$enc)|ConvertFrom-Json
$r=Invoke-Calculations -Loaded $L -Matter $matter -Document 'F010' -ValidationGateResults @{}
$trace=@($r.trace)
$disagree=@($trace|Where-Object{ -not $_.agrees })
$summary=[ordered]@{
    ok=[bool]$r.ok
    error=[string]$r.error
    succeeded=@($r.succeeded)
    skipped_not_required=@($r.skipped)
    blocked=@($r.blocked).Count
    missing_prerequisites=@($r.missing_prerequisites).Count
    validation_gate_failures=@($r.validation_gate_failures).Count
    conflicts=@($r.conflicts).Count
    trace_records=$trace.Count
    disagreements=@($disagree|ForEach-Object{ [string]$_.calculation_id+' '+[string]$_.output_path })
    outputs=@($trace|ForEach-Object{ [ordered]@{calculation_id=[string]$_.calculation_id;output_path=[string]$_.output_path;value=[string]$_.value;computed=[string]$_.computed;agrees=[bool]$_.agrees} })
}
$summary['passed']=($summary.ok -and $summary.conflicts -eq 0 -and $summary.disagreements.Count -eq 0 -and $summary.blocked -eq 0 -and $summary.missing_prerequisites -eq 0 -and $summary.validation_gate_failures -eq 0)
[System.IO.File]::WriteAllText($OutPath,($summary|ConvertTo-Json -Depth 8),$enc)
Write-Host ('CALC passed='+$summary.passed+' records='+$summary.trace_records)
if(-not $summary.passed){ exit 1 }
