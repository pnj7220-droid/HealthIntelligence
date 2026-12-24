/*==============================================================================
  Health Intelligence 360  |  05_etl_procedures.sql
  Purpose : Validate staging data, load dimensions and facts, record every step.
  Safe to rerun: yes (CREATE OR ALTER). Loading the same batch twice adds nothing.

  Every load procedure follows the same frame:
    1. log "Running" in audit.AuditETL
    2. do the work inside one transaction
    3. on success, commit and log row counts
    4. on failure, roll back, log the error text, and rethrow so the caller stops

  Entry point:  EXEC etl.usp_RunBatch @BatchId = 1;
==============================================================================*/
USE HealthIntelligence360;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO
CREATE OR ALTER PROCEDURE audit.usp_StepStart
    @BatchId  int,
    @StepName varchar(100),
    @AuditKey bigint OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    INSERT INTO audit.AuditETL (BatchId, StepName, StepStatus) VALUES (@BatchId, @StepName, 'Running');
    SET @AuditKey = SCOPE_IDENTITY();
END;
GO
CREATE OR ALTER PROCEDURE audit.usp_StepEnd
    @AuditKey     bigint,
    @StepStatus   varchar(10),
    @RowsInserted int = NULL,
    @RowsUpdated  int = NULL,
    @ErrorMessage nvarchar(4000) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE audit.AuditETL
    SET StepStatus = @StepStatus, EndedAt = SYSUTCDATETIME(),
        RowsInserted = @RowsInserted, RowsUpdated = @RowsUpdated, ErrorMessage = @ErrorMessage
    WHERE AuditKey = @AuditKey;
