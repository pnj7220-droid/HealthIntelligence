# SSIS implementation guide

**Status: instructions. No package has been built or run.** The tested logic stays in the T-SQL procedures; SSIS handles files, order and alerts.

Needs Visual Studio with the SQL Server Integration Services Projects extension, and a deployed database.

## 1. Project

1. Create an **Integration Services Project** named `HI360_ETL`.
2. Set `TargetServerVersion` to match your server.
3. Add project parameters: `ServerName` (String), `DataPath` (String), `BatchId` (Int32).
4. Add an OLE DB connection manager `HI360` using Windows authentication. Set its `ServerName` property by expression to `@[$Project::ServerName]`.
5. Set `ProtectionLevel` to `DontSaveSensitive` so no password is stored.

## 2. Package `Load_Batch.dtsx`

Add a String variable `BatchFolder` with this expression:

```
"batch_" + RIGHT("000" + (DT_WSTR, 3) @[$Project::BatchId], 3)
```

| Order | Task | Setting |
|---|---|---|
| 1 | Execute SQL: Clear staging | `TRUNCATE TABLE stg.Encounter;` and the other ten tables |
| 2 | Sequence container: Load files | One Data Flow per CSV file |
| 3 | Execute SQL: Run batch | `EXEC etl.usp_RunBatch @BatchId = ?`, parameter 0 mapped to `BatchId` |
| 4 | Execute SQL: Count breaches | `SELECT COUNT(*) FROM audit.AuditDataQuality WHERE BatchId = ? AND RuleStatus = 'Breach'`, single row result into `Breaches` |
| 5 | Send Mail or your alert tool | Precedence expression `@[User::Breaches] > 0` |

Join the tasks with green success arrows.

## 3. Data flow, using encounters as the example

1. **Flat File Source.** Header row on, text qualifier `"`, row delimiter `{LF}`, every column `DT_STR` length 50. Set `ConnectionString` by expression to `@[$Project::DataPath] + "\\" + @[User::BatchFolder] + "\\encounter.csv"`.
2. **Conditional Split.** Output `Empty line` when `ISNULL(RecordSeq) || TRIM(RecordSeq) == ""`. Everything else continues.
3. **Row Count** into a variable for the log.
4. **OLE DB Destination** to `stg.Encounter`, fast load, table lock on.
5. On the source, set **Error** and **Truncation** to Redirect row, and send those rows to a dated reject file.

Do not repeat business rules here. Two versions of a rule will drift apart.

## 4. Incremental loads

Raise `BatchId` for each new extract. The procedures insert new rows, update changed ones and ignore repeats, so a failed package can be restarted.

## 5. Deploy and schedule

1. Create the SSISDB catalog in SSMS, then deploy the project to it.
2. Create an environment per server and map the parameters.
3. Schedule with SQL Server Agent, using a proxy account with least privilege.

## 6. Acceptance checks

- `sql/10_validation_tests.sql` passes.
- Row counts in staging equal the file rows.
- Running the same batch again adds nothing.
- Renaming a file makes the package fail and alert.
