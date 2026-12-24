/*==============================================================================
  Advanced query 04  |  Quarterly cohort return to care
  Question   : Of people first seen in each quarter, how many were seen again in later quarters?
  Techniques : Cohort assignment with MIN OVER, distinct person counts, observation time guard
  Run after  : sql/00_run_all.sql, or scripts 01 to 07 with both batches loaded
==============================================================================*/
USE HealthIntelligence360;
GO
WITH Visits AS (
    SELECT p.PatientCode, e.EncounterDate,
           MIN(e.EncounterDate) OVER (PARTITION BY p.PatientCode) AS FirstVisit
    FROM dw.FactEncounter AS e
    INNER JOIN dw.DimPatient AS p ON p.PatientKey = e.PatientKey
),
Indexed AS (
    SELECT v.PatientCode,
           YEAR(v.FirstVisit) * 4 + (MONTH(v.FirstVisit) - 1) / 3 AS CohortIndex,
           YEAR(v.EncounterDate) * 4 + (MONTH(v.EncounterDate) - 1) / 3 AS VisitIndex
    FROM Visits AS v
),
CohortSize AS (
    SELECT i.CohortIndex, COUNT(DISTINCT i.PatientCode) AS CohortPeople FROM Indexed AS i GROUP BY i.CohortIndex
),
Returned AS (
    SELECT i.CohortIndex, i.VisitIndex - i.CohortIndex AS QuartersSince, COUNT(DISTINCT i.PatientCode) AS PeopleSeen
    FROM Indexed AS i
    GROUP BY i.CohortIndex, i.VisitIndex - i.CohortIndex
)
SELECT CONCAT(r.CohortIndex / 4, ' Q', r.CohortIndex % 4 + 1) AS Cohort, z.CohortPeople, r.QuartersSince, r.PeopleSeen,
       ROUND(100.0 * r.PeopleSeen / z.CohortPeople, 1) AS SeenPct
FROM Returned AS r
INNER JOIN CohortSize AS z ON z.CohortIndex = r.CohortIndex
WHERE r.QuartersSince <= 8
ORDER BY r.CohortIndex, r.QuartersSince;
GO
