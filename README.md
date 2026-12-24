# Health Intelligence 360

An executive and technical portfolio in health analytics by **Paris N. Johnson, DrPH, MSHI, MPH**: a SQL Server health data warehouse, a reporting layer that replaces SSRS, statistics, governance and team supervision.

**All data is synthetic.** The jurisdiction, facilities and people are invented. No employer data, system name or record was used.

## Why this is a simulation

Health departments hold sensitive information about real people. It cannot be shared in a public portfolio, and it should not be. This project recreates the work, not the records. It simulates a public health department that relies on scattered extracts and aging reports and needs faster, more trustworthy information.

- **Privacy:** no patient, employer or partner information is used or described.
- **Proof:** known errors and patterns were planted, so the checks can be tested against the right answers.
- **Openness:** anyone can review, run or question the code.

It does not describe any real organization, and its findings should not be used for care, funding or policy.

## Two modules, one framework

| Module | Covers |
|---|---|
| Core health intelligence | Department-wide encounters, laboratory surveillance, rates, linkage, supervision |
| [Sexual Health and Wellness](docs/09_clinic_module.md) | 15 services including STI, HIV, PrEP, family planning, maternal and child health, dental, vaccines and behavioral health, plus appointment waits, visit times and patient surveys |

Both follow the [Enterprise Health Intelligence Framework](docs/08_enterprise_framework.md).

## Start here

| If you want to | Open |
|---|---|
| See results in a browser | [docs/index.html](docs/index.html) and [docs/clinic.html](docs/clinic.html) |
| Read the patient surveys | [Patient surveys](docs/10_patient_surveys.md) |
| Deploy to SQL Server | [Setup guide](docs/01_setup_guide.md) |
| Know what each SQL file does | [SQL walkthrough](docs/02_sql_walkthrough.md) |
| Replace SSRS | [SSRS retirement plan](sql/ssrs_retirement/README.md) and [sample output](results/sample_reports) |
| Prepare for the interview | [Interview guide](docs/07_interview_guide.md) |
| Check what was tested | [Test evidence](docs/05_test_evidence.md) |

## What was tested and what was not

| Component | Status |
|---|---|
| Synthetic data generator | **Executed.** Same seed gives identical files |
| Load rules, views, 33 reports, 12 queries | **Logic executed** on DuckDB, an open source engine, and compared with independent calculations |
| Python and R statistics, Excel and CSV report delivery (offline mode) | **Executed** |
| SQL Server scripts as a full deployment | **Syntax checked** with Microsoft's T-SQL parser. Not yet run on a live SQL Server. The [GitHub workflow](.github/workflows/validate.yml) does this on SQL Server 2022 |
| SSIS, Microsoft Fabric, Power BI, Tableau | **Implementation instructions and templates.** Not built or run |

## Architecture

```mermaid
flowchart LR
  A[Synthetic CSV extracts] --> B[stg: text staging and typed views]
  B --> C{20 quality rules}
  C -- rejected --> Q[audit: quarantine and scorecard]
  C -- accepted --> D[dw: star schema]
  D --> E[rpt: governed views and reports]
  E --> F[Excel and CSV delivery]
  E --> G[Power BI and Tableau]
  D --> H[Python and R statistics]
  A -. SSIS or Fabric pipeline .-> B
```

## What the project demonstrates

- 99,649 encounters and 52,986 laboratory tests loaded across an initial and an incremental batch
- 3,281 planted data defects, all detected, with no false positives
- Patient history (type 2 dimension), late corrections, and reruns that change nothing
- 293,000 clinic records across 18 subjects, with all 1,104 planted defects detected
- Reports that withhold counts from 1 to 10
- A planted outbreak, slow laboratory quarter and long-wait facility, all found by the analysis
- A report approval workflow with separation of duties

## Folders

| Folder | Contents |
|---|---|
| `sql` | Database, load procedures, reports, security, tests, advanced queries |
| `data` | Raw extracts, answer key, map, dashboard-ready files |
| `python`, `r` | Generator, SQL test engine, exports, report delivery, statistics |
| `ssis`, `fabric`, `powerbi`, `tableau` | Implementation guides and templates |
| `governance`, `supervision` | Policies, procedures, workload and approval workflows |
| `docs`, `results`, `tests` | Documentation, statistical output, automated tests |

## Rebuild everything without SQL Server

```
pip install -r requirements.txt
python python/generate_synthetic_data.py
python python/generate_clinic_data.py
python python/export_dashboard_data.py
python python/export_clinic_reports.py
python python/statistical_analysis.py
Rscript r/statistical_analysis.R
python python/build_portfolio_page.py
python python/build_clinic_page.py
python -m pytest -q
```

Code is under the [MIT license](LICENSE). Results are for demonstration only and must not inform care or policy.
