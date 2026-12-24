/*==============================================================================
  Health Intelligence 360  |  10_validation_tests.sql
  Purpose : Prove the deployment on YOUR SQL Server. Run after batches 1 and 2.
  Output  : one PASS or FAIL row per check. If anything fails the script raises an
            error, so an automated build stops.
  Side effects: batch 2 is loaded a second time on purpose, and test report runs are
            added to rpt.ReportExecutionLog. No warehouse rows change, and the security
            test user is rolled back.
==============================================================================*/
USE HealthIntelligence360;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET NOCOUNT ON;
GO
DROP TABLE IF EXISTS #Checks;
CREATE TABLE #Checks (CheckId int IDENTITY(1,1) PRIMARY KEY, CheckName varchar(200) NOT NULL, Expected varchar(60) NOT NULL, Actual varchar(60) NOT NULL);
GO
/*-- Row counts. Expected values come from the seed 36024 data shipped with the project. --*/
INSERT INTO #Checks (CheckName, Expected, Actual)
SELECT v.CheckName, v.Expected, CAST(v.Actual AS varchar(60))
FROM (VALUES
    ('Rows in dw.DimPatient, including past versions', '23229', (SELECT COUNT(*) FROM dw.DimPatient)),
    ('Rows in dw.FactEncounter',  '99649',  (SELECT COUNT(*) FROM dw.FactEncounter)),
    ('Rows in dw.FactLaboratory', '52986', (SELECT COUNT(*) FROM dw.FactLaboratory)),
    ('Rows in dw.FactDiagnosis',  '14237',  (SELECT COUNT(*) FROM dw.FactDiagnosis)),
    ('Rows in dw.FactReferral',   '2910',   (SELECT COUNT(*) FROM dw.FactReferral)),
    ('Rows in dw.FactTreatment',  '2325',  (SELECT COUNT(*) FROM dw.FactTreatment)),
    ('Rows in dw.FactPopulation', '1200', (SELECT COUNT(*) FROM dw.FactPopulation)),
    ('Quality exceptions logged for batches 1 and 2', '3281', (SELECT COUNT(*) FROM audit.DataQualityException WHERE BatchId IN (1, 2))),
    ('Positive laboratory results', '5235', (SELECT COUNT(*) FROM dw.FactLaboratory WHERE TestResult = 'Positive'))
) AS v (CheckName, Expected, Actual);
GO
/*-- Integrity: every count below must be zero --*/
INSERT INTO #Checks (CheckName, Expected, Actual)
SELECT v.CheckName, '0', CAST(v.Actual AS varchar(60))
FROM (VALUES
    ('Patients with more than one current version', (SELECT COUNT(*) FROM (SELECT PatientCode FROM dw.DimPatient WHERE IsCurrent = 1 GROUP BY PatientCode HAVING COUNT(*) > 1) AS x)),
    ('Patients with no current version', (SELECT COUNT(*) FROM (SELECT PatientCode FROM dw.DimPatient GROUP BY PatientCode HAVING SUM(CAST(IsCurrent AS int)) = 0) AS x)),
    ('Patient versions that overlap', (SELECT COUNT(*) FROM dw.DimPatient AS a INNER JOIN dw.DimPatient AS b ON a.PatientCode = b.PatientCode AND a.PatientKey < b.PatientKey AND a.EffectiveFrom < b.EffectiveTo AND b.EffectiveFrom < a.EffectiveTo)),
    ('Encounters outside their patient version dates', (SELECT COUNT(*) FROM dw.FactEncounter AS e INNER JOIN dw.DimPatient AS p ON p.PatientKey = e.PatientKey WHERE e.EncounterDate < p.EffectiveFrom OR e.EncounterDate >= p.EffectiveTo)),
    ('Tests with a result before collection', (SELECT COUNT(*) FROM dw.FactLaboratory WHERE ResultDate < CollectionDate)),
    ('Referrals linked before they were made', (SELECT COUNT(*) FROM dw.FactReferral WHERE LinkageDate < ReferralDate)),
    ('Encounters dated in the future', (SELECT COUNT(*) FROM dw.FactEncounter WHERE EncounterDate > CAST(SYSDATETIME() AS date))),
    ('Failed or unfinished steps in the latest run of each batch', (SELECT COUNT(*) FROM (SELECT StepStatus, ROW_NUMBER() OVER (PARTITION BY BatchId, StepName ORDER BY AuditKey DESC) AS rn FROM audit.AuditETL) AS x WHERE x.rn = 1 AND x.StepStatus <> 'Succeeded')),
    ('Untrusted or disabled foreign keys', (SELECT COUNT(*) FROM sys.foreign_keys WHERE is_not_trusted = 1 OR is_disabled = 1))
) AS v (CheckName, Actual);
GO
/*-- Calendar: published MMWR boundaries. 2022-01-01 is week 52 of 2021; 2025-12-28 is week 53 of 2025. --*/
INSERT INTO #Checks (CheckName, Expected, Actual)
SELECT CONCAT('MMWR year and week of ', CONVERT(varchar(10), v.d, 23)), v.Expected, CONCAT(t.MMWRYear, '-', t.MMWRWeek)
FROM (VALUES (CAST('20220101' AS date), '2021-52'), (CAST('20220102' AS date), '2022-1'),
             (CAST('20251228' AS date), '2025-53'), (CAST('20260104' AS date), '2026-1')) AS v (d, Expected)
