/*==============================================================================
  Health Intelligence 360  |  12_clinic_load.sql
  Module  : Sexual Health and Wellness (fictional clinic network)
  Purpose : Load, validate and publish the clinic data.
  Usage   : EXEC etl.usp_LoadClinicStaging @DataPath = N'C:\HI360\data\raw', @BatchFolder = N'clinic_101';
            EXEC etl.usp_RunClinicBatch @BatchId = 101;
  Batch numbers 101 and up are reserved for this module.
  Safe to rerun: yes.
==============================================================================*/
USE HealthIntelligence360;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET NOCOUNT ON;
GO
CREATE OR ALTER PROCEDURE etl.usp_LoadClinicStaging
    @DataPath    nvarchar(400),
    @BatchFolder nvarchar(50)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    IF @DataPath IS NULL OR @BatchFolder IS NULL OR @BatchFolder LIKE N'%[^A-Za-z0-9_]%'
        THROW 50010, 'Supply @DataPath, and a @BatchFolder made of letters, digits and underscores.', 1;
    DECLARE @Slash nchar(1) = CASE WHEN CHARINDEX(N'/', @DataPath) > 0 THEN N'/' ELSE N'\' END;
    DECLARE @Files TABLE (LoadOrder int NOT NULL PRIMARY KEY, EntityName sysname NOT NULL);
    INSERT INTO @Files (LoadOrder, EntityName)
    VALUES (1, N'Patient'), (2, N'Appointment'), (3, N'InfectionTest'), (4, N'Prevention'), (5, N'HivCare'), (6, N'PartnerService'), (7, N'Reproductive'), (8, N'Pregnancy'), (9, N'ChildHealth'), (10, N'Dental'), (11, N'Immunization'), (12, N'Screening'), (13, N'SurveyInvitation'), (14, N'SurveyAnswer'), (15, N'Staffing'), (16, N'Supply'), (17, N'InterfaceDay'), (18, N'Funding');
    DECLARE @i int = 1, @Entity sysname, @Path nvarchar(600), @Sql nvarchar(max), @Rows bigint;
    WHILE @i <= 18
    BEGIN
        SELECT @Entity = f.EntityName, @Path = @DataPath + @Slash + @BatchFolder + @Slash + LOWER(f.EntityName) + N'.csv'
        FROM @Files AS f WHERE f.LoadOrder = @i;
        SET @Sql = N'TRUNCATE TABLE stg.' + QUOTENAME(N'Clinic' + @Entity) + N'; '
                 + N'BULK INSERT stg.' + QUOTENAME(N'Clinic' + @Entity) + N' FROM ''' + REPLACE(@Path, N'''', N'''''') + N''''
                 + N' WITH (FORMAT = ''CSV'', FIRSTROW = 2, ROWTERMINATOR = ''0x0a'', TABLOCK, MAXERRORS = 0);'
                 + N' SELECT @RowsOut = COUNT_BIG(*) FROM stg.' + QUOTENAME(N'Clinic' + @Entity) + N';';
        EXEC sys.sp_executesql @Sql, N'@RowsOut bigint OUTPUT', @RowsOut = @Rows OUTPUT;
        PRINT CONCAT(N'Loaded ', @Rows, N' rows into stg.Clinic', @Entity);
        SET @i += 1;
    END;
END;
GO
CREATE OR ALTER VIEW stg.vw_ClinicPatient AS
SELECT TRY_CAST(NULLIF(TRIM(s.RecordSeq), '') AS int) AS RecordSeq,
       NULLIF(TRIM(s.PatientCode), '') AS PatientCode,
       TRY_CAST(NULLIF(TRIM(s.BirthDate), '') AS date) AS BirthDate,
       NULLIF(TRIM(s.Sex), '') AS Sex,
       NULLIF(TRIM(s.GenderIdentity), '') AS GenderIdentity,
       NULLIF(TRIM(s.RaceEthnicity), '') AS RaceEthnicity,
       NULLIF(TRIM(s.PreferredLanguage), '') AS PreferredLanguage,
       NULLIF(TRIM(s.InsuranceType), '') AS InsuranceType,
       NULLIF(TRIM(REPLACE(s.AreaCode, CHAR(13), '')), '') AS AreaCode
FROM stg.ClinicPatient AS s;
GO
CREATE OR ALTER VIEW stg.vw_ClinicAppointment AS
SELECT TRY_CAST(NULLIF(TRIM(s.RecordSeq), '') AS int) AS RecordSeq,
       NULLIF(TRIM(s.AppointmentCode), '') AS AppointmentCode,
       NULLIF(TRIM(s.PatientCode), '') AS PatientCode,
       NULLIF(TRIM(s.FacilityCode), '') AS FacilityCode,
       NULLIF(TRIM(s.ServiceCode), '') AS ServiceCode,
       NULLIF(TRIM(s.BookingChannel), '') AS BookingChannel,
       TRY_CAST(NULLIF(TRIM(s.RequestedDate), '') AS date) AS RequestedDate,
       TRY_CAST(NULLIF(TRIM(s.ScheduledAt), '') AS datetime2(0)) AS ScheduledAt,
       NULLIF(TRIM(s.AppointmentStatus), '') AS AppointmentStatus,
       TRY_CAST(NULLIF(TRIM(s.ArrivedAt), '') AS datetime2(0)) AS ArrivedAt,
       TRY_CAST(NULLIF(TRIM(s.RegisteredAt), '') AS datetime2(0)) AS RegisteredAt,
       TRY_CAST(NULLIF(TRIM(s.RoomedAt), '') AS datetime2(0)) AS RoomedAt,
       TRY_CAST(NULLIF(TRIM(s.SeenAt), '') AS datetime2(0)) AS SeenAt,
       TRY_CAST(NULLIF(TRIM(REPLACE(s.CheckedOutAt, CHAR(13), '')), '') AS datetime2(0)) AS CheckedOutAt
FROM stg.ClinicAppointment AS s;
GO
CREATE OR ALTER VIEW stg.vw_ClinicInfectionTest AS
SELECT TRY_CAST(NULLIF(TRIM(s.RecordSeq), '') AS int) AS RecordSeq,
       NULLIF(TRIM(s.TestCode), '') AS TestCode,
       NULLIF(TRIM(s.PatientCode), '') AS PatientCode,
       NULLIF(TRIM(s.FacilityCode), '') AS FacilityCode,
       NULLIF(TRIM(s.InfectionCode), '') AS InfectionCode,
       NULLIF(TRIM(s.SpecimenSite), '') AS SpecimenSite,
       TRY_CAST(NULLIF(TRIM(s.CollectedDate), '') AS date) AS CollectedDate,
       TRY_CAST(NULLIF(TRIM(s.ResultDate), '') AS date) AS ResultDate,
       NULLIF(TRIM(s.TestResult), '') AS TestResult,
       TRY_CAST(NULLIF(TRIM(s.NotifiedDate), '') AS date) AS NotifiedDate,
       TRY_CAST(NULLIF(TRIM(REPLACE(s.TreatedDate, CHAR(13), '')), '') AS date) AS TreatedDate
FROM stg.ClinicInfectionTest AS s;
GO
CREATE OR ALTER VIEW stg.vw_ClinicPrevention AS
SELECT TRY_CAST(NULLIF(TRIM(s.RecordSeq), '') AS int) AS RecordSeq,
       NULLIF(TRIM(s.EpisodeCode), '') AS EpisodeCode,
       NULLIF(TRIM(s.PatientCode), '') AS PatientCode,
       NULLIF(TRIM(s.FacilityCode), '') AS FacilityCode,
       NULLIF(TRIM(s.PreventionType), '') AS PreventionType,
       TRY_CAST(NULLIF(TRIM(s.AssessedDate), '') AS date) AS AssessedDate,
       TRY_CAST(NULLIF(TRIM(s.OfferedDate), '') AS date) AS OfferedDate,
       TRY_CAST(NULLIF(TRIM(s.StartedDate), '') AS date) AS StartedDate,
       TRY_CAST(NULLIF(TRIM(s.CoveredThrough), '') AS date) AS CoveredThrough,
       TRY_CAST(NULLIF(TRIM(REPLACE(s.HoursSinceExposure, CHAR(13), '')), '') AS int) AS HoursSinceExposure
FROM stg.ClinicPrevention AS s;
GO
CREATE OR ALTER VIEW stg.vw_ClinicHivCare AS
SELECT TRY_CAST(NULLIF(TRIM(s.RecordSeq), '') AS int) AS RecordSeq,
       NULLIF(TRIM(s.CaseCode), '') AS CaseCode,
       NULLIF(TRIM(s.PatientCode), '') AS PatientCode,
       NULLIF(TRIM(s.FacilityCode), '') AS FacilityCode,
       TRY_CAST(NULLIF(TRIM(s.DiagnosisDate), '') AS date) AS DiagnosisDate,
       TRY_CAST(NULLIF(TRIM(s.LinkedDate), '') AS date) AS LinkedDate,
       TRY_CAST(NULLIF(TRIM(s.TreatmentStartDate), '') AS date) AS TreatmentStartDate,
       TRY_CAST(NULLIF(TRIM(REPLACE(s.FirstSuppressedDate, CHAR(13), '')), '') AS date) AS FirstSuppressedDate
FROM stg.ClinicHivCare AS s;
GO
CREATE OR ALTER VIEW stg.vw_ClinicPartnerService AS
SELECT TRY_CAST(NULLIF(TRIM(s.RecordSeq), '') AS int) AS RecordSeq,
       NULLIF(TRIM(s.IndexCode), '') AS IndexCode,
       NULLIF(TRIM(s.FacilityCode), '') AS FacilityCode,
       NULLIF(TRIM(s.InfectionCode), '') AS InfectionCode,
       TRY_CAST(NULLIF(TRIM(s.AssignedDate), '') AS date) AS AssignedDate,
       TRY_CAST(NULLIF(TRIM(s.InterviewedDate), '') AS date) AS InterviewedDate,
       TRY_CAST(NULLIF(TRIM(s.PartnersNamed), '') AS int) AS PartnersNamed,
       TRY_CAST(NULLIF(TRIM(s.PartnersNotified), '') AS int) AS PartnersNotified,
       TRY_CAST(NULLIF(TRIM(s.PartnersTested), '') AS int) AS PartnersTested,
       TRY_CAST(NULLIF(TRIM(REPLACE(s.PartnersTreated, CHAR(13), '')), '') AS int) AS PartnersTreated
FROM stg.ClinicPartnerService AS s;
GO
CREATE OR ALTER VIEW stg.vw_ClinicReproductive AS
SELECT TRY_CAST(NULLIF(TRIM(s.RecordSeq), '') AS int) AS RecordSeq,
       NULLIF(TRIM(s.ReproductiveCode), '') AS ReproductiveCode,
       NULLIF(TRIM(s.PatientCode), '') AS PatientCode,
       NULLIF(TRIM(s.FacilityCode), '') AS FacilityCode,
       TRY_CAST(NULLIF(TRIM(s.VisitDate), '') AS date) AS VisitDate,
       TRY_CAST(NULLIF(TRIM(s.PregnancyGoalsAsked), '') AS tinyint) AS PregnancyGoalsAsked,
       NULLIF(TRIM(s.MethodRequested), '') AS MethodRequested,
       TRY_CAST(NULLIF(TRIM(s.MethodProvidedDate), '') AS date) AS MethodProvidedDate,
       TRY_CAST(NULLIF(TRIM(s.CervicalScreenDue), '') AS tinyint) AS CervicalScreenDue,
       TRY_CAST(NULLIF(TRIM(s.CervicalScreenDate), '') AS date) AS CervicalScreenDate,
       TRY_CAST(NULLIF(TRIM(s.AbnormalResult), '') AS tinyint) AS AbnormalResult,
       TRY_CAST(NULLIF(TRIM(REPLACE(s.FollowUpDate, CHAR(13), '')), '') AS date) AS FollowUpDate
FROM stg.ClinicReproductive AS s;
GO
CREATE OR ALTER VIEW stg.vw_ClinicPregnancy AS
SELECT TRY_CAST(NULLIF(TRIM(s.RecordSeq), '') AS int) AS RecordSeq,
       NULLIF(TRIM(s.PregnancyCode), '') AS PregnancyCode,
       NULLIF(TRIM(s.PatientCode), '') AS PatientCode,
       NULLIF(TRIM(s.FacilityCode), '') AS FacilityCode,
       TRY_CAST(NULLIF(TRIM(s.FirstContactDate), '') AS date) AS FirstContactDate,
       TRY_CAST(NULLIF(TRIM(s.FirstVisitWeek), '') AS int) AS FirstVisitWeek,
       TRY_CAST(NULLIF(TRIM(s.FirstSyphilisScreenDate), '') AS date) AS FirstSyphilisScreenDate,
       TRY_CAST(NULLIF(TRIM(s.ThirdTrimesterScreenDate), '') AS date) AS ThirdTrimesterScreenDate,
       TRY_CAST(NULLIF(TRIM(s.HivScreenDate), '') AS date) AS HivScreenDate,
       TRY_CAST(NULLIF(TRIM(s.DeliveryDate), '') AS date) AS DeliveryDate,
       TRY_CAST(NULLIF(TRIM(s.GestationWeeks), '') AS int) AS GestationWeeks,
       TRY_CAST(NULLIF(TRIM(s.BirthWeightGrams), '') AS int) AS BirthWeightGrams,
       TRY_CAST(NULLIF(TRIM(s.PostpartumVisitDate), '') AS date) AS PostpartumVisitDate,
       TRY_CAST(NULLIF(TRIM(s.InfantFirstVisitDate), '') AS date) AS InfantFirstVisitDate,
       TRY_CAST(NULLIF(TRIM(REPLACE(s.BreastfeedingSixWeeks, CHAR(13), '')), '') AS tinyint) AS BreastfeedingSixWeeks
FROM stg.ClinicPregnancy AS s;
GO
CREATE OR ALTER VIEW stg.vw_ClinicChildHealth AS
SELECT TRY_CAST(NULLIF(TRIM(s.RecordSeq), '') AS int) AS RecordSeq,
       NULLIF(TRIM(s.ChildVisitCode), '') AS ChildVisitCode,
       NULLIF(TRIM(s.PatientCode), '') AS PatientCode,
       NULLIF(TRIM(s.FacilityCode), '') AS FacilityCode,
       TRY_CAST(NULLIF(TRIM(s.VisitDate), '') AS date) AS VisitDate,
       TRY_CAST(NULLIF(TRIM(s.DevelopmentScreenDue), '') AS tinyint) AS DevelopmentScreenDue,
       TRY_CAST(NULLIF(TRIM(s.DevelopmentScreenDone), '') AS tinyint) AS DevelopmentScreenDone,
       TRY_CAST(NULLIF(TRIM(s.LeadTestDue), '') AS tinyint) AS LeadTestDue,
       TRY_CAST(NULLIF(TRIM(s.LeadTestDone), '') AS tinyint) AS LeadTestDone,
       TRY_CAST(NULLIF(TRIM(s.ConcernFound), '') AS tinyint) AS ConcernFound,
       TRY_CAST(NULLIF(TRIM(REPLACE(s.EarlyInterventionDate, CHAR(13), '')), '') AS date) AS EarlyInterventionDate
FROM stg.ClinicChildHealth AS s;
GO
CREATE OR ALTER VIEW stg.vw_ClinicDental AS
SELECT TRY_CAST(NULLIF(TRIM(s.RecordSeq), '') AS int) AS RecordSeq,
       NULLIF(TRIM(s.DentalCode), '') AS DentalCode,
       NULLIF(TRIM(s.PatientCode), '') AS PatientCode,
       NULLIF(TRIM(s.FacilityCode), '') AS FacilityCode,
       TRY_CAST(NULLIF(TRIM(s.VisitDate), '') AS date) AS VisitDate,
       NULLIF(TRIM(s.VisitReason), '') AS VisitReason,
       TRY_CAST(NULLIF(TRIM(s.UntreatedDecay), '') AS tinyint) AS UntreatedDecay,
       TRY_CAST(NULLIF(TRIM(s.FluorideApplied), '') AS tinyint) AS FluorideApplied,
       TRY_CAST(NULLIF(TRIM(s.SealantPlaced), '') AS tinyint) AS SealantPlaced,
       TRY_CAST(NULLIF(TRIM(s.TreatmentPlanDate), '') AS date) AS TreatmentPlanDate,
       TRY_CAST(NULLIF(TRIM(s.TreatmentCompletedDate), '') AS date) AS TreatmentCompletedDate,
       TRY_CAST(NULLIF(TRIM(REPLACE(s.TobaccoCounseled, CHAR(13), '')), '') AS tinyint) AS TobaccoCounseled
FROM stg.ClinicDental AS s;
GO
CREATE OR ALTER VIEW stg.vw_ClinicImmunization AS
SELECT TRY_CAST(NULLIF(TRIM(s.RecordSeq), '') AS int) AS RecordSeq,
       NULLIF(TRIM(s.DoseCode), '') AS DoseCode,
       NULLIF(TRIM(s.PatientCode), '') AS PatientCode,
       NULLIF(TRIM(s.FacilityCode), '') AS FacilityCode,
       NULLIF(TRIM(s.VaccineCode), '') AS VaccineCode,
       TRY_CAST(NULLIF(TRIM(s.DoseNumber), '') AS int) AS DoseNumber,
       TRY_CAST(NULLIF(TRIM(s.DosesNeeded), '') AS int) AS DosesNeeded,
       TRY_CAST(NULLIF(TRIM(REPLACE(s.DoseDate, CHAR(13), '')), '') AS date) AS DoseDate
FROM stg.ClinicImmunization AS s;
GO
CREATE OR ALTER VIEW stg.vw_ClinicScreening AS
SELECT TRY_CAST(NULLIF(TRIM(s.RecordSeq), '') AS int) AS RecordSeq,
       NULLIF(TRIM(s.ScreeningCode), '') AS ScreeningCode,
       NULLIF(TRIM(s.PatientCode), '') AS PatientCode,
       NULLIF(TRIM(s.FacilityCode), '') AS FacilityCode,
       NULLIF(TRIM(s.ScreeningType), '') AS ScreeningType,
       TRY_CAST(NULLIF(TRIM(s.ScreenedDate), '') AS date) AS ScreenedDate,
       TRY_CAST(NULLIF(TRIM(s.IsPositive), '') AS tinyint) AS IsPositive,
       TRY_CAST(NULLIF(TRIM(REPLACE(s.FollowUpDate, CHAR(13), '')), '') AS date) AS FollowUpDate
FROM stg.ClinicScreening AS s;
GO
CREATE OR ALTER VIEW stg.vw_ClinicSurveyInvitation AS
SELECT TRY_CAST(NULLIF(TRIM(s.RecordSeq), '') AS int) AS RecordSeq,
       NULLIF(TRIM(s.InvitationCode), '') AS InvitationCode,
       NULLIF(TRIM(s.FacilityCode), '') AS FacilityCode,
       NULLIF(TRIM(s.ServiceCode), '') AS ServiceCode,
       NULLIF(TRIM(s.SurveyCode), '') AS SurveyCode,
       NULLIF(TRIM(s.DeliveryMode), '') AS DeliveryMode,
       NULLIF(TRIM(s.SurveyLanguage), '') AS SurveyLanguage,
       TRY_CAST(NULLIF(TRIM(s.SentWeek), '') AS date) AS SentWeek,
       TRY_CAST(NULLIF(TRIM(REPLACE(s.CompletedDate, CHAR(13), '')), '') AS date) AS CompletedDate
FROM stg.ClinicSurveyInvitation AS s;
GO
CREATE OR ALTER VIEW stg.vw_ClinicSurveyAnswer AS
SELECT TRY_CAST(NULLIF(TRIM(s.RecordSeq), '') AS int) AS RecordSeq,
       NULLIF(TRIM(s.AnswerCode), '') AS AnswerCode,
       NULLIF(TRIM(s.InvitationCode), '') AS InvitationCode,
       NULLIF(TRIM(s.QuestionCode), '') AS QuestionCode,
       TRY_CAST(NULLIF(TRIM(s.Score), '') AS int) AS Score,
       TRY_CAST(NULLIF(TRIM(REPLACE(s.AnsweredDate, CHAR(13), '')), '') AS date) AS AnsweredDate
FROM stg.ClinicSurveyAnswer AS s;
GO
CREATE OR ALTER VIEW stg.vw_ClinicStaffing AS
SELECT TRY_CAST(NULLIF(TRIM(s.RecordSeq), '') AS int) AS RecordSeq,
       NULLIF(TRIM(s.StaffingCode), '') AS StaffingCode,
       NULLIF(TRIM(s.FacilityCode), '') AS FacilityCode,
       NULLIF(TRIM(s.StaffRole), '') AS StaffRole,
       TRY_CAST(NULLIF(TRIM(s.MonthStart), '') AS date) AS MonthStart,
       TRY_CAST(NULLIF(TRIM(s.BudgetedFTE), '') AS decimal(6,2)) AS BudgetedFTE,
       TRY_CAST(NULLIF(TRIM(s.FilledFTE), '') AS decimal(6,2)) AS FilledFTE,
       TRY_CAST(NULLIF(TRIM(s.OvertimeHours), '') AS decimal(8,1)) AS OvertimeHours,
       TRY_CAST(NULLIF(TRIM(s.TrainingDue), '') AS int) AS TrainingDue,
       TRY_CAST(NULLIF(TRIM(REPLACE(s.TrainingDone, CHAR(13), '')), '') AS int) AS TrainingDone
FROM stg.ClinicStaffing AS s;
GO
CREATE OR ALTER VIEW stg.vw_ClinicSupply AS
SELECT TRY_CAST(NULLIF(TRIM(s.RecordSeq), '') AS int) AS RecordSeq,
       NULLIF(TRIM(s.SupplyCode), '') AS SupplyCode,
       NULLIF(TRIM(s.FacilityCode), '') AS FacilityCode,
       NULLIF(TRIM(s.ItemName), '') AS ItemName,
       TRY_CAST(NULLIF(TRIM(s.MonthStart), '') AS date) AS MonthStart,
       TRY_CAST(NULLIF(TRIM(s.UnitsUsed), '') AS int) AS UnitsUsed,
       TRY_CAST(NULLIF(TRIM(s.UnitsOnHand), '') AS int) AS UnitsOnHand,
       TRY_CAST(NULLIF(TRIM(REPLACE(s.DaysOutOfStock, CHAR(13), '')), '') AS int) AS DaysOutOfStock
FROM stg.ClinicSupply AS s;
GO
CREATE OR ALTER VIEW stg.vw_ClinicInterfaceDay AS
SELECT TRY_CAST(NULLIF(TRIM(s.RecordSeq), '') AS int) AS RecordSeq,
       NULLIF(TRIM(s.InterfaceDayCode), '') AS InterfaceDayCode,
       NULLIF(TRIM(s.InterfaceName), '') AS InterfaceName,
       TRY_CAST(NULLIF(TRIM(s.MessageDate), '') AS date) AS MessageDate,
       TRY_CAST(NULLIF(TRIM(s.MessagesExpected), '') AS int) AS MessagesExpected,
       TRY_CAST(NULLIF(TRIM(s.MessagesReceived), '') AS int) AS MessagesReceived,
       TRY_CAST(NULLIF(TRIM(s.MessagesAccepted), '') AS int) AS MessagesAccepted,
       TRY_CAST(NULLIF(TRIM(REPLACE(s.AverageDelayMinutes, CHAR(13), '')), '') AS decimal(9,1)) AS AverageDelayMinutes
FROM stg.ClinicInterfaceDay AS s;
GO
CREATE OR ALTER VIEW stg.vw_ClinicFunding AS
SELECT TRY_CAST(NULLIF(TRIM(s.RecordSeq), '') AS int) AS RecordSeq,
       NULLIF(TRIM(s.FundingCode), '') AS FundingCode,
       NULLIF(TRIM(s.FundName), '') AS FundName,
       TRY_CAST(NULLIF(TRIM(s.MonthStart), '') AS date) AS MonthStart,
       TRY_CAST(NULLIF(TRIM(s.BudgetAmount), '') AS decimal(12,2)) AS BudgetAmount,
       TRY_CAST(NULLIF(TRIM(REPLACE(s.SpentAmount, CHAR(13), '')), '') AS decimal(12,2)) AS SpentAmount
FROM stg.ClinicFunding AS s;
GO
/* Patient: check the extract, quarantine bad rows, then update and insert */
CREATE OR ALTER PROCEDURE etl.usp_LoadClinicPatient
    @BatchId int
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    DECLARE @AuditKey bigint, @Inserted int = 0, @Updated int = 0;
    EXEC audit.usp_StepStart @BatchId = @BatchId, @StepName = 'usp_LoadClinicPatient', @AuditKey = @AuditKey OUTPUT;
    BEGIN TRY
        BEGIN TRANSACTION;

        DELETE FROM audit.AuditDataQuality WHERE BatchId = @BatchId;
        DELETE FROM audit.DataQualityException WHERE BatchId = @BatchId;

        INSERT INTO audit.DataQualityException (BatchId, EntityName, RuleCode, RecordSeq, BusinessKey, IsRejected)
        SELECT @BatchId, 'ClinicPatient', 'CLN-01', r.RecordSeq, r.PatientCode, 1
        FROM (SELECT s.RecordSeq, s.PatientCode, ROW_NUMBER() OVER (PARTITION BY s.PatientCode ORDER BY s.RecordSeq) AS CopyNumber
              FROM stg.vw_ClinicPatient AS s) AS r
        WHERE r.CopyNumber > 1;

        INSERT INTO audit.DataQualityException (BatchId, EntityName, RuleCode, RecordSeq, BusinessKey, IsRejected)
        SELECT @BatchId, 'ClinicPatient', 'CLN-09', s.RecordSeq, s.PatientCode, 0
        FROM stg.vw_ClinicPatient AS s
        WHERE (s.BirthDate IS NULL OR s.BirthDate > CAST(SYSUTCDATETIME() AS date))
          AND NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x WHERE x.BatchId = @BatchId AND x.EntityName = 'ClinicPatient' AND x.RecordSeq = s.RecordSeq);

        INSERT INTO audit.DataQualityException (BatchId, EntityName, RuleCode, RecordSeq, BusinessKey, IsRejected)
        SELECT @BatchId, 'ClinicPatient', 'CLN-10', s.RecordSeq, s.PatientCode, 0
        FROM stg.vw_ClinicPatient AS s
        WHERE NOT EXISTS (SELECT 1 FROM dw.DimGeography AS d WHERE d.AreaCode = s.AreaCode)
          AND NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x WHERE x.BatchId = @BatchId AND x.EntityName = 'ClinicPatient' AND x.RecordSeq = s.RecordSeq);

        UPDATE t
        SET t.BirthDate = s.BirthDate,
            t.Sex = s.Sex,
            t.GenderIdentity = s.GenderIdentity,
            t.RaceEthnicity = s.RaceEthnicity,
            t.PreferredLanguage = s.PreferredLanguage,
            t.InsuranceType = s.InsuranceType,
            t.AreaKey = s.AreaKey,
            t.BatchId = @BatchId
        FROM clinic.Patient AS t
        INNER JOIN (
            SELECT v.PatientCode, CASE WHEN v.BirthDate <= CAST(SYSUTCDATETIME() AS date) THEN v.BirthDate END AS BirthDate,
                   COALESCE(v.Sex, 'Unknown') AS Sex,
                   COALESCE(v.GenderIdentity, 'Unknown') AS GenderIdentity,
                   COALESCE(v.RaceEthnicity, 'Unknown') AS RaceEthnicity,
                   COALESCE(v.PreferredLanguage, 'Unknown') AS PreferredLanguage,
                   COALESCE(v.InsuranceType, 'Unknown') AS InsuranceType,
                   COALESCE(a.AreaKey, -1) AS AreaKey
            FROM stg.vw_ClinicPatient AS v
            LEFT JOIN dw.DimGeography AS a ON a.AreaCode = v.AreaCode
            WHERE NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x
                              WHERE x.BatchId = @BatchId AND x.EntityName = 'ClinicPatient' AND x.RecordSeq = v.RecordSeq AND x.IsRejected = 1)
        ) AS s ON s.PatientCode = t.PatientCode
        WHERE t.BatchId <= @BatchId
          AND EXISTS (SELECT s.BirthDate, s.Sex, s.GenderIdentity, s.RaceEthnicity, s.PreferredLanguage, s.InsuranceType, s.AreaKey EXCEPT SELECT t.BirthDate, t.Sex, t.GenderIdentity, t.RaceEthnicity, t.PreferredLanguage, t.InsuranceType, t.AreaKey);
        SET @Updated = @@ROWCOUNT;

        INSERT INTO clinic.Patient (PatientCode, BirthDate, Sex, GenderIdentity, RaceEthnicity, PreferredLanguage, InsuranceType, AreaKey, BatchId)
        SELECT s.PatientCode, s.BirthDate, s.Sex, s.GenderIdentity, s.RaceEthnicity, s.PreferredLanguage, s.InsuranceType, s.AreaKey, @BatchId
        FROM (
            SELECT v.PatientCode, CASE WHEN v.BirthDate <= CAST(SYSUTCDATETIME() AS date) THEN v.BirthDate END AS BirthDate,
                   COALESCE(v.Sex, 'Unknown') AS Sex,
                   COALESCE(v.GenderIdentity, 'Unknown') AS GenderIdentity,
                   COALESCE(v.RaceEthnicity, 'Unknown') AS RaceEthnicity,
                   COALESCE(v.PreferredLanguage, 'Unknown') AS PreferredLanguage,
                   COALESCE(v.InsuranceType, 'Unknown') AS InsuranceType,
                   COALESCE(a.AreaKey, -1) AS AreaKey
            FROM stg.vw_ClinicPatient AS v
            LEFT JOIN dw.DimGeography AS a ON a.AreaCode = v.AreaCode
            WHERE NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x
                              WHERE x.BatchId = @BatchId AND x.EntityName = 'ClinicPatient' AND x.RecordSeq = v.RecordSeq AND x.IsRejected = 1)
        ) AS s
        WHERE NOT EXISTS (SELECT 1 FROM clinic.Patient AS t WHERE t.PatientCode = s.PatientCode);
        SET @Inserted = @@ROWCOUNT;

        COMMIT TRANSACTION;
        EXEC audit.usp_StepEnd @AuditKey = @AuditKey, @StepStatus = 'Succeeded', @RowsInserted = @Inserted, @RowsUpdated = @Updated;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        DECLARE @ErrorText nvarchar(4000) = CONCAT(N'Line ', ERROR_LINE(), N': ', ERROR_MESSAGE());
        EXEC audit.usp_StepEnd @AuditKey = @AuditKey, @StepStatus = 'Failed', @ErrorMessage = @ErrorText;
        THROW;
    END CATCH;