END;
GO
/* Geography, type 1: corrections overwrite. The EXCEPT test is a NULL-safe "did anything change" check. */
CREATE OR ALTER PROCEDURE etl.usp_LoadDimGeography
    @BatchId int
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    DECLARE @AuditKey bigint, @Inserted int = 0, @Updated int = 0;
    EXEC audit.usp_StepStart @BatchId = @BatchId, @StepName = 'usp_LoadDimGeography', @AuditKey = @AuditKey OUTPUT;
    BEGIN TRY
        BEGIN TRANSACTION;

        UPDATE t
        SET t.AreaName = s.AreaName,
            t.RegionName = s.RegionName,
            t.RuralUrban = s.RuralUrban,
            t.DeprivationQuintile = s.DeprivationQuintile,
            t.CentroidLongitude = s.CentroidLongitude,
            t.CentroidLatitude = s.CentroidLatitude
        FROM dw.DimGeography AS t
        INNER JOIN (
            SELECT v.AreaCode AS AreaCode,
                   v.AreaName AS AreaName,
                   v.RegionName AS RegionName,
                   v.RuralUrban AS RuralUrban,
                   v.DeprivationQuintile AS DeprivationQuintile,
                   v.CentroidLongitude AS CentroidLongitude,
                   v.CentroidLatitude AS CentroidLatitude
            FROM stg.vw_Geography AS v
            WHERE v.AreaCode IS NOT NULL
        ) AS s ON s.AreaCode = t.AreaCode
        WHERE EXISTS (SELECT s.AreaName, s.RegionName, s.RuralUrban, s.DeprivationQuintile, s.CentroidLongitude, s.CentroidLatitude EXCEPT SELECT t.AreaName, t.RegionName, t.RuralUrban, t.DeprivationQuintile, t.CentroidLongitude, t.CentroidLatitude);
        SET @Updated = @@ROWCOUNT;

        INSERT INTO dw.DimGeography (AreaCode, AreaName, RegionName, RuralUrban, DeprivationQuintile, CentroidLongitude, CentroidLatitude)
        SELECT s.AreaCode, s.AreaName, s.RegionName, s.RuralUrban, s.DeprivationQuintile, s.CentroidLongitude, s.CentroidLatitude
        FROM (
            SELECT v.AreaCode AS AreaCode,
                   v.AreaName AS AreaName,
                   v.RegionName AS RegionName,
                   v.RuralUrban AS RuralUrban,
                   v.DeprivationQuintile AS DeprivationQuintile,
                   v.CentroidLongitude AS CentroidLongitude,
                   v.CentroidLatitude AS CentroidLatitude
            FROM stg.vw_Geography AS v
            WHERE v.AreaCode IS NOT NULL
        ) AS s
        WHERE NOT EXISTS (SELECT 1 FROM dw.DimGeography AS t WHERE t.AreaCode = s.AreaCode);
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
/* Facility, type 1 */
CREATE OR ALTER PROCEDURE etl.usp_LoadDimFacility
    @BatchId int
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    DECLARE @AuditKey bigint, @Inserted int = 0, @Updated int = 0;
    EXEC audit.usp_StepStart @BatchId = @BatchId, @StepName = 'usp_LoadDimFacility', @AuditKey = @AuditKey OUTPUT;
    BEGIN TRY
        BEGIN TRANSACTION;

        UPDATE t
        SET t.FacilityName = s.FacilityName,
            t.FacilityType = s.FacilityType,
            t.AreaKey = s.AreaKey,
            t.OpenDate = s.OpenDate,
            t.MonthlyCapacity = s.MonthlyCapacity
        FROM dw.DimFacility AS t
        INNER JOIN (
            SELECT v.FacilityCode AS FacilityCode,
                   v.FacilityName AS FacilityName,
                   v.FacilityType AS FacilityType,
                   COALESCE(a.AreaKey, -1) AS AreaKey,
                   v.OpenDate AS OpenDate,
                   v.MonthlyCapacity AS MonthlyCapacity
            FROM stg.vw_Facility AS v
            LEFT JOIN dw.DimGeography AS a ON a.AreaCode = v.AreaCode
            WHERE v.FacilityCode IS NOT NULL
        ) AS s ON s.FacilityCode = t.FacilityCode
        WHERE EXISTS (SELECT s.FacilityName, s.FacilityType, s.AreaKey, s.OpenDate, s.MonthlyCapacity EXCEPT SELECT t.FacilityName, t.FacilityType, t.AreaKey, t.OpenDate, t.MonthlyCapacity);
        SET @Updated = @@ROWCOUNT;

        INSERT INTO dw.DimFacility (FacilityCode, FacilityName, FacilityType, AreaKey, OpenDate, MonthlyCapacity)
        SELECT s.FacilityCode, s.FacilityName, s.FacilityType, s.AreaKey, s.OpenDate, s.MonthlyCapacity
        FROM (
            SELECT v.FacilityCode AS FacilityCode,
                   v.FacilityName AS FacilityName,
                   v.FacilityType AS FacilityType,
                   COALESCE(a.AreaKey, -1) AS AreaKey,
                   v.OpenDate AS OpenDate,
                   v.MonthlyCapacity AS MonthlyCapacity
            FROM stg.vw_Facility AS v
            LEFT JOIN dw.DimGeography AS a ON a.AreaCode = v.AreaCode
            WHERE v.FacilityCode IS NOT NULL
        ) AS s
        WHERE NOT EXISTS (SELECT 1 FROM dw.DimFacility AS t WHERE t.FacilityCode = s.FacilityCode);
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
/* Provider, type 1 */
CREATE OR ALTER PROCEDURE etl.usp_LoadDimProvider
    @BatchId int
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    DECLARE @AuditKey bigint, @Inserted int = 0, @Updated int = 0;
    EXEC audit.usp_StepStart @BatchId = @BatchId, @StepName = 'usp_LoadDimProvider', @AuditKey = @AuditKey OUTPUT;
    BEGIN TRY
        BEGIN TRANSACTION;

        UPDATE t
        SET t.ProviderRole = s.ProviderRole,
            t.FacilityKey = s.FacilityKey
        FROM dw.DimProvider AS t
        INNER JOIN (
            SELECT v.ProviderCode AS ProviderCode,
                   COALESCE(v.ProviderRole, 'Unknown') AS ProviderRole,
                   COALESCE(f.FacilityKey, -1) AS FacilityKey
            FROM stg.vw_Provider AS v
            LEFT JOIN dw.DimFacility AS f ON f.FacilityCode = v.FacilityCode
            WHERE v.ProviderCode IS NOT NULL
        ) AS s ON s.ProviderCode = t.ProviderCode
        WHERE EXISTS (SELECT s.ProviderRole, s.FacilityKey EXCEPT SELECT t.ProviderRole, t.FacilityKey);
        SET @Updated = @@ROWCOUNT;

        INSERT INTO dw.DimProvider (ProviderCode, ProviderRole, FacilityKey)
        SELECT s.ProviderCode, s.ProviderRole, s.FacilityKey
        FROM (
            SELECT v.ProviderCode AS ProviderCode,
                   COALESCE(v.ProviderRole, 'Unknown') AS ProviderRole,
                   COALESCE(f.FacilityKey, -1) AS FacilityKey
            FROM stg.vw_Provider AS v
            LEFT JOIN dw.DimFacility AS f ON f.FacilityCode = v.FacilityCode
            WHERE v.ProviderCode IS NOT NULL
        ) AS s
        WHERE NOT EXISTS (SELECT 1 FROM dw.DimProvider AS t WHERE t.ProviderCode = s.ProviderCode);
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
/* Condition, type 1 */
CREATE OR ALTER PROCEDURE etl.usp_LoadDimCondition
    @BatchId int
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    DECLARE @AuditKey bigint, @Inserted int = 0, @Updated int = 0;
    EXEC audit.usp_StepStart @BatchId = @BatchId, @StepName = 'usp_LoadDimCondition', @AuditKey = @AuditKey OUTPUT;
    BEGIN TRY
        BEGIN TRANSACTION;

        UPDATE t
        SET t.ConditionName = s.ConditionName,
            t.ConditionGroup = s.ConditionGroup,
            t.ICD10Code = s.ICD10Code,
            t.IsReportable = s.IsReportable,
            t.TargetTurnaroundDays = s.TargetTurnaroundDays
        FROM dw.DimCondition AS t
        INNER JOIN (
            SELECT v.ConditionCode AS ConditionCode,
                   v.ConditionName AS ConditionName,
                   v.ConditionGroup AS ConditionGroup,
                   v.ICD10Code AS ICD10Code,
                   COALESCE(v.IsReportable, 0) AS IsReportable,
                   v.TargetTurnaroundDays AS TargetTurnaroundDays
            FROM stg.vw_Condition AS v
            WHERE v.ConditionCode IS NOT NULL
        ) AS s ON s.ConditionCode = t.ConditionCode
        WHERE EXISTS (SELECT s.ConditionName, s.ConditionGroup, s.ICD10Code, s.IsReportable, s.TargetTurnaroundDays EXCEPT SELECT t.ConditionName, t.ConditionGroup, t.ICD10Code, t.IsReportable, t.TargetTurnaroundDays);
        SET @Updated = @@ROWCOUNT;

        INSERT INTO dw.DimCondition (ConditionCode, ConditionName, ConditionGroup, ICD10Code, IsReportable, TargetTurnaroundDays)
        SELECT s.ConditionCode, s.ConditionName, s.ConditionGroup, s.ICD10Code, s.IsReportable, s.TargetTurnaroundDays
        FROM (
            SELECT v.ConditionCode AS ConditionCode,
                   v.ConditionName AS ConditionName,
                   v.ConditionGroup AS ConditionGroup,
                   v.ICD10Code AS ICD10Code,
                   COALESCE(v.IsReportable, 0) AS IsReportable,
                   v.TargetTurnaroundDays AS TargetTurnaroundDays
            FROM stg.vw_Condition AS v
            WHERE v.ConditionCode IS NOT NULL
        ) AS s
        WHERE NOT EXISTS (SELECT 1 FROM dw.DimCondition AS t WHERE t.ConditionCode = s.ConditionCode);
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
/* Population denominators by area, year, age group and sex */
CREATE OR ALTER PROCEDURE etl.usp_LoadFactPopulation
    @BatchId int
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    DECLARE @AuditKey bigint, @Inserted int = 0, @Updated int = 0;
    EXEC audit.usp_StepStart @BatchId = @BatchId, @StepName = 'usp_LoadFactPopulation', @AuditKey = @AuditKey OUTPUT;
    BEGIN TRY
        BEGIN TRANSACTION;

        UPDATE t
        SET t.PopulationCount = s.PopulationCount
        FROM dw.FactPopulation AS t
        INNER JOIN (
            SELECT a.AreaKey, v.PopulationYear, v.AgeGroup, v.Sex, v.PopulationCount
            FROM stg.vw_Population AS v
            INNER JOIN dw.DimGeography AS a ON a.AreaCode = v.AreaCode
        ) AS s ON s.AreaKey = t.AreaKey AND s.PopulationYear = t.PopulationYear AND s.AgeGroup = t.AgeGroup AND s.Sex = t.Sex
        WHERE s.PopulationCount <> t.PopulationCount;
        SET @Updated = @@ROWCOUNT;

        INSERT INTO dw.FactPopulation (AreaKey, PopulationYear, AgeGroup, Sex, PopulationCount)
        SELECT a.AreaKey, v.PopulationYear, v.AgeGroup, v.Sex, v.PopulationCount
        FROM stg.vw_Population AS v
        INNER JOIN dw.DimGeography AS a ON a.AreaCode = v.AreaCode
        WHERE v.PopulationCount IS NOT NULL
          AND NOT EXISTS (SELECT 1 FROM dw.FactPopulation AS t
                          WHERE t.AreaKey = a.AreaKey AND t.PopulationYear = v.PopulationYear
                            AND t.AgeGroup = v.AgeGroup AND t.Sex = v.Sex);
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
/* Quality rules PAT-01 to PAT-04. Clears earlier evidence for this batch first, so a rerun starts clean. */
CREATE OR ALTER PROCEDURE etl.usp_ValidatePatients
    @BatchId int
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    DECLARE @AuditKey bigint, @Inserted int = 0, @Updated int = 0;
    EXEC audit.usp_StepStart @BatchId = @BatchId, @StepName = 'usp_ValidatePatients', @AuditKey = @AuditKey OUTPUT;
    BEGIN TRY
        BEGIN TRANSACTION;

        DELETE FROM audit.AuditDataQuality WHERE BatchId = @BatchId;
        DELETE FROM audit.DataQualityException WHERE BatchId = @BatchId;

        INSERT INTO audit.DataQualityException (BatchId, EntityName, RuleCode, RecordSeq, BusinessKey, IsRejected)
        SELECT @BatchId, 'Patient', 'PAT-01', r.RecordSeq, r.PatientCode, 1
        FROM (SELECT s.RecordSeq, s.PatientCode,
                     ROW_NUMBER() OVER (PARTITION BY s.PatientCode ORDER BY s.RecordSeq) AS CopyNumber
              FROM stg.vw_Patient AS s
              WHERE s.PatientCode IS NOT NULL) AS r
        WHERE r.CopyNumber > 1;

        INSERT INTO audit.DataQualityException (BatchId, EntityName, RuleCode, RecordSeq, BusinessKey, IsRejected)
        SELECT @BatchId, 'Patient', 'PAT-02', s.RecordSeq, s.PatientCode, 0
        FROM stg.vw_Patient AS s
        WHERE (s.BirthDate IS NULL OR s.BirthDate > CAST(SYSUTCDATETIME() AS date))
          AND NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x WHERE x.BatchId = @BatchId AND x.RuleCode = 'PAT-01' AND x.RecordSeq = s.RecordSeq);

        INSERT INTO audit.DataQualityException (BatchId, EntityName, RuleCode, RecordSeq, BusinessKey, IsRejected)
        SELECT @BatchId, 'Patient', 'PAT-03', s.RecordSeq, s.PatientCode, 0
        FROM stg.vw_Patient AS s
        WHERE s.RaceEthnicity IS NULL
          AND NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x WHERE x.BatchId = @BatchId AND x.RuleCode = 'PAT-01' AND x.RecordSeq = s.RecordSeq);

        INSERT INTO audit.DataQualityException (BatchId, EntityName, RuleCode, RecordSeq, BusinessKey, IsRejected)
        SELECT @BatchId, 'Patient', 'PAT-04', s.RecordSeq, s.PatientCode, 0
        FROM stg.vw_Patient AS s
        WHERE NOT EXISTS (SELECT 1 FROM dw.DimGeography AS a WHERE a.AreaCode = s.AreaCode)
          AND NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x WHERE x.BatchId = @BatchId AND x.RuleCode = 'PAT-01' AND x.RecordSeq = s.RecordSeq);

        SELECT @Inserted = COUNT(*) FROM audit.DataQualityException AS x WHERE x.BatchId = @BatchId;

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
/* Patient, type 2. Step 1 closes the current version of any patient whose area or
   coverage changed. Step 2 opens a version for every patient without a current one:
   brand new patients start at 1900-01-01, changed patients at their effective date.
   Step 3 applies type 1 corrections (birth date, sex, race and ethnicity), and an
   older file never overwrites a newer correction. Step 4 carries known values across
   all versions of the same patient, so a blank in one extract does not erase them. */
