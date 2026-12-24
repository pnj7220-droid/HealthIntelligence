/*==============================================================================
  Advanced query 02  |  Three month rolling positivity
  Question   : What is the underlying trend once small months are smoothed correctly?
  Techniques : Window frame over aggregated rows, ratio of sums rather than average of ratios
  Run after  : sql/00_run_all.sql, or scripts 01 to 07 with both batches loaded
==============================================================================*/
USE HealthIntelligence360;
GO
WITH Monthly AS (
    SELECT v.ConditionName, v.MonthStart, SUM(v.IsPositive) AS PositiveTests, SUM(v.IsInterpretable) AS TotalTests
    FROM rpt.vw_LaboratorySurveillance AS v
    GROUP BY v.ConditionName, v.MonthStart
)
SELECT m.ConditionName, m.MonthStart, m.PositiveTests, m.TotalTests,
       ROUND(100.0 * m.PositiveTests / NULLIF(m.TotalTests, 0), 2) AS MonthPct,
       ROUND(100.0 * SUM(m.PositiveTests) OVER (PARTITION BY m.ConditionName ORDER BY m.MonthStart ROWS BETWEEN 2 PRECEDING AND CURRENT ROW) / NULLIF(SUM(m.TotalTests) OVER (PARTITION BY m.ConditionName ORDER BY m.MonthStart ROWS BETWEEN 2 PRECEDING AND CURRENT ROW), 0), 2) AS Rolling3MonthPct
FROM Monthly AS m
ORDER BY m.ConditionName, m.MonthStart;
GO