END;
GO
/* Appointment: check the extract, quarantine bad rows, then update and insert */
CREATE OR ALTER PROCEDURE etl.usp_LoadClinicAppointment
    @BatchId int
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    DECLARE @AuditKey bigint, @Inserted int = 0, @Updated int = 0;
    EXEC audit.usp_StepStart @BatchId = @BatchId, @StepName = 'usp_LoadClinicAppointment', @AuditKey = @AuditKey OUTPUT;
    BEGIN TRY
        BEGIN TRANSACTION;

        INSERT INTO audit.DataQualityException (BatchId, EntityName, RuleCode, RecordSeq, BusinessKey, IsRejected)
        SELECT @BatchId, 'ClinicAppointment', 'CLN-01', r.RecordSeq, r.AppointmentCode, 1
        FROM (SELECT s.RecordSeq, s.AppointmentCode, ROW_NUMBER() OVER (PARTITION BY s.AppointmentCode ORDER BY s.RecordSeq) AS CopyNumber
              FROM stg.vw_ClinicAppointment AS s) AS r
        WHERE r.CopyNumber > 1;

        INSERT INTO audit.DataQualityException (BatchId, EntityName, RuleCode, RecordSeq, BusinessKey, IsRejected)
        SELECT @BatchId, 'ClinicAppointment', 'CLN-02', s.RecordSeq, s.AppointmentCode, 1
        FROM stg.vw_ClinicAppointment AS s
        WHERE NOT EXISTS (SELECT 1 FROM clinic.Patient AS d WHERE d.PatientCode = s.PatientCode)
          AND NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x WHERE x.BatchId = @BatchId AND x.EntityName = 'ClinicAppointment' AND x.RecordSeq = s.RecordSeq);

        INSERT INTO audit.DataQualityException (BatchId, EntityName, RuleCode, RecordSeq, BusinessKey, IsRejected)
        SELECT @BatchId, 'ClinicAppointment', 'CLN-03', s.RecordSeq, s.AppointmentCode, 1
        FROM stg.vw_ClinicAppointment AS s
        WHERE NOT EXISTS (SELECT 1 FROM dw.DimFacility AS d WHERE d.FacilityCode = s.FacilityCode)
          AND NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x WHERE x.BatchId = @BatchId AND x.EntityName = 'ClinicAppointment' AND x.RecordSeq = s.RecordSeq);

        INSERT INTO audit.DataQualityException (BatchId, EntityName, RuleCode, RecordSeq, BusinessKey, IsRejected)
        SELECT @BatchId, 'ClinicAppointment', 'CLN-03', s.RecordSeq, s.AppointmentCode, 1
        FROM stg.vw_ClinicAppointment AS s
        WHERE NOT EXISTS (SELECT 1 FROM clinic.Service AS d WHERE d.ServiceCode = s.ServiceCode)
          AND NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x WHERE x.BatchId = @BatchId AND x.EntityName = 'ClinicAppointment' AND x.RecordSeq = s.RecordSeq);

        INSERT INTO audit.DataQualityException (BatchId, EntityName, RuleCode, RecordSeq, BusinessKey, IsRejected)
        SELECT @BatchId, 'ClinicAppointment', 'CLN-04', s.RecordSeq, s.AppointmentCode, 1
        FROM stg.vw_ClinicAppointment AS s
        WHERE (s.RequestedDate IS NULL OR s.RequestedDate > CAST(SYSUTCDATETIME() AS date))
          AND NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x WHERE x.BatchId = @BatchId AND x.EntityName = 'ClinicAppointment' AND x.RecordSeq = s.RecordSeq);

        INSERT INTO audit.DataQualityException (BatchId, EntityName, RuleCode, RecordSeq, BusinessKey, IsRejected)
        SELECT @BatchId, 'ClinicAppointment', 'CLN-05', s.RecordSeq, s.AppointmentCode, 0
        FROM stg.vw_ClinicAppointment AS s
        WHERE (s.RegisteredAt < s.ArrivedAt OR s.RoomedAt < s.RegisteredAt OR s.SeenAt < s.RoomedAt OR s.CheckedOutAt < s.SeenAt)
          AND NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x WHERE x.BatchId = @BatchId AND x.EntityName = 'ClinicAppointment' AND x.RecordSeq = s.RecordSeq);

        UPDATE t
        SET t.PatientKey = s.PatientKey,
            t.FacilityKey = s.FacilityKey,
            t.ServiceKey = s.ServiceKey,
            t.BookingChannel = s.BookingChannel,
            t.RequestedDate = s.RequestedDate,
            t.ScheduledAt = s.ScheduledAt,
            t.AppointmentStatus = s.AppointmentStatus,
            t.ArrivedAt = s.ArrivedAt,
            t.RegisteredAt = s.RegisteredAt,
            t.RoomedAt = s.RoomedAt,
            t.SeenAt = s.SeenAt,
            t.CheckedOutAt = s.CheckedOutAt,
            t.BatchId = @BatchId
        FROM clinic.Appointment AS t
        INNER JOIN (
            SELECT v.AppointmentCode, p.PatientKey,
                   f.FacilityKey,
                   sv.ServiceKey,
                   COALESCE(v.BookingChannel, 'Unknown') AS BookingChannel,
                   v.RequestedDate,
                   v.ScheduledAt,
                   COALESCE(v.AppointmentStatus, 'Unknown') AS AppointmentStatus,
                   CASE WHEN w.RecordSeq IS NULL THEN v.ArrivedAt END AS ArrivedAt,
                   CASE WHEN w.RecordSeq IS NULL THEN v.RegisteredAt END AS RegisteredAt,
                   CASE WHEN w.RecordSeq IS NULL THEN v.RoomedAt END AS RoomedAt,
                   CASE WHEN w.RecordSeq IS NULL THEN v.SeenAt END AS SeenAt,
                   CASE WHEN w.RecordSeq IS NULL THEN v.CheckedOutAt END AS CheckedOutAt
            FROM stg.vw_ClinicAppointment AS v
            INNER JOIN clinic.Patient AS p ON p.PatientCode = v.PatientCode
            INNER JOIN dw.DimFacility AS f ON f.FacilityCode = v.FacilityCode
            INNER JOIN clinic.Service AS sv ON sv.ServiceCode = v.ServiceCode
            LEFT JOIN audit.DataQualityException AS w ON w.BatchId = @BatchId AND w.EntityName = 'ClinicAppointment' AND w.RuleCode = 'CLN-05' AND w.RecordSeq = v.RecordSeq
            WHERE NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x
                              WHERE x.BatchId = @BatchId AND x.EntityName = 'ClinicAppointment' AND x.RecordSeq = v.RecordSeq AND x.IsRejected = 1)
        ) AS s ON s.AppointmentCode = t.AppointmentCode
        WHERE t.BatchId <= @BatchId
          AND EXISTS (SELECT s.PatientKey, s.FacilityKey, s.ServiceKey, s.BookingChannel, s.RequestedDate, s.ScheduledAt, s.AppointmentStatus, s.ArrivedAt, s.RegisteredAt, s.RoomedAt, s.SeenAt, s.CheckedOutAt EXCEPT SELECT t.PatientKey, t.FacilityKey, t.ServiceKey, t.BookingChannel, t.RequestedDate, t.ScheduledAt, t.AppointmentStatus, t.ArrivedAt, t.RegisteredAt, t.RoomedAt, t.SeenAt, t.CheckedOutAt);
        SET @Updated = @@ROWCOUNT;

        INSERT INTO clinic.Appointment (AppointmentCode, PatientKey, FacilityKey, ServiceKey, BookingChannel, RequestedDate, ScheduledAt, AppointmentStatus, ArrivedAt, RegisteredAt, RoomedAt, SeenAt, CheckedOutAt, BatchId)
        SELECT s.AppointmentCode, s.PatientKey, s.FacilityKey, s.ServiceKey, s.BookingChannel, s.RequestedDate, s.ScheduledAt, s.AppointmentStatus, s.ArrivedAt, s.RegisteredAt, s.RoomedAt, s.SeenAt, s.CheckedOutAt, @BatchId
        FROM (
            SELECT v.AppointmentCode, p.PatientKey,
                   f.FacilityKey,
                   sv.ServiceKey,
                   COALESCE(v.BookingChannel, 'Unknown') AS BookingChannel,
                   v.RequestedDate,
                   v.ScheduledAt,
                   COALESCE(v.AppointmentStatus, 'Unknown') AS AppointmentStatus,
                   CASE WHEN w.RecordSeq IS NULL THEN v.ArrivedAt END AS ArrivedAt,
                   CASE WHEN w.RecordSeq IS NULL THEN v.RegisteredAt END AS RegisteredAt,
                   CASE WHEN w.RecordSeq IS NULL THEN v.RoomedAt END AS RoomedAt,
                   CASE WHEN w.RecordSeq IS NULL THEN v.SeenAt END AS SeenAt,
                   CASE WHEN w.RecordSeq IS NULL THEN v.CheckedOutAt END AS CheckedOutAt
            FROM stg.vw_ClinicAppointment AS v
            INNER JOIN clinic.Patient AS p ON p.PatientCode = v.PatientCode
            INNER JOIN dw.DimFacility AS f ON f.FacilityCode = v.FacilityCode
            INNER JOIN clinic.Service AS sv ON sv.ServiceCode = v.ServiceCode
            LEFT JOIN audit.DataQualityException AS w ON w.BatchId = @BatchId AND w.EntityName = 'ClinicAppointment' AND w.RuleCode = 'CLN-05' AND w.RecordSeq = v.RecordSeq
            WHERE NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x
                              WHERE x.BatchId = @BatchId AND x.EntityName = 'ClinicAppointment' AND x.RecordSeq = v.RecordSeq AND x.IsRejected = 1)
        ) AS s
        WHERE NOT EXISTS (SELECT 1 FROM clinic.Appointment AS t WHERE t.AppointmentCode = s.AppointmentCode);
        SET @Inserted = @@ROWCOUNT;

        COMMIT TRANSACTION;
        EXEC audit.usp_StepEnd @AuditKey = @AuditKey, @StepStatus = 'Succeeded', @RowsInserted = @Inserted, @RowsUpdated = @Updated;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        DECLARE @ErrorText nvarchar(4000) = CONCAT(N'Line ', ERROR_LINE(), N': ', ERROR_MESSAGE());
        EXEC audit.usp_StepEnd @AuditKey = @AuditKey, @StepStatus = 'Failed', @ErrorMessage = @ErrorText;
        THROW;
    END CATCH;