CREATE OR ALTER PROCEDURE etl.usp_LoadDimPatient
    @BatchId int
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    DECLARE @AuditKey bigint, @Inserted int = 0, @Updated int = 0;
    EXEC audit.usp_StepStart @BatchId = @BatchId, @StepName = 'usp_LoadDimPatient', @AuditKey = @AuditKey OUTPUT;
    BEGIN TRY
        BEGIN TRANSACTION;

        UPDATE t
        SET t.EffectiveTo = s.EffectiveDate, t.IsCurrent = 0
        FROM dw.DimPatient AS t
        INNER JOIN (
            SELECT v.PatientCode,
                   CASE WHEN v.BirthDate <= CAST(SYSUTCDATETIME() AS date) THEN v.BirthDate END AS BirthDate,
                   COALESCE(v.Sex, 'Unknown')           AS Sex,
                   COALESCE(v.RaceEthnicity, 'Unknown') AS RaceEthnicity,
                   COALESCE(v.InsuranceType, 'Unknown') AS InsuranceType,
                   COALESCE(a.AreaKey, -1)              AS AreaKey,
                   COALESCE(v.EffectiveDate, CAST('19000101' AS date)) AS EffectiveDate
            FROM stg.vw_Patient AS v
            LEFT JOIN dw.DimGeography AS a ON a.AreaCode = v.AreaCode
            WHERE v.PatientCode IS NOT NULL
              AND NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x
                              WHERE x.BatchId = @BatchId AND x.EntityName = 'Patient' AND x.RecordSeq = v.RecordSeq AND x.IsRejected = 1)
        ) AS s ON s.PatientCode = t.PatientCode
        WHERE t.IsCurrent = 1
          AND s.EffectiveDate > t.EffectiveFrom
          AND t.EffectiveFrom < s.EffectiveDate
          AND s.AreaKey <> -1
          AND (s.AreaKey <> t.AreaKey OR s.InsuranceType <> t.InsuranceType);
        SET @Updated = @@ROWCOUNT;

        INSERT INTO dw.DimPatient (PatientCode, BirthDate, Sex, RaceEthnicity, InsuranceType, AreaKey, EffectiveFrom, EffectiveTo, IsCurrent, BatchId)
        SELECT s.PatientCode, s.BirthDate, s.Sex, s.RaceEthnicity, s.InsuranceType, s.AreaKey,
               CASE WHEN EXISTS (SELECT 1 FROM dw.DimPatient AS p WHERE p.PatientCode = s.PatientCode)
                    THEN s.EffectiveDate ELSE CAST('19000101' AS date) END,
               CAST('99991231' AS date), 1, @BatchId
        FROM (
            SELECT v.PatientCode,
                   CASE WHEN v.BirthDate <= CAST(SYSUTCDATETIME() AS date) THEN v.BirthDate END AS BirthDate,
                   COALESCE(v.Sex, 'Unknown')           AS Sex,
                   COALESCE(v.RaceEthnicity, 'Unknown') AS RaceEthnicity,
                   COALESCE(v.InsuranceType, 'Unknown') AS InsuranceType,
                   COALESCE(a.AreaKey, -1)              AS AreaKey,
                   COALESCE(v.EffectiveDate, CAST('19000101' AS date)) AS EffectiveDate
            FROM stg.vw_Patient AS v
            LEFT JOIN dw.DimGeography AS a ON a.AreaCode = v.AreaCode
            WHERE v.PatientCode IS NOT NULL
              AND NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x
                              WHERE x.BatchId = @BatchId AND x.EntityName = 'Patient' AND x.RecordSeq = v.RecordSeq AND x.IsRejected = 1)
        ) AS s
        WHERE NOT EXISTS (SELECT 1 FROM dw.DimPatient AS c WHERE c.PatientCode = s.PatientCode AND c.IsCurrent = 1);
        SET @Inserted = @@ROWCOUNT;

        UPDATE t
        SET t.BirthDate     = COALESCE(s.BirthDate, t.BirthDate),
            t.Sex           = CASE WHEN s.Sex <> 'Unknown' THEN s.Sex ELSE t.Sex END,
            t.RaceEthnicity = CASE WHEN s.RaceEthnicity <> 'Unknown' THEN s.RaceEthnicity ELSE t.RaceEthnicity END,
            t.BatchId       = @BatchId
        FROM dw.DimPatient AS t
        INNER JOIN (
            SELECT v.PatientCode,
                   CASE WHEN v.BirthDate <= CAST(SYSUTCDATETIME() AS date) THEN v.BirthDate END AS BirthDate,
                   COALESCE(v.Sex, 'Unknown')           AS Sex,
                   COALESCE(v.RaceEthnicity, 'Unknown') AS RaceEthnicity,
                   COALESCE(v.InsuranceType, 'Unknown') AS InsuranceType,
                   COALESCE(a.AreaKey, -1)              AS AreaKey,
                   COALESCE(v.EffectiveDate, CAST('19000101' AS date)) AS EffectiveDate
            FROM stg.vw_Patient AS v
            LEFT JOIN dw.DimGeography AS a ON a.AreaCode = v.AreaCode
            WHERE v.PatientCode IS NOT NULL
              AND NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x
                              WHERE x.BatchId = @BatchId AND x.EntityName = 'Patient' AND x.RecordSeq = v.RecordSeq AND x.IsRejected = 1)
        ) AS s ON s.PatientCode = t.PatientCode
        WHERE t.BatchId <= @BatchId
          AND (   (s.BirthDate IS NOT NULL AND (t.BirthDate IS NULL OR t.BirthDate <> s.BirthDate))
               OR (s.Sex <> 'Unknown' AND s.Sex <> t.Sex)
               OR (s.RaceEthnicity <> 'Unknown' AND s.RaceEthnicity <> t.RaceEthnicity));
        SET @Updated = @Updated + @@ROWCOUNT;

        UPDATE t
        SET t.BirthDate     = COALESCE(t.BirthDate, s.BirthDate),
            t.Sex           = CASE WHEN t.Sex = 'Unknown' THEN s.Sex ELSE t.Sex END,
            t.RaceEthnicity = CASE WHEN t.RaceEthnicity = 'Unknown' THEN s.RaceEthnicity ELSE t.RaceEthnicity END
        FROM dw.DimPatient AS t
        INNER JOIN (
            SELECT p.PatientCode, MAX(p.BirthDate) AS BirthDate,
                   COALESCE(MAX(NULLIF(p.Sex, 'Unknown')), 'Unknown') AS Sex,
                   COALESCE(MAX(NULLIF(p.RaceEthnicity, 'Unknown')), 'Unknown') AS RaceEthnicity
            FROM dw.DimPatient AS p
            GROUP BY p.PatientCode
        ) AS s ON s.PatientCode = t.PatientCode
        WHERE (t.BirthDate IS NULL AND s.BirthDate IS NOT NULL)
           OR (t.Sex = 'Unknown' AND s.Sex <> 'Unknown')
           OR (t.RaceEthnicity = 'Unknown' AND s.RaceEthnicity <> 'Unknown');
        SET @Updated = @Updated + @@ROWCOUNT;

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
/* Quality rules ENC-01 to ENC-06. A row is charged to one reject rule only, the
   first that applies, so rule counts can be added without double counting. */
