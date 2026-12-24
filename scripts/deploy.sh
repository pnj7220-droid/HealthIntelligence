#!/usr/bin/env bash
# Deploys and validates Health Intelligence 360 with sqlcmd (Linux, macOS, or inside the SQL Server container).
# Usage: scripts/deploy.sh <server> <data path as seen by SQL Server> [sql login]
# With a SQL login, put its password in the SQLCMDPASSWORD environment variable. Without one, integrated security is used.
set -euo pipefail
SERVER="${1:?server name required}"; DATA_PATH="${2:?data path required}"; LOGIN="${3:-}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
export PATH="$PATH:/opt/mssql-tools18/bin:/opt/mssql-tools/bin"
command -v sqlcmd >/dev/null || { echo "sqlcmd was not found. Install the Microsoft sqlcmd utility first." >&2; exit 1; }
AUTH=(-E)
if [[ -n "$LOGIN" ]]; then
  : "${SQLCMDPASSWORD:?set SQLCMDPASSWORD for the SQL login}"
  AUTH=(-U "$LOGIN")
fi
# -b stop on error, -I quoted identifiers on, -C accept a development certificate, -x leave $(...) text alone
run() { sqlcmd -S "$SERVER" "${AUTH[@]}" -b -I -C -x "$@"; }

for f in 01_create_database 02_schemas_and_tables 03_reference_data 04_staging_load 05_etl_procedures \
         06_reporting_views 07_ssrs_replacement 08_supervision_workflow 09_security; do
  echo "== $f"; run -i "$ROOT/sql/$f.sql"
done
for n in 1 2; do
  echo "== batch $n"
  run -d HealthIntelligence360 -Q "EXEC etl.usp_LoadStaging @DataPath = N'${DATA_PATH//\'/\'\'}', @BatchFolder = N'batch_00$n'; EXEC etl.usp_RunBatch @BatchId = $n;"
done
echo "== 10_validation_tests"; run -i "$ROOT/sql/10_validation_tests.sql" -W -s "|"
for f in 11_clinic_tables 12_clinic_load 13_clinic_reports; do echo "== $f"; run -i "$ROOT/sql/$f.sql"; done
echo "== clinic batch 101"
run -d HealthIntelligence360 -Q "EXEC etl.usp_LoadClinicStaging @DataPath = N'${DATA_PATH//\'/\'\'}', @BatchFolder = N'clinic_101'; EXEC etl.usp_RunClinicBatch @BatchId = 101;"
echo "== 14_clinic_validation_tests"; run -i "$ROOT/sql/14_clinic_validation_tests.sql" -W -s "|"
echo "Deployment finished and validated."
