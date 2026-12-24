/*==============================================================================
  Advanced query 03  |  Year over year on the same calendar span
  Question   : Is activity growing, when the current year is only partly complete?
  Techniques : LAG, period alignment, data driven cutoff date
  Run after  : sql/00_run_all.sql, or scripts 01 to 07 with both batches loaded
==============================================================================*/
USE HealthIntelligence360;
GO
WITH Cutoff AS (
    SELECT MAX(v.EncounterDate) AS LastDate FROM rpt.vw_EncounterActivity AS v
),
Yearly AS (
    SELECT v.RegionName, v.CalendarYear, COUNT(*) AS Encounters
    FROM rpt.vw_EncounterActivity AS v
    CROSS JOIN Cutoff AS k
    WHERE MONTH(v.EncounterDate) * 100 + DAY(v.EncounterDate) <= MONTH(k.LastDate) * 100 + DAY(k.LastDate)
    GROUP BY v.RegionName, v.CalendarYear
)
SELECT y.RegionName, y.CalendarYear, y.Encounters,
       LAG(y.Encounters) OVER (PARTITION BY y.RegionName ORDER BY y.CalendarYear) AS PriorYear,
       ROUND(100.0 * (y.Encounters - LAG(y.Encounters) OVER (PARTITION BY y.RegionName ORDER BY y.CalendarYear))
             / NULLIF(LAG(y.Encounters) OVER (PARTITION BY y.RegionName ORDER BY y.CalendarYear), 0), 1) AS ChangePct
FROM Yearly AS y
ORDER BY y.RegionName, y.CalendarYear;
GO