CREATE OR ALTER PROCEDURE etl.usp_ValidateEncounters
    @BatchId int
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    DECLARE @AuditKey bigint, @Inserted int = 0, @Updated int = 0;
    EXEC audit.usp_StepStart @BatchId = @BatchId, @StepName = 'usp_ValidateEncounters', @AuditKey = @AuditKey OUTPUT;
    BEGIN TRY
        BEGIN TRANSACTION;

        INSERT INTO audit.DataQualityException (BatchId, EntityName, RuleCode, RecordSeq, BusinessKey, IsRejected)
        SELECT @BatchId, 'Encounter', 'ENC-01', s.RecordSeq, s.EncounterCode, 1
        FROM stg.vw_Encounter AS s
        WHERE s.EncounterCode IS NULL;

        INSERT INTO audit.DataQualityException (BatchId, EntityName, RuleCode, RecordSeq, BusinessKey, IsRejected)
        SELECT @BatchId, 'Encounter', 'ENC-02', r.RecordSeq, r.EncounterCode, 1
        FROM (SELECT s.RecordSeq, s.EncounterCode,
                     ROW_NUMBER() OVER (PARTITION BY s.EncounterCode ORDER BY s.ExtractedAt DESC, s.RecordSeq DESC) AS CopyNumber
              FROM stg.vw_Encounter AS s
              WHERE s.EncounterCode IS NOT NULL) AS r
        WHERE r.CopyNumber > 1;

        INSERT INTO audit.DataQualityException (BatchId, EntityName, RuleCode, RecordSeq, BusinessKey, IsRejected)
        SELECT @BatchId, 'Encounter', 'ENC-03', s.RecordSeq, s.EncounterCode, 1
        FROM stg.vw_Encounter AS s
        WHERE (s.EncounterDate IS NULL OR s.EncounterDate > CAST(SYSUTCDATETIME() AS date)
               OR NOT EXISTS (SELECT 1 FROM dw.DimDate AS d WHERE d.FullDate = s.EncounterDate))
          AND NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x WHERE x.BatchId = @BatchId AND x.RecordSeq = s.RecordSeq AND x.RuleCode IN ('ENC-01', 'ENC-02'));

        INSERT INTO audit.DataQualityException (BatchId, EntityName, RuleCode, RecordSeq, BusinessKey, IsRejected)
        SELECT @BatchId, 'Encounter', 'ENC-04', s.RecordSeq, s.EncounterCode, 1
        FROM stg.vw_Encounter AS s
        WHERE NOT EXISTS (SELECT 1 FROM dw.DimPatient AS p WHERE p.PatientCode = s.PatientCode)
          AND NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x WHERE x.BatchId = @BatchId AND x.RecordSeq = s.RecordSeq AND x.RuleCode IN ('ENC-01', 'ENC-02', 'ENC-03'));

        INSERT INTO audit.DataQualityException (BatchId, EntityName, RuleCode, RecordSeq, BusinessKey, IsRejected)
        SELECT @BatchId, 'Encounter', 'ENC-05', s.RecordSeq, s.EncounterCode, 1
        FROM stg.vw_Encounter AS s
        WHERE NOT EXISTS (SELECT 1 FROM dw.DimFacility AS f WHERE f.FacilityCode = s.FacilityCode)
          AND NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x WHERE x.BatchId = @BatchId AND x.RecordSeq = s.RecordSeq AND x.RuleCode IN ('ENC-01', 'ENC-02', 'ENC-03', 'ENC-04'));

        INSERT INTO audit.DataQualityException (BatchId, EntityName, RuleCode, RecordSeq, BusinessKey, IsRejected)
        SELECT @BatchId, 'Encounter', 'ENC-06', s.RecordSeq, s.EncounterCode, 0
        FROM stg.vw_Encounter AS s
        WHERE s.VisitType IS NULL
          AND NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x WHERE x.BatchId = @BatchId AND x.RecordSeq = s.RecordSeq AND x.RuleCode IN ('ENC-01', 'ENC-02', 'ENC-03', 'ENC-04', 'ENC-05'));

        SELECT @Inserted = COUNT(*) FROM audit.DataQualityException AS x WHERE x.BatchId = @BatchId AND x.EntityName = 'Encounter';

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
/* Encounters. The patient version in force on the encounter date is used, and age
   is completed years on that date (DATEDIFF alone would overstate it). */
