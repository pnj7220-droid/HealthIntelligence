<#
.SYNOPSIS
  Deploys and validates Health Intelligence 360 with sqlcmd on Windows.
.EXAMPLE
  .\scripts\deploy.ps1 -Server localhost -DataPath C:\HI360\data\raw
.NOTES
  Uses Windows authentication. DataPath must be readable by the SQL Server service.
#>
param(
    [Parameter(Mandatory = $true)][string]$Server,
    [Parameter(Mandatory = $true)][string]$DataPath
)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
if (-not (Get-Command sqlcmd -ErrorAction SilentlyContinue)) { throw 'sqlcmd was not found. Install the Microsoft sqlcmd utility first.' }

function Invoke-Sql {
    param([string]$Label, [string[]]$Arguments)
    Write-Host "== $Label"
    # -b stop on error, -I quoted identifiers on, -C accept a development certificate, -x no variable substitution
    & sqlcmd -S $Server -E -b -I -C -x @Arguments
    if ($LASTEXITCODE -ne 0) { throw "$Label failed. Read the message above, fix the cause, then run this script again. It is safe to rerun." }
}

$files = '01_create_database', '02_schemas_and_tables', '03_reference_data', '04_staging_load', '05_etl_procedures',
         '06_reporting_views', '07_ssrs_replacement', '08_supervision_workflow', '09_security'
foreach ($f in $files) { Invoke-Sql $f @('-i', (Join-Path $root "sql\$f.sql")) }

$safePath = $DataPath.TrimEnd('\').Replace("'", "''")
foreach ($n in 1, 2) {
    $q = "EXEC etl.usp_LoadStaging @DataPath = N'$safePath', @BatchFolder = N'batch_00$n'; EXEC etl.usp_RunBatch @BatchId = $n;"
    Invoke-Sql "batch $n" @('-d', 'HealthIntelligence360', '-Q', $q)
}
Invoke-Sql '10_validation_tests' @('-i', (Join-Path $root 'sql\10_validation_tests.sql'), '-W', '-s', '|')
foreach ($f in '11_clinic_tables', '12_clinic_load', '13_clinic_reports') { Invoke-Sql $f @('-i', (Join-Path $root "sql\$f.sql")) }
$q = "EXEC etl.usp_LoadClinicStaging @DataPath = N'$safePath', @BatchFolder = N'clinic_101'; EXEC etl.usp_RunClinicBatch @BatchId = 101;"
Invoke-Sql 'clinic batch 101' @('-d', 'HealthIntelligence360', '-Q', $q)
Invoke-Sql '14_clinic_validation_tests' @('-i', (Join-Path $root 'sql\14_clinic_validation_tests.sql'), '-W', '-s', '|')
Write-Host 'Deployment finished and validated.'
