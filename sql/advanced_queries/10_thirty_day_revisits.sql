/*==============================================================================
  Advanced query 10  |  Return visits within 30 days
  Question   : Which facilities see the same person again unusually soon?
  Techniques : LEAD, right censoring, HAVING
  Run after  : sql/00_run_all.sql, or scripts 01 to 07 with both batches loaded
==============================================================================*/
USE HealthIntelligence360;
GO
WITH NextVisit AS (
    SELECT f.FacilityName, e.EncounterDate,
           LEAD(e.EncounterDate) OVER (PARTITION BY p.PatientCode ORDER BY e.EncounterDate, e.EncounterKey) AS NextDate
    FROM dw.FactEncounter AS e
    INNER JOIN dw.DimPatient  AS p ON p.PatientKey = e.PatientKey
    INNER JOIN dw.DimFacility AS f ON f.FacilityKey = e.FacilityKey
    WHERE e.VisitType <> 'Preventive'
)
SELECT n.FacilityName, COUNT(*) AS IndexVisits,
       SUM(CASE WHEN DATEDIFF(DAY, n.EncounterDate, n.NextDate) <= 30 THEN 1 ELSE 0 END) AS ReturnedIn30Days,
       ROUND(100.0 * SUM(CASE WHEN DATEDIFF(DAY, n.EncounterDate, n.NextDate) <= 30 THEN 1 ELSE 0 END) / COUNT(*), 2) AS ReturnPct
FROM NextVisit AS n
WHERE n.EncounterDate <= '20261031'
GROUP BY n.FacilityName
HAVING COUNT(*) >= 100
ORDER BY ReturnPct DESC, n.FacilityName;
GO
