# Test evidence

Recorded 24 December 2026 with Python 3.13, R 4.6 and seed 36024.

## Executed

| Check | Result |
|---|---|
| Automated tests (`python -m pytest -q`) | 104 passed |
| Generator run twice | Identical files |
| Clinic module: planted against detected defects | 1,104 of 1,104, no extras |
| Clinic waits, visit times, treatment times, survey scores | Match independent pandas and NumPy results |
| Clinic reports, all and small sites | No person count from 1 to 10 shown |
| Planted defects against detected defects | 3,281 of 3,281, no extras |
| Accepted rows against raw files | Exact match for all five fact tables |
| Batch 2 loaded twice, then batch 1 loaded late | No change |
| MMWR weeks, 2021 to 2027 | All 2,556 dates match the `epiweeks` library |
| Positivity, age-adjusted rates, percentiles, revisits | Match independent pandas, NumPy or statsmodels results |
| R against Python | Nine shared estimates agree within 0.001 |
| `deploy.sh` and `deploy.ps1` | Command order and stop-on-error confirmed with a stand-in for sqlcmd |

## Parsed only

Every numbered script in `sql` apart from `00_run_all.sql`, plus the optional, SSRS and query scripts, passed Microsoft's ScriptDom parser using SQL Server 2019 grammar. Parsing finds syntax errors. It does not prove run-time behavior.

## Not yet run

- Any script on a live SQL Server. That includes BULK INSERT, transactions, error handling, the report dispatcher, the approval procedure and row security. `10_validation_tests.sql` and the GitHub workflow cover these.
- `00_run_all.sql`, the Agent job, the SSRS inventory and the runner's SQL Server mode.
- Fabric scripts, DAX measures, SSIS steps, Power BI and Tableau builds.

## Problems found by testing, now fixed

| Problem | Fix |
|---|---|
| A birth date or area corrected later did not reach earlier encounters | Encounters are pointed to the right version and re-aged on each load |
| A new patient version could lose a known race or ethnicity | Known values carry across versions |
| Decimal arithmetic could round very small rate terms to zero | Rate calculations use float |
| Clinic scorecard showed a rate the detailed report withheld | Both now use the same privacy function |
| A clinic key had two names | Renamed, found by running the views |
| A path in a comment opened a nested T-SQL comment | Reworded, found by the parser |

## How to update this page

After the workflow passes, move the SQL Server items from "Not yet run" to "Executed" and link the run.