END;
GO
/* InfectionTest: check the extract, quarantine bad rows, then update and insert */
CREATE OR ALTER PROCEDURE etl.usp_LoadClinicInfectionTest
    @BatchId int
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    DECLARE @AuditKey bigint, @Inserted int = 0, @Updated int = 0;
    EXEC audit.usp_StepStart @BatchId = @BatchId, @StepName = 'usp_LoadClinicInfectionTest', @AuditKey = @AuditKey OUTPUT;
    BEGIN TRY
        BEGIN TRANSACTION;

        INSERT INTO audit.DataQualityException (BatchId, EntityName, RuleCode, RecordSeq, BusinessKey, IsRejected)
        SELECT @BatchId, 'ClinicInfectionTest', 'CLN-01', r.RecordSeq, r.TestCode, 1
        FROM (SELECT s.RecordSeq, s.TestCode, ROW_NUMBER() OVER (PARTITION BY s.TestCode ORDER BY s.RecordSeq) AS CopyNumber
              FROM stg.vw_ClinicInfectionTest AS s) AS r
        WHERE r.CopyNumber > 1;

        INSERT INTO audit.DataQualityException (BatchId, EntityName, RuleCode, RecordSeq, BusinessKey, IsRejected)
        SELECT @BatchId, 'ClinicInfectionTest', 'CLN-02', s.RecordSeq, s.TestCode, 1
        FROM stg.vw_ClinicInfectionTest AS s
        WHERE NOT EXISTS (SELECT 1 FROM clinic.Patient AS d WHERE d.PatientCode = s.PatientCode)
          AND NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x WHERE x.BatchId = @BatchId AND x.EntityName = 'ClinicInfectionTest' AND x.RecordSeq = s.RecordSeq);

        INSERT INTO audit.DataQualityException (BatchId, EntityName, RuleCode, RecordSeq, BusinessKey, IsRejected)
        SELECT @BatchId, 'ClinicInfectionTest', 'CLN-03', s.RecordSeq, s.TestCode, 1
        FROM stg.vw_ClinicInfectionTest AS s
        WHERE NOT EXISTS (SELECT 1 FROM dw.DimFacility AS d WHERE d.FacilityCode = s.FacilityCode)
          AND NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x WHERE x.BatchId = @BatchId AND x.EntityName = 'ClinicInfectionTest' AND x.RecordSeq = s.RecordSeq);

        INSERT INTO audit.DataQualityException (BatchId, EntityName, RuleCode, RecordSeq, BusinessKey, IsRejected)
        SELECT @BatchId, 'ClinicInfectionTest', 'CLN-04', s.RecordSeq, s.TestCode, 1
        FROM stg.vw_ClinicInfectionTest AS s
        WHERE (s.CollectedDate IS NULL OR s.CollectedDate > CAST(SYSUTCDATETIME() AS date))
          AND NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x WHERE x.BatchId = @BatchId AND x.EntityName = 'ClinicInfectionTest' AND x.RecordSeq = s.RecordSeq);

        INSERT INTO audit.DataQualityException (BatchId, EntityName, RuleCode, RecordSeq, BusinessKey, IsRejected)
        SELECT @BatchId, 'ClinicInfectionTest', 'CLN-07', s.RecordSeq, s.TestCode, 0
        FROM stg.vw_ClinicInfectionTest AS s
        WHERE s.ResultDate < s.CollectedDate
          AND NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x WHERE x.BatchId = @BatchId AND x.EntityName = 'ClinicInfectionTest' AND x.RecordSeq = s.RecordSeq);

        UPDATE t
        SET t.PatientKey = s.PatientKey,
            t.FacilityKey = s.FacilityKey,
            t.InfectionCode = s.InfectionCode,
            t.SpecimenSite = s.SpecimenSite,
            t.CollectedDate = s.CollectedDate,
            t.ResultDate = s.ResultDate,
            t.TestResult = s.TestResult,
            t.NotifiedDate = s.NotifiedDate,
            t.TreatedDate = s.TreatedDate,
            t.BatchId = @BatchId
        FROM clinic.InfectionTest AS t
        INNER JOIN (
            SELECT v.TestCode, p.PatientKey,
                   f.FacilityKey,
                   COALESCE(v.InfectionCode, 'Unknown') AS InfectionCode,
                   COALESCE(v.SpecimenSite, 'Unknown') AS SpecimenSite,
                   v.CollectedDate,
                   CASE WHEN v.ResultDate >= v.CollectedDate THEN v.ResultDate END AS ResultDate,
                   COALESCE(v.TestResult, 'Unknown') AS TestResult,
                   v.NotifiedDate,
                   v.TreatedDate
            FROM stg.vw_ClinicInfectionTest AS v
            INNER JOIN clinic.Patient AS p ON p.PatientCode = v.PatientCode
            INNER JOIN dw.DimFacility AS f ON f.FacilityCode = v.FacilityCode
            WHERE NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x
                              WHERE x.BatchId = @BatchId AND x.EntityName = 'ClinicInfectionTest' AND x.RecordSeq = v.RecordSeq AND x.IsRejected = 1)
        ) AS s ON s.TestCode = t.TestCode
        WHERE t.BatchId <= @BatchId
          AND EXISTS (SELECT s.PatientKey, s.FacilityKey, s.InfectionCode, s.SpecimenSite, s.CollectedDate, s.ResultDate, s.TestResult, s.NotifiedDate, s.TreatedDate EXCEPT SELECT t.PatientKey, t.FacilityKey, t.InfectionCode, t.SpecimenSite, t.CollectedDate, t.ResultDate, t.TestResult, t.NotifiedDate, t.TreatedDate);
        SET @Updated = @@ROWCOUNT;

        INSERT INTO clinic.InfectionTest (TestCode, PatientKey, FacilityKey, InfectionCode, SpecimenSite, CollectedDate, ResultDate, TestResult, NotifiedDate, TreatedDate, BatchId)
        SELECT s.TestCode, s.PatientKey, s.FacilityKey, s.InfectionCode, s.SpecimenSite, s.CollectedDate, s.ResultDate, s.TestResult, s.NotifiedDate, s.TreatedDate, @BatchId
        FROM (
            SELECT v.TestCode, p.PatientKey,
                   f.FacilityKey,
                   COALESCE(v.InfectionCode, 'Unknown') AS InfectionCode,
                   COALESCE(v.SpecimenSite, 'Unknown') AS SpecimenSite,
                   v.CollectedDate,
                   CASE WHEN v.ResultDate >= v.CollectedDate THEN v.ResultDate END AS ResultDate,
                   COALESCE(v.TestResult, 'Unknown') AS TestResult,
                   v.NotifiedDate,
                   v.TreatedDate
            FROM stg.vw_ClinicInfectionTest AS v
            INNER JOIN clinic.Patient AS p ON p.PatientCode = v.PatientCode
            INNER JOIN dw.DimFacility AS f ON f.FacilityCode = v.FacilityCode
            WHERE NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x
                              WHERE x.BatchId = @BatchId AND x.EntityName = 'ClinicInfectionTest' AND x.RecordSeq = v.RecordSeq AND x.IsRejected = 1)
        ) AS s
        WHERE NOT EXISTS (SELECT 1 FROM clinic.InfectionTest AS t WHERE t.TestCode = s.TestCode);
        SET @Inserted = @@ROWCOUNT;

        COMMIT TRANSACTION;
        EXEC audit.usp_StepEnd @AuditKey = @AuditKey, @StepStatus = 'Succeeded', @RowsInserted = @Inserted, @RowsUpdated = @Updated;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        DECLARE @ErrorText nvarchar(4000) = CONCAT(N'Line ', ERROR_LINE(), N': ', ERROR_MESSAGE());
        EXEC audit.usp_StepEnd @AuditKey = @AuditKey, @StepStatus = 'Failed', @ErrorMessage = @ErrorText;
        THROW;
    END CATCH;
END;
GO
/* Prevention: check the extract, quarantine bad rows, then update and insert */
CREATE OR ALTER PROCEDURE etl.usp_LoadClinicPrevention
    @BatchId int
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    DECLARE @AuditKey bigint, @Inserted int = 0, @Updated int = 0;
    EXEC audit.usp_StepStart @BatchId = @BatchId, @StepName = 'usp_LoadClinicPrevention', @AuditKey = @AuditKey OUTPUT;
    BEGIN TRY
        BEGIN TRANSACTION;

        INSERT INTO audit.DataQualityException (BatchId, EntityName, RuleCode, RecordSeq, BusinessKey, IsRejected)
        SELECT @BatchId, 'ClinicPrevention', 'CLN-01', r.RecordSeq, r.EpisodeCode, 1
        FROM (SELECT s.RecordSeq, s.EpisodeCode, ROW_NUMBER() OVER (PARTITION BY s.EpisodeCode ORDER BY s.RecordSeq) AS CopyNumber
              FROM stg.vw_ClinicPrevention AS s) AS r
        WHERE r.CopyNumber > 1;

        INSERT INTO audit.DataQualityException (BatchId, EntityName, RuleCode, RecordSeq, BusinessKey, IsRejected)
        SELECT @BatchId, 'ClinicPrevention', 'CLN-02', s.RecordSeq, s.EpisodeCode, 1
        FROM stg.vw_ClinicPrevention AS s
        WHERE NOT EXISTS (SELECT 1 FROM clinic.Patient AS d WHERE d.PatientCode = s.PatientCode)
          AND NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x WHERE x.BatchId = @BatchId AND x.EntityName = 'ClinicPrevention' AND x.RecordSeq = s.RecordSeq);

        INSERT INTO audit.DataQualityException (BatchId, EntityName, RuleCode, RecordSeq, BusinessKey, IsRejected)
        SELECT @BatchId, 'ClinicPrevention', 'CLN-03', s.RecordSeq, s.EpisodeCode, 1
        FROM stg.vw_ClinicPrevention AS s
        WHERE NOT EXISTS (SELECT 1 FROM dw.DimFacility AS d WHERE d.FacilityCode = s.FacilityCode)
          AND NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x WHERE x.BatchId = @BatchId AND x.EntityName = 'ClinicPrevention' AND x.RecordSeq = s.RecordSeq);

        INSERT INTO audit.DataQualityException (BatchId, EntityName, RuleCode, RecordSeq, BusinessKey, IsRejected)
        SELECT @BatchId, 'ClinicPrevention', 'CLN-04', s.RecordSeq, s.EpisodeCode, 1
        FROM stg.vw_ClinicPrevention AS s
        WHERE (s.AssessedDate IS NULL OR s.AssessedDate > CAST(SYSUTCDATETIME() AS date))
          AND NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x WHERE x.BatchId = @BatchId AND x.EntityName = 'ClinicPrevention' AND x.RecordSeq = s.RecordSeq);


        UPDATE t
        SET t.PatientKey = s.PatientKey,
            t.FacilityKey = s.FacilityKey,
            t.PreventionType = s.PreventionType,
            t.AssessedDate = s.AssessedDate,
            t.OfferedDate = s.OfferedDate,
            t.StartedDate = s.StartedDate,
            t.CoveredThrough = s.CoveredThrough,
            t.HoursSinceExposure = s.HoursSinceExposure,
            t.BatchId = @BatchId
        FROM clinic.Prevention AS t
        INNER JOIN (
            SELECT v.EpisodeCode, p.PatientKey,
                   f.FacilityKey,
                   COALESCE(v.PreventionType, 'Unknown') AS PreventionType,
                   v.AssessedDate,
                   v.OfferedDate,
                   v.StartedDate,
                   v.CoveredThrough,
                   v.HoursSinceExposure
            FROM stg.vw_ClinicPrevention AS v
            INNER JOIN clinic.Patient AS p ON p.PatientCode = v.PatientCode
            INNER JOIN dw.DimFacility AS f ON f.FacilityCode = v.FacilityCode
            WHERE NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x
                              WHERE x.BatchId = @BatchId AND x.EntityName = 'ClinicPrevention' AND x.RecordSeq = v.RecordSeq AND x.IsRejected = 1)
        ) AS s ON s.EpisodeCode = t.EpisodeCode
        WHERE t.BatchId <= @BatchId
          AND EXISTS (SELECT s.PatientKey, s.FacilityKey, s.PreventionType, s.AssessedDate, s.OfferedDate, s.StartedDate, s.CoveredThrough, s.HoursSinceExposure EXCEPT SELECT t.PatientKey, t.FacilityKey, t.PreventionType, t.AssessedDate, t.OfferedDate, t.StartedDate, t.CoveredThrough, t.HoursSinceExposure);
        SET @Updated = @@ROWCOUNT;

        INSERT INTO clinic.Prevention (EpisodeCode, PatientKey, FacilityKey, PreventionType, AssessedDate, OfferedDate, StartedDate, CoveredThrough, HoursSinceExposure, BatchId)
        SELECT s.EpisodeCode, s.PatientKey, s.FacilityKey, s.PreventionType, s.AssessedDate, s.OfferedDate, s.StartedDate, s.CoveredThrough, s.HoursSinceExposure, @BatchId
        FROM (
            SELECT v.EpisodeCode, p.PatientKey,
                   f.FacilityKey,
                   COALESCE(v.PreventionType, 'Unknown') AS PreventionType,
                   v.AssessedDate,
                   v.OfferedDate,
                   v.StartedDate,
                   v.CoveredThrough,
                   v.HoursSinceExposure
            FROM stg.vw_ClinicPrevention AS v
            INNER JOIN clinic.Patient AS p ON p.PatientCode = v.PatientCode
            INNER JOIN dw.DimFacility AS f ON f.FacilityCode = v.FacilityCode
            WHERE NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x
                              WHERE x.BatchId = @BatchId AND x.EntityName = 'ClinicPrevention' AND x.RecordSeq = v.RecordSeq AND x.IsRejected = 1)
        ) AS s
        WHERE NOT EXISTS (SELECT 1 FROM clinic.Prevention AS t WHERE t.EpisodeCode = s.EpisodeCode);
        SET @Inserted = @@ROWCOUNT;

        COMMIT TRANSACTION;
        EXEC audit.usp_StepEnd @AuditKey = @AuditKey, @StepStatus = 'Succeeded', @RowsInserted = @Inserted, @RowsUpdated = @Updated;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        DECLARE @ErrorText nvarchar(4000) = CONCAT(N'Line ', ERROR_LINE(), N': ', ERROR_MESSAGE());
        EXEC audit.usp_StepEnd @AuditKey = @AuditKey, @StepStatus = 'Failed', @ErrorMessage = @ErrorText;
        THROW;
    END CATCH;
END;
GO
/* HivCare: check the extract, quarantine bad rows, then update and insert */
CREATE OR ALTER PROCEDURE etl.usp_LoadClinicHivCare
    @BatchId int
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    DECLARE @AuditKey bigint, @Inserted int = 0, @Updated int = 0;
    EXEC audit.usp_StepStart @BatchId = @BatchId, @StepName = 'usp_LoadClinicHivCare', @AuditKey = @AuditKey OUTPUT;
    BEGIN TRY
        BEGIN TRANSACTION;

        INSERT INTO audit.DataQualityException (BatchId, EntityName, RuleCode, RecordSeq, BusinessKey, IsRejected)
        SELECT @BatchId, 'ClinicHivCare', 'CLN-01', r.RecordSeq, r.CaseCode, 1
        FROM (SELECT s.RecordSeq, s.CaseCode, ROW_NUMBER() OVER (PARTITION BY s.CaseCode ORDER BY s.RecordSeq) AS CopyNumber
              FROM stg.vw_ClinicHivCare AS s) AS r
        WHERE r.CopyNumber > 1;

        INSERT INTO audit.DataQualityException (BatchId, EntityName, RuleCode, RecordSeq, BusinessKey, IsRejected)
        SELECT @BatchId, 'ClinicHivCare', 'CLN-02', s.RecordSeq, s.CaseCode, 1
        FROM stg.vw_ClinicHivCare AS s
        WHERE NOT EXISTS (SELECT 1 FROM clinic.Patient AS d WHERE d.PatientCode = s.PatientCode)
          AND NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x WHERE x.BatchId = @BatchId AND x.EntityName = 'ClinicHivCare' AND x.RecordSeq = s.RecordSeq);

        INSERT INTO audit.DataQualityException (BatchId, EntityName, RuleCode, RecordSeq, BusinessKey, IsRejected)
        SELECT @BatchId, 'ClinicHivCare', 'CLN-03', s.RecordSeq, s.CaseCode, 1
        FROM stg.vw_ClinicHivCare AS s
        WHERE NOT EXISTS (SELECT 1 FROM dw.DimFacility AS d WHERE d.FacilityCode = s.FacilityCode)
          AND NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x WHERE x.BatchId = @BatchId AND x.EntityName = 'ClinicHivCare' AND x.RecordSeq = s.RecordSeq);

        INSERT INTO audit.DataQualityException (BatchId, EntityName, RuleCode, RecordSeq, BusinessKey, IsRejected)
        SELECT @BatchId, 'ClinicHivCare', 'CLN-04', s.RecordSeq, s.CaseCode, 1
        FROM stg.vw_ClinicHivCare AS s
        WHERE (s.DiagnosisDate IS NULL OR s.DiagnosisDate > CAST(SYSUTCDATETIME() AS date))
          AND NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x WHERE x.BatchId = @BatchId AND x.EntityName = 'ClinicHivCare' AND x.RecordSeq = s.RecordSeq);


        UPDATE t
        SET t.PatientKey = s.PatientKey,
            t.FacilityKey = s.FacilityKey,
            t.DiagnosisDate = s.DiagnosisDate,
            t.LinkedDate = s.LinkedDate,
            t.TreatmentStartDate = s.TreatmentStartDate,
            t.FirstSuppressedDate = s.FirstSuppressedDate,
            t.BatchId = @BatchId
        FROM clinic.HivCare AS t
        INNER JOIN (
            SELECT v.CaseCode, p.PatientKey,
                   f.FacilityKey,
                   v.DiagnosisDate,
                   v.LinkedDate,
                   v.TreatmentStartDate,
                   v.FirstSuppressedDate
            FROM stg.vw_ClinicHivCare AS v
            INNER JOIN clinic.Patient AS p ON p.PatientCode = v.PatientCode
            INNER JOIN dw.DimFacility AS f ON f.FacilityCode = v.FacilityCode
            WHERE NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x
                              WHERE x.BatchId = @BatchId AND x.EntityName = 'ClinicHivCare' AND x.RecordSeq = v.RecordSeq AND x.IsRejected = 1)
        ) AS s ON s.CaseCode = t.CaseCode
        WHERE t.BatchId <= @BatchId
          AND EXISTS (SELECT s.PatientKey, s.FacilityKey, s.DiagnosisDate, s.LinkedDate, s.TreatmentStartDate, s.FirstSuppressedDate EXCEPT SELECT t.PatientKey, t.FacilityKey, t.DiagnosisDate, t.LinkedDate, t.TreatmentStartDate, t.FirstSuppressedDate);
        SET @Updated = @@ROWCOUNT;

        INSERT INTO clinic.HivCare (CaseCode, PatientKey, FacilityKey, DiagnosisDate, LinkedDate, TreatmentStartDate, FirstSuppressedDate, BatchId)
        SELECT s.CaseCode, s.PatientKey, s.FacilityKey, s.DiagnosisDate, s.LinkedDate, s.TreatmentStartDate, s.FirstSuppressedDate, @BatchId
        FROM (
            SELECT v.CaseCode, p.PatientKey,
                   f.FacilityKey,
                   v.DiagnosisDate,
                   v.LinkedDate,
                   v.TreatmentStartDate,
                   v.FirstSuppressedDate
            FROM stg.vw_ClinicHivCare AS v
            INNER JOIN clinic.Patient AS p ON p.PatientCode = v.PatientCode
            INNER JOIN dw.DimFacility AS f ON f.FacilityCode = v.FacilityCode
            WHERE NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x
                              WHERE x.BatchId = @BatchId AND x.EntityName = 'ClinicHivCare' AND x.RecordSeq = v.RecordSeq AND x.IsRejected = 1)
        ) AS s
        WHERE NOT EXISTS (SELECT 1 FROM clinic.HivCare AS t WHERE t.CaseCode = s.CaseCode);
        SET @Inserted = @@ROWCOUNT;

        COMMIT TRANSACTION;
        EXEC audit.usp_StepEnd @AuditKey = @AuditKey, @StepStatus = 'Succeeded', @RowsInserted = @Inserted, @RowsUpdated = @Updated;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        DECLARE @ErrorText nvarchar(4000) = CONCAT(N'Line ', ERROR_LINE(), N': ', ERROR_MESSAGE());
        EXEC audit.usp_StepEnd @AuditKey = @AuditKey, @StepStatus = 'Failed', @ErrorMessage = @ErrorText;
        THROW;
    END CATCH;
