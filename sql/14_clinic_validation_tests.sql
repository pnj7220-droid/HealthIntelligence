/*==============================================================================
  Health Intelligence 360  |  14_clinic_validation_tests.sql
  Module  : Sexual Health and Wellness (fictional clinic network)
  Purpose : Prove the clinic module on YOUR SQL Server, after batch 101 is loaded.
  Output  : one PASS or FAIL row per check, and an error if anything fails.
  Side effects: batch 101 is loaded a second time on purpose, and report runs are logged.
==============================================================================*/
USE HealthIntelligence360;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET NOCOUNT ON;
GO
/* Load again first: every count below must be the same as after one load */
EXEC etl.usp_RunClinicBatch @BatchId = 101;
GO
DROP TABLE IF EXISTS #ClinicChecks;
CREATE TABLE #ClinicChecks (CheckId int IDENTITY(1,1) PRIMARY KEY, CheckName varchar(200) NOT NULL, Expected varchar(60) NOT NULL, Actual varchar(60) NOT NULL);
GO
INSERT INTO #ClinicChecks (CheckName, Expected, Actual)
SELECT v.CheckName, v.Expected, CAST(v.Actual AS varchar(60))
FROM (VALUES
    ('Rows in clinic.Patient', '14000', (SELECT COUNT(*) FROM clinic.Patient)),
    ('Rows in clinic.Appointment', '45899', (SELECT COUNT(*) FROM clinic.Appointment)),
    ('Rows in clinic.InfectionTest', '98086', (SELECT COUNT(*) FROM clinic.InfectionTest)),
    ('Rows in clinic.Prevention', '5741', (SELECT COUNT(*) FROM clinic.Prevention)),
    ('Rows in clinic.HivCare', '76', (SELECT COUNT(*) FROM clinic.HivCare)),
    ('Rows in clinic.PartnerService', '1033', (SELECT COUNT(*) FROM clinic.PartnerService)),
    ('Rows in clinic.Reproductive', '4042', (SELECT COUNT(*) FROM clinic.Reproductive)),
    ('Rows in clinic.Pregnancy', '1693', (SELECT COUNT(*) FROM clinic.Pregnancy)),
    ('Rows in clinic.ChildHealth', '2291', (SELECT COUNT(*) FROM clinic.ChildHealth)),
    ('Rows in clinic.Dental', '2723', (SELECT COUNT(*) FROM clinic.Dental)),
    ('Rows in clinic.Immunization', '11161', (SELECT COUNT(*) FROM clinic.Immunization)),
    ('Rows in clinic.Screening', '42001', (SELECT COUNT(*) FROM clinic.Screening)),
    ('Rows in clinic.SurveyInvitation', '12504', (SELECT COUNT(*) FROM clinic.SurveyInvitation)),
    ('Rows in clinic.SurveyAnswer', '44399', (SELECT COUNT(*) FROM clinic.SurveyAnswer)),
    ('Rows in clinic.Staffing', '1050', (SELECT COUNT(*) FROM clinic.Staffing)),
    ('Rows in clinic.Supply', '735', (SELECT COUNT(*) FROM clinic.Supply)),
    ('Rows in clinic.InterfaceDay', '5325', (SELECT COUNT(*) FROM clinic.InterfaceDay)),
    ('Rows in clinic.Funding', '210', (SELECT COUNT(*) FROM clinic.Funding)),
    ('Quality exceptions in batch 101', '1104', (SELECT COUNT(*) FROM audit.DataQualityException WHERE BatchId = 101))
) AS v (CheckName, Expected, Actual);
GO
/* Every count below must be zero */
INSERT INTO #ClinicChecks (CheckName, Expected, Actual)
SELECT v.CheckName, '0', CAST(v.Actual AS varchar(60))
FROM (VALUES
    ('Visits with times out of order', (SELECT COUNT(*) FROM clinic.Appointment WHERE RegisteredAt < ArrivedAt OR RoomedAt < RegisteredAt OR SeenAt < RoomedAt OR CheckedOutAt < SeenAt)),
    ('Results dated before collection', (SELECT COUNT(*) FROM clinic.InfectionTest WHERE ResultDate < CollectedDate)),
    ('Survey scores outside 1 to 5', (SELECT COUNT(*) FROM clinic.SurveyAnswer WHERE Score NOT BETWEEN 1 AND 5)),
    ('Answers to surveys that were never completed', (SELECT COUNT(*) FROM clinic.SurveyAnswer AS a INNER JOIN clinic.SurveyInvitation AS i ON i.InvitationKey = a.InvitationKey WHERE i.CompletedDate IS NULL)),
    ('More people than possible: met exceeds eligible', (SELECT COUNT(*) FROM clinic.vw_MeasureEvent WHERE MetValue > EligibleValue))
) AS v (CheckName, Actual);
GO
/* Every clinic report runs through the dispatcher and returns rows */
DECLARE @Code varchar(40), @LogStart bigint = (SELECT COALESCE(MAX(ExecutionId), 0) FROM rpt.ReportExecutionLog);
DECLARE ReportCursor CURSOR LOCAL FAST_FORWARD FOR SELECT ReportCode FROM rpt.ReportCatalog WHERE ReportCode LIKE 'CLINIC[_]%' ORDER BY ReportCode;
OPEN ReportCursor;
FETCH NEXT FROM ReportCursor INTO @Code;
WHILE @@FETCH_STATUS = 0
BEGIN
    EXEC rpt.usp_RunReport @ReportCode = @Code, @StartDate = '20240101', @EndDate = '20261130';
    FETCH NEXT FROM ReportCursor INTO @Code;
END;
CLOSE ReportCursor;
DEALLOCATE ReportCursor;
INSERT INTO #ClinicChecks (CheckName, Expected, Actual)
SELECT 'Clinic reports that ran and returned rows', '26', CAST(COUNT(*) AS varchar(60))
FROM rpt.ReportExecutionLog WHERE ExecutionId > @LogStart AND RunStatus = 'Succeeded' AND RowsReturned > 0;
GO
SELECT CheckId, CASE WHEN Expected = Actual THEN 'PASS' ELSE 'FAIL' END AS Outcome, CheckName, Expected, Actual FROM #ClinicChecks ORDER BY CheckId;
DECLARE @Failed int = (SELECT COUNT(*) FROM #ClinicChecks WHERE Expected <> Actual), @Total int = (SELECT COUNT(*) FROM #ClinicChecks);
DECLARE @Text nvarchar(200) = CONCAT(@Failed, N' of ', @Total, N' clinic checks failed.');
IF @Failed > 0 THROW 50071, @Text, 1;
PRINT CONCAT('14 complete: all ', @Total, ' clinic validation checks passed.');
GO
