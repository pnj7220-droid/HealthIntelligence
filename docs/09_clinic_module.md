# Sexual Health and Wellness module

A fictional network of two clinics, a mobile unit and a telehealth hub. See it in the [clinic dashboard](clinic.html).

## Services covered

| Group | Services |
|---|---|
| Sexual health | STI screening and treatment, HIV testing, mpox testing, partner services |
| HIV care and prevention | HIV primary care, PrEP, PEP, hepatitis C |
| Reproductive health | Family planning, cervical and anal cancer screening |
| Maternal and child health | Prenatal and postpartum care, birth outcomes, infant and child visits, early intervention |
| Oral health | Exams, urgent visits, treatment plans, fluoride, sealants, tobacco counseling |
| Prevention and wellness | Vaccines, behavioral health, harm reduction, case management, social needs, partner safety |
| Clinic operations | Appointments, visit times, staffing, training, supplies, data exchange, funding |
| Patient voice | [Three short surveys](10_patient_surveys.md) |

## Run it

Run the core batches first, because this module uses their sites and areas. `00_run_all.sql` and the deploy scripts already do everything.

| File | Purpose |
|---|---|
| `sql/11_clinic_tables.sql` | Tables, services, survey questions, objectives, quality rules |
| `sql/12_clinic_load.sql` | Checks and loads 18 files |
| `sql/13_clinic_reports.sql` | 26 reports, privacy functions, row security |
| `sql/14_clinic_validation_tests.sql` | Proves it works on your server |

```sql
EXEC etl.usp_LoadClinicStaging @DataPath = N'C:\HI360\data\raw', @BatchFolder = N'clinic_101';
EXEC etl.usp_RunClinicBatch @BatchId = 101;
EXEC rpt.usp_RunReport 'CLINIC_ACCESS', '20251201', '20261130';
EXEC rpt.usp_RunReport 'CLINIC_VISIT_TIME', '20251201', '20261130', @FacilityCode = 'F08';
```

Sites: F04 and F08 are clinics, F06 is the mobile unit and F10 is telehealth.

## Time to appointment and time lapse

```
Requested > Scheduled                                          time to appointment
Arrived > Registered > Roomed > Seen > Checked out             visit time lapse
Collected > Result > Patient told > Treated                    treatment time lapse
Diagnosed > Linked > Treatment started > Virally suppressed    HIV care time lapse
Plan made > Dental treatment completed                         dental time lapse
Concern found > Early intervention                             child development time lapse
```

| Measure | Definition |
|---|---|
| Median days to visit | Middle value of days from request to scheduled visit. Cancelled requests are included |
| Within target | Scheduled within the service target in `clinic.Service` |
| No-show rate | No-shows out of booked visits that were not cancelled. Walk-ins excluded |
| Left unseen | People who arrived and left before being seen |
| Treated within 7 days | Positive chlamydia, gonorrhea, syphilis or trichomoniasis treated by 7 days after the result. Same-day treatment counts |
| Missed by urine only | People positive at the throat or rectum but not in urine, among people tested at both |
| PrEP start | Started within 30 days of an offer |
| Still covered | Had PrEP supply 90 or 180 days after starting |
| Third trimester syphilis screening | Deliveries at 32 weeks or later with a third trimester screen |
| Dental plan completed | Finished within 90 days of the plan |
| Repeat infection | A new positive 30 to 365 days after the first |
| Care hours needed | Weekly requests times mean care time, divided by 0.85 |

Recent events are left out until enough time has passed to judge them. Repeat infection and vaccine series need a window longer than 12 months. These are working definitions for a demonstration, not official federal measures. Targets are illustrative.

## What the simulation shows

| Pattern built into the data | Found |
|---|---|
| Dental has the longest wait | Median 24 days, against a target of 14 |
| Longer waits go with missed visits | No-shows rise from 11 percent (0 to 1 day) to 38 percent (over 28 days) |
| One clinic is slow to room patients | 31 minutes in the waiting room, against 14 |
| Treatment got faster in 2026 | 84 percent treated within 7 days, up from 73 percent |
| Same-day STI slots opened at one site | Same-day visits rose by more than 15 points |
| Laboratory feed failed for five days | Five silent days, last on 14 August 2026 |
| Text surveys beat email | 36 percent against 18 percent, English speakers |

Different sites serve different patients. A gap is a reason to look closer, not proof of cause.

## Privacy

- Report readers cannot open the `clinic` schema. They see totals through reports.
- Counts from 1 to 10 are hidden, and so is any count that would reveal one.
- Site results can sometimes be subtracted from the network total. Review before publishing both.
- Surveys are not linked to patients. They hold a site, service and week only.
- Reproductive, HIV, substance use, partner safety and minors' records can carry extra legal protection. Have privacy counsel review real use.

## What I would add with a real clinic

Language service use, transportation support, disability access, pharmacy pick-up, call center wait time, and patient advisory feedback.