CREATE OR ALTER PROCEDURE etl.usp_LoadFactEncounter
    @BatchId int
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    DECLARE @AuditKey bigint, @Inserted int = 0, @Updated int = 0;
    EXEC audit.usp_StepStart @BatchId = @BatchId, @StepName = 'usp_LoadFactEncounter', @AuditKey = @AuditKey OUTPUT;
    BEGIN TRY
        BEGIN TRANSACTION;

        UPDATE t
        SET t.PatientKey = s.PatientKey,
            t.FacilityKey = s.FacilityKey,
            t.ProviderKey = s.ProviderKey,
            t.AreaKey = s.AreaKey,
            t.EncounterDateKey = s.EncounterDateKey,
            t.EncounterDate = s.EncounterDate,
            t.VisitType = s.VisitType,
            t.AgeYears = s.AgeYears,
            t.AgeGroup = s.AgeGroup,
            t.DurationMinutes = s.DurationMinutes,
            t.WaitMinutes = s.WaitMinutes,
            t.BatchId = s.BatchId
        FROM dw.FactEncounter AS t
        INNER JOIN (
            SELECT v.EncounterCode AS EncounterCode,
                   p.PatientKey AS PatientKey,
                   f.FacilityKey AS FacilityKey,
                   COALESCE(pr.ProviderKey, -1) AS ProviderKey,
                   p.AreaKey AS AreaKey,
                   YEAR(v.EncounterDate) * 10000 + MONTH(v.EncounterDate) * 100 + DAY(v.EncounterDate) AS EncounterDateKey,
                   v.EncounterDate AS EncounterDate,
                   COALESCE(v.VisitType, 'Unknown') AS VisitType,
                   ag.AgeYears AS AgeYears,
                   CASE WHEN ag.AgeYears IS NULL OR ag.AgeYears < 0 THEN 'Unknown'
                        WHEN ag.AgeYears < 18 THEN '0-17' WHEN ag.AgeYears < 35 THEN '18-34'
                        WHEN ag.AgeYears < 50 THEN '35-49' WHEN ag.AgeYears < 65 THEN '50-64' ELSE '65+' END AS AgeGroup,
                   v.DurationMinutes AS DurationMinutes,
                   v.WaitMinutes AS WaitMinutes,
                   @BatchId AS BatchId
            FROM stg.vw_Encounter AS v
            INNER JOIN dw.DimPatient AS p ON p.PatientCode = v.PatientCode AND v.EncounterDate >= p.EffectiveFrom AND v.EncounterDate < p.EffectiveTo
            INNER JOIN dw.DimFacility AS f ON f.FacilityCode = v.FacilityCode
            LEFT JOIN dw.DimProvider AS pr ON pr.ProviderCode = v.ProviderCode
            CROSS APPLY (SELECT DATEDIFF(YEAR, p.BirthDate, v.EncounterDate) - CASE WHEN MONTH(p.BirthDate) * 100 + DAY(p.BirthDate) > MONTH(v.EncounterDate) * 100 + DAY(v.EncounterDate) THEN 1 ELSE 0 END AS AgeYears) AS ag
            WHERE NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x
                              WHERE x.BatchId = @BatchId AND x.EntityName = 'Encounter' AND x.RecordSeq = v.RecordSeq AND x.IsRejected = 1)
        ) AS s ON s.EncounterCode = t.EncounterCode
        WHERE s.BatchId >= t.BatchId
          AND EXISTS (SELECT s.PatientKey, s.FacilityKey, s.ProviderKey, s.AreaKey, s.EncounterDateKey, s.EncounterDate, s.VisitType, s.AgeYears, s.AgeGroup, s.DurationMinutes, s.WaitMinutes EXCEPT SELECT t.PatientKey, t.FacilityKey, t.ProviderKey, t.AreaKey, t.EncounterDateKey, t.EncounterDate, t.VisitType, t.AgeYears, t.AgeGroup, t.DurationMinutes, t.WaitMinutes);
        SET @Updated = @@ROWCOUNT;

        INSERT INTO dw.FactEncounter (EncounterCode, PatientKey, FacilityKey, ProviderKey, AreaKey, EncounterDateKey, EncounterDate, VisitType, AgeYears, AgeGroup, DurationMinutes, WaitMinutes, BatchId)
        SELECT s.EncounterCode, s.PatientKey, s.FacilityKey, s.ProviderKey, s.AreaKey, s.EncounterDateKey, s.EncounterDate, s.VisitType, s.AgeYears, s.AgeGroup, s.DurationMinutes, s.WaitMinutes, s.BatchId
        FROM (
            SELECT v.EncounterCode AS EncounterCode,
                   p.PatientKey AS PatientKey,
                   f.FacilityKey AS FacilityKey,
                   COALESCE(pr.ProviderKey, -1) AS ProviderKey,
                   p.AreaKey AS AreaKey,
                   YEAR(v.EncounterDate) * 10000 + MONTH(v.EncounterDate) * 100 + DAY(v.EncounterDate) AS EncounterDateKey,
                   v.EncounterDate AS EncounterDate,
                   COALESCE(v.VisitType, 'Unknown') AS VisitType,
                   ag.AgeYears AS AgeYears,
                   CASE WHEN ag.AgeYears IS NULL OR ag.AgeYears < 0 THEN 'Unknown'
                        WHEN ag.AgeYears < 18 THEN '0-17' WHEN ag.AgeYears < 35 THEN '18-34'
                        WHEN ag.AgeYears < 50 THEN '35-49' WHEN ag.AgeYears < 65 THEN '50-64' ELSE '65+' END AS AgeGroup,
                   v.DurationMinutes AS DurationMinutes,
                   v.WaitMinutes AS WaitMinutes,
                   @BatchId AS BatchId
            FROM stg.vw_Encounter AS v
            INNER JOIN dw.DimPatient AS p ON p.PatientCode = v.PatientCode AND v.EncounterDate >= p.EffectiveFrom AND v.EncounterDate < p.EffectiveTo
            INNER JOIN dw.DimFacility AS f ON f.FacilityCode = v.FacilityCode
            LEFT JOIN dw.DimProvider AS pr ON pr.ProviderCode = v.ProviderCode
            CROSS APPLY (SELECT DATEDIFF(YEAR, p.BirthDate, v.EncounterDate) - CASE WHEN MONTH(p.BirthDate) * 100 + DAY(p.BirthDate) > MONTH(v.EncounterDate) * 100 + DAY(v.EncounterDate) THEN 1 ELSE 0 END AS AgeYears) AS ag
            WHERE NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x
                              WHERE x.BatchId = @BatchId AND x.EntityName = 'Encounter' AND x.RecordSeq = v.RecordSeq AND x.IsRejected = 1)
        ) AS s
        WHERE NOT EXISTS (SELECT 1 FROM dw.FactEncounter AS t WHERE t.EncounterCode = s.EncounterCode);
        SET @Inserted = @@ROWCOUNT;

        /* Late corrections: when a later batch repairs a birth date or adds a patient
           version, encounters already loaded are pointed at the right version and re-aged. */
        UPDATE t
        SET t.PatientKey = s.PatientKey, t.AreaKey = s.AreaKey, t.AgeYears = s.AgeYears, t.AgeGroup = s.AgeGroup
        FROM dw.FactEncounter AS t
        INNER JOIN (
            SELECT e.EncounterKey, p.PatientKey, p.AreaKey, ag.AgeYears,
                   CASE WHEN ag.AgeYears IS NULL OR ag.AgeYears < 0 THEN 'Unknown'
                        WHEN ag.AgeYears < 18 THEN '0-17' WHEN ag.AgeYears < 35 THEN '18-34'
                        WHEN ag.AgeYears < 50 THEN '35-49' WHEN ag.AgeYears < 65 THEN '50-64' ELSE '65+' END AS AgeGroup
            FROM dw.FactEncounter AS e
            INNER JOIN dw.DimPatient AS o ON o.PatientKey = e.PatientKey
            INNER JOIN dw.DimPatient AS p ON p.PatientCode = o.PatientCode AND e.EncounterDate >= p.EffectiveFrom AND e.EncounterDate < p.EffectiveTo
            CROSS APPLY (SELECT DATEDIFF(YEAR, p.BirthDate, e.EncounterDate) - CASE WHEN MONTH(p.BirthDate) * 100 + DAY(p.BirthDate) > MONTH(e.EncounterDate) * 100 + DAY(e.EncounterDate) THEN 1 ELSE 0 END AS AgeYears) AS ag
        ) AS s ON s.EncounterKey = t.EncounterKey
        WHERE EXISTS (SELECT s.PatientKey, s.AreaKey, s.AgeYears, s.AgeGroup EXCEPT SELECT t.PatientKey, t.AreaKey, t.AgeYears, t.AgeGroup);
        SET @Updated = @Updated + @@ROWCOUNT;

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
/* Quality rules for laboratory, diagnosis, referral and treatment rows. Runs after
   encounters load, so a child of a quarantined encounter is caught as an orphan. */
