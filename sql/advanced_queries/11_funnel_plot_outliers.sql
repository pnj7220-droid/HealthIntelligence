/*==============================================================================
  Advanced query 11  |  Funnel plot limits for on time laboratory results
  Question   : Which facilities differ from the system by more than expected for their volume?
  Techniques : Binomial control limits around a system average
  Run after  : sql/00_run_all.sql, or scripts 01 to 07 with both batches loaded
==============================================================================*/
USE HealthIntelligence360;
GO
WITH Quarterly AS (
    SELECT v.FacilityCode, v.CalendarYear, (v.MonthNumber + 2) / 3 AS QuarterNumber,
           COUNT(*) AS Tests,
           SUM(CASE WHEN v.TurnaroundDays <= v.TargetTurnaroundDays THEN 1 ELSE 0 END) AS OnTime
    FROM rpt.vw_LaboratorySurveillance AS v
    WHERE v.TurnaroundDays IS NOT NULL
    GROUP BY v.FacilityCode, v.CalendarYear, (v.MonthNumber + 2) / 3
),
System AS (
    SELECT q.FacilityCode, q.CalendarYear, q.QuarterNumber, q.Tests, CAST(q.OnTime AS float) / q.Tests AS OnTimeRate,
           CAST(SUM(q.OnTime) OVER () AS float) / SUM(q.Tests) OVER () AS SystemRate
    FROM Quarterly AS q
)
SELECT s.CalendarYear, s.QuarterNumber, s.FacilityCode, s.Tests, ROUND(100.0 * s.OnTimeRate, 1) AS OnTimePct,
       ROUND(100.0 * s.SystemRate, 1) AS SystemPct,
       ROUND(100.0 * (s.SystemRate - 3 * SQRT(s.SystemRate * (1 - s.SystemRate) / s.Tests)), 1) AS LowerLimitPct,
       ROUND((s.OnTimeRate - s.SystemRate) / SQRT(s.SystemRate * (1 - s.SystemRate) / s.Tests), 2) AS ZScore
FROM System AS s
WHERE s.OnTimeRate < s.SystemRate - 3 * SQRT(s.SystemRate * (1 - s.SystemRate) / s.Tests)
ORDER BY ZScore;
GO
