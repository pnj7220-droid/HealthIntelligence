# SQL walkthrough

Run the files in number order. Files 01 to 09 and 11 to 13 can be rerun safely; none deletes data.

| File | What it does | What you see |
|---|---|---|
| `00_run_all.sql` | Runs everything below from SSMS | Progress lines and a final pass message |
| `01_create_database.sql` | Checks the version and creates the database if missing | `01 complete` |
| `02_schemas_and_tables.sql` | Nine schemas, staging, dimensions, facts, audit tables, keys, indexes | `02 complete` |
| `03_reference_data.sql` | Calendar for 2021 to 2027, Unknown rows, result code map, 20 quality rules | `03 complete` |
| `04_staging_load.sql` | CSV loader and typed views | `04 complete` |
| `05_etl_procedures.sql` | Validation and load procedures | `05 complete` |
| `06_reporting_views.sql` | One shared definition of each subject | `06 complete` |
| `07_ssrs_replacement.sql` | Report catalog, seven reports, subscriptions, run log | `07 complete` |
| `08_supervision_workflow.sql` | Assignments, capacity, approvals | `08 complete` |
| `09_security.sql` | Roles and facility-level row security | `09 complete` |
| `10_validation_tests.sql` | Tests your deployment. Reloads batch 2 on purpose | PASS or FAIL per check |
| `11_clinic_tables.sql` | Sexual Health and Wellness tables and lists | `11 complete` |
| `12_clinic_load.sql` | Checks and loads 18 clinic files | `12 complete` |
| `13_clinic_reports.sql` | 26 clinic reports and privacy functions | `13 complete` |
| `14_clinic_validation_tests.sql` | Tests the clinic module | PASS or FAIL per check |
| `99_teardown.sql` | Deletes the database, only after you edit a safety switch | Refuses by default |
| `optional/create_agent_job.sql` | Nightly SQL Server Agent job | A job named HI360 Nightly Load |

## What happens inside `etl.usp_RunBatch`

1. Takes a lock so two loads cannot overlap.
2. Loads areas, facilities, providers, conditions and population.
3. Checks patients, then updates patient history. A move or coverage change opens a new version, so past visits keep the old area.
4. Checks encounters, quarantines bad rows and loads the rest. Late birth date or area corrections also repair earlier encounters.
5. Checks laboratory, diagnosis, referral and treatment rows against loaded encounters.
6. Loads those facts, updating open referrals and treatments.
7. Writes a scorecard row for every quality rule.

Each step is one transaction, logged in `audit.AuditETL`. A failure rolls back that step, records the message and stops the run.

## Design choices worth explaining in an interview

- **Blank text is not zero.** SQL Server turns an empty string into 1900-01-01 or 0 when cast. The typed views convert blanks to NULL first.
- **EXCEPT finds changes.** It compares NULLs correctly, unlike `<>`.
- **Set-based throughout.** The only row loops are the 11-file list and the report test.
- **Dynamic SQL is limited to two places,** with names drawn from a fixed list and quoted.

## Advanced queries

| Query | Question answered |
|---|---|
| 01 | Which conditions changed by more than chance? |
| 02 | What is the smoothed trend? |
| 03 | Is activity growing, given a part year? |
| 04 | How many people return in later quarters? |
| 05 | Which duplicate was kept, and why? |
| 06 | Does burden differ by deprivation after adjusting for age? |
| 07 | When did an unusual increase start and end? |
| 08 | Which fields are complete enough to publish? |
| 09 | How long is the wait in the slow tail? |
| 10 | Where do people return within 30 days? |
| 11 | Which facilities differ from the system by more than expected? |
| 12 | What are the regional and overall totals? |

These files return exact counts for analysts. Use the `rpt` reports for anything that will be shared.
