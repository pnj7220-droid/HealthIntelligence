# SSRS retirement plan

Microsoft states that [SSRS 2022 is the last version](https://learn.microsoft.com/en-us/sql/reporting-services/reporting-services-consolidation-faq), supported until January 11, 2033. Power BI Report Server is the on-premises successor and still runs paginated RDL reports. So there is time to do this carefully.

## Pick the right destination for each report

| Report type | Destination |
|---|---|
| Interactive, many users | Power BI or Tableau on the `rpt` views |
| Scheduled Excel or CSV | `rpt.ReportSubscription` with `python/report_runner.py` |
| Pixel-perfect or regulatory form | Keep as RDL on Power BI Report Server or as a Power BI paginated report |
| Unused | Archive, with owner sign-off |

The code here does not reproduce SSRS page layouts, PDF output or browser parameter screens. Reports that need those belong in the third row.

## Steps

1. **Inventory.** Run [01_inventory_ssrs.sql](01_inventory_ssrs.sql) against your ReportServer database. It only reads. Usage reflects the log retention period, often 60 days, so ask about quarterly and annual reports.
2. **Agree on owners.** Every report gets keep, replace or retire, in writing.
3. **Rebuild.** Copy a `rpt.usp_Report_*` procedure, keep the five standard parameters, and add one row to `rpt.ReportCatalog`.
4. **Run in parallel** for two reporting cycles. Compare totals and explain every difference.
5. **Switch over.** Add the subscription, tell recipients, and make the old report read only.
6. **Decommission.** Back up the ReportServer database and its encryption key, export RDL files, then stop the service. Remove it only after an agreed waiting period.

## Schedule delivery

Set the `HI360_ODBC` environment variable, then schedule this with Windows Task Scheduler:

```
python python\report_runner.py --frequency Monthly --out \\server\secured\reports
```

Try it without SQL Server by adding `--as-of 2026-12-01 --offline`.
