/*==============================================================================
  Advanced query 07  |  Consecutive alert weeks as one event
  Question   : When did an unusual increase start, and how long did it last?
  Techniques : Gaps and islands on top of a moving baseline
  Run after  : sql/00_run_all.sql, or scripts 01 to 07 with both batches loaded
==============================================================================*/
USE HealthIntelligence360;
GO
WITH Weeks AS (
    SELECT d.MMWRYear, d.MMWRWeek, MIN(d.FullDate) AS WeekStart
    FROM dw.DimDate AS d
    WHERE d.FullDate >= '20220102' AND d.FullDate <= '20261128'
    GROUP BY d.MMWRYear, d.MMWRWeek
),
Series AS (
    SELECT w.WeekStart, r.RegionName, COALESCE(p.PositiveTests, 0) AS PositiveTests
    FROM Weeks AS w
    CROSS JOIN (SELECT DISTINCT g.RegionName FROM dw.DimGeography AS g WHERE g.AreaKey <> -1) AS r
    LEFT JOIN (
        SELECT v.MMWRYear, v.MMWRWeek, v.RegionName, SUM(v.IsPositive) AS PositiveTests
        FROM rpt.vw_LaboratorySurveillance AS v
        WHERE v.ConditionCode = 'FLU'
        GROUP BY v.MMWRYear, v.MMWRWeek, v.RegionName
    ) AS p ON p.MMWRYear = w.MMWRYear AND p.MMWRWeek = w.MMWRWeek AND p.RegionName = r.RegionName
),
Baseline AS (
    SELECT s.WeekStart, s.RegionName, s.PositiveTests,
           ROW_NUMBER() OVER (PARTITION BY s.RegionName ORDER BY s.WeekStart) AS WeekNo,
           AVG(CAST(s.PositiveTests AS float)) OVER (PARTITION BY s.RegionName ORDER BY s.WeekStart ROWS BETWEEN 10 PRECEDING AND 3 PRECEDING) AS MeanPositives,
           STDEV(CAST(s.PositiveTests AS float)) OVER (PARTITION BY s.RegionName ORDER BY s.WeekStart ROWS BETWEEN 10 PRECEDING AND 3 PRECEDING) AS SdPositives
    FROM Series AS s
),
Alerts AS (
    SELECT b.WeekStart, b.RegionName, b.PositiveTests, b.WeekNo,
           b.WeekNo - ROW_NUMBER() OVER (PARTITION BY b.RegionName ORDER BY b.WeekStart) AS IslandId
    FROM Baseline AS b
    WHERE b.WeekNo > 10 AND b.PositiveTests >= 5
      AND b.PositiveTests > b.MeanPositives + 3 * CASE WHEN b.SdPositives < 1 THEN 1 ELSE b.SdPositives END
)
SELECT a.RegionName, MIN(a.WeekStart) AS FirstAlertWeek, MAX(a.WeekStart) AS LastAlertWeek,
       COUNT(*) AS ConsecutiveWeeks, SUM(a.PositiveTests) AS PositiveTests
FROM Alerts AS a
GROUP BY a.RegionName, a.IslandId
ORDER BY PositiveTests DESC, a.RegionName, FirstAlertWeek;
GO