END;
GO
/* PartnerService: check the extract, quarantine bad rows, then update and insert */
CREATE OR ALTER PROCEDURE etl.usp_LoadClinicPartnerService
    @BatchId int
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    DECLARE @AuditKey bigint, @Inserted int = 0, @Updated int = 0;
    EXEC audit.usp_StepStart @BatchId = @BatchId, @StepName = 'usp_LoadClinicPartnerService', @AuditKey = @AuditKey OUTPUT;
    BEGIN TRY
        BEGIN TRANSACTION;

        INSERT INTO audit.DataQualityException (BatchId, EntityName, RuleCode, RecordSeq, BusinessKey, IsRejected)
        SELECT @BatchId, 'ClinicPartnerService', 'CLN-01', r.RecordSeq, r.IndexCode, 1
        FROM (SELECT s.RecordSeq, s.IndexCode, ROW_NUMBER() OVER (PARTITION BY s.IndexCode ORDER BY s.RecordSeq) AS CopyNumber
              FROM stg.vw_ClinicPartnerService AS s) AS r
        WHERE r.CopyNumber > 1;

        INSERT INTO audit.DataQualityException (BatchId, EntityName, RuleCode, RecordSeq, BusinessKey, IsRejected)
        SELECT @BatchId, 'ClinicPartnerService', 'CLN-03', s.RecordSeq, s.IndexCode, 1
        FROM stg.vw_ClinicPartnerService AS s
        WHERE NOT EXISTS (SELECT 1 FROM dw.DimFacility AS d WHERE d.FacilityCode = s.FacilityCode)
          AND NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x WHERE x.BatchId = @BatchId AND x.EntityName = 'ClinicPartnerService' AND x.RecordSeq = s.RecordSeq);

        INSERT INTO audit.DataQualityException (BatchId, EntityName, RuleCode, RecordSeq, BusinessKey, IsRejected)
        SELECT @BatchId, 'ClinicPartnerService', 'CLN-04', s.RecordSeq, s.IndexCode, 1
        FROM stg.vw_ClinicPartnerService AS s
        WHERE (s.AssignedDate IS NULL OR s.AssignedDate > CAST(SYSUTCDATETIME() AS date))
          AND NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x WHERE x.BatchId = @BatchId AND x.EntityName = 'ClinicPartnerService' AND x.RecordSeq = s.RecordSeq);


        UPDATE t
        SET t.FacilityKey = s.FacilityKey,
            t.InfectionCode = s.InfectionCode,
            t.AssignedDate = s.AssignedDate,
            t.InterviewedDate = s.InterviewedDate,
            t.PartnersNamed = s.PartnersNamed,
            t.PartnersNotified = s.PartnersNotified,
            t.PartnersTested = s.PartnersTested,
            t.PartnersTreated = s.PartnersTreated,
            t.BatchId = @BatchId
        FROM clinic.PartnerService AS t
        INNER JOIN (
            SELECT v.IndexCode, f.FacilityKey,
                   COALESCE(v.InfectionCode, 'Unknown') AS InfectionCode,
                   v.AssignedDate,
                   v.InterviewedDate,
                   v.PartnersNamed,
                   v.PartnersNotified,
                   v.PartnersTested,
                   v.PartnersTreated
            FROM stg.vw_ClinicPartnerService AS v
            INNER JOIN dw.DimFacility AS f ON f.FacilityCode = v.FacilityCode
            WHERE NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x
                              WHERE x.BatchId = @BatchId AND x.EntityName = 'ClinicPartnerService' AND x.RecordSeq = v.RecordSeq AND x.IsRejected = 1)
        ) AS s ON s.IndexCode = t.IndexCode
        WHERE t.BatchId <= @BatchId
          AND EXISTS (SELECT s.FacilityKey, s.InfectionCode, s.AssignedDate, s.InterviewedDate, s.PartnersNamed, s.PartnersNotified, s.PartnersTested, s.PartnersTreated EXCEPT SELECT t.FacilityKey, t.InfectionCode, t.AssignedDate, t.InterviewedDate, t.PartnersNamed, t.PartnersNotified, t.PartnersTested, t.PartnersTreated);
        SET @Updated = @@ROWCOUNT;

        INSERT INTO clinic.PartnerService (IndexCode, FacilityKey, InfectionCode, AssignedDate, InterviewedDate, PartnersNamed, PartnersNotified, PartnersTested, PartnersTreated, BatchId)
        SELECT s.IndexCode, s.FacilityKey, s.InfectionCode, s.AssignedDate, s.InterviewedDate, s.PartnersNamed, s.PartnersNotified, s.PartnersTested, s.PartnersTreated, @BatchId
        FROM (
            SELECT v.IndexCode, f.FacilityKey,
                   COALESCE(v.InfectionCode, 'Unknown') AS InfectionCode,
                   v.AssignedDate,
                   v.InterviewedDate,
                   v.PartnersNamed,
                   v.PartnersNotified,
                   v.PartnersTested,
                   v.PartnersTreated
            FROM stg.vw_ClinicPartnerService AS v
            INNER JOIN dw.DimFacility AS f ON f.FacilityCode = v.FacilityCode
            WHERE NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x
                              WHERE x.BatchId = @BatchId AND x.EntityName = 'ClinicPartnerService' AND x.RecordSeq = v.RecordSeq AND x.IsRejected = 1)
        ) AS s
        WHERE NOT EXISTS (SELECT 1 FROM clinic.PartnerService AS t WHERE t.IndexCode = s.IndexCode);
        SET @Inserted = @@ROWCOUNT;

        COMMIT TRANSACTION;
        EXEC audit.usp_StepEnd @AuditKey = @AuditKey, @StepStatus = 'Succeeded', @RowsInserted = @Inserted, @RowsUpdated = @Updated;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        DECLARE @ErrorText nvarchar(4000) = CONCAT(N'Line ', ERROR_LINE(), N': ', ERROR_MESSAGE());
        EXEC audit.usp_StepEnd @AuditKey = @AuditKey, @StepStatus = 'Failed', @ErrorMessage = @ErrorText;
        THROW;
    END CATCH;
END;
GO
/* Reproductive: check the extract, quarantine bad rows, then update and insert */
CREATE OR ALTER PROCEDURE etl.usp_LoadClinicReproductive
    @BatchId int
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    DECLARE @AuditKey bigint, @Inserted int = 0, @Updated int = 0;
    EXEC audit.usp_StepStart @BatchId = @BatchId, @StepName = 'usp_LoadClinicReproductive', @AuditKey = @AuditKey OUTPUT;
    BEGIN TRY
        BEGIN TRANSACTION;

        INSERT INTO audit.DataQualityException (BatchId, EntityName, RuleCode, RecordSeq, BusinessKey, IsRejected)
        SELECT @BatchId, 'ClinicReproductive', 'CLN-01', r.RecordSeq, r.ReproductiveCode, 1
        FROM (SELECT s.RecordSeq, s.ReproductiveCode, ROW_NUMBER() OVER (PARTITION BY s.ReproductiveCode ORDER BY s.RecordSeq) AS CopyNumber
              FROM stg.vw_ClinicReproductive AS s) AS r
        WHERE r.CopyNumber > 1;

        INSERT INTO audit.DataQualityException (BatchId, EntityName, RuleCode, RecordSeq, BusinessKey, IsRejected)
        SELECT @BatchId, 'ClinicReproductive', 'CLN-02', s.RecordSeq, s.ReproductiveCode, 1
        FROM stg.vw_ClinicReproductive AS s
        WHERE NOT EXISTS (SELECT 1 FROM clinic.Patient AS d WHERE d.PatientCode = s.PatientCode)
          AND NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x WHERE x.BatchId = @BatchId AND x.EntityName = 'ClinicReproductive' AND x.RecordSeq = s.RecordSeq);

        INSERT INTO audit.DataQualityException (BatchId, EntityName, RuleCode, RecordSeq, BusinessKey, IsRejected)
        SELECT @BatchId, 'ClinicReproductive', 'CLN-03', s.RecordSeq, s.ReproductiveCode, 1
        FROM stg.vw_ClinicReproductive AS s
        WHERE NOT EXISTS (SELECT 1 FROM dw.DimFacility AS d WHERE d.FacilityCode = s.FacilityCode)
          AND NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x WHERE x.BatchId = @BatchId AND x.EntityName = 'ClinicReproductive' AND x.RecordSeq = s.RecordSeq);

        INSERT INTO audit.DataQualityException (BatchId, EntityName, RuleCode, RecordSeq, BusinessKey, IsRejected)
        SELECT @BatchId, 'ClinicReproductive', 'CLN-04', s.RecordSeq, s.ReproductiveCode, 1
        FROM stg.vw_ClinicReproductive AS s
        WHERE (s.VisitDate IS NULL OR s.VisitDate > CAST(SYSUTCDATETIME() AS date))
          AND NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x WHERE x.BatchId = @BatchId AND x.EntityName = 'ClinicReproductive' AND x.RecordSeq = s.RecordSeq);


        UPDATE t
        SET t.PatientKey = s.PatientKey,
            t.FacilityKey = s.FacilityKey,
            t.VisitDate = s.VisitDate,
            t.PregnancyGoalsAsked = s.PregnancyGoalsAsked,
            t.MethodRequested = s.MethodRequested,
            t.MethodProvidedDate = s.MethodProvidedDate,
            t.CervicalScreenDue = s.CervicalScreenDue,
            t.CervicalScreenDate = s.CervicalScreenDate,
            t.AbnormalResult = s.AbnormalResult,
            t.FollowUpDate = s.FollowUpDate,
            t.BatchId = @BatchId
        FROM clinic.Reproductive AS t
        INNER JOIN (
            SELECT v.ReproductiveCode, p.PatientKey,
                   f.FacilityKey,
                   v.VisitDate,
                   v.PregnancyGoalsAsked,
                   v.MethodRequested,
                   v.MethodProvidedDate,
                   v.CervicalScreenDue,
                   v.CervicalScreenDate,
                   v.AbnormalResult,
                   v.FollowUpDate
            FROM stg.vw_ClinicReproductive AS v
            INNER JOIN clinic.Patient AS p ON p.PatientCode = v.PatientCode
            INNER JOIN dw.DimFacility AS f ON f.FacilityCode = v.FacilityCode
            WHERE NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x
                              WHERE x.BatchId = @BatchId AND x.EntityName = 'ClinicReproductive' AND x.RecordSeq = v.RecordSeq AND x.IsRejected = 1)
        ) AS s ON s.ReproductiveCode = t.ReproductiveCode
        WHERE t.BatchId <= @BatchId
          AND EXISTS (SELECT s.PatientKey, s.FacilityKey, s.VisitDate, s.PregnancyGoalsAsked, s.MethodRequested, s.MethodProvidedDate, s.CervicalScreenDue, s.CervicalScreenDate, s.AbnormalResult, s.FollowUpDate EXCEPT SELECT t.PatientKey, t.FacilityKey, t.VisitDate, t.PregnancyGoalsAsked, t.MethodRequested, t.MethodProvidedDate, t.CervicalScreenDue, t.CervicalScreenDate, t.AbnormalResult, t.FollowUpDate);
        SET @Updated = @@ROWCOUNT;

        INSERT INTO clinic.Reproductive (ReproductiveCode, PatientKey, FacilityKey, VisitDate, PregnancyGoalsAsked, MethodRequested, MethodProvidedDate, CervicalScreenDue, CervicalScreenDate, AbnormalResult, FollowUpDate, BatchId)
        SELECT s.ReproductiveCode, s.PatientKey, s.FacilityKey, s.VisitDate, s.PregnancyGoalsAsked, s.MethodRequested, s.MethodProvidedDate, s.CervicalScreenDue, s.CervicalScreenDate, s.AbnormalResult, s.FollowUpDate, @BatchId
        FROM (
            SELECT v.ReproductiveCode, p.PatientKey,
                   f.FacilityKey,
                   v.VisitDate,
                   v.PregnancyGoalsAsked,
                   v.MethodRequested,
                   v.MethodProvidedDate,
                   v.CervicalScreenDue,
                   v.CervicalScreenDate,
                   v.AbnormalResult,
                   v.FollowUpDate
            FROM stg.vw_ClinicReproductive AS v
            INNER JOIN clinic.Patient AS p ON p.PatientCode = v.PatientCode
            INNER JOIN dw.DimFacility AS f ON f.FacilityCode = v.FacilityCode
            WHERE NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x
                              WHERE x.BatchId = @BatchId AND x.EntityName = 'ClinicReproductive' AND x.RecordSeq = v.RecordSeq AND x.IsRejected = 1)
        ) AS s
        WHERE NOT EXISTS (SELECT 1 FROM clinic.Reproductive AS t WHERE t.ReproductiveCode = s.ReproductiveCode);
        SET @Inserted = @@ROWCOUNT;

        COMMIT TRANSACTION;
        EXEC audit.usp_StepEnd @AuditKey = @AuditKey, @StepStatus = 'Succeeded', @RowsInserted = @Inserted, @RowsUpdated = @Updated;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        DECLARE @ErrorText nvarchar(4000) = CONCAT(N'Line ', ERROR_LINE(), N': ', ERROR_MESSAGE());
        EXEC audit.usp_StepEnd @AuditKey = @AuditKey, @StepStatus = 'Failed', @ErrorMessage = @ErrorText;
        THROW;
    END CATCH;