CREATE OR ALTER PROCEDURE etl.usp_ValidateClinical
    @BatchId int
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    DECLARE @AuditKey bigint, @Inserted int = 0, @Updated int = 0;
    EXEC audit.usp_StepStart @BatchId = @BatchId, @StepName = 'usp_ValidateClinical', @AuditKey = @AuditKey OUTPUT;
    BEGIN TRY
        BEGIN TRANSACTION;

        INSERT INTO audit.DataQualityException (BatchId, EntityName, RuleCode, RecordSeq, BusinessKey, IsRejected)
        SELECT @BatchId, 'Laboratory', 'LAB-01', r.RecordSeq, r.LabCode, 1
        FROM (SELECT s.RecordSeq, s.LabCode,
                     ROW_NUMBER() OVER (PARTITION BY s.LabCode ORDER BY s.ExtractedAt DESC, s.RecordSeq DESC) AS CopyNumber
              FROM stg.vw_Laboratory AS s
              WHERE s.LabCode IS NOT NULL) AS r
        WHERE r.CopyNumber > 1;

        INSERT INTO audit.DataQualityException (BatchId, EntityName, RuleCode, RecordSeq, BusinessKey, IsRejected)
        SELECT @BatchId, 'Laboratory', 'LAB-02', s.RecordSeq, s.LabCode, 1
        FROM stg.vw_Laboratory AS s
        WHERE NOT EXISTS (SELECT 1 FROM dw.FactEncounter AS e WHERE e.EncounterCode = s.EncounterCode)
          AND NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x WHERE x.BatchId = @BatchId AND x.RecordSeq = s.RecordSeq AND x.RuleCode IN ('LAB-01'));

        INSERT INTO audit.DataQualityException (BatchId, EntityName, RuleCode, RecordSeq, BusinessKey, IsRejected)
        SELECT @BatchId, 'Laboratory', 'LAB-05', s.RecordSeq, s.LabCode, 1
        FROM stg.vw_Laboratory AS s
        WHERE NOT EXISTS (SELECT 1 FROM dw.DimDate AS d WHERE d.FullDate = s.CollectionDate)
          AND NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x WHERE x.BatchId = @BatchId AND x.RecordSeq = s.RecordSeq AND x.RuleCode IN ('LAB-01', 'LAB-02'));

        INSERT INTO audit.DataQualityException (BatchId, EntityName, RuleCode, RecordSeq, BusinessKey, IsRejected)
        SELECT @BatchId, 'Laboratory', 'LAB-03', s.RecordSeq, s.LabCode, 0
        FROM stg.vw_Laboratory AS s
        WHERE NOT EXISTS (SELECT 1 FROM ref.ResultCodeMap AS m WHERE m.RawResultLower = s.RawResultLower)
          AND NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x WHERE x.BatchId = @BatchId AND x.RecordSeq = s.RecordSeq AND x.RuleCode IN ('LAB-01', 'LAB-02', 'LAB-05'));

        INSERT INTO audit.DataQualityException (BatchId, EntityName, RuleCode, RecordSeq, BusinessKey, IsRejected)
        SELECT @BatchId, 'Laboratory', 'LAB-04', s.RecordSeq, s.LabCode, 0
        FROM stg.vw_Laboratory AS s
        WHERE s.ResultDate < s.CollectionDate
          AND NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x WHERE x.BatchId = @BatchId AND x.RecordSeq = s.RecordSeq AND x.RuleCode IN ('LAB-01', 'LAB-02', 'LAB-05'));

        INSERT INTO audit.DataQualityException (BatchId, EntityName, RuleCode, RecordSeq, BusinessKey, IsRejected)
        SELECT @BatchId, 'Diagnosis', 'DIA-01', r.RecordSeq, r.DiagnosisCode, 1
        FROM (SELECT s.RecordSeq, s.DiagnosisCode,
                     ROW_NUMBER() OVER (PARTITION BY s.DiagnosisCode ORDER BY s.RecordSeq) AS CopyNumber
              FROM stg.vw_Diagnosis AS s
              WHERE s.DiagnosisCode IS NOT NULL) AS r
        WHERE r.CopyNumber > 1;

        INSERT INTO audit.DataQualityException (BatchId, EntityName, RuleCode, RecordSeq, BusinessKey, IsRejected)
        SELECT @BatchId, 'Diagnosis', 'DIA-02', s.RecordSeq, s.DiagnosisCode, 1
        FROM stg.vw_Diagnosis AS s
        WHERE NOT EXISTS (SELECT 1 FROM dw.FactEncounter AS e WHERE e.EncounterCode = s.EncounterCode)
          AND NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x WHERE x.BatchId = @BatchId AND x.RecordSeq = s.RecordSeq AND x.RuleCode IN ('DIA-01'));

        INSERT INTO audit.DataQualityException (BatchId, EntityName, RuleCode, RecordSeq, BusinessKey, IsRejected)
        SELECT @BatchId, 'Referral', 'REF-01', s.RecordSeq, s.ReferralCode, 1
        FROM stg.vw_Referral AS s
        WHERE NOT EXISTS (SELECT 1 FROM dw.FactEncounter AS e WHERE e.EncounterCode = s.EncounterCode);

        INSERT INTO audit.DataQualityException (BatchId, EntityName, RuleCode, RecordSeq, BusinessKey, IsRejected)
        SELECT @BatchId, 'Referral', 'REF-02', s.RecordSeq, s.ReferralCode, 0
        FROM stg.vw_Referral AS s
        WHERE s.LinkageDate < s.ReferralDate
          AND NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x WHERE x.BatchId = @BatchId AND x.RecordSeq = s.RecordSeq AND x.RuleCode IN ('REF-01'));

        INSERT INTO audit.DataQualityException (BatchId, EntityName, RuleCode, RecordSeq, BusinessKey, IsRejected)
        SELECT @BatchId, 'Treatment', 'TRT-01', s.RecordSeq, s.TreatmentCode, 1
        FROM stg.vw_Treatment AS s
        WHERE NOT EXISTS (SELECT 1 FROM dw.FactEncounter AS e WHERE e.EncounterCode = s.EncounterCode);

        SELECT @Inserted = COUNT(*) FROM audit.DataQualityException AS x
        WHERE x.BatchId = @BatchId AND x.EntityName IN ('Laboratory', 'Diagnosis', 'Referral', 'Treatment');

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
/* Laboratory tests, with raw result text standardized through ref.ResultCodeMap */
CREATE OR ALTER PROCEDURE etl.usp_LoadFactLaboratory
    @BatchId int
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    DECLARE @AuditKey bigint, @Inserted int = 0, @Updated int = 0;
    EXEC audit.usp_StepStart @BatchId = @BatchId, @StepName = 'usp_LoadFactLaboratory', @AuditKey = @AuditKey OUTPUT;
    BEGIN TRY
        BEGIN TRANSACTION;

        UPDATE t
        SET t.EncounterKey = s.EncounterKey,
            t.ConditionKey = s.ConditionKey,
            t.CollectionDateKey = s.CollectionDateKey,
            t.CollectionDate = s.CollectionDate,
            t.ResultDate = s.ResultDate,
            t.TurnaroundDays = s.TurnaroundDays,
            t.TestResult = s.TestResult,
            t.BatchId = s.BatchId
        FROM dw.FactLaboratory AS t
        INNER JOIN (
            SELECT v.LabCode AS LabCode,
                   e.EncounterKey AS EncounterKey,
                   c.ConditionKey AS ConditionKey,
                   YEAR(v.CollectionDate) * 10000 + MONTH(v.CollectionDate) * 100 + DAY(v.CollectionDate) AS CollectionDateKey,
                   v.CollectionDate AS CollectionDate,
                   CASE WHEN v.ResultDate >= v.CollectionDate THEN v.ResultDate END AS ResultDate,
                   CASE WHEN v.ResultDate >= v.CollectionDate THEN DATEDIFF(DAY, v.CollectionDate, v.ResultDate) END AS TurnaroundDays,
                   COALESCE(m.StandardResult, 'Unknown') AS TestResult,
                   @BatchId AS BatchId
            FROM stg.vw_Laboratory AS v
            INNER JOIN dw.FactEncounter AS e ON e.EncounterCode = v.EncounterCode
            INNER JOIN dw.DimCondition AS c ON c.ConditionCode = v.ConditionCode
            LEFT JOIN ref.ResultCodeMap AS m ON m.RawResultLower = v.RawResultLower
            WHERE NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x
                              WHERE x.BatchId = @BatchId AND x.EntityName = 'Laboratory' AND x.RecordSeq = v.RecordSeq AND x.IsRejected = 1)
        ) AS s ON s.LabCode = t.LabCode
        WHERE s.BatchId >= t.BatchId
          AND EXISTS (SELECT s.EncounterKey, s.ConditionKey, s.CollectionDateKey, s.CollectionDate, s.ResultDate, s.TurnaroundDays, s.TestResult EXCEPT SELECT t.EncounterKey, t.ConditionKey, t.CollectionDateKey, t.CollectionDate, t.ResultDate, t.TurnaroundDays, t.TestResult);
        SET @Updated = @@ROWCOUNT;

        INSERT INTO dw.FactLaboratory (LabCode, EncounterKey, ConditionKey, CollectionDateKey, CollectionDate, ResultDate, TurnaroundDays, TestResult, BatchId)
        SELECT s.LabCode, s.EncounterKey, s.ConditionKey, s.CollectionDateKey, s.CollectionDate, s.ResultDate, s.TurnaroundDays, s.TestResult, s.BatchId
        FROM (
            SELECT v.LabCode AS LabCode,
                   e.EncounterKey AS EncounterKey,
                   c.ConditionKey AS ConditionKey,
                   YEAR(v.CollectionDate) * 10000 + MONTH(v.CollectionDate) * 100 + DAY(v.CollectionDate) AS CollectionDateKey,
                   v.CollectionDate AS CollectionDate,
                   CASE WHEN v.ResultDate >= v.CollectionDate THEN v.ResultDate END AS ResultDate,
                   CASE WHEN v.ResultDate >= v.CollectionDate THEN DATEDIFF(DAY, v.CollectionDate, v.ResultDate) END AS TurnaroundDays,
                   COALESCE(m.StandardResult, 'Unknown') AS TestResult,
                   @BatchId AS BatchId
            FROM stg.vw_Laboratory AS v
            INNER JOIN dw.FactEncounter AS e ON e.EncounterCode = v.EncounterCode
            INNER JOIN dw.DimCondition AS c ON c.ConditionCode = v.ConditionCode
            LEFT JOIN ref.ResultCodeMap AS m ON m.RawResultLower = v.RawResultLower
            WHERE NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x
                              WHERE x.BatchId = @BatchId AND x.EntityName = 'Laboratory' AND x.RecordSeq = v.RecordSeq AND x.IsRejected = 1)
        ) AS s
        WHERE NOT EXISTS (SELECT 1 FROM dw.FactLaboratory AS t WHERE t.LabCode = s.LabCode);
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
/* Diagnoses */
CREATE OR ALTER PROCEDURE etl.usp_LoadFactDiagnosis
    @BatchId int
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    DECLARE @AuditKey bigint, @Inserted int = 0, @Updated int = 0;
    EXEC audit.usp_StepStart @BatchId = @BatchId, @StepName = 'usp_LoadFactDiagnosis', @AuditKey = @AuditKey OUTPUT;
    BEGIN TRY
        BEGIN TRANSACTION;

        UPDATE t
        SET t.EncounterKey = s.EncounterKey,
            t.ConditionKey = s.ConditionKey,
            t.DiagnosisDateKey = s.DiagnosisDateKey,
            t.DiagnosisDate = s.DiagnosisDate,
            t.DiagnosisRank = s.DiagnosisRank,
            t.BatchId = s.BatchId
        FROM dw.FactDiagnosis AS t
        INNER JOIN (
            SELECT v.DiagnosisCode AS DiagnosisCode,
                   e.EncounterKey AS EncounterKey,
                   c.ConditionKey AS ConditionKey,
                   YEAR(v.DiagnosisDate) * 10000 + MONTH(v.DiagnosisDate) * 100 + DAY(v.DiagnosisDate) AS DiagnosisDateKey,
                   v.DiagnosisDate AS DiagnosisDate,
                   v.DiagnosisRank AS DiagnosisRank,
                   @BatchId AS BatchId
            FROM stg.vw_Diagnosis AS v
            INNER JOIN dw.FactEncounter AS e ON e.EncounterCode = v.EncounterCode
            INNER JOIN dw.DimCondition AS c ON c.ConditionCode = v.ConditionCode
            WHERE NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x
                              WHERE x.BatchId = @BatchId AND x.EntityName = 'Diagnosis' AND x.RecordSeq = v.RecordSeq AND x.IsRejected = 1)
        ) AS s ON s.DiagnosisCode = t.DiagnosisCode
        WHERE s.BatchId >= t.BatchId
          AND EXISTS (SELECT s.EncounterKey, s.ConditionKey, s.DiagnosisDateKey, s.DiagnosisDate, s.DiagnosisRank EXCEPT SELECT t.EncounterKey, t.ConditionKey, t.DiagnosisDateKey, t.DiagnosisDate, t.DiagnosisRank);
        SET @Updated = @@ROWCOUNT;

        INSERT INTO dw.FactDiagnosis (DiagnosisCode, EncounterKey, ConditionKey, DiagnosisDateKey, DiagnosisDate, DiagnosisRank, BatchId)
        SELECT s.DiagnosisCode, s.EncounterKey, s.ConditionKey, s.DiagnosisDateKey, s.DiagnosisDate, s.DiagnosisRank, s.BatchId
        FROM (
            SELECT v.DiagnosisCode AS DiagnosisCode,
                   e.EncounterKey AS EncounterKey,
                   c.ConditionKey AS ConditionKey,
                   YEAR(v.DiagnosisDate) * 10000 + MONTH(v.DiagnosisDate) * 100 + DAY(v.DiagnosisDate) AS DiagnosisDateKey,
                   v.DiagnosisDate AS DiagnosisDate,
                   v.DiagnosisRank AS DiagnosisRank,
                   @BatchId AS BatchId
            FROM stg.vw_Diagnosis AS v
            INNER JOIN dw.FactEncounter AS e ON e.EncounterCode = v.EncounterCode
            INNER JOIN dw.DimCondition AS c ON c.ConditionCode = v.ConditionCode
            WHERE NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x
                              WHERE x.BatchId = @BatchId AND x.EntityName = 'Diagnosis' AND x.RecordSeq = v.RecordSeq AND x.IsRejected = 1)
        ) AS s
        WHERE NOT EXISTS (SELECT 1 FROM dw.FactDiagnosis AS t WHERE t.DiagnosisCode = s.DiagnosisCode);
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
/* Referrals. Later batches update open referrals when linkage is reported. */
CREATE OR ALTER PROCEDURE etl.usp_LoadFactReferral
    @BatchId int
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    DECLARE @AuditKey bigint, @Inserted int = 0, @Updated int = 0;
    EXEC audit.usp_StepStart @BatchId = @BatchId, @StepName = 'usp_LoadFactReferral', @AuditKey = @AuditKey OUTPUT;
    BEGIN TRY
        BEGIN TRANSACTION;

        UPDATE t
        SET t.EncounterKey = s.EncounterKey,
            t.ConditionKey = s.ConditionKey,
            t.ReferralDateKey = s.ReferralDateKey,
            t.ReferralDate = s.ReferralDate,
            t.LinkageDate = s.LinkageDate,
            t.DaysToLinkage = s.DaysToLinkage,
            t.ReferralStatus = s.ReferralStatus,
            t.BatchId = s.BatchId
        FROM dw.FactReferral AS t
        INNER JOIN (
            SELECT v.ReferralCode AS ReferralCode,
                   e.EncounterKey AS EncounterKey,
                   c.ConditionKey AS ConditionKey,
                   YEAR(v.ReferralDate) * 10000 + MONTH(v.ReferralDate) * 100 + DAY(v.ReferralDate) AS ReferralDateKey,
                   v.ReferralDate AS ReferralDate,
                   CASE WHEN v.LinkageDate >= v.ReferralDate THEN v.LinkageDate END AS LinkageDate,
                   CASE WHEN v.LinkageDate >= v.ReferralDate THEN DATEDIFF(DAY, v.ReferralDate, v.LinkageDate) END AS DaysToLinkage,
                   CASE WHEN v.LinkageDate < v.ReferralDate THEN 'Needs review' ELSE COALESCE(v.ReferralStatus, 'Unknown') END AS ReferralStatus,
                   @BatchId AS BatchId
            FROM stg.vw_Referral AS v
            INNER JOIN dw.FactEncounter AS e ON e.EncounterCode = v.EncounterCode
            INNER JOIN dw.DimCondition AS c ON c.ConditionCode = v.ConditionCode
            WHERE NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x
                              WHERE x.BatchId = @BatchId AND x.EntityName = 'Referral' AND x.RecordSeq = v.RecordSeq AND x.IsRejected = 1)
        ) AS s ON s.ReferralCode = t.ReferralCode
        WHERE s.BatchId >= t.BatchId
          AND EXISTS (SELECT s.EncounterKey, s.ConditionKey, s.ReferralDateKey, s.ReferralDate, s.LinkageDate, s.DaysToLinkage, s.ReferralStatus EXCEPT SELECT t.EncounterKey, t.ConditionKey, t.ReferralDateKey, t.ReferralDate, t.LinkageDate, t.DaysToLinkage, t.ReferralStatus);
        SET @Updated = @@ROWCOUNT;

        INSERT INTO dw.FactReferral (ReferralCode, EncounterKey, ConditionKey, ReferralDateKey, ReferralDate, LinkageDate, DaysToLinkage, ReferralStatus, BatchId)
        SELECT s.ReferralCode, s.EncounterKey, s.ConditionKey, s.ReferralDateKey, s.ReferralDate, s.LinkageDate, s.DaysToLinkage, s.ReferralStatus, s.BatchId
        FROM (
            SELECT v.ReferralCode AS ReferralCode,
                   e.EncounterKey AS EncounterKey,
                   c.ConditionKey AS ConditionKey,
                   YEAR(v.ReferralDate) * 10000 + MONTH(v.ReferralDate) * 100 + DAY(v.ReferralDate) AS ReferralDateKey,
                   v.ReferralDate AS ReferralDate,
                   CASE WHEN v.LinkageDate >= v.ReferralDate THEN v.LinkageDate END AS LinkageDate,
                   CASE WHEN v.LinkageDate >= v.ReferralDate THEN DATEDIFF(DAY, v.ReferralDate, v.LinkageDate) END AS DaysToLinkage,
                   CASE WHEN v.LinkageDate < v.ReferralDate THEN 'Needs review' ELSE COALESCE(v.ReferralStatus, 'Unknown') END AS ReferralStatus,
                   @BatchId AS BatchId
            FROM stg.vw_Referral AS v
            INNER JOIN dw.FactEncounter AS e ON e.EncounterCode = v.EncounterCode
            INNER JOIN dw.DimCondition AS c ON c.ConditionCode = v.ConditionCode
            WHERE NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x
                              WHERE x.BatchId = @BatchId AND x.EntityName = 'Referral' AND x.RecordSeq = v.RecordSeq AND x.IsRejected = 1)
        ) AS s
        WHERE NOT EXISTS (SELECT 1 FROM dw.FactReferral AS t WHERE t.ReferralCode = s.ReferralCode);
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
/* Treatments. Later batches close treatments that were in progress. */
CREATE OR ALTER PROCEDURE etl.usp_LoadFactTreatment
    @BatchId int
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    DECLARE @AuditKey bigint, @Inserted int = 0, @Updated int = 0;
    EXEC audit.usp_StepStart @BatchId = @BatchId, @StepName = 'usp_LoadFactTreatment', @AuditKey = @AuditKey OUTPUT;
    BEGIN TRY
        BEGIN TRANSACTION;

        UPDATE t
        SET t.EncounterKey = s.EncounterKey,
            t.ConditionKey = s.ConditionKey,
            t.StartDateKey = s.StartDateKey,
            t.StartDate = s.StartDate,
            t.EndDate = s.EndDate,
            t.TreatmentOutcome = s.TreatmentOutcome,
            t.BatchId = s.BatchId
        FROM dw.FactTreatment AS t
        INNER JOIN (
            SELECT v.TreatmentCode AS TreatmentCode,
                   e.EncounterKey AS EncounterKey,
                   c.ConditionKey AS ConditionKey,
                   YEAR(v.StartDate) * 10000 + MONTH(v.StartDate) * 100 + DAY(v.StartDate) AS StartDateKey,
                   v.StartDate AS StartDate,
                   v.EndDate AS EndDate,
                   COALESCE(v.TreatmentOutcome, 'Unknown') AS TreatmentOutcome,
                   @BatchId AS BatchId
            FROM stg.vw_Treatment AS v
            INNER JOIN dw.FactEncounter AS e ON e.EncounterCode = v.EncounterCode
            INNER JOIN dw.DimCondition AS c ON c.ConditionCode = v.ConditionCode
            WHERE NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x
                              WHERE x.BatchId = @BatchId AND x.EntityName = 'Treatment' AND x.RecordSeq = v.RecordSeq AND x.IsRejected = 1)
        ) AS s ON s.TreatmentCode = t.TreatmentCode
        WHERE s.BatchId >= t.BatchId
          AND EXISTS (SELECT s.EncounterKey, s.ConditionKey, s.StartDateKey, s.StartDate, s.EndDate, s.TreatmentOutcome EXCEPT SELECT t.EncounterKey, t.ConditionKey, t.StartDateKey, t.StartDate, t.EndDate, t.TreatmentOutcome);
        SET @Updated = @@ROWCOUNT;

        INSERT INTO dw.FactTreatment (TreatmentCode, EncounterKey, ConditionKey, StartDateKey, StartDate, EndDate, TreatmentOutcome, BatchId)
        SELECT s.TreatmentCode, s.EncounterKey, s.ConditionKey, s.StartDateKey, s.StartDate, s.EndDate, s.TreatmentOutcome, s.BatchId
        FROM (
            SELECT v.TreatmentCode AS TreatmentCode,
                   e.EncounterKey AS EncounterKey,
                   c.ConditionKey AS ConditionKey,
                   YEAR(v.StartDate) * 10000 + MONTH(v.StartDate) * 100 + DAY(v.StartDate) AS StartDateKey,
                   v.StartDate AS StartDate,
                   v.EndDate AS EndDate,
                   COALESCE(v.TreatmentOutcome, 'Unknown') AS TreatmentOutcome,
                   @BatchId AS BatchId
            FROM stg.vw_Treatment AS v
            INNER JOIN dw.FactEncounter AS e ON e.EncounterCode = v.EncounterCode
            INNER JOIN dw.DimCondition AS c ON c.ConditionCode = v.ConditionCode
            WHERE NOT EXISTS (SELECT 1 FROM audit.DataQualityException AS x
                              WHERE x.BatchId = @BatchId AND x.EntityName = 'Treatment' AND x.RecordSeq = v.RecordSeq AND x.IsRejected = 1)
        ) AS s
        WHERE NOT EXISTS (SELECT 1 FROM dw.FactTreatment AS t WHERE t.TreatmentCode = s.TreatmentCode);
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
/* One scorecard row per rule per batch, including rules with zero failures */
CREATE OR ALTER PROCEDURE etl.usp_SummarizeQuality
    @BatchId int
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    DECLARE @AuditKey bigint, @Inserted int = 0, @Updated int = 0;
    EXEC audit.usp_StepStart @BatchId = @BatchId, @StepName = 'usp_SummarizeQuality', @AuditKey = @AuditKey OUTPUT;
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
            SELECT 'Patient' AS EntityName, COUNT(*) AS RecordsTested FROM stg.Patient
            UNION ALL SELECT 'Encounter',  COUNT(*) FROM stg.Encounter
            UNION ALL SELECT 'Laboratory', COUNT(*) FROM stg.Laboratory
            UNION ALL SELECT 'Diagnosis',  COUNT(*) FROM stg.Diagnosis
            UNION ALL SELECT 'Referral',   COUNT(*) FROM stg.Referral
            UNION ALL SELECT 'Treatment',  COUNT(*) FROM stg.Treatment
        ) AS n ON n.EntityName = r.EntityName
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
/* Runs the whole batch in dependency order. An application lock stops two loads
   from running at once. Any failure stops the run, and the failed step is in audit.AuditETL. */
