/*==============================================================================
  Advanced query 09  |  Median and 90th percentile days to linkage
  Question   : How long do people wait, not just on average but in the slow tail?
  Techniques : PERCENTILE_CONT as a window function, complete follow up guard
  Run after  : sql/00_run_all.sql, or scripts 01 to 07 with both batches loaded
==============================================================================*/
USE HealthIntelligence360;
GO
WITH Linked AS (
    SELECT v.ConditionName, CAST(v.DaysToLinkage AS float) AS DaysToLinkage
    FROM rpt.vw_ReferralLinkage AS v
    WHERE v.DaysToLinkage IS NOT NULL
      AND v.ReferralDate <= DATEADD(DAY, -180, CAST('20261130' AS date))
)
SELECT DISTINCT l.ConditionName,
       COUNT(*) OVER (PARTITION BY l.ConditionName) AS LinkedReferrals,
       PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY l.DaysToLinkage) OVER (PARTITION BY l.ConditionName) AS MedianDays,
       PERCENTILE_CONT(0.9) WITHIN GROUP (ORDER BY l.DaysToLinkage) OVER (PARTITION BY l.ConditionName) AS P90Days
FROM Linked AS l
ORDER BY l.ConditionName;
GO
