# Tableau build guide

**Status: instructions.** Files are ready in `data/dashboard_ready/tableau`. No workbook has been built. Tableau Public is acceptable here only because the data is synthetic.

## Sheets

| Sheet | File | Build |
|---|---|---|
| Positivity trend | `surveillance_monthly.csv` | Month on columns, `Positivity` on rows, condition filter |
| Respiratory by week | `respiratory_weekly.csv` | First test date on columns, positives on rows, region as color |
| Alerts | `surveillance_alerts.csv` | Week by region, circles for alerts |
| Area map | `area_rates.csv` with `data/gis/veridia_areas.geojson` | Relate on `AreaCode`, Geometry to Detail, age-adjusted rate to Color, year filter |
| Facility performance | `facility_monthly.csv` | Mean wait and capacity by facility |
| Linkage | `referral_linkage.csv` | Share linked, filter `HasNinetyDaysFollowUp = 1` |

## Calculated fields

```
Positivity
IF SUM([PositiveTests]) >= 1 AND SUM([PositiveTests]) <= 10 THEN NULL
ELSE SUM([PositiveTests]) / SUM([TotalTests]) END

Mean wait
SUM([WaitMinutesTotal]) / SUM([Encounters])

Linked within 30 days
IF [ReferralStatus] <> "Needs review" THEN
  IF NOT ISNULL([DaysToLinkage]) AND [DaysToLinkage] <= 30 THEN 1 ELSE 0 END
END
```

Use `AVG([Linked within 30 days])` for the share.

`MonthlyCapacity` repeats on each visit type row. Fix it before summing:

```
Capacity
{ FIXED [FacilityCode], [MonthStart] : MAX([MonthlyCapacity]) }
```

## Map note

The hexagons sit at latitude and longitude zero so they cannot be mistaken for a real place. Turn off the background map.

## Checks

Totals with no filters: 99,649 encounters, 52,438 tests and 5,235 positives. In 2025 the May alert week of 4 May in Northreach should show 14 positive influenza tests.

`surveillance_alerts.csv` uses a minimum cell of 5 for internal monitoring. `surveillance_monthly.csv` and `respiratory_weekly.csv` contain small unsuppressed counts, which is safe only because the data is synthetic.