END;
GO
/* Pregnancy: check the extract, quarantine bad rows, then update and insert */
CREATE OR ALTER PROCEDURE etl.usp_LoadClinicPregnancy
    @BatchId int
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    DECLARE @AuditKey bigint, @Inserted int = 0, @Updated int = 0;
    EXEC audit.usp_StepStart @BatchId = @BatchId, @StepName = 'usp_LoadClinicPregnancy', @AuditKey = @AuditKey OUTPUT;
    BEGIN TRY
        BEGIN TRANSACTION;

        INSERT INTO audit.DataQualityException (BatchId, EntityName, RuleCode, RecordSeq, BusinessKey, IsRejected)
        SELECT @BatchId, 'ClinicPregnancy', 'CLN-01', r.RecordSeq, r.PregnancyCode, 1
        FROM (SELECT s.RecordSeq, s.PregnancyCode, ROW_NUMBER() OVER (PARTITION BY s.PregnancyCode ORDER BY s.RecordSeq) AS CopyNumber
              FROM stg.vw_ClinicPregnancy AS s) AS r
        WHERE r.CopyNumber > 1;

        INSERT INTO audit.DataQualityException (BatchId, EntityName, RuleCode, RecordSeq, BusinessKey, IsRejected)
        SELECT @BatchId, 'ClinicPregnancy', 'CLN-02', s.RecordSeq, s.PregnancyCode, 1
        FROM stg.vw_ClinicPregnancy AS s
        WHERE NOT EXISTS (SELECT 1 FROM clinic.Patient AS d WHERE d.PatientCode = s.PatientCode)
          AND NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x WHERE x.BatchId = @BatchId AND x.EntityName = 'ClinicPregnancy' AND x.RecordSeq = s.RecordSeq);

        INSERT INTO audit.DataQualityException (BatchId, EntityName, RuleCode, RecordSeq, BusinessKey, IsRejected)
        SELECT @BatchId, 'ClinicPregnancy', 'CLN-03', s.RecordSeq, s.PregnancyCode, 1
        FROM stg.vw_ClinicPregnancy AS s
        WHERE NOT EXISTS (SELECT 1 FROM dw.DimFacility AS d WHERE d.FacilityCode = s.FacilityCode)
          AND NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x WHERE x.BatchId = @BatchId AND x.EntityName = 'ClinicPregnancy' AND x.RecordSeq = s.RecordSeq);

        INSERT INTO audit.DataQualityException (BatchId, EntityName, RuleCode, RecordSeq, BusinessKey, IsRejected)
        SELECT @BatchId, 'ClinicPregnancy', 'CLN-04', s.RecordSeq, s.PregnancyCode, 1
        FROM stg.vw_ClinicPregnancy AS s
        WHERE (s.FirstContactDate IS NULL OR s.FirstContactDate > CAST(SYSUTCDATETIME() AS date))
          AND NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x WHERE x.BatchId = @BatchId AND x.EntityName = 'ClinicPregnancy' AND x.RecordSeq = s.RecordSeq);


        UPDATE t
        SET t.PatientKey = s.PatientKey,
            t.FacilityKey = s.FacilityKey,
            t.FirstContactDate = s.FirstContactDate,
            t.FirstVisitWeek = s.FirstVisitWeek,
            t.FirstSyphilisScreenDate = s.FirstSyphilisScreenDate,
            t.ThirdTrimesterScreenDate = s.ThirdTrimesterScreenDate,
            t.HivScreenDate = s.HivScreenDate,
            t.DeliveryDate = s.DeliveryDate,
            t.GestationWeeks = s.GestationWeeks,
            t.BirthWeightGrams = s.BirthWeightGrams,
            t.PostpartumVisitDate = s.PostpartumVisitDate,
            t.InfantFirstVisitDate = s.InfantFirstVisitDate,
            t.BreastfeedingSixWeeks = s.BreastfeedingSixWeeks,
            t.BatchId = @BatchId
        FROM clinic.Pregnancy AS t
        INNER JOIN (
            SELECT v.PregnancyCode, p.PatientKey,
                   f.FacilityKey,
                   v.FirstContactDate,
                   v.FirstVisitWeek,
                   v.FirstSyphilisScreenDate,
                   v.ThirdTrimesterScreenDate,
                   v.HivScreenDate,
                   v.DeliveryDate,
                   v.GestationWeeks,
                   v.BirthWeightGrams,
                   v.PostpartumVisitDate,
                   v.InfantFirstVisitDate,
                   v.BreastfeedingSixWeeks
            FROM stg.vw_ClinicPregnancy AS v
            INNER JOIN clinic.Patient AS p ON p.PatientCode = v.PatientCode
            INNER JOIN dw.DimFacility AS f ON f.FacilityCode = v.FacilityCode
            WHERE NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x
                              WHERE x.BatchId = @BatchId AND x.EntityName = 'ClinicPregnancy' AND x.RecordSeq = v.RecordSeq AND x.IsRejected = 1)
        ) AS s ON s.PregnancyCode = t.PregnancyCode
        WHERE t.BatchId <= @BatchId
          AND EXISTS (SELECT s.PatientKey, s.FacilityKey, s.FirstContactDate, s.FirstVisitWeek, s.FirstSyphilisScreenDate, s.ThirdTrimesterScreenDate, s.HivScreenDate, s.DeliveryDate, s.GestationWeeks, s.BirthWeightGrams, s.PostpartumVisitDate, s.InfantFirstVisitDate, s.BreastfeedingSixWeeks EXCEPT SELECT t.PatientKey, t.FacilityKey, t.FirstContactDate, t.FirstVisitWeek, t.FirstSyphilisScreenDate, t.ThirdTrimesterScreenDate, t.HivScreenDate, t.DeliveryDate, t.GestationWeeks, t.BirthWeightGrams, t.PostpartumVisitDate, t.InfantFirstVisitDate, t.BreastfeedingSixWeeks);
        SET @Updated = @@ROWCOUNT;

        INSERT INTO clinic.Pregnancy (PregnancyCode, PatientKey, FacilityKey, FirstContactDate, FirstVisitWeek, FirstSyphilisScreenDate, ThirdTrimesterScreenDate, HivScreenDate, DeliveryDate, GestationWeeks, BirthWeightGrams, PostpartumVisitDate, InfantFirstVisitDate, BreastfeedingSixWeeks, BatchId)
        SELECT s.PregnancyCode, s.PatientKey, s.FacilityKey, s.FirstContactDate, s.FirstVisitWeek, s.FirstSyphilisScreenDate, s.ThirdTrimesterScreenDate, s.HivScreenDate, s.DeliveryDate, s.GestationWeeks, s.BirthWeightGrams, s.PostpartumVisitDate, s.InfantFirstVisitDate, s.BreastfeedingSixWeeks, @BatchId
        FROM (
            SELECT v.PregnancyCode, p.PatientKey,
                   f.FacilityKey,
                   v.FirstContactDate,
                   v.FirstVisitWeek,
                   v.FirstSyphilisScreenDate,
                   v.ThirdTrimesterScreenDate,
                   v.HivScreenDate,
                   v.DeliveryDate,
                   v.GestationWeeks,
                   v.BirthWeightGrams,
                   v.PostpartumVisitDate,
                   v.InfantFirstVisitDate,
                   v.BreastfeedingSixWeeks
            FROM stg.vw_ClinicPregnancy AS v
            INNER JOIN clinic.Patient AS p ON p.PatientCode = v.PatientCode
            INNER JOIN dw.DimFacility AS f ON f.FacilityCode = v.FacilityCode
            WHERE NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x
                              WHERE x.BatchId = @BatchId AND x.EntityName = 'ClinicPregnancy' AND x.RecordSeq = v.RecordSeq AND x.IsRejected = 1)
        ) AS s
        WHERE NOT EXISTS (SELECT 1 FROM clinic.Pregnancy AS t WHERE t.PregnancyCode = s.PregnancyCode);
        SET @Inserted = @@ROWCOUNT;

        COMMIT TRANSACTION;
        EXEC audit.usp_StepEnd @AuditKey = @AuditKey, @StepStatus = 'Succeeded', @RowsInserted = @Inserted, @RowsUpdated = @Updated;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        DECLARE @ErrorText nvarchar(4000) = CONCAT(N'Line ', ERROR_LINE(), N': ', ERROR_MESSAGE());
        EXEC audit.usp_StepEnd @AuditKey = @AuditKey, @StepStatus = 'Failed', @ErrorMessage = @ErrorText;
        THROW;
    END CATCH;
END;
GO
/* ChildHealth: check the extract, quarantine bad rows, then update and insert */
CREATE OR ALTER PROCEDURE etl.usp_LoadClinicChildHealth
    @BatchId int
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    DECLARE @AuditKey bigint, @Inserted int = 0, @Updated int = 0;
    EXEC audit.usp_StepStart @BatchId = @BatchId, @StepName = 'usp_LoadClinicChildHealth', @AuditKey = @AuditKey OUTPUT;
    BEGIN TRY
        BEGIN TRANSACTION;

        INSERT INTO audit.DataQualityException (BatchId, EntityName, RuleCode, RecordSeq, BusinessKey, IsRejected)
        SELECT @BatchId, 'ClinicChildHealth', 'CLN-01', r.RecordSeq, r.ChildVisitCode, 1
        FROM (SELECT s.RecordSeq, s.ChildVisitCode, ROW_NUMBER() OVER (PARTITION BY s.ChildVisitCode ORDER BY s.RecordSeq) AS CopyNumber
              FROM stg.vw_ClinicChildHealth AS s) AS r
        WHERE r.CopyNumber > 1;

        INSERT INTO audit.DataQualityException (BatchId, EntityName, RuleCode, RecordSeq, BusinessKey, IsRejected)
        SELECT @BatchId, 'ClinicChildHealth', 'CLN-02', s.RecordSeq, s.ChildVisitCode, 1
        FROM stg.vw_ClinicChildHealth AS s
        WHERE NOT EXISTS (SELECT 1 FROM clinic.Patient AS d WHERE d.PatientCode = s.PatientCode)
          AND NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x WHERE x.BatchId = @BatchId AND x.EntityName = 'ClinicChildHealth' AND x.RecordSeq = s.RecordSeq);

        INSERT INTO audit.DataQualityException (BatchId, EntityName, RuleCode, RecordSeq, BusinessKey, IsRejected)
        SELECT @BatchId, 'ClinicChildHealth', 'CLN-03', s.RecordSeq, s.ChildVisitCode, 1
        FROM stg.vw_ClinicChildHealth AS s
        WHERE NOT EXISTS (SELECT 1 FROM dw.DimFacility AS d WHERE d.FacilityCode = s.FacilityCode)
          AND NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x WHERE x.BatchId = @BatchId AND x.EntityName = 'ClinicChildHealth' AND x.RecordSeq = s.RecordSeq);

        INSERT INTO audit.DataQualityException (BatchId, EntityName, RuleCode, RecordSeq, BusinessKey, IsRejected)
        SELECT @BatchId, 'ClinicChildHealth', 'CLN-04', s.RecordSeq, s.ChildVisitCode, 1
        FROM stg.vw_ClinicChildHealth AS s
        WHERE (s.VisitDate IS NULL OR s.VisitDate > CAST(SYSUTCDATETIME() AS date))
          AND NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x WHERE x.BatchId = @BatchId AND x.EntityName = 'ClinicChildHealth' AND x.RecordSeq = s.RecordSeq);


        UPDATE t
        SET t.PatientKey = s.PatientKey,
            t.FacilityKey = s.FacilityKey,
            t.VisitDate = s.VisitDate,
            t.DevelopmentScreenDue = s.DevelopmentScreenDue,
            t.DevelopmentScreenDone = s.DevelopmentScreenDone,
            t.LeadTestDue = s.LeadTestDue,
            t.LeadTestDone = s.LeadTestDone,
            t.ConcernFound = s.ConcernFound,
            t.EarlyInterventionDate = s.EarlyInterventionDate,
            t.BatchId = @BatchId
        FROM clinic.ChildHealth AS t
        INNER JOIN (
            SELECT v.ChildVisitCode, p.PatientKey,
                   f.FacilityKey,
                   v.VisitDate,
                   v.DevelopmentScreenDue,
                   v.DevelopmentScreenDone,
                   v.LeadTestDue,
                   v.LeadTestDone,
                   v.ConcernFound,
                   v.EarlyInterventionDate
            FROM stg.vw_ClinicChildHealth AS v
            INNER JOIN clinic.Patient AS p ON p.PatientCode = v.PatientCode
            INNER JOIN dw.DimFacility AS f ON f.FacilityCode = v.FacilityCode
            WHERE NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x
                              WHERE x.BatchId = @BatchId AND x.EntityName = 'ClinicChildHealth' AND x.RecordSeq = v.RecordSeq AND x.IsRejected = 1)
        ) AS s ON s.ChildVisitCode = t.ChildVisitCode
        WHERE t.BatchId <= @BatchId
          AND EXISTS (SELECT s.PatientKey, s.FacilityKey, s.VisitDate, s.DevelopmentScreenDue, s.DevelopmentScreenDone, s.LeadTestDue, s.LeadTestDone, s.ConcernFound, s.EarlyInterventionDate EXCEPT SELECT t.PatientKey, t.FacilityKey, t.VisitDate, t.DevelopmentScreenDue, t.DevelopmentScreenDone, t.LeadTestDue, t.LeadTestDone, t.ConcernFound, t.EarlyInterventionDate);
        SET @Updated = @@ROWCOUNT;

        INSERT INTO clinic.ChildHealth (ChildVisitCode, PatientKey, FacilityKey, VisitDate, DevelopmentScreenDue, DevelopmentScreenDone, LeadTestDue, LeadTestDone, ConcernFound, EarlyInterventionDate, BatchId)
        SELECT s.ChildVisitCode, s.PatientKey, s.FacilityKey, s.VisitDate, s.DevelopmentScreenDue, s.DevelopmentScreenDone, s.LeadTestDue, s.LeadTestDone, s.ConcernFound, s.EarlyInterventionDate, @BatchId
        FROM (
            SELECT v.ChildVisitCode, p.PatientKey,
                   f.FacilityKey,
                   v.VisitDate,
                   v.DevelopmentScreenDue,
                   v.DevelopmentScreenDone,
                   v.LeadTestDue,
                   v.LeadTestDone,
                   v.ConcernFound,
                   v.EarlyInterventionDate
            FROM stg.vw_ClinicChildHealth AS v
            INNER JOIN clinic.Patient AS p ON p.PatientCode = v.PatientCode
            INNER JOIN dw.DimFacility AS f ON f.FacilityCode = v.FacilityCode
            WHERE NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x
                              WHERE x.BatchId = @BatchId AND x.EntityName = 'ClinicChildHealth' AND x.RecordSeq = v.RecordSeq AND x.IsRejected = 1)
        ) AS s
        WHERE NOT EXISTS (SELECT 1 FROM clinic.ChildHealth AS t WHERE t.ChildVisitCode = s.ChildVisitCode);
        SET @Inserted = @@ROWCOUNT;

        COMMIT TRANSACTION;
        EXEC audit.usp_StepEnd @AuditKey = @AuditKey, @StepStatus = 'Succeeded', @RowsInserted = @Inserted, @RowsUpdated = @Updated;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        DECLARE @ErrorText nvarchar(4000) = CONCAT(N'Line ', ERROR_LINE(), N': ', ERROR_MESSAGE());
        EXEC audit.usp_StepEnd @AuditKey = @AuditKey, @StepStatus = 'Failed', @ErrorMessage = @ErrorText;
        THROW;
    END CATCH;
END;
GO
/* Dental: check the extract, quarantine bad rows, then update and insert */
CREATE OR ALTER PROCEDURE etl.usp_LoadClinicDental
    @BatchId int
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    DECLARE @AuditKey bigint, @Inserted int = 0, @Updated int = 0;
    EXEC audit.usp_StepStart @BatchId = @BatchId, @StepName = 'usp_LoadClinicDental', @AuditKey = @AuditKey OUTPUT;
    BEGIN TRY
        BEGIN TRANSACTION;

        INSERT INTO audit.DataQualityException (BatchId, EntityName, RuleCode, RecordSeq, BusinessKey, IsRejected)
        SELECT @BatchId, 'ClinicDental', 'CLN-01', r.RecordSeq, r.DentalCode, 1
        FROM (SELECT s.RecordSeq, s.DentalCode, ROW_NUMBER() OVER (PARTITION BY s.DentalCode ORDER BY s.RecordSeq) AS CopyNumber
              FROM stg.vw_ClinicDental AS s) AS r
        WHERE r.CopyNumber > 1;

        INSERT INTO audit.DataQualityException (BatchId, EntityName, RuleCode, RecordSeq, BusinessKey, IsRejected)
        SELECT @BatchId, 'ClinicDental', 'CLN-02', s.RecordSeq, s.DentalCode, 1
        FROM stg.vw_ClinicDental AS s
        WHERE NOT EXISTS (SELECT 1 FROM clinic.Patient AS d WHERE d.PatientCode = s.PatientCode)
          AND NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x WHERE x.BatchId = @BatchId AND x.EntityName = 'ClinicDental' AND x.RecordSeq = s.RecordSeq);

        INSERT INTO audit.DataQualityException (BatchId, EntityName, RuleCode, RecordSeq, BusinessKey, IsRejected)
        SELECT @BatchId, 'ClinicDental', 'CLN-03', s.RecordSeq, s.DentalCode, 1
        FROM stg.vw_ClinicDental AS s
        WHERE NOT EXISTS (SELECT 1 FROM dw.DimFacility AS d WHERE d.FacilityCode = s.FacilityCode)
          AND NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x WHERE x.BatchId = @BatchId AND x.EntityName = 'ClinicDental' AND x.RecordSeq = s.RecordSeq);

        INSERT INTO audit.DataQualityException (BatchId, EntityName, RuleCode, RecordSeq, BusinessKey, IsRejected)
        SELECT @BatchId, 'ClinicDental', 'CLN-04', s.RecordSeq, s.DentalCode, 1
        FROM stg.vw_ClinicDental AS s
        WHERE (s.VisitDate IS NULL OR s.VisitDate > CAST(SYSUTCDATETIME() AS date))
          AND NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x WHERE x.BatchId = @BatchId AND x.EntityName = 'ClinicDental' AND x.RecordSeq = s.RecordSeq);


        UPDATE t
        SET t.PatientKey = s.PatientKey,
            t.FacilityKey = s.FacilityKey,
            t.VisitDate = s.VisitDate,
            t.VisitReason = s.VisitReason,
            t.UntreatedDecay = s.UntreatedDecay,
            t.FluorideApplied = s.FluorideApplied,
            t.SealantPlaced = s.SealantPlaced,
            t.TreatmentPlanDate = s.TreatmentPlanDate,
            t.TreatmentCompletedDate = s.TreatmentCompletedDate,
            t.TobaccoCounseled = s.TobaccoCounseled,
            t.BatchId = @BatchId
        FROM clinic.Dental AS t
        INNER JOIN (
            SELECT v.DentalCode, p.PatientKey,
                   f.FacilityKey,
                   v.VisitDate,
                   COALESCE(v.VisitReason, 'Unknown') AS VisitReason,
                   v.UntreatedDecay,
                   v.FluorideApplied,
                   v.SealantPlaced,
                   v.TreatmentPlanDate,
                   v.TreatmentCompletedDate,
                   v.TobaccoCounseled
            FROM stg.vw_ClinicDental AS v
            INNER JOIN clinic.Patient AS p ON p.PatientCode = v.PatientCode
            INNER JOIN dw.DimFacility AS f ON f.FacilityCode = v.FacilityCode
            WHERE NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x
                              WHERE x.BatchId = @BatchId AND x.EntityName = 'ClinicDental' AND x.RecordSeq = v.RecordSeq AND x.IsRejected = 1)
        ) AS s ON s.DentalCode = t.DentalCode
        WHERE t.BatchId <= @BatchId
          AND EXISTS (SELECT s.PatientKey, s.FacilityKey, s.VisitDate, s.VisitReason, s.UntreatedDecay, s.FluorideApplied, s.SealantPlaced, s.TreatmentPlanDate, s.TreatmentCompletedDate, s.TobaccoCounseled EXCEPT SELECT t.PatientKey, t.FacilityKey, t.VisitDate, t.VisitReason, t.UntreatedDecay, t.FluorideApplied, t.SealantPlaced, t.TreatmentPlanDate, t.TreatmentCompletedDate, t.TobaccoCounseled);
        SET @Updated = @@ROWCOUNT;

        INSERT INTO clinic.Dental (DentalCode, PatientKey, FacilityKey, VisitDate, VisitReason, UntreatedDecay, FluorideApplied, SealantPlaced, TreatmentPlanDate, TreatmentCompletedDate, TobaccoCounseled, BatchId)
        SELECT s.DentalCode, s.PatientKey, s.FacilityKey, s.VisitDate, s.VisitReason, s.UntreatedDecay, s.FluorideApplied, s.SealantPlaced, s.TreatmentPlanDate, s.TreatmentCompletedDate, s.TobaccoCounseled, @BatchId
        FROM (
            SELECT v.DentalCode, p.PatientKey,
                   f.FacilityKey,
                   v.VisitDate,
                   COALESCE(v.VisitReason, 'Unknown') AS VisitReason,
                   v.UntreatedDecay,
                   v.FluorideApplied,
                   v.SealantPlaced,
                   v.TreatmentPlanDate,
                   v.TreatmentCompletedDate,
                   v.TobaccoCounseled
            FROM stg.vw_ClinicDental AS v
            INNER JOIN clinic.Patient AS p ON p.PatientCode = v.PatientCode
            INNER JOIN dw.DimFacility AS f ON f.FacilityCode = v.FacilityCode
            WHERE NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x
                              WHERE x.BatchId = @BatchId AND x.EntityName = 'ClinicDental' AND x.RecordSeq = v.RecordSeq AND x.IsRejected = 1)
        ) AS s
        WHERE NOT EXISTS (SELECT 1 FROM clinic.Dental AS t WHERE t.DentalCode = s.DentalCode);
        SET @Inserted = @@ROWCOUNT;

        COMMIT TRANSACTION;
        EXEC audit.usp_StepEnd @AuditKey = @AuditKey, @StepStatus = 'Succeeded', @RowsInserted = @Inserted, @RowsUpdated = @Updated;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        DECLARE @ErrorText nvarchar(4000) = CONCAT(N'Line ', ERROR_LINE(), N': ', ERROR_MESSAGE());
        EXEC audit.usp_StepEnd @AuditKey = @AuditKey, @StepStatus = 'Failed', @ErrorMessage = @ErrorText;
        THROW;
    END CATCH;
