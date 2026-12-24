/*==============================================================================
  Advanced query 06  |  Age standardized diabetes rate by deprivation quintile
  Question   : Does the burden differ by deprivation after accounting for age?
  Techniques : Direct standardization, population denominators, FIRST_VALUE rate ratio
  Run after  : sql/00_run_all.sql, or scripts 01 to 07 with both batches loaded
==============================================================================*/
USE HealthIntelligence360;
GO
WITH StandardWeights AS (
    SELECT s.AgeGroup, CAST(SUM(s.PopulationCount) AS float) / SUM(SUM(s.PopulationCount)) OVER () AS AgeWeight
    FROM dw.FactPopulation AS s
    WHERE s.PopulationYear = 2024
    GROUP BY s.AgeGroup
),
Denominator AS (
    SELECT g.DeprivationQuintile, p.AgeGroup, SUM(CAST(p.PopulationCount AS float)) AS Population
    FROM dw.FactPopulation AS p
    INNER JOIN dw.DimGeography AS g ON g.AreaKey = p.AreaKey
    WHERE p.PopulationYear = 2025
    GROUP BY g.DeprivationQuintile, p.AgeGroup
),
Numerator AS (
    SELECT g.DeprivationQuintile, e.AgeGroup, COUNT(DISTINCT p.PatientCode) AS People
    FROM dw.FactDiagnosis AS x
    INNER JOIN dw.FactEncounter AS e ON e.EncounterKey = x.EncounterKey
    INNER JOIN dw.DimPatient    AS p ON p.PatientKey = e.PatientKey
    INNER JOIN dw.DimGeography  AS g ON g.AreaKey = e.AreaKey
    INNER JOIN dw.DimCondition  AS c ON c.ConditionKey = x.ConditionKey
    WHERE c.ConditionCode = 'DM2' AND x.DiagnosisDate >= '20250101' AND x.DiagnosisDate < '20260101'
    GROUP BY g.DeprivationQuintile, e.AgeGroup
),
Rates AS (
    SELECT d.DeprivationQuintile, SUM(COALESCE(n.People, 0)) AS People,
           100000.0 * SUM(w.AgeWeight * COALESCE(n.People, 0) / d.Population) AS AdjustedRate
    FROM Denominator AS d
    INNER JOIN StandardWeights AS w ON w.AgeGroup = d.AgeGroup
    LEFT JOIN Numerator AS n ON n.DeprivationQuintile = d.DeprivationQuintile AND n.AgeGroup = d.AgeGroup
    GROUP BY d.DeprivationQuintile
)
SELECT r.DeprivationQuintile, r.People, ROUND(r.AdjustedRate, 1) AS AdjustedRatePer100k,
       ROUND(r.AdjustedRate / FIRST_VALUE(r.AdjustedRate) OVER (ORDER BY r.DeprivationQuintile ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW), 2) AS RatioToLeastDeprived
FROM Rates AS r
ORDER BY r.DeprivationQuintile;
GO
