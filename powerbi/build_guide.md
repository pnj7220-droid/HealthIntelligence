# Power BI build guide

**Status: instructions.** The CSV files, joins and column names are tested. The DAX has been checked for valid column names only, not run.

## 1. Load

1. **Get data > Text/CSV** for the ten files in `data/dashboard_ready/powerbi`, or connect to the `rpt` views in SQL Server.
2. Set `FullDate`, `MonthStart` and `ReferralDate` to Date. Keep `DateKey` as a whole number.
3. **View > Themes > Browse** and choose `hi360_theme.json`.

## 2. Relationships

All are one to many with a single filter direction, from dimension to fact.

| From | To |
|---|---|
| `DimDate[DateKey]` | `DateKey` in FactEncounter, FactLaboratory, FactDiagnosis, FactReferral |
| `DimFacility[FacilityCode]` | The same four facts |
| `DimGeography[AreaCode]` | The same four facts, plus FactPopulation |
| `DimCondition[ConditionCode]` | FactLaboratory, FactDiagnosis, FactReferral |

Mark `DimDate` as the date table using `FullDate`. Delete any other relationship Power BI adds. Sort `MonthShort` by `MonthNumber`.

## 3. Measures

Create each measure in [measures.dax](measures.dax). Then check these cards with no filters:

| Measure | Expected |
|---|---|
| Encounters | 99,649 |
| Interpretable Tests | 52,438 |
| Positivity % | 9.98% |
| Mean Wait Minutes | 22.7 |
| On Time Results % | 84.3% |
| Referrals With Follow Up | 2,712 |
| Linked 30 Days % | 57.9% |
| Encounters Prior Year Same Period, year 2026 selected | 19,643 |
| Rules In Breach, batch 2 selected | 10 |

## 4. Pages

| Page | Visuals |
|---|---|
| Executive overview | Four cards, encounters by month, facility table |
| Surveillance | Positivity by month, condition slicer, region bars |
| Care and access | Linked 30 Days % by facility, wait time bars |
| Facility performance | Capacity used, on-time results, change from prior year |
| Data quality | Breach count, rule table with status colors |

## 5. Privacy

Hide `Positive Tests Unsuppressed` and turn off **Export underlying data** and **See records**. Measures suppress small counts, but a user who can open the tables can still count rows. For wide sharing, load the already aggregated Tableau files or the `rpt` procedures instead.
