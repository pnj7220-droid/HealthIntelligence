# Enterprise Health Intelligence Framework

A proposed framework that links daily operations to leadership decisions. Each area has a question to answer, reports that answer it, and an owner who acts.

```mermaid
flowchart TB
  I[2 Integration: laboratory, registries, exchange, dental, claims, surveys] --> G[5 Governance: quality rules, privacy, definitions]
  G --> C[3 Clinical intelligence]
  G --> O[4 Operations and workforce]
  C --> E[1 Executive performance]
  O --> E
  E --> S[6 Strategic planning]
  S -. priorities and resources .-> I
```

## 1. Executive performance dashboards

**Question:** Is the department meeting its goals, and what do patients say?

| Report code | Report | What it shows | Owner |
|---|---|---|---|
| `CLINIC_SCORECARD` | Clinic executive scorecard | Thirteen headline measures against target and the same period last year | Clinic director |
| `CLINIC_SURVEY_RESULTS` | Patient survey results | Average score and share answering 4 or 5 for every question | Patient experience lead |

Also in the core module: `FACILITY_PERFORMANCE`, `YEAR_OVER_YEAR`.

## 2. Enterprise data integration and interoperability

**Question:** Is information arriving from every system, on time and intact?

| Report code | Report | What it shows | Owner |
|---|---|---|---|
| `CLINIC_INTERFACES` | Data exchange reliability | Messages expected, received and accepted, delay and silent days by interface | Data engineer |

## 3. Epidemiological and clinical intelligence

**Question:** What is happening to people's health, and are they getting timely care?

| Report code | Report | What it shows | Owner |
|---|---|---|---|
| `CLINIC_INFECTIONS` | Infection positivity by body site | Tests and positivity by infection and specimen site | Sexual health lead |
| `CLINIC_MISSED_BY_URINE` | Infections a urine-only approach would miss | Chlamydia and gonorrhea found only in the throat or rectum among people tested at both | Sexual health lead |
| `CLINIC_TREATMENT_TIME` | Time from test to treatment | Median days at each step and share treated within 7 and 14 days, curable infections | Sexual health lead |
| `CLINIC_REPEAT_INFECTION` | Retesting and repeat infection | People retested about three months after a positive, and repeat positives within 12 months | Sexual health lead |
| `CLINIC_PREP_PEP` | PrEP and PEP | Offer, start and persistence, and PEP started within 72 hours | HIV services lead |
| `CLINIC_HIV_LINKAGE` | HIV linkage and suppression | New diagnoses linked, treated and virally suppressed, with enough follow up time for each step | HIV services lead |
| `CLINIC_PARTNER_SERVICES` | Partner services | Interviews, and partners named, notified, tested and treated | Disease intervention lead |
| `CLINIC_REPRODUCTIVE` | Reproductive health | Pregnancy goals, same day methods, cancer screening and follow up | Family planning lead |
| `CLINIC_MATERNAL_CHILD` | Maternal and child health | Prenatal timing, infection screening, birth outcomes, postpartum and child development | Maternal and child health lead |
| `CLINIC_DENTAL` | Dental care | Urgent visits, decay, prevention and completion of treatment plans | Dental director |
| `CLINIC_WELLNESS` | Behavioral health, safety and social needs | Positive screens and follow up within 30 days | Behavioral health lead |
| `CLINIC_IMMUNIZATION` | Vaccine series completion | People starting a series and finishing within 12 months | Immunization lead |

Also in the core module: `MONTHLY_POSITIVITY`, `AGE_STANDARDIZED`, `SURVEILLANCE_ALERTS`, `LINKAGE_TO_CARE`.

## 4. Operational and workforce analytics

**Question:** Can people get in, how long do they wait, and is the team staffed for it?

| Report code | Report | What it shows | Owner |
|---|---|---|---|
| `CLINIC_ACCESS` | Time to appointment by service | Days from request to visit, same day access, no-shows and people who left unseen | Clinic operations manager |
| `CLINIC_NO_SHOW_BY_WAIT` | No-shows by days waited | Whether longer waits go with more missed visits | Clinic operations manager |
| `CLINIC_VISIT_TIME` | Visit time lapse | Median minutes at each stage from arrival to checkout | Clinic operations manager |
| `CLINIC_WORKFORCE` | Workforce | Vacancy, overtime and training by role | Workforce lead |
| `CLINIC_SUPPLY` | Critical supplies | Months of supply on hand and days out of stock | Clinic operations manager |
| `CLINIC_EQUITY` | Access by patient group | Whether some groups wait longer or miss more visits | Health equity lead |

Team workload and report approvals are in [supervision](../supervision/01_operating_model.md).

## 5. Data governance and quality management

**Question:** Can the numbers be trusted, and whose voice is missing?

| Report code | Report | What it shows | Owner |
|---|---|---|---|
| `CLINIC_SURVEY_RESPONSE` | Patient survey response | Response rate by delivery method and language, to show whose voice is missing | Patient experience lead |
| `CLINIC_DATA_QUALITY` | Clinic data quality scorecard | Rule results for the latest clinic batch, breaches first | Data governance lead |

Also in the core module: `DATA_QUALITY`, and the policies in [governance](../governance/01_data_governance_policy.md).

## 6. Strategic planning and decision support

**Question:** Where should time and money go next?

| Report code | Report | What it shows | Owner |
|---|---|---|---|
| `CLINIC_STRATEGIC_TREND` | Progress toward objectives | Quarterly result for every objective against its target | Clinic director |
| `CLINIC_DEMAND` | Demand and care team hours needed | Weekly requests by service and the care team hours to meet them at 85 percent scheduled time | Clinic director |
| `CLINIC_FUNDING` | Funding use | Budget, spending and projected year end position by fund | Finance lead |

## How decisions get made

| Rhythm | Who | Uses | Decides |
|---|---|---|---|
| Weekly | Clinic operations | Access, visit time, data exchange | Schedules, open slots, outreach |
| Monthly | Program leads | Clinical reports, surveys, workforce | Corrective action and coaching |
| Quarterly | Executive team | Scorecard, objectives, funding, demand | Priorities, staffing, budget |

An off-target measure needs an owner, a cause, an action and a date. A number without those is only a number.
