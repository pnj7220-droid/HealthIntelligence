/*==============================================================================
  Advanced query 01  |  Monthly positivity with a Wilson 95 percent confidence interval
  Question   : Which conditions changed over time by more than chance would explain?
  Techniques : CTEs, conditional aggregation, NULLIF, floating point safety
  Run after  : sql/00_run_all.sql, or scripts 01 to 07 with both batches loaded
==============================================================================*/
USE HealthIntelligence360;
GO
WITH MonthlySurveillance AS (
    SELECT v.CalendarYear, v.MonthNumber, v.ConditionName,
           SUM(v.IsInterpretable) AS TotalTests,
           SUM(v.IsPositive)      AS PositiveTests
    FROM rpt.vw_LaboratorySurveillance AS v
    GROUP BY v.CalendarYear, v.MonthNumber, v.ConditionName
),
Proportion AS (
    SELECT m.CalendarYear, m.MonthNumber, m.ConditionName, m.TotalTests, m.PositiveTests,
           CAST(m.TotalTests AS float) AS n,
           CAST(m.PositiveTests AS float) / NULLIF(m.TotalTests, 0) AS p
    FROM MonthlySurveillance AS m
)
SELECT q.CalendarYear, q.MonthNumber, q.ConditionName, q.TotalTests, q.PositiveTests,
       ROUND(100.0 * q.p, 2) AS PositivityPct,
       ROUND(100.0 * (q.p + 3.8416 / (2 * q.n) - 1.96 * SQRT(q.p * (1 - q.p) / q.n + 3.8416 / (4 * q.n * q.n))) / (1 + 3.8416 / q.n), 2) AS LowerCI,
       ROUND(100.0 * (q.p + 3.8416 / (2 * q.n) + 1.96 * SQRT(q.p * (1 - q.p) / q.n + 3.8416 / (4 * q.n * q.n))) / (1 + 3.8416 / q.n), 2) AS UpperCI
FROM Proportion AS q
WHERE q.TotalTests > 0
ORDER BY q.ConditionName, q.CalendarYear, q.MonthNumber;
GO