END;
GO
/* Immunization: check the extract, quarantine bad rows, then update and insert */
CREATE OR ALTER PROCEDURE etl.usp_LoadClinicImmunization
    @BatchId int
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    DECLARE @AuditKey bigint, @Inserted int = 0, @Updated int = 0;
    EXEC audit.usp_StepStart @BatchId = @BatchId, @StepName = 'usp_LoadClinicImmunization', @AuditKey = @AuditKey OUTPUT;
    BEGIN TRY
        BEGIN TRANSACTION;

        INSERT INTO audit.DataQualityException (BatchId, EntityName, RuleCode, RecordSeq, BusinessKey, IsRejected)
        SELECT @BatchId, 'ClinicImmunization', 'CLN-01', r.RecordSeq, r.DoseCode, 1
        FROM (SELECT s.RecordSeq, s.DoseCode, ROW_NUMBER() OVER (PARTITION BY s.DoseCode ORDER BY s.RecordSeq) AS CopyNumber
              FROM stg.vw_ClinicImmunization AS s) AS r
        WHERE r.CopyNumber > 1;

        INSERT INTO audit.DataQualityException (BatchId, EntityName, RuleCode, RecordSeq, BusinessKey, IsRejected)
        SELECT @BatchId, 'ClinicImmunization', 'CLN-02', s.RecordSeq, s.DoseCode, 1
        FROM stg.vw_ClinicImmunization AS s
        WHERE NOT EXISTS (SELECT 1 FROM clinic.Patient AS d WHERE d.PatientCode = s.PatientCode)
          AND NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x WHERE x.BatchId = @BatchId AND x.EntityName = 'ClinicImmunization' AND x.RecordSeq = s.RecordSeq);

        INSERT INTO audit.DataQualityException (BatchId, EntityName, RuleCode, RecordSeq, BusinessKey, IsRejected)
        SELECT @BatchId, 'ClinicImmunization', 'CLN-03', s.RecordSeq, s.DoseCode, 1
        FROM stg.vw_ClinicImmunization AS s
        WHERE NOT EXISTS (SELECT 1 FROM dw.DimFacility AS d WHERE d.FacilityCode = s.FacilityCode)
          AND NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x WHERE x.BatchId = @BatchId AND x.EntityName = 'ClinicImmunization' AND x.RecordSeq = s.RecordSeq);

        INSERT INTO audit.DataQualityException (BatchId, EntityName, RuleCode, RecordSeq, BusinessKey, IsRejected)
        SELECT @BatchId, 'ClinicImmunization', 'CLN-04', s.RecordSeq, s.DoseCode, 1
        FROM stg.vw_ClinicImmunization AS s
        WHERE (s.DoseDate IS NULL OR s.DoseDate > CAST(SYSUTCDATETIME() AS date))
          AND NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x WHERE x.BatchId = @BatchId AND x.EntityName = 'ClinicImmunization' AND x.RecordSeq = s.RecordSeq);


        UPDATE t
        SET t.PatientKey = s.PatientKey,
            t.FacilityKey = s.FacilityKey,
            t.VaccineCode = s.VaccineCode,
            t.DoseNumber = s.DoseNumber,
            t.DosesNeeded = s.DosesNeeded,
            t.DoseDate = s.DoseDate,
            t.BatchId = @BatchId
        FROM clinic.Immunization AS t
        INNER JOIN (
            SELECT v.DoseCode, p.PatientKey,
                   f.FacilityKey,
                   COALESCE(v.VaccineCode, 'Unknown') AS VaccineCode,
                   v.DoseNumber,
                   v.DosesNeeded,
                   v.DoseDate
            FROM stg.vw_ClinicImmunization AS v
            INNER JOIN clinic.Patient AS p ON p.PatientCode = v.PatientCode
            INNER JOIN dw.DimFacility AS f ON f.FacilityCode = v.FacilityCode
            WHERE NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x
                              WHERE x.BatchId = @BatchId AND x.EntityName = 'ClinicImmunization' AND x.RecordSeq = v.RecordSeq AND x.IsRejected = 1)
        ) AS s ON s.DoseCode = t.DoseCode
        WHERE t.BatchId <= @BatchId
          AND EXISTS (SELECT s.PatientKey, s.FacilityKey, s.VaccineCode, s.DoseNumber, s.DosesNeeded, s.DoseDate EXCEPT SELECT t.PatientKey, t.FacilityKey, t.VaccineCode, t.DoseNumber, t.DosesNeeded, t.DoseDate);
        SET @Updated = @@ROWCOUNT;

        INSERT INTO clinic.Immunization (DoseCode, PatientKey, FacilityKey, VaccineCode, DoseNumber, DosesNeeded, DoseDate, BatchId)
        SELECT s.DoseCode, s.PatientKey, s.FacilityKey, s.VaccineCode, s.DoseNumber, s.DosesNeeded, s.DoseDate, @BatchId
        FROM (
            SELECT v.DoseCode, p.PatientKey,
                   f.FacilityKey,
                   COALESCE(v.VaccineCode, 'Unknown') AS VaccineCode,
                   v.DoseNumber,
                   v.DosesNeeded,
                   v.DoseDate
            FROM stg.vw_ClinicImmunization AS v
            INNER JOIN clinic.Patient AS p ON p.PatientCode = v.PatientCode
            INNER JOIN dw.DimFacility AS f ON f.FacilityCode = v.FacilityCode
            WHERE NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x
                              WHERE x.BatchId = @BatchId AND x.EntityName = 'ClinicImmunization' AND x.RecordSeq = v.RecordSeq AND x.IsRejected = 1)
        ) AS s
        WHERE NOT EXISTS (SELECT 1 FROM clinic.Immunization AS t WHERE t.DoseCode = s.DoseCode);
        SET @Inserted = @@ROWCOUNT;

        COMMIT TRANSACTION;
        EXEC audit.usp_StepEnd @AuditKey = @AuditKey, @StepStatus = 'Succeeded', @RowsInserted = @Inserted, @RowsUpdated = @Updated;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        DECLARE @ErrorText nvarchar(4000) = CONCAT(N'Line ', ERROR_LINE(), N': ', ERROR_MESSAGE());
        EXEC audit.usp_StepEnd @AuditKey = @AuditKey, @StepStatus = 'Failed', @ErrorMessage = @ErrorText;
        THROW;
    END CATCH;
END;
GO
/* Screening: check the extract, quarantine bad rows, then update and insert */
CREATE OR ALTER PROCEDURE etl.usp_LoadClinicScreening
    @BatchId int
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    DECLARE @AuditKey bigint, @Inserted int = 0, @Updated int = 0;
    EXEC audit.usp_StepStart @BatchId = @BatchId, @StepName = 'usp_LoadClinicScreening', @AuditKey = @AuditKey OUTPUT;
    BEGIN TRY
        BEGIN TRANSACTION;

        INSERT INTO audit.DataQualityException (BatchId, EntityName, RuleCode, RecordSeq, BusinessKey, IsRejected)
        SELECT @BatchId, 'ClinicScreening', 'CLN-01', r.RecordSeq, r.ScreeningCode, 1
        FROM (SELECT s.RecordSeq, s.ScreeningCode, ROW_NUMBER() OVER (PARTITION BY s.ScreeningCode ORDER BY s.RecordSeq) AS CopyNumber
              FROM stg.vw_ClinicScreening AS s) AS r
        WHERE r.CopyNumber > 1;

        INSERT INTO audit.DataQualityException (BatchId, EntityName, RuleCode, RecordSeq, BusinessKey, IsRejected)
        SELECT @BatchId, 'ClinicScreening', 'CLN-02', s.RecordSeq, s.ScreeningCode, 1
        FROM stg.vw_ClinicScreening AS s
        WHERE NOT EXISTS (SELECT 1 FROM clinic.Patient AS d WHERE d.PatientCode = s.PatientCode)
          AND NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x WHERE x.BatchId = @BatchId AND x.EntityName = 'ClinicScreening' AND x.RecordSeq = s.RecordSeq);

        INSERT INTO audit.DataQualityException (BatchId, EntityName, RuleCode, RecordSeq, BusinessKey, IsRejected)
        SELECT @BatchId, 'ClinicScreening', 'CLN-03', s.RecordSeq, s.ScreeningCode, 1
        FROM stg.vw_ClinicScreening AS s
        WHERE NOT EXISTS (SELECT 1 FROM dw.DimFacility AS d WHERE d.FacilityCode = s.FacilityCode)
          AND NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x WHERE x.BatchId = @BatchId AND x.EntityName = 'ClinicScreening' AND x.RecordSeq = s.RecordSeq);

        INSERT INTO audit.DataQualityException (BatchId, EntityName, RuleCode, RecordSeq, BusinessKey, IsRejected)
        SELECT @BatchId, 'ClinicScreening', 'CLN-04', s.RecordSeq, s.ScreeningCode, 1
        FROM stg.vw_ClinicScreening AS s
        WHERE (s.ScreenedDate IS NULL OR s.ScreenedDate > CAST(SYSUTCDATETIME() AS date))
          AND NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x WHERE x.BatchId = @BatchId AND x.EntityName = 'ClinicScreening' AND x.RecordSeq = s.RecordSeq);


        UPDATE t
        SET t.PatientKey = s.PatientKey,
            t.FacilityKey = s.FacilityKey,
            t.ScreeningType = s.ScreeningType,
            t.ScreenedDate = s.ScreenedDate,
            t.IsPositive = s.IsPositive,
            t.FollowUpDate = s.FollowUpDate,
            t.BatchId = @BatchId
        FROM clinic.Screening AS t
        INNER JOIN (
            SELECT v.ScreeningCode, p.PatientKey,
                   f.FacilityKey,
                   COALESCE(v.ScreeningType, 'Unknown') AS ScreeningType,
                   v.ScreenedDate,
                   v.IsPositive,
                   v.FollowUpDate
            FROM stg.vw_ClinicScreening AS v
            INNER JOIN clinic.Patient AS p ON p.PatientCode = v.PatientCode
            INNER JOIN dw.DimFacility AS f ON f.FacilityCode = v.FacilityCode
            WHERE NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x
                              WHERE x.BatchId = @BatchId AND x.EntityName = 'ClinicScreening' AND x.RecordSeq = v.RecordSeq AND x.IsRejected = 1)
        ) AS s ON s.ScreeningCode = t.ScreeningCode
        WHERE t.BatchId <= @BatchId
          AND EXISTS (SELECT s.PatientKey, s.FacilityKey, s.ScreeningType, s.ScreenedDate, s.IsPositive, s.FollowUpDate EXCEPT SELECT t.PatientKey, t.FacilityKey, t.ScreeningType, t.ScreenedDate, t.IsPositive, t.FollowUpDate);
        SET @Updated = @@ROWCOUNT;

        INSERT INTO clinic.Screening (ScreeningCode, PatientKey, FacilityKey, ScreeningType, ScreenedDate, IsPositive, FollowUpDate, BatchId)
        SELECT s.ScreeningCode, s.PatientKey, s.FacilityKey, s.ScreeningType, s.ScreenedDate, s.IsPositive, s.FollowUpDate, @BatchId
        FROM (
            SELECT v.ScreeningCode, p.PatientKey,
                   f.FacilityKey,
                   COALESCE(v.ScreeningType, 'Unknown') AS ScreeningType,
                   v.ScreenedDate,
                   v.IsPositive,
                   v.FollowUpDate
            FROM stg.vw_ClinicScreening AS v
            INNER JOIN clinic.Patient AS p ON p.PatientCode = v.PatientCode
            INNER JOIN dw.DimFacility AS f ON f.FacilityCode = v.FacilityCode
            WHERE NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x
                              WHERE x.BatchId = @BatchId AND x.EntityName = 'ClinicScreening' AND x.RecordSeq = v.RecordSeq AND x.IsRejected = 1)
        ) AS s
        WHERE NOT EXISTS (SELECT 1 FROM clinic.Screening AS t WHERE t.ScreeningCode = s.ScreeningCode);
        SET @Inserted = @@ROWCOUNT;

        COMMIT TRANSACTION;
        EXEC audit.usp_StepEnd @AuditKey = @AuditKey, @StepStatus = 'Succeeded', @RowsInserted = @Inserted, @RowsUpdated = @Updated;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        DECLARE @ErrorText nvarchar(4000) = CONCAT(N'Line ', ERROR_LINE(), N': ', ERROR_MESSAGE());
        EXEC audit.usp_StepEnd @AuditKey = @AuditKey, @StepStatus = 'Failed', @ErrorMessage = @ErrorText;
        THROW;
    END CATCH;
END;
GO
/* SurveyInvitation: check the extract, quarantine bad rows, then update and insert */
CREATE OR ALTER PROCEDURE etl.usp_LoadClinicSurveyInvitation
    @BatchId int
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    DECLARE @AuditKey bigint, @Inserted int = 0, @Updated int = 0;
    EXEC audit.usp_StepStart @BatchId = @BatchId, @StepName = 'usp_LoadClinicSurveyInvitation', @AuditKey = @AuditKey OUTPUT;
    BEGIN TRY
        BEGIN TRANSACTION;

        INSERT INTO audit.DataQualityException (BatchId, EntityName, RuleCode, RecordSeq, BusinessKey, IsRejected)
        SELECT @BatchId, 'ClinicSurveyInvitation', 'CLN-01', r.RecordSeq, r.InvitationCode, 1
        FROM (SELECT s.RecordSeq, s.InvitationCode, ROW_NUMBER() OVER (PARTITION BY s.InvitationCode ORDER BY s.RecordSeq) AS CopyNumber
              FROM stg.vw_ClinicSurveyInvitation AS s) AS r
        WHERE r.CopyNumber > 1;

        INSERT INTO audit.DataQualityException (BatchId, EntityName, RuleCode, RecordSeq, BusinessKey, IsRejected)
        SELECT @BatchId, 'ClinicSurveyInvitation', 'CLN-03', s.RecordSeq, s.InvitationCode, 1
        FROM stg.vw_ClinicSurveyInvitation AS s
        WHERE NOT EXISTS (SELECT 1 FROM dw.DimFacility AS d WHERE d.FacilityCode = s.FacilityCode)
          AND NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x WHERE x.BatchId = @BatchId AND x.EntityName = 'ClinicSurveyInvitation' AND x.RecordSeq = s.RecordSeq);

        INSERT INTO audit.DataQualityException (BatchId, EntityName, RuleCode, RecordSeq, BusinessKey, IsRejected)
        SELECT @BatchId, 'ClinicSurveyInvitation', 'CLN-03', s.RecordSeq, s.InvitationCode, 1
        FROM stg.vw_ClinicSurveyInvitation AS s
        WHERE NOT EXISTS (SELECT 1 FROM clinic.Service AS d WHERE d.ServiceCode = s.ServiceCode)
          AND NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x WHERE x.BatchId = @BatchId AND x.EntityName = 'ClinicSurveyInvitation' AND x.RecordSeq = s.RecordSeq);

        INSERT INTO audit.DataQualityException (BatchId, EntityName, RuleCode, RecordSeq, BusinessKey, IsRejected)
        SELECT @BatchId, 'ClinicSurveyInvitation', 'CLN-04', s.RecordSeq, s.InvitationCode, 1
        FROM stg.vw_ClinicSurveyInvitation AS s
        WHERE (s.SentWeek IS NULL OR s.SentWeek > CAST(SYSUTCDATETIME() AS date))
          AND NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x WHERE x.BatchId = @BatchId AND x.EntityName = 'ClinicSurveyInvitation' AND x.RecordSeq = s.RecordSeq);


        UPDATE t
        SET t.FacilityKey = s.FacilityKey,
            t.ServiceKey = s.ServiceKey,
            t.SurveyCode = s.SurveyCode,
            t.DeliveryMode = s.DeliveryMode,
            t.SurveyLanguage = s.SurveyLanguage,
            t.SentWeek = s.SentWeek,
            t.CompletedDate = s.CompletedDate,
            t.BatchId = @BatchId
        FROM clinic.SurveyInvitation AS t
        INNER JOIN (
            SELECT v.InvitationCode, f.FacilityKey,
                   sv.ServiceKey,
                   COALESCE(v.SurveyCode, 'Unknown') AS SurveyCode,
                   COALESCE(v.DeliveryMode, 'Unknown') AS DeliveryMode,
                   COALESCE(v.SurveyLanguage, 'Unknown') AS SurveyLanguage,
                   v.SentWeek,
                   v.CompletedDate
            FROM stg.vw_ClinicSurveyInvitation AS v
            INNER JOIN dw.DimFacility AS f ON f.FacilityCode = v.FacilityCode
            INNER JOIN clinic.Service AS sv ON sv.ServiceCode = v.ServiceCode
            WHERE NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x
                              WHERE x.BatchId = @BatchId AND x.EntityName = 'ClinicSurveyInvitation' AND x.RecordSeq = v.RecordSeq AND x.IsRejected = 1)
        ) AS s ON s.InvitationCode = t.InvitationCode
        WHERE t.BatchId <= @BatchId
          AND EXISTS (SELECT s.FacilityKey, s.ServiceKey, s.SurveyCode, s.DeliveryMode, s.SurveyLanguage, s.SentWeek, s.CompletedDate EXCEPT SELECT t.FacilityKey, t.ServiceKey, t.SurveyCode, t.DeliveryMode, t.SurveyLanguage, t.SentWeek, t.CompletedDate);
        SET @Updated = @@ROWCOUNT;

        INSERT INTO clinic.SurveyInvitation (InvitationCode, FacilityKey, ServiceKey, SurveyCode, DeliveryMode, SurveyLanguage, SentWeek, CompletedDate, BatchId)
        SELECT s.InvitationCode, s.FacilityKey, s.ServiceKey, s.SurveyCode, s.DeliveryMode, s.SurveyLanguage, s.SentWeek, s.CompletedDate, @BatchId
        FROM (
            SELECT v.InvitationCode, f.FacilityKey,
                   sv.ServiceKey,
                   COALESCE(v.SurveyCode, 'Unknown') AS SurveyCode,
                   COALESCE(v.DeliveryMode, 'Unknown') AS DeliveryMode,
                   COALESCE(v.SurveyLanguage, 'Unknown') AS SurveyLanguage,
                   v.SentWeek,
                   v.CompletedDate
            FROM stg.vw_ClinicSurveyInvitation AS v
            INNER JOIN dw.DimFacility AS f ON f.FacilityCode = v.FacilityCode
            INNER JOIN clinic.Service AS sv ON sv.ServiceCode = v.ServiceCode
            WHERE NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x
                              WHERE x.BatchId = @BatchId AND x.EntityName = 'ClinicSurveyInvitation' AND x.RecordSeq = v.RecordSeq AND x.IsRejected = 1)
        ) AS s
        WHERE NOT EXISTS (SELECT 1 FROM clinic.SurveyInvitation AS t WHERE t.InvitationCode = s.InvitationCode);
        SET @Inserted = @@ROWCOUNT;

        COMMIT TRANSACTION;
        EXEC audit.usp_StepEnd @AuditKey = @AuditKey, @StepStatus = 'Succeeded', @RowsInserted = @Inserted, @RowsUpdated = @Updated;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        DECLARE @ErrorText nvarchar(4000) = CONCAT(N'Line ', ERROR_LINE(), N': ', ERROR_MESSAGE());
        EXEC audit.usp_StepEnd @AuditKey = @AuditKey, @StepStatus = 'Failed', @ErrorMessage = @ErrorText;
        THROW;
    END CATCH;
