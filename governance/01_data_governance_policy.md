# Data governance policy (template)

A model policy for an analytics unit. Have legal, privacy and information security review it before real use.

## Roles

| Role | Decides |
|---|---|
| Health analysis supervisor | Metric definitions, release approval, priorities |
| Data governance lead | Quality rules, thresholds, issue log |
| Data stewards | Corrections in their source area |
| Data engineer | Load design, access setup, recovery |
| Privacy officer | Disclosure rules and exceptions |

## Rules

1. Every published metric has one written definition and one owner.
2. Code and definitions change through a reviewed pull request.
3. Access follows least privilege, is approved by the data owner and is reviewed every quarter.
4. Identifiable data never enters GitHub, email, or a public dashboard.
5. Raw extracts are never edited. Corrections happen at the source or in a documented rule.
6. Retention and disposal follow the applicable records schedule.

## Access levels in this database

| Role | Sees |
|---|---|
| `hi360_report_reader` | Reports and views, only for granted facilities |
| `hi360_analyst` | The above for all facilities, plus the warehouse |
| `hi360_etl` | Staging and load procedures |
| `hi360_supervisor` | Analyst access plus audit and workflow |

Report readers can query row-level `rpt` views for their own facilities. If they should see suppressed totals only, grant EXECUTE on `rpt.usp_RunReport` and the report procedures instead of SELECT on the schema.

## Change control

Request, impact note, peer review, test evidence, supervisor approval, release, then a check the next working day.
