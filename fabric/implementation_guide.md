# Microsoft Fabric implementation guide

**Status: instructions and templates. Never run in a Fabric tenant.** Fabric changes often, so confirm preview features before relying on them.

## 1. Set up

1. Create a workspace on a Fabric or trial capacity.
2. Create a lakehouse `hi360_landing` and a warehouse `hi360_wh`.
3. In the lakehouse, create `Files/hi360` and upload the ten CSV files from `data/dashboard_ready/powerbi`.

## 2. Create and load the warehouse

1. Run [01_create_warehouse_tables.sql](01_create_warehouse_tables.sql) once.
2. In [02_load_from_onelake.sql](02_load_from_onelake.sql), replace the two placeholders and run it.
3. Run [03_views_and_checks.sql](03_views_and_checks.sql), then `SELECT * FROM hi.vw_LoadReconciliation;`. Every row should say OK.

The [COPY INTO from OneLake pattern](https://community.fabric.microsoft.com/t5/Fabric-Updates-Blog/OneLake-as-a-Source-for-COPY-INTO-and-OPENROWSET-Preview/ba-p/5172646) was announced as a preview. If it is unavailable to you, use a Copy activity from the lakehouse to each table.

## 3. Build the pipeline `pl_hi360_daily`

| Order | Activity | Setting |
|---|---|---|
| 1 | Get Metadata | Confirm the ten files exist |
| 2 | If Condition | Stop with a Fail activity if any is missing |
| 3 | Script | Contents of `02_load_from_onelake.sql`, without the `GO` lines |
| 4 | Stored procedure | `hi.usp_ReconcileLoad`, with `LoadId` set to `@pipeline().RunId` |
| 5 | Semantic model refresh | The Power BI model |
| On failure | Outlook or Teams | Pipeline name, run ID and error |

Expected row counts are written into `hi.vw_LoadReconciliation` for the shipped files. For live feeds, replace them with counts from a manifest file.

## 4. What changes from SQL Server

| SQL Server | Fabric Warehouse |
|---|---|
| Enforced keys | [Keys must be NOT ENFORCED](https://learn.microsoft.com/en-us/fabric/data-warehouse/tsql-surface-area), so the pipeline tests them |
| `nvarchar`, `tinyint` | `varchar`, `smallint` |
| Identity surrogate keys | Joins on business codes |
| Rowstore and filtered indexes | Not used |

## 5. Moving existing SSIS packages

The [Invoke SSIS Package activity](https://learn.microsoft.com/en-ie/fabric/data-factory/invoke-ssis-package-activity) can run packages stored in OneLake. It was documented as a preview, with no connection to on-premises sources, private networks or custom components. A package that reads local files must read from cloud storage first.

Suggested order: run both paths in parallel, compare reports for two cycles, then retire the old path.