END;
GO
/* SurveyAnswer: check the extract, quarantine bad rows, then update and insert */
CREATE OR ALTER PROCEDURE etl.usp_LoadClinicSurveyAnswer
    @BatchId int
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    DECLARE @AuditKey bigint, @Inserted int = 0, @Updated int = 0;
    EXEC audit.usp_StepStart @BatchId = @BatchId, @StepName = 'usp_LoadClinicSurveyAnswer', @AuditKey = @AuditKey OUTPUT;
    BEGIN TRY
        BEGIN TRANSACTION;

        INSERT INTO audit.DataQualityException (BatchId, EntityName, RuleCode, RecordSeq, BusinessKey, IsRejected)
        SELECT @BatchId, 'ClinicSurveyAnswer', 'CLN-01', r.RecordSeq, r.AnswerCode, 1
        FROM (SELECT s.RecordSeq, s.AnswerCode, ROW_NUMBER() OVER (PARTITION BY s.AnswerCode ORDER BY s.RecordSeq) AS CopyNumber
              FROM stg.vw_ClinicSurveyAnswer AS s) AS r
        WHERE r.CopyNumber > 1;

        INSERT INTO audit.DataQualityException (BatchId, EntityName, RuleCode, RecordSeq, BusinessKey, IsRejected)
        SELECT @BatchId, 'ClinicSurveyAnswer', 'CLN-08', s.RecordSeq, s.AnswerCode, 1
        FROM stg.vw_ClinicSurveyAnswer AS s
        WHERE NOT EXISTS (SELECT 1 FROM clinic.SurveyInvitation AS d WHERE d.InvitationCode = s.InvitationCode)
          AND NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x WHERE x.BatchId = @BatchId AND x.EntityName = 'ClinicSurveyAnswer' AND x.RecordSeq = s.RecordSeq);

        INSERT INTO audit.DataQualityException (BatchId, EntityName, RuleCode, RecordSeq, BusinessKey, IsRejected)
        SELECT @BatchId, 'ClinicSurveyAnswer', 'CLN-06', s.RecordSeq, s.AnswerCode, 1
        FROM stg.vw_ClinicSurveyAnswer AS s
        WHERE (s.Score IS NULL OR s.Score NOT BETWEEN 1 AND 5)
          AND NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x WHERE x.BatchId = @BatchId AND x.EntityName = 'ClinicSurveyAnswer' AND x.RecordSeq = s.RecordSeq);

        UPDATE t
        SET t.InvitationKey = s.InvitationKey,
            t.QuestionCode = s.QuestionCode,
            t.Score = s.Score,
            t.AnsweredDate = s.AnsweredDate,
            t.BatchId = @BatchId
        FROM clinic.SurveyAnswer AS t
        INNER JOIN (
            SELECT v.AnswerCode, i.InvitationKey,
                   COALESCE(v.QuestionCode, 'Unknown') AS QuestionCode,
                   v.Score,
                   v.AnsweredDate
            FROM stg.vw_ClinicSurveyAnswer AS v
            INNER JOIN clinic.SurveyInvitation AS i ON i.InvitationCode = v.InvitationCode
            WHERE NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x
                              WHERE x.BatchId = @BatchId AND x.EntityName = 'ClinicSurveyAnswer' AND x.RecordSeq = v.RecordSeq AND x.IsRejected = 1)
        ) AS s ON s.AnswerCode = t.AnswerCode
        WHERE t.BatchId <= @BatchId
          AND EXISTS (SELECT s.InvitationKey, s.QuestionCode, s.Score, s.AnsweredDate EXCEPT SELECT t.InvitationKey, t.QuestionCode, t.Score, t.AnsweredDate);
        SET @Updated = @@ROWCOUNT;

        INSERT INTO clinic.SurveyAnswer (AnswerCode, InvitationKey, QuestionCode, Score, AnsweredDate, BatchId)
        SELECT s.AnswerCode, s.InvitationKey, s.QuestionCode, s.Score, s.AnsweredDate, @BatchId
        FROM (
            SELECT v.AnswerCode, i.InvitationKey,
                   COALESCE(v.QuestionCode, 'Unknown') AS QuestionCode,
                   v.Score,
                   v.AnsweredDate
            FROM stg.vw_ClinicSurveyAnswer AS v
            INNER JOIN clinic.SurveyInvitation AS i ON i.InvitationCode = v.InvitationCode
            WHERE NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x
                              WHERE x.BatchId = @BatchId AND x.EntityName = 'ClinicSurveyAnswer' AND x.RecordSeq = v.RecordSeq AND x.IsRejected = 1)
        ) AS s
        WHERE NOT EXISTS (SELECT 1 FROM clinic.SurveyAnswer AS t WHERE t.AnswerCode = s.AnswerCode);
        SET @Inserted = @@ROWCOUNT;

        COMMIT TRANSACTION;
        EXEC audit.usp_StepEnd @AuditKey = @AuditKey, @StepStatus = 'Succeeded', @RowsInserted = @Inserted, @RowsUpdated = @Updated;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        DECLARE @ErrorText nvarchar(4000) = CONCAT(N'Line ', ERROR_LINE(), N': ', ERROR_MESSAGE());
        EXEC audit.usp_StepEnd @AuditKey = @AuditKey, @StepStatus = 'Failed', @ErrorMessage = @ErrorText;
        THROW;
    END CATCH;
END;
GO
/* Staffing: check the extract, quarantine bad rows, then update and insert */
CREATE OR ALTER PROCEDURE etl.usp_LoadClinicStaffing
    @BatchId int
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    DECLARE @AuditKey bigint, @Inserted int = 0, @Updated int = 0;
    EXEC audit.usp_StepStart @BatchId = @BatchId, @StepName = 'usp_LoadClinicStaffing', @AuditKey = @AuditKey OUTPUT;
    BEGIN TRY
        BEGIN TRANSACTION;

        INSERT INTO audit.DataQualityException (BatchId, EntityName, RuleCode, RecordSeq, BusinessKey, IsRejected)
        SELECT @BatchId, 'ClinicStaffing', 'CLN-01', r.RecordSeq, r.StaffingCode, 1
        FROM (SELECT s.RecordSeq, s.StaffingCode, ROW_NUMBER() OVER (PARTITION BY s.StaffingCode ORDER BY s.RecordSeq) AS CopyNumber
              FROM stg.vw_ClinicStaffing AS s) AS r
        WHERE r.CopyNumber > 1;

        INSERT INTO audit.DataQualityException (BatchId, EntityName, RuleCode, RecordSeq, BusinessKey, IsRejected)
        SELECT @BatchId, 'ClinicStaffing', 'CLN-03', s.RecordSeq, s.StaffingCode, 1
        FROM stg.vw_ClinicStaffing AS s
        WHERE NOT EXISTS (SELECT 1 FROM dw.DimFacility AS d WHERE d.FacilityCode = s.FacilityCode)
          AND NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x WHERE x.BatchId = @BatchId AND x.EntityName = 'ClinicStaffing' AND x.RecordSeq = s.RecordSeq);

        INSERT INTO audit.DataQualityException (BatchId, EntityName, RuleCode, RecordSeq, BusinessKey, IsRejected)
        SELECT @BatchId, 'ClinicStaffing', 'CLN-04', s.RecordSeq, s.StaffingCode, 1
        FROM stg.vw_ClinicStaffing AS s
        WHERE (s.MonthStart IS NULL OR s.MonthStart > CAST(SYSUTCDATETIME() AS date))
          AND NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x WHERE x.BatchId = @BatchId AND x.EntityName = 'ClinicStaffing' AND x.RecordSeq = s.RecordSeq);


        UPDATE t
        SET t.FacilityKey = s.FacilityKey,
            t.StaffRole = s.StaffRole,
            t.MonthStart = s.MonthStart,
            t.BudgetedFTE = s.BudgetedFTE,
            t.FilledFTE = s.FilledFTE,
            t.OvertimeHours = s.OvertimeHours,
            t.TrainingDue = s.TrainingDue,
            t.TrainingDone = s.TrainingDone,
            t.BatchId = @BatchId
        FROM clinic.Staffing AS t
        INNER JOIN (
            SELECT v.StaffingCode, f.FacilityKey,
                   COALESCE(v.StaffRole, 'Unknown') AS StaffRole,
                   v.MonthStart,
                   v.BudgetedFTE,
                   v.FilledFTE,
                   v.OvertimeHours,
                   v.TrainingDue,
                   v.TrainingDone
            FROM stg.vw_ClinicStaffing AS v
            INNER JOIN dw.DimFacility AS f ON f.FacilityCode = v.FacilityCode
            WHERE NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x
                              WHERE x.BatchId = @BatchId AND x.EntityName = 'ClinicStaffing' AND x.RecordSeq = v.RecordSeq AND x.IsRejected = 1)
        ) AS s ON s.StaffingCode = t.StaffingCode
        WHERE t.BatchId <= @BatchId
          AND EXISTS (SELECT s.FacilityKey, s.StaffRole, s.MonthStart, s.BudgetedFTE, s.FilledFTE, s.OvertimeHours, s.TrainingDue, s.TrainingDone EXCEPT SELECT t.FacilityKey, t.StaffRole, t.MonthStart, t.BudgetedFTE, t.FilledFTE, t.OvertimeHours, t.TrainingDue, t.TrainingDone);
        SET @Updated = @@ROWCOUNT;

        INSERT INTO clinic.Staffing (StaffingCode, FacilityKey, StaffRole, MonthStart, BudgetedFTE, FilledFTE, OvertimeHours, TrainingDue, TrainingDone, BatchId)
        SELECT s.StaffingCode, s.FacilityKey, s.StaffRole, s.MonthStart, s.BudgetedFTE, s.FilledFTE, s.OvertimeHours, s.TrainingDue, s.TrainingDone, @BatchId
        FROM (
            SELECT v.StaffingCode, f.FacilityKey,
                   COALESCE(v.StaffRole, 'Unknown') AS StaffRole,
                   v.MonthStart,
                   v.BudgetedFTE,
                   v.FilledFTE,
                   v.OvertimeHours,
                   v.TrainingDue,
                   v.TrainingDone
            FROM stg.vw_ClinicStaffing AS v
            INNER JOIN dw.DimFacility AS f ON f.FacilityCode = v.FacilityCode
            WHERE NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x
                              WHERE x.BatchId = @BatchId AND x.EntityName = 'ClinicStaffing' AND x.RecordSeq = v.RecordSeq AND x.IsRejected = 1)
        ) AS s
        WHERE NOT EXISTS (SELECT 1 FROM clinic.Staffing AS t WHERE t.StaffingCode = s.StaffingCode);
        SET @Inserted = @@ROWCOUNT;

        COMMIT TRANSACTION;
        EXEC audit.usp_StepEnd @AuditKey = @AuditKey, @StepStatus = 'Succeeded', @RowsInserted = @Inserted, @RowsUpdated = @Updated;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        DECLARE @ErrorText nvarchar(4000) = CONCAT(N'Line ', ERROR_LINE(), N': ', ERROR_MESSAGE());
        EXEC audit.usp_StepEnd @AuditKey = @AuditKey, @StepStatus = 'Failed', @ErrorMessage = @ErrorText;
        THROW;
    END CATCH;
END;
GO
/* Supply: check the extract, quarantine bad rows, then update and insert */
CREATE OR ALTER PROCEDURE etl.usp_LoadClinicSupply
    @BatchId int
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    DECLARE @AuditKey bigint, @Inserted int = 0, @Updated int = 0;
    EXEC audit.usp_StepStart @BatchId = @BatchId, @StepName = 'usp_LoadClinicSupply', @AuditKey = @AuditKey OUTPUT;
    BEGIN TRY
        BEGIN TRANSACTION;

        INSERT INTO audit.DataQualityException (BatchId, EntityName, RuleCode, RecordSeq, BusinessKey, IsRejected)
        SELECT @BatchId, 'ClinicSupply', 'CLN-01', r.RecordSeq, r.SupplyCode, 1
        FROM (SELECT s.RecordSeq, s.SupplyCode, ROW_NUMBER() OVER (PARTITION BY s.SupplyCode ORDER BY s.RecordSeq) AS CopyNumber
              FROM stg.vw_ClinicSupply AS s) AS r
        WHERE r.CopyNumber > 1;

        INSERT INTO audit.DataQualityException (BatchId, EntityName, RuleCode, RecordSeq, BusinessKey, IsRejected)
        SELECT @BatchId, 'ClinicSupply', 'CLN-03', s.RecordSeq, s.SupplyCode, 1
        FROM stg.vw_ClinicSupply AS s
        WHERE NOT EXISTS (SELECT 1 FROM dw.DimFacility AS d WHERE d.FacilityCode = s.FacilityCode)
          AND NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x WHERE x.BatchId = @BatchId AND x.EntityName = 'ClinicSupply' AND x.RecordSeq = s.RecordSeq);

        INSERT INTO audit.DataQualityException (BatchId, EntityName, RuleCode, RecordSeq, BusinessKey, IsRejected)
        SELECT @BatchId, 'ClinicSupply', 'CLN-04', s.RecordSeq, s.SupplyCode, 1
        FROM stg.vw_ClinicSupply AS s
        WHERE (s.MonthStart IS NULL OR s.MonthStart > CAST(SYSUTCDATETIME() AS date))
          AND NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x WHERE x.BatchId = @BatchId AND x.EntityName = 'ClinicSupply' AND x.RecordSeq = s.RecordSeq);


        UPDATE t
        SET t.FacilityKey = s.FacilityKey,
            t.ItemName = s.ItemName,
            t.MonthStart = s.MonthStart,
            t.UnitsUsed = s.UnitsUsed,
            t.UnitsOnHand = s.UnitsOnHand,
            t.DaysOutOfStock = s.DaysOutOfStock,
            t.BatchId = @BatchId
        FROM clinic.Supply AS t
        INNER JOIN (
            SELECT v.SupplyCode, f.FacilityKey,
                   COALESCE(v.ItemName, 'Unknown') AS ItemName,
                   v.MonthStart,
                   v.UnitsUsed,
                   v.UnitsOnHand,
                   v.DaysOutOfStock
            FROM stg.vw_ClinicSupply AS v
            INNER JOIN dw.DimFacility AS f ON f.FacilityCode = v.FacilityCode
            WHERE NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x
                              WHERE x.BatchId = @BatchId AND x.EntityName = 'ClinicSupply' AND x.RecordSeq = v.RecordSeq AND x.IsRejected = 1)
        ) AS s ON s.SupplyCode = t.SupplyCode
        WHERE t.BatchId <= @BatchId
          AND EXISTS (SELECT s.FacilityKey, s.ItemName, s.MonthStart, s.UnitsUsed, s.UnitsOnHand, s.DaysOutOfStock EXCEPT SELECT t.FacilityKey, t.ItemName, t.MonthStart, t.UnitsUsed, t.UnitsOnHand, t.DaysOutOfStock);
        SET @Updated = @@ROWCOUNT;

        INSERT INTO clinic.Supply (SupplyCode, FacilityKey, ItemName, MonthStart, UnitsUsed, UnitsOnHand, DaysOutOfStock, BatchId)
        SELECT s.SupplyCode, s.FacilityKey, s.ItemName, s.MonthStart, s.UnitsUsed, s.UnitsOnHand, s.DaysOutOfStock, @BatchId
        FROM (
            SELECT v.SupplyCode, f.FacilityKey,
                   COALESCE(v.ItemName, 'Unknown') AS ItemName,
                   v.MonthStart,
                   v.UnitsUsed,
                   v.UnitsOnHand,
                   v.DaysOutOfStock
            FROM stg.vw_ClinicSupply AS v
            INNER JOIN dw.DimFacility AS f ON f.FacilityCode = v.FacilityCode
            WHERE NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x
                              WHERE x.BatchId = @BatchId AND x.EntityName = 'ClinicSupply' AND x.RecordSeq = v.RecordSeq AND x.IsRejected = 1)
        ) AS s
        WHERE NOT EXISTS (SELECT 1 FROM clinic.Supply AS t WHERE t.SupplyCode = s.SupplyCode);
        SET @Inserted = @@ROWCOUNT;

        COMMIT TRANSACTION;
        EXEC audit.usp_StepEnd @AuditKey = @AuditKey, @StepStatus = 'Succeeded', @RowsInserted = @Inserted, @RowsUpdated = @Updated;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        DECLARE @ErrorText nvarchar(4000) = CONCAT(N'Line ', ERROR_LINE(), N': ', ERROR_MESSAGE());
        EXEC audit.usp_StepEnd @AuditKey = @AuditKey, @StepStatus = 'Failed', @ErrorMessage = @ErrorText;
        THROW;
    END CATCH;
END;
GO
/* InterfaceDay: check the extract, quarantine bad rows, then update and insert */
CREATE OR ALTER PROCEDURE etl.usp_LoadClinicInterfaceDay
    @BatchId int
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    DECLARE @AuditKey bigint, @Inserted int = 0, @Updated int = 0;
    EXEC audit.usp_StepStart @BatchId = @BatchId, @StepName = 'usp_LoadClinicInterfaceDay', @AuditKey = @AuditKey OUTPUT;
    BEGIN TRY
        BEGIN TRANSACTION;

        INSERT INTO audit.DataQualityException (BatchId, EntityName, RuleCode, RecordSeq, BusinessKey, IsRejected)
        SELECT @BatchId, 'ClinicInterfaceDay', 'CLN-01', r.RecordSeq, r.InterfaceDayCode, 1
        FROM (SELECT s.RecordSeq, s.InterfaceDayCode, ROW_NUMBER() OVER (PARTITION BY s.InterfaceDayCode ORDER BY s.RecordSeq) AS CopyNumber
              FROM stg.vw_ClinicInterfaceDay AS s) AS r
        WHERE r.CopyNumber > 1;

        INSERT INTO audit.DataQualityException (BatchId, EntityName, RuleCode, RecordSeq, BusinessKey, IsRejected)
        SELECT @BatchId, 'ClinicInterfaceDay', 'CLN-04', s.RecordSeq, s.InterfaceDayCode, 1
        FROM stg.vw_ClinicInterfaceDay AS s
        WHERE (s.MessageDate IS NULL OR s.MessageDate > CAST(SYSUTCDATETIME() AS date))
          AND NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x WHERE x.BatchId = @BatchId AND x.EntityName = 'ClinicInterfaceDay' AND x.RecordSeq = s.RecordSeq);


        UPDATE t
        SET t.InterfaceName = s.InterfaceName,
            t.MessageDate = s.MessageDate,
            t.MessagesExpected = s.MessagesExpected,
            t.MessagesReceived = s.MessagesReceived,
            t.MessagesAccepted = s.MessagesAccepted,
            t.AverageDelayMinutes = s.AverageDelayMinutes,
            t.BatchId = @BatchId
        FROM clinic.InterfaceDay AS t
        INNER JOIN (
            SELECT v.InterfaceDayCode, COALESCE(v.InterfaceName, 'Unknown') AS InterfaceName,
                   v.MessageDate,
                   v.MessagesExpected,
                   v.MessagesReceived,
                   v.MessagesAccepted,
                   v.AverageDelayMinutes
            FROM stg.vw_ClinicInterfaceDay AS v
            WHERE NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x
                              WHERE x.BatchId = @BatchId AND x.EntityName = 'ClinicInterfaceDay' AND x.RecordSeq = v.RecordSeq AND x.IsRejected = 1)
        ) AS s ON s.InterfaceDayCode = t.InterfaceDayCode
        WHERE t.BatchId <= @BatchId
          AND EXISTS (SELECT s.InterfaceName, s.MessageDate, s.MessagesExpected, s.MessagesReceived, s.MessagesAccepted, s.AverageDelayMinutes EXCEPT SELECT t.InterfaceName, t.MessageDate, t.MessagesExpected, t.MessagesReceived, t.MessagesAccepted, t.AverageDelayMinutes);
        SET @Updated = @@ROWCOUNT;

        INSERT INTO clinic.InterfaceDay (InterfaceDayCode, InterfaceName, MessageDate, MessagesExpected, MessagesReceived, MessagesAccepted, AverageDelayMinutes, BatchId)
        SELECT s.InterfaceDayCode, s.InterfaceName, s.MessageDate, s.MessagesExpected, s.MessagesReceived, s.MessagesAccepted, s.AverageDelayMinutes, @BatchId
        FROM (
            SELECT v.InterfaceDayCode, COALESCE(v.InterfaceName, 'Unknown') AS InterfaceName,
                   v.MessageDate,
                   v.MessagesExpected,
                   v.MessagesReceived,
                   v.MessagesAccepted,
                   v.AverageDelayMinutes
            FROM stg.vw_ClinicInterfaceDay AS v
            WHERE NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x
                              WHERE x.BatchId = @BatchId AND x.EntityName = 'ClinicInterfaceDay' AND x.RecordSeq = v.RecordSeq AND x.IsRejected = 1)
        ) AS s
        WHERE NOT EXISTS (SELECT 1 FROM clinic.InterfaceDay AS t WHERE t.InterfaceDayCode = s.InterfaceDayCode);
        SET @Inserted = @@ROWCOUNT;

        COMMIT TRANSACTION;
        EXEC audit.usp_StepEnd @AuditKey = @AuditKey, @StepStatus = 'Succeeded', @RowsInserted = @Inserted, @RowsUpdated = @Updated;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        DECLARE @ErrorText nvarchar(4000) = CONCAT(N'Line ', ERROR_LINE(), N': ', ERROR_MESSAGE());
        EXEC audit.usp_StepEnd @AuditKey = @AuditKey, @StepStatus = 'Failed', @ErrorMessage = @ErrorText;
        THROW;
    END CATCH;