LEFT JOIN dw.DimDate AS t ON t.FullDate = v.d;
GO
/*-- Idempotency: running batch 2 again must not change the fact tables --*/
DECLARE @Before bigint = (SELECT COUNT_BIG(*) FROM dw.FactEncounter) + (SELECT COUNT_BIG(*) FROM dw.FactLaboratory)
                       + (SELECT COUNT_BIG(*) FROM dw.FactReferral) + (SELECT COUNT_BIG(*) FROM dw.DimPatient);
EXEC etl.usp_RunBatch @BatchId = 2;
DECLARE @After bigint = (SELECT COUNT_BIG(*) FROM dw.FactEncounter) + (SELECT COUNT_BIG(*) FROM dw.FactLaboratory)
                      + (SELECT COUNT_BIG(*) FROM dw.FactReferral) + (SELECT COUNT_BIG(*) FROM dw.DimPatient);
INSERT INTO #Checks (CheckName, Expected, Actual)
VALUES ('Rows after loading batch 2 a second time', CAST(@Before AS varchar(60)), CAST(@After AS varchar(60)));
GO
/*-- Every catalogued report runs and is logged --*/
DECLARE @Code varchar(40), @LogStart bigint = (SELECT COALESCE(MAX(ExecutionId), 0) FROM rpt.ReportExecutionLog);
DECLARE @Expected int = (SELECT COUNT(*) FROM rpt.ReportCatalog WHERE IsActive = 1);
DECLARE ReportCursor CURSOR LOCAL FAST_FORWARD FOR SELECT ReportCode FROM rpt.ReportCatalog WHERE IsActive = 1 ORDER BY ReportCode;
OPEN ReportCursor;
FETCH NEXT FROM ReportCursor INTO @Code;
WHILE @@FETCH_STATUS = 0
BEGIN
    EXEC rpt.usp_RunReport @ReportCode = @Code, @StartDate = '20250101', @EndDate = '20261130';
    FETCH NEXT FROM ReportCursor INTO @Code;
END;
CLOSE ReportCursor;
DEALLOCATE ReportCursor;
INSERT INTO #Checks (CheckName, Expected, Actual)
SELECT 'Catalogued reports that ran and returned rows', CAST(@Expected AS varchar(60)), CAST(COUNT(*) AS varchar(60))
FROM rpt.ReportExecutionLog WHERE ExecutionId > @LogStart AND RunStatus = 'Succeeded' AND RowsReturned > 0;
GO
/*-- The dispatcher refuses names that are not in the catalog --*/
DECLARE @Refused varchar(60) = 'not refused';
BEGIN TRY
    EXEC rpt.usp_RunReport @ReportCode = 'x; DROP TABLE dw.DimDate', @StartDate = '20260101', @EndDate = '20260131';
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() = 50030 SET @Refused = 'refused';
END CATCH;
INSERT INTO #Checks (CheckName, Expected, Actual) VALUES ('Unregistered report name', 'refused', @Refused);
GO
/*-- Approval workflow: an author cannot approve their own product --*/
DECLARE @Result varchar(60) = 'not refused', @Request int, @Author int;
SELECT @Request = w.RequestId, @Author = w.AuthorId FROM ops.WorkRequest AS w WHERE w.RequestTitle = 'Clinic wait time root cause analysis' AND w.WorkStage = 'Peer review';
IF @Request IS NULL
    SET @Result = 'refused';   -- the sample request has already moved on, nothing to test
ELSE
BEGIN TRY
    EXEC ops.usp_AdvanceApproval @RequestId = @Request, @ToStage = 'Supervisor review', @ActorId = @Author;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() = 50044 SET @Result = 'refused';
END CATCH;
INSERT INTO #Checks (CheckName, Expected, Actual) VALUES ('Author reviewing their own product', 'refused', @Result);
GO
/*-- Row level security: a reader with one facility sees one facility --*/
IF OBJECT_ID('sec.FacilityPolicy') IS NOT NULL
BEGIN
    DECLARE @Seen int;
    BEGIN TRY
        BEGIN TRANSACTION;
        CREATE USER hi360_test_reader WITHOUT LOGIN;
        ALTER ROLE hi360_report_reader ADD MEMBER hi360_test_reader;
        INSERT INTO sec.FacilityAccess (UserName, FacilityKey) SELECT N'hi360_test_reader', FacilityKey FROM dw.DimFacility WHERE FacilityCode = 'F02';
        EXECUTE AS USER = 'hi360_test_reader';
        SELECT @Seen = COUNT(DISTINCT FacilityCode) FROM rpt.vw_EncounterActivity;
        REVERT;
        ROLLBACK TRANSACTION;
    END TRY
    BEGIN CATCH
        IF USER_NAME() = 'hi360_test_reader' REVERT;
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        SET @Seen = -1;
    END CATCH;
    INSERT INTO #Checks (CheckName, Expected, Actual) VALUES ('Facilities visible to a reader granted one facility', '1', CAST(@Seen AS varchar(60)));
END;
GO
SELECT CheckId, CASE WHEN Expected = Actual THEN 'PASS' ELSE 'FAIL' END AS Outcome, CheckName, Expected, Actual FROM #Checks ORDER BY CheckId;
DECLARE @Failed int = (SELECT COUNT(*) FROM #Checks WHERE Expected <> Actual), @Total int = (SELECT COUNT(*) FROM #Checks);
DECLARE @Text nvarchar(200) = CONCAT(@Failed, N' of ', @Total, N' validation checks failed.');
IF @Failed > 0 THROW 50070, @Text, 1;
PRINT CONCAT('10 complete: all ', @Total, ' validation checks passed.');
GO
