# Setup guide

Requires SQL Server 2019 or later. Developer Edition is free for non-production use. Choose one route.

## Route A: SQL Server Management Studio

1. Copy the whole project to `C:\HI360`. Do not use Desktop or Documents: SQL Server's service account usually cannot read them.
2. Open `sql\00_run_all.sql`.
3. Choose **Query > SQLCMD Mode**. Lines that start with `:` turn grey.
4. If you used another folder, edit the two paths at the top.
5. Press **F5**. The Messages tab should end with `10 complete` and `14 complete`, each saying that all validation checks passed.

To go one step at a time, open files 01 to 09 in order and press F5 on each. Then run this, followed by file 10:

```sql
USE HealthIntelligence360;
EXEC etl.usp_LoadStaging @DataPath = N'C:\HI360\data\raw', @BatchFolder = N'batch_001';
EXEC etl.usp_RunBatch @BatchId = 1;
EXEC etl.usp_LoadStaging @DataPath = N'C:\HI360\data\raw', @BatchFolder = N'batch_002';
EXEC etl.usp_RunBatch @BatchId = 2;
```

For the clinic module, open files 11, 12 and 13 in order, then run this and file 14:

```sql
EXEC etl.usp_LoadClinicStaging @DataPath = N'C:\HI360\data\raw', @BatchFolder = N'clinic_101';
EXEC etl.usp_RunClinicBatch @BatchId = 101;
```

## Route B: PowerShell

```
.\scripts\deploy.ps1 -Server localhost -DataPath C:\HI360\data\raw
```

## Route C: Docker

Copy `.env.example` to `.env`, set a password, then use the commands at the top of `docker-compose.yml`.

## Route D: GitHub, with nothing installed

Push the project to GitHub and open the **Actions** tab. The `validate` workflow starts a temporary SQL Server 2022, deploys twice, runs the validation script and all queries. A green check is your proof that it works on a real server.

## Try it

```sql
EXEC rpt.usp_RunReport @ReportCode = 'MONTHLY_POSITIVITY', @StartDate = '20260101', @EndDate = '20261130';
SELECT ReportCode, ReportTitle, Purpose FROM rpt.ReportCatalog;
SELECT * FROM ops.vw_WorkQueue;
```

## If something goes wrong

| Message | Cause | Fix |
|---|---|---|
| `Incorrect syntax near ':'` | SQLCMD Mode is off | Query > SQLCMD Mode |
| `Cannot bulk load ... Operating system error code 5` | The service account cannot read the folder | Give the SQL Server service account read permission, or move the project to `C:\HI360` |
| `Operating system error code 3` or `2` | Wrong path, or the file is on your computer and SQL Server is on another | Use a path that exists on the server |
| `You do not have permission to use the bulk load statement` | Missing server permission | Ask an administrator for ADMINISTER BULK OPERATIONS. On Linux before SQL Server 2025 CU3, a sysadmin must run the load |
| `Msg 50021 Staging is empty` | Load order | Run `etl.usp_LoadStaging` before `etl.usp_RunBatch` |
| Row counts differ in file 10 | Data was regenerated with another seed | Restore the shipped `data` folder |

A failed load rolls back the step that failed. See what happened with `SELECT * FROM audit.AuditETL ORDER BY AuditKey DESC;`, fix it, and run the batch again.
