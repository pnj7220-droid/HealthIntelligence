/*==============================================================================
  Health Intelligence 360  |  fabric/03_views_and_checks.sql
  Target  : Microsoft Fabric Data Warehouse
  Status  : IMPLEMENTATION TEMPLATE. Parsed for syntax, never run in a Fabric tenant.
==============================================================================*/
CREATE OR ALTER VIEW hi.vw_MonthlyPositivity AS
SELECT d.MonthStart, c.ConditionName, g.RegionName,
       SUM(CASE WHEN l.TestResult IN ('Positive', 'Negative') THEN 1 ELSE 0 END) AS TotalTests,
       SUM(CASE WHEN l.TestResult = 'Positive' THEN 1 ELSE 0 END) AS PositiveTests
FROM hi.FactLaboratory AS l
INNER JOIN hi.DimDate AS d ON d.DateKey = l.DateKey
INNER JOIN hi.DimCondition AS c ON c.ConditionCode = l.ConditionCode
INNER JOIN hi.DimGeography AS g ON g.AreaCode = l.AreaCode
GROUP BY d.MonthStart, c.ConditionName, g.RegionName;
GO
CREATE OR ALTER VIEW hi.vw_LoadReconciliation AS
SELECT x.TableName, x.ExpectedRows, x.LoadedRows, CASE WHEN x.ExpectedRows = x.LoadedRows THEN 'OK' ELSE 'MISMATCH' END AS Outcome
FROM (
    SELECT 'DimDate' AS TableName, 1826 AS ExpectedRows, (SELECT COUNT_BIG(*) FROM hi.DimDate) AS LoadedRows
    UNION ALL SELECT 'DimGeography' AS TableName, 25 AS ExpectedRows, (SELECT COUNT_BIG(*) FROM hi.DimGeography) AS LoadedRows
    UNION ALL SELECT 'DimFacility' AS TableName, 10 AS ExpectedRows, (SELECT COUNT_BIG(*) FROM hi.DimFacility) AS LoadedRows
    UNION ALL SELECT 'DimCondition' AS TableName, 8 AS ExpectedRows, (SELECT COUNT_BIG(*) FROM hi.DimCondition) AS LoadedRows
    UNION ALL SELECT 'FactEncounter' AS TableName, 99649 AS ExpectedRows, (SELECT COUNT_BIG(*) FROM hi.FactEncounter) AS LoadedRows
    UNION ALL SELECT 'FactLaboratory' AS TableName, 52986 AS ExpectedRows, (SELECT COUNT_BIG(*) FROM hi.FactLaboratory) AS LoadedRows
    UNION ALL SELECT 'FactDiagnosis' AS TableName, 14237 AS ExpectedRows, (SELECT COUNT_BIG(*) FROM hi.FactDiagnosis) AS LoadedRows
    UNION ALL SELECT 'FactReferral' AS TableName, 2910 AS ExpectedRows, (SELECT COUNT_BIG(*) FROM hi.FactReferral) AS LoadedRows
    UNION ALL SELECT 'FactPopulation' AS TableName, 1200 AS ExpectedRows, (SELECT COUNT_BIG(*) FROM hi.FactPopulation) AS LoadedRows
    UNION ALL SELECT 'DataQuality' AS TableName, 40 AS ExpectedRows, (SELECT COUNT_BIG(*) FROM hi.DataQuality) AS LoadedRows
) AS x;
GO
/* Keys are not enforced in Fabric, so the pipeline must test them. Every row should read OK. */
CREATE OR ALTER PROCEDURE hi.usp_ReconcileLoad @LoadId varchar(50)
AS
BEGIN
    INSERT INTO hi.LoadAudit (LoadId, TableName, RowsLoaded, LoadedAt)
    SELECT @LoadId, r.TableName, r.LoadedRows, CAST(SYSUTCDATETIME() AS datetime2(6))
    FROM hi.vw_LoadReconciliation AS r;

    IF EXISTS (SELECT 1 FROM hi.vw_LoadReconciliation AS r WHERE r.LoadedRows <> r.ExpectedRows)
        THROW 50080, 'Row counts do not match the published extract. See hi.vw_LoadReconciliation.', 1;
    IF EXISTS (SELECT 1 FROM hi.FactLaboratory AS l LEFT JOIN hi.DimCondition AS c ON c.ConditionCode = l.ConditionCode WHERE c.ConditionCode IS NULL)
        THROW 50081, 'Laboratory rows refer to a condition that does not exist.', 1;
    IF EXISTS (SELECT EncounterCode FROM hi.FactEncounter GROUP BY EncounterCode HAVING COUNT(*) > 1)
        THROW 50082, 'Duplicate encounter codes were loaded.', 1;
END;
GO