CREATE OR ALTER PROCEDURE etl.usp_RunBatch
    @BatchId int
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    IF @BatchId IS NULL OR @BatchId < 1
        THROW 50020, '@BatchId must be a positive number.', 1;
    IF NOT EXISTS (SELECT 1 FROM stg.Encounter)
        THROW 50021, 'Staging is empty. Run etl.usp_LoadStaging first.', 1;

    DECLARE @LockResult int;
    EXEC @LockResult = sys.sp_getapplock @Resource = N'HI360_ETL', @LockMode = N'Exclusive', @LockOwner = N'Session', @LockTimeout = 0;
    IF @LockResult < 0
        THROW 50022, 'Another Health Intelligence 360 load is already running.', 1;

    BEGIN TRY
        EXEC etl.usp_LoadDimGeography @BatchId = @BatchId;
        EXEC etl.usp_LoadDimFacility @BatchId = @BatchId;
        EXEC etl.usp_LoadDimProvider @BatchId = @BatchId;
        EXEC etl.usp_LoadDimCondition @BatchId = @BatchId;
        EXEC etl.usp_LoadFactPopulation @BatchId = @BatchId;
        EXEC etl.usp_ValidatePatients @BatchId = @BatchId;
        EXEC etl.usp_LoadDimPatient @BatchId = @BatchId;
        EXEC etl.usp_ValidateEncounters @BatchId = @BatchId;
        EXEC etl.usp_LoadFactEncounter @BatchId = @BatchId;
        EXEC etl.usp_ValidateClinical @BatchId = @BatchId;
        EXEC etl.usp_LoadFactLaboratory @BatchId = @BatchId;
        EXEC etl.usp_LoadFactDiagnosis @BatchId = @BatchId;
        EXEC etl.usp_LoadFactReferral @BatchId = @BatchId;
        EXEC etl.usp_LoadFactTreatment @BatchId = @BatchId;
        EXEC etl.usp_SummarizeQuality @BatchId = @BatchId;
        EXEC sys.sp_releaseapplock @Resource = N'HI360_ETL', @LockOwner = N'Session';
    END TRY
    BEGIN CATCH
        EXEC sys.sp_releaseapplock @Resource = N'HI360_ETL', @LockOwner = N'Session';
        THROW;
    END CATCH;

    SELECT a.StepName, a.StepStatus, a.RowsInserted, a.RowsUpdated,
           DATEDIFF(MILLISECOND, a.StartedAt, a.EndedAt) AS DurationMs
    FROM audit.AuditETL AS a
    WHERE a.BatchId = @BatchId
      AND a.AuditKey > (SELECT MAX(b.AuditKey) - 15 FROM audit.AuditETL AS b WHERE b.BatchId = @BatchId)
    ORDER BY a.AuditKey;
END;
GO
PRINT '05 complete: load procedures are ready. Next: load staging, then EXEC etl.usp_RunBatch.';
GO