END;
GO
/* Funding: check the extract, quarantine bad rows, then update and insert */
CREATE OR ALTER PROCEDURE etl.usp_LoadClinicFunding
    @BatchId int
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    DECLARE @AuditKey bigint, @Inserted int = 0, @Updated int = 0;
    EXEC audit.usp_StepStart @BatchId = @BatchId, @StepName = 'usp_LoadClinicFunding', @AuditKey = @AuditKey OUTPUT;
    BEGIN TRY
        BEGIN TRANSACTION;

        INSERT INTO audit.DataQualityException (BatchId, EntityName, RuleCode, RecordSeq, BusinessKey, IsRejected)
        SELECT @BatchId, 'ClinicFunding', 'CLN-01', r.RecordSeq, r.FundingCode, 1
        FROM (SELECT s.RecordSeq, s.FundingCode, ROW_NUMBER() OVER (PARTITION BY s.FundingCode ORDER BY s.RecordSeq) AS CopyNumber
              FROM stg.vw_ClinicFunding AS s) AS r
        WHERE r.CopyNumber > 1;

        INSERT INTO audit.DataQualityException (BatchId, EntityName, RuleCode, RecordSeq, BusinessKey, IsRejected)
        SELECT @BatchId, 'ClinicFunding', 'CLN-04', s.RecordSeq, s.FundingCode, 1
        FROM stg.vw_ClinicFunding AS s
        WHERE (s.MonthStart IS NULL OR s.MonthStart > CAST(SYSUTCDATETIME() AS date))
          AND NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x WHERE x.BatchId = @BatchId AND x.EntityName = 'ClinicFunding' AND x.RecordSeq = s.RecordSeq);


        UPDATE t
        SET t.FundName = s.FundName,
            t.MonthStart = s.MonthStart,
            t.BudgetAmount = s.BudgetAmount,
            t.SpentAmount = s.SpentAmount,
            t.BatchId = @BatchId
        FROM clinic.Funding AS t
        INNER JOIN (
            SELECT v.FundingCode, COALESCE(v.FundName, 'Unknown') AS FundName,
                   v.MonthStart,
                   v.BudgetAmount,
                   v.SpentAmount
            FROM stg.vw_ClinicFunding AS v
            WHERE NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x
                              WHERE x.BatchId = @BatchId AND x.EntityName = 'ClinicFunding' AND x.RecordSeq = v.RecordSeq AND x.IsRejected = 1)
        ) AS s ON s.FundingCode = t.FundingCode
        WHERE t.BatchId <= @BatchId
          AND EXISTS (SELECT s.FundName, s.MonthStart, s.BudgetAmount, s.SpentAmount EXCEPT SELECT t.FundName, t.MonthStart, t.BudgetAmount, t.SpentAmount);
        SET @Updated = @@ROWCOUNT;

        INSERT INTO clinic.Funding (FundingCode, FundName, MonthStart, BudgetAmount, SpentAmount, BatchId)
        SELECT s.FundingCode, s.FundName, s.MonthStart, s.BudgetAmount, s.SpentAmount, @BatchId
        FROM (
            SELECT v.FundingCode, COALESCE(v.FundName, 'Unknown') AS FundName,
                   v.MonthStart,
                   v.BudgetAmount,
                   v.SpentAmount
            FROM stg.vw_ClinicFunding AS v
            WHERE NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x
                              WHERE x.BatchId = @BatchId AND x.EntityName = 'ClinicFunding' AND x.RecordSeq = v.RecordSeq AND x.IsRejected = 1)
        ) AS s
        WHERE NOT EXISTS (SELECT 1 FROM clinic.Funding AS t WHERE t.FundingCode = s.FundingCode);
        SET @Inserted = @@ROWCOUNT;

        COMMIT TRANSACTION;
        EXEC audit.usp_StepEnd @AuditKey = @AuditKey, @StepStatus = 'Succeeded', @RowsInserted = @Inserted, @RowsUpdated = @Updated;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        DECLARE @ErrorText nvarchar(4000) = CONCAT(N'Line ', ERROR_LINE(), N': ', ERROR_MESSAGE());
        EXEC audit.usp_StepEnd @AuditKey = @AuditKey, @StepStatus = 'Failed', @ErrorMessage = @ErrorText;
        THROW;
    END CATCH;
END;
GO
/* One scorecard row per clinic rule */
CREATE OR ALTER PROCEDURE etl.usp_SummarizeClinicQuality
    @BatchId int
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    DECLARE @AuditKey bigint, @Inserted int = 0, @Updated int = 0;
    EXEC audit.usp_StepStart @BatchId = @BatchId, @StepName = 'usp_SummarizeClinicQuality', @AuditKey = @AuditKey OUTPUT;
    BEGIN TRY
        BEGIN TRANSACTION;

        INSERT INTO audit.AuditDataQuality (BatchId, RuleCode, RecordsTested, RecordsFailed, FailureRatePct, RuleStatus)
        SELECT @BatchId, r.RuleCode, n.RecordsTested, COALESCE(f.RecordsFailed, 0),
               CAST(100.0 * COALESCE(f.RecordsFailed, 0) / NULLIF(n.RecordsTested, 0) AS decimal(7,3)),
               CASE WHEN COALESCE(f.RecordsFailed, 0) = 0 THEN 'Pass'
                    WHEN 100.0 * f.RecordsFailed / NULLIF(n.RecordsTested, 0) <= r.ThresholdPct THEN 'Within'
                    ELSE 'Breach' END
        FROM gov.DataQualityRule AS r
        INNER JOIN (
            SELECT u.RuleCode, SUM(u.RowsTested) AS RecordsTested
            FROM (
                SELECT 'CLN-01' AS RuleCode, COUNT(*) AS RowsTested FROM stg.ClinicPatient
                UNION ALL SELECT 'CLN-01' AS RuleCode, COUNT(*) AS RowsTested FROM stg.ClinicAppointment
                UNION ALL SELECT 'CLN-01' AS RuleCode, COUNT(*) AS RowsTested FROM stg.ClinicInfectionTest
                UNION ALL SELECT 'CLN-01' AS RuleCode, COUNT(*) AS RowsTested FROM stg.ClinicPrevention
                UNION ALL SELECT 'CLN-01' AS RuleCode, COUNT(*) AS RowsTested FROM stg.ClinicHivCare
                UNION ALL SELECT 'CLN-01' AS RuleCode, COUNT(*) AS RowsTested FROM stg.ClinicPartnerService
                UNION ALL SELECT 'CLN-01' AS RuleCode, COUNT(*) AS RowsTested FROM stg.ClinicReproductive
                UNION ALL SELECT 'CLN-01' AS RuleCode, COUNT(*) AS RowsTested FROM stg.ClinicPregnancy
                UNION ALL SELECT 'CLN-01' AS RuleCode, COUNT(*) AS RowsTested FROM stg.ClinicChildHealth
                UNION ALL SELECT 'CLN-01' AS RuleCode, COUNT(*) AS RowsTested FROM stg.ClinicDental
                UNION ALL SELECT 'CLN-01' AS RuleCode, COUNT(*) AS RowsTested FROM stg.ClinicImmunization
                UNION ALL SELECT 'CLN-01' AS RuleCode, COUNT(*) AS RowsTested FROM stg.ClinicScreening
                UNION ALL SELECT 'CLN-01' AS RuleCode, COUNT(*) AS RowsTested FROM stg.ClinicSurveyInvitation
                UNION ALL SELECT 'CLN-01' AS RuleCode, COUNT(*) AS RowsTested FROM stg.ClinicSurveyAnswer
                UNION ALL SELECT 'CLN-01' AS RuleCode, COUNT(*) AS RowsTested FROM stg.ClinicStaffing
                UNION ALL SELECT 'CLN-01' AS RuleCode, COUNT(*) AS RowsTested FROM stg.ClinicSupply
                UNION ALL SELECT 'CLN-01' AS RuleCode, COUNT(*) AS RowsTested FROM stg.ClinicInterfaceDay
                UNION ALL SELECT 'CLN-01' AS RuleCode, COUNT(*) AS RowsTested FROM stg.ClinicFunding
                UNION ALL SELECT 'CLN-02' AS RuleCode, COUNT(*) AS RowsTested FROM stg.ClinicAppointment
                UNION ALL SELECT 'CLN-02' AS RuleCode, COUNT(*) AS RowsTested FROM stg.ClinicInfectionTest
                UNION ALL SELECT 'CLN-02' AS RuleCode, COUNT(*) AS RowsTested FROM stg.ClinicPrevention
                UNION ALL SELECT 'CLN-02' AS RuleCode, COUNT(*) AS RowsTested FROM stg.ClinicHivCare
                UNION ALL SELECT 'CLN-02' AS RuleCode, COUNT(*) AS RowsTested FROM stg.ClinicReproductive
                UNION ALL SELECT 'CLN-02' AS RuleCode, COUNT(*) AS RowsTested FROM stg.ClinicPregnancy
                UNION ALL SELECT 'CLN-02' AS RuleCode, COUNT(*) AS RowsTested FROM stg.ClinicChildHealth
                UNION ALL SELECT 'CLN-02' AS RuleCode, COUNT(*) AS RowsTested FROM stg.ClinicDental
                UNION ALL SELECT 'CLN-02' AS RuleCode, COUNT(*) AS RowsTested FROM stg.ClinicImmunization
                UNION ALL SELECT 'CLN-02' AS RuleCode, COUNT(*) AS RowsTested FROM stg.ClinicScreening
                UNION ALL SELECT 'CLN-03' AS RuleCode, COUNT(*) AS RowsTested FROM stg.ClinicAppointment
                UNION ALL SELECT 'CLN-03' AS RuleCode, COUNT(*) AS RowsTested FROM stg.ClinicInfectionTest
                UNION ALL SELECT 'CLN-03' AS RuleCode, COUNT(*) AS RowsTested FROM stg.ClinicPrevention
                UNION ALL SELECT 'CLN-03' AS RuleCode, COUNT(*) AS RowsTested FROM stg.ClinicHivCare
                UNION ALL SELECT 'CLN-03' AS RuleCode, COUNT(*) AS RowsTested FROM stg.ClinicPartnerService
                UNION ALL SELECT 'CLN-03' AS RuleCode, COUNT(*) AS RowsTested FROM stg.ClinicReproductive
                UNION ALL SELECT 'CLN-03' AS RuleCode, COUNT(*) AS RowsTested FROM stg.ClinicPregnancy
                UNION ALL SELECT 'CLN-03' AS RuleCode, COUNT(*) AS RowsTested FROM stg.ClinicChildHealth
                UNION ALL SELECT 'CLN-03' AS RuleCode, COUNT(*) AS RowsTested FROM stg.ClinicDental
                UNION ALL SELECT 'CLN-03' AS RuleCode, COUNT(*) AS RowsTested FROM stg.ClinicImmunization
                UNION ALL SELECT 'CLN-03' AS RuleCode, COUNT(*) AS RowsTested FROM stg.ClinicScreening
                UNION ALL SELECT 'CLN-03' AS RuleCode, COUNT(*) AS RowsTested FROM stg.ClinicSurveyInvitation
                UNION ALL SELECT 'CLN-03' AS RuleCode, COUNT(*) AS RowsTested FROM stg.ClinicStaffing
                UNION ALL SELECT 'CLN-03' AS RuleCode, COUNT(*) AS RowsTested FROM stg.ClinicSupply
                UNION ALL SELECT 'CLN-04' AS RuleCode, COUNT(*) AS RowsTested FROM stg.ClinicAppointment
                UNION ALL SELECT 'CLN-04' AS RuleCode, COUNT(*) AS RowsTested FROM stg.ClinicInfectionTest
                UNION ALL SELECT 'CLN-04' AS RuleCode, COUNT(*) AS RowsTested FROM stg.ClinicPrevention
                UNION ALL SELECT 'CLN-04' AS RuleCode, COUNT(*) AS RowsTested FROM stg.ClinicHivCare
                UNION ALL SELECT 'CLN-04' AS RuleCode, COUNT(*) AS RowsTested FROM stg.ClinicPartnerService
                UNION ALL SELECT 'CLN-04' AS RuleCode, COUNT(*) AS RowsTested FROM stg.ClinicReproductive
                UNION ALL SELECT 'CLN-04' AS RuleCode, COUNT(*) AS RowsTested FROM stg.ClinicPregnancy
                UNION ALL SELECT 'CLN-04' AS RuleCode, COUNT(*) AS RowsTested FROM stg.ClinicChildHealth
                UNION ALL SELECT 'CLN-04' AS RuleCode, COUNT(*) AS RowsTested FROM stg.ClinicDental
                UNION ALL SELECT 'CLN-04' AS RuleCode, COUNT(*) AS RowsTested FROM stg.ClinicImmunization
                UNION ALL SELECT 'CLN-04' AS RuleCode, COUNT(*) AS RowsTested FROM stg.ClinicScreening
                UNION ALL SELECT 'CLN-04' AS RuleCode, COUNT(*) AS RowsTested FROM stg.ClinicSurveyInvitation
                UNION ALL SELECT 'CLN-04' AS RuleCode, COUNT(*) AS RowsTested FROM stg.ClinicStaffing
                UNION ALL SELECT 'CLN-04' AS RuleCode, COUNT(*) AS RowsTested FROM stg.ClinicSupply
                UNION ALL SELECT 'CLN-04' AS RuleCode, COUNT(*) AS RowsTested FROM stg.ClinicInterfaceDay
                UNION ALL SELECT 'CLN-04' AS RuleCode, COUNT(*) AS RowsTested FROM stg.ClinicFunding
                UNION ALL SELECT 'CLN-05' AS RuleCode, COUNT(*) AS RowsTested FROM stg.ClinicAppointment
                UNION ALL SELECT 'CLN-06' AS RuleCode, COUNT(*) AS RowsTested FROM stg.ClinicSurveyAnswer
                UNION ALL SELECT 'CLN-07' AS RuleCode, COUNT(*) AS RowsTested FROM stg.ClinicInfectionTest
                UNION ALL SELECT 'CLN-08' AS RuleCode, COUNT(*) AS RowsTested FROM stg.ClinicSurveyAnswer
                UNION ALL SELECT 'CLN-09' AS RuleCode, COUNT(*) AS RowsTested FROM stg.ClinicPatient
                UNION ALL SELECT 'CLN-10' AS RuleCode, COUNT(*) AS RowsTested FROM stg.ClinicPatient
            ) AS u
            GROUP BY u.RuleCode
        ) AS n ON n.RuleCode = r.RuleCode
        LEFT JOIN (
            SELECT x.RuleCode, COUNT(*) AS RecordsFailed
            FROM audit.DataQualityException AS x
            WHERE x.BatchId = @BatchId
            GROUP BY x.RuleCode
        ) AS f ON f.RuleCode = r.RuleCode
        WHERE n.RecordsTested > 0;
        SET @Inserted = @@ROWCOUNT;

        COMMIT TRANSACTION;
        EXEC audit.usp_StepEnd @AuditKey = @AuditKey, @StepStatus = 'Succeeded', @RowsInserted = @Inserted, @RowsUpdated = @Updated;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        DECLARE @ErrorText nvarchar(4000) = CONCAT(N'Line ', ERROR_LINE(), N': ', ERROR_MESSAGE());
        EXEC audit.usp_StepEnd @AuditKey = @AuditKey, @StepStatus = 'Failed', @ErrorMessage = @ErrorText;
        THROW;
    END CATCH;
END;
GO
/* Runs every step in order. Shares the load lock with etl.usp_RunBatch. */
CREATE OR ALTER PROCEDURE etl.usp_RunClinicBatch
    @BatchId int
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    IF @BatchId IS NULL OR @BatchId < 101
        THROW 50023, 'Clinic batches use numbers from 101 up.', 1;
    IF NOT EXISTS (SELECT 1 FROM stg.ClinicAppointment)
        THROW 50021, 'Staging is empty. Run etl.usp_LoadClinicStaging first.', 1;
    IF NOT EXISTS (SELECT 1 FROM dw.DimFacility WHERE FacilityCode = 'F04')
        THROW 50024, 'Load the core batches first: this module uses their facilities and areas.', 1;
    DECLARE @LockResult int;
    EXEC @LockResult = sys.sp_getapplock @Resource = N'HI360_ETL', @LockMode = N'Exclusive', @LockOwner = N'Session', @LockTimeout = 0;
    IF @LockResult < 0
        THROW 50022, 'Another Health Intelligence 360 load is already running.', 1;
    BEGIN TRY
        EXEC etl.usp_LoadClinicPatient @BatchId = @BatchId;
        EXEC etl.usp_LoadClinicAppointment @BatchId = @BatchId;
        EXEC etl.usp_LoadClinicInfectionTest @BatchId = @BatchId;
        EXEC etl.usp_LoadClinicPrevention @BatchId = @BatchId;
        EXEC etl.usp_LoadClinicHivCare @BatchId = @BatchId;
        EXEC etl.usp_LoadClinicPartnerService @BatchId = @BatchId;
        EXEC etl.usp_LoadClinicReproductive @BatchId = @BatchId;
        EXEC etl.usp_LoadClinicPregnancy @BatchId = @BatchId;
        EXEC etl.usp_LoadClinicChildHealth @BatchId = @BatchId;
        EXEC etl.usp_LoadClinicDental @BatchId = @BatchId;
        EXEC etl.usp_LoadClinicImmunization @BatchId = @BatchId;
        EXEC etl.usp_LoadClinicScreening @BatchId = @BatchId;
        EXEC etl.usp_LoadClinicSurveyInvitation @BatchId = @BatchId;
        EXEC etl.usp_LoadClinicSurveyAnswer @BatchId = @BatchId;
        EXEC etl.usp_LoadClinicStaffing @BatchId = @BatchId;
        EXEC etl.usp_LoadClinicSupply @BatchId = @BatchId;
        EXEC etl.usp_LoadClinicInterfaceDay @BatchId = @BatchId;
        EXEC etl.usp_LoadClinicFunding @BatchId = @BatchId;
        EXEC etl.usp_SummarizeClinicQuality @BatchId = @BatchId;
        EXEC sys.sp_releaseapplock @Resource = N'HI360_ETL', @LockOwner = N'Session';
    END TRY
    BEGIN CATCH
        EXEC sys.sp_releaseapplock @Resource = N'HI360_ETL', @LockOwner = N'Session';
        THROW;
    END CATCH;
END;
GO
PRINT '12 complete: clinic load procedures are ready.';
GO
