/*==============================================================================
  Advanced query 12  |  Executive rollup in one result set
  Question   : Give me facility, region and total figures in a single table.
  Techniques : GROUPING SETS and GROUPING for labelled subtotals
  Run after  : sql/00_run_all.sql, or scripts 01 to 07 with both batches loaded
==============================================================================*/
USE HealthIntelligence360;
GO
SELECT CASE WHEN GROUPING(v.RegionName) = 1 THEN 'All regions' ELSE v.RegionName END AS RegionName,
       CASE WHEN GROUPING(v.CalendarYear) = 1 THEN 'All years' ELSE CAST(v.CalendarYear AS varchar(10)) END AS ReportYear,
       COUNT(*) AS Encounters,
       ROUND(AVG(CAST(v.WaitMinutes AS float)), 1) AS MeanWaitMinutes,
       ROUND(100.0 * SUM(CASE WHEN v.WaitMinutes > 30 THEN 1 ELSE 0 END) / COUNT(*), 1) AS Over30MinutesPct
FROM rpt.vw_EncounterActivity AS v
GROUP BY GROUPING SETS ((v.RegionName, v.CalendarYear), (v.RegionName), (v.CalendarYear), ())
ORDER BY GROUPING(v.RegionName), RegionName, GROUPING(v.CalendarYear), ReportYear;
GO
