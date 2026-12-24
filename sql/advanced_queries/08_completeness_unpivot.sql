/*==============================================================================
  Advanced query 08  |  Field completeness by year
  Question   : Which fields are complete enough to publish?
  Techniques : CROSS APPLY VALUES to unpivot many columns in one scan
  Run after  : sql/00_run_all.sql, or scripts 01 to 07 with both batches loaded
==============================================================================*/
USE HealthIntelligence360;
GO
SELECT YEAR(e.EncounterDate) AS EncounterYear, f.FieldName, COUNT(*) AS Records,
       SUM(f.IsPresent) AS PresentRecords,
       ROUND(100.0 * SUM(f.IsPresent) / COUNT(*), 2) AS CompletePct
FROM dw.FactEncounter AS e
INNER JOIN dw.DimPatient AS p ON p.PatientKey = e.PatientKey
CROSS APPLY (VALUES
    ('Race or ethnicity', CASE WHEN p.RaceEthnicity <> 'Unknown' THEN 1 ELSE 0 END),
    ('Birth date',        CASE WHEN p.BirthDate IS NOT NULL THEN 1 ELSE 0 END),
    ('Area of residence', CASE WHEN e.AreaKey <> -1 THEN 1 ELSE 0 END),
    ('Visit type',        CASE WHEN e.VisitType <> 'Unknown' THEN 1 ELSE 0 END),
    ('Wait minutes',      CASE WHEN e.WaitMinutes IS NOT NULL THEN 1 ELSE 0 END)
) AS f (FieldName, IsPresent)
GROUP BY YEAR(e.EncounterDate), f.FieldName
ORDER BY f.FieldName, EncounterYear;
GO
