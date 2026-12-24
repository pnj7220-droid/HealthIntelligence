/*==============================================================================
  Health Intelligence 360  |  04_staging_load.sql
  Purpose : Load raw CSV extracts and expose cleaned, typed staging views.
  Safe to rerun: yes (CREATE OR ALTER).

  Why the views matter: in SQL Server, TRY_CAST('' AS date) returns 1900-01-01 and
  TRY_CAST('' AS int) returns 0. Every column is therefore trimmed and passed
  through NULLIF(value, '') before casting. The last column in each file also has
  any carriage return removed, so Windows line endings cannot corrupt values.
==============================================================================*/
USE HealthIntelligence360;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO
/* Load all 11 files of one batch folder. @DataPath must be a folder the SQL SERVER
   SERVICE can read (not merely your own login), ending without a slash, for example
   C:\HI360\data\raw or /repo/data/raw. */
CREATE OR ALTER PROCEDURE etl.usp_LoadStaging
    @DataPath    nvarchar(400),
    @BatchFolder nvarchar(50)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @DataPath IS NULL OR @BatchFolder IS NULL OR @BatchFolder LIKE N'%[^A-Za-z0-9_]%'
        THROW 50010, 'Supply @DataPath, and a @BatchFolder made of letters, digits and underscores.', 1;

    DECLARE @Slash nchar(1) = CASE WHEN CHARINDEX(N'/', @DataPath) > 0 THEN N'/' ELSE N'\' END;
    DECLARE @Files TABLE (LoadOrder int NOT NULL PRIMARY KEY, TableName sysname NOT NULL, FileName nvarchar(100) NOT NULL);
    INSERT INTO @Files (LoadOrder, TableName, FileName)
    VALUES (1, N'Geography',  N'geography.csv'),  (2, N'Facility',   N'facility.csv'),
           (3, N'Provider',   N'provider.csv'),   (4, N'Condition',  N'condition.csv'),
           (5, N'Population', N'population.csv'), (6, N'Patient',    N'patient.csv'),
           (7, N'Encounter',  N'encounter.csv'),  (8, N'Laboratory', N'laboratory.csv'),
           (9, N'Diagnosis',  N'diagnosis.csv'),  (10, N'Referral',  N'referral.csv'),
           (11, N'Treatment', N'treatment.csv');

    DECLARE @i int = 1, @Table sysname, @Path nvarchar(600), @Sql nvarchar(max), @Rows bigint;
    WHILE @i <= 11
    BEGIN
        SELECT @Table = f.TableName, @Path = @DataPath + @Slash + @BatchFolder + @Slash + f.FileName
        FROM @Files AS f WHERE f.LoadOrder = @i;

        /* BULK INSERT cannot take a variable path, so the statement is built here.
           The table name comes only from the list above; quotes in the path are doubled. */
        SET @Sql = N'TRUNCATE TABLE stg.' + QUOTENAME(@Table) + N'; '
                 + N'BULK INSERT stg.' + QUOTENAME(@Table)
                 + N' FROM ''' + REPLACE(@Path, N'''', N'''''') + N''''
                 + N' WITH (FORMAT = ''CSV'', FIRSTROW = 2, ROWTERMINATOR = ''0x0a'', TABLOCK, MAXERRORS = 0);'
                 + N' SELECT @RowsOut = COUNT_BIG(*) FROM stg.' + QUOTENAME(@Table) + N';';
        EXEC sys.sp_executesql @Sql, N'@RowsOut bigint OUTPUT', @RowsOut = @Rows OUTPUT;

        IF @Rows = 0
        BEGIN
            DECLARE @Msg nvarchar(700) = N'No rows were loaded from ' + @Path;
            THROW 50011, @Msg, 1;
        END;
        PRINT CONCAT(N'Loaded ', @Rows, N' rows into stg.', @Table);
        SET @i += 1;
    END;
END;
GO

CREATE OR ALTER VIEW stg.vw_Geography AS
SELECT NULLIF(TRIM(s.AreaCode), '')   AS AreaCode,
       NULLIF(TRIM(s.AreaName), '')   AS AreaName,
       NULLIF(TRIM(s.RegionName), '') AS RegionName,
       NULLIF(TRIM(s.RuralUrban), '') AS RuralUrban,
       TRY_CAST(NULLIF(TRIM(s.DeprivationQuintile), '') AS tinyint)      AS DeprivationQuintile,
       TRY_CAST(NULLIF(TRIM(s.CentroidLongitude), '') AS decimal(9,4))   AS CentroidLongitude,
       TRY_CAST(NULLIF(TRIM(REPLACE(s.CentroidLatitude, CHAR(13), '')), '') AS decimal(9,4)) AS CentroidLatitude
FROM stg.Geography AS s;
GO
CREATE OR ALTER VIEW stg.vw_Facility AS
SELECT NULLIF(TRIM(s.FacilityCode), '') AS FacilityCode,
       NULLIF(TRIM(s.FacilityName), '') AS FacilityName,
       NULLIF(TRIM(s.FacilityType), '') AS FacilityType,
       NULLIF(TRIM(s.AreaCode), '')     AS AreaCode,
       TRY_CAST(NULLIF(TRIM(s.OpenDate), '') AS date) AS OpenDate,
       TRY_CAST(NULLIF(TRIM(REPLACE(s.MonthlyCapacity, CHAR(13), '')), '') AS int) AS MonthlyCapacity
FROM stg.Facility AS s;
GO
CREATE OR ALTER VIEW stg.vw_Provider AS
SELECT NULLIF(TRIM(s.ProviderCode), '') AS ProviderCode,
       NULLIF(TRIM(s.ProviderRole), '') AS ProviderRole,
       NULLIF(TRIM(REPLACE(s.FacilityCode, CHAR(13), '')), '') AS FacilityCode
FROM stg.Provider AS s;
GO
CREATE OR ALTER VIEW stg.vw_Condition AS
SELECT NULLIF(TRIM(s.ConditionCode), '')  AS ConditionCode,
       NULLIF(TRIM(s.ConditionName), '')  AS ConditionName,
       NULLIF(TRIM(s.ConditionGroup), '') AS ConditionGroup,
       NULLIF(TRIM(s.ICD10Code), '')      AS ICD10Code,
       TRY_CAST(NULLIF(TRIM(s.IsReportable), '') AS bit) AS IsReportable,
       TRY_CAST(NULLIF(TRIM(REPLACE(s.TargetTurnaroundDays, CHAR(13), '')), '') AS int) AS TargetTurnaroundDays
FROM stg.Condition AS s;
GO
CREATE OR ALTER VIEW stg.vw_Population AS
SELECT NULLIF(TRIM(s.AreaCode), '') AS AreaCode,
       TRY_CAST(NULLIF(TRIM(s.PopulationYear), '') AS smallint) AS PopulationYear,
       NULLIF(TRIM(s.AgeGroup), '') AS AgeGroup,
       NULLIF(TRIM(s.Sex), '')      AS Sex,
       TRY_CAST(NULLIF(TRIM(REPLACE(s.PopulationCount, CHAR(13), '')), '') AS int) AS PopulationCount
FROM stg.Population AS s;
GO
CREATE OR ALTER VIEW stg.vw_Patient AS
SELECT TRY_CAST(NULLIF(TRIM(s.RecordSeq), '') AS int)  AS RecordSeq,
       NULLIF(TRIM(s.PatientCode), '')                 AS PatientCode,
       TRY_CAST(NULLIF(TRIM(s.BirthDate), '') AS date) AS BirthDate,
       NULLIF(TRIM(s.Sex), '')                         AS Sex,
       NULLIF(TRIM(s.RaceEthnicity), '')               AS RaceEthnicity,
       NULLIF(TRIM(s.InsuranceType), '')               AS InsuranceType,
       NULLIF(TRIM(s.AreaCode), '')                    AS AreaCode,
       TRY_CAST(NULLIF(TRIM(REPLACE(s.EffectiveDate, CHAR(13), '')), '') AS date) AS EffectiveDate
FROM stg.Patient AS s;
GO
CREATE OR ALTER VIEW stg.vw_Encounter AS
SELECT TRY_CAST(NULLIF(TRIM(s.RecordSeq), '') AS int)       AS RecordSeq,
       NULLIF(TRIM(s.EncounterCode), '')                    AS EncounterCode,
       NULLIF(TRIM(s.PatientCode), '')                      AS PatientCode,
       NULLIF(TRIM(s.FacilityCode), '')                     AS FacilityCode,
       NULLIF(TRIM(s.ProviderCode), '')                     AS ProviderCode,
       TRY_CAST(NULLIF(TRIM(s.EncounterDate), '') AS date)  AS EncounterDate,
       NULLIF(TRIM(s.VisitType), '')                        AS VisitType,
       TRY_CAST(NULLIF(TRIM(s.DurationMinutes), '') AS int) AS DurationMinutes,
       TRY_CAST(NULLIF(TRIM(s.WaitMinutes), '') AS int)     AS WaitMinutes,
       TRY_CAST(NULLIF(TRIM(REPLACE(s.ExtractedAt, CHAR(13), '')), '') AS datetime2(0)) AS ExtractedAt
FROM stg.Encounter AS s;
GO
CREATE OR ALTER VIEW stg.vw_Laboratory AS
SELECT TRY_CAST(NULLIF(TRIM(s.RecordSeq), '') AS int)       AS RecordSeq,
       NULLIF(TRIM(s.LabCode), '')                          AS LabCode,
       NULLIF(TRIM(s.EncounterCode), '')                    AS EncounterCode,
       NULLIF(TRIM(s.ConditionCode), '')                    AS ConditionCode,
       TRY_CAST(NULLIF(TRIM(s.CollectionDate), '') AS date) AS CollectionDate,
       TRY_CAST(NULLIF(TRIM(s.ResultDate), '') AS date)     AS ResultDate,
       LOWER(NULLIF(TRIM(s.RawResult), ''))                 AS RawResultLower,
       TRY_CAST(NULLIF(TRIM(REPLACE(s.ExtractedAt, CHAR(13), '')), '') AS datetime2(0)) AS ExtractedAt
FROM stg.Laboratory AS s;
GO
CREATE OR ALTER VIEW stg.vw_Diagnosis AS
SELECT TRY_CAST(NULLIF(TRIM(s.RecordSeq), '') AS int)      AS RecordSeq,
       NULLIF(TRIM(s.DiagnosisCode), '')                   AS DiagnosisCode,
       NULLIF(TRIM(s.EncounterCode), '')                   AS EncounterCode,
       NULLIF(TRIM(s.ConditionCode), '')                   AS ConditionCode,
       TRY_CAST(NULLIF(TRIM(s.DiagnosisDate), '') AS date) AS DiagnosisDate,
       TRY_CAST(NULLIF(TRIM(REPLACE(s.DiagnosisRank, CHAR(13), '')), '') AS int) AS DiagnosisRank
FROM stg.Diagnosis AS s;
GO
CREATE OR ALTER VIEW stg.vw_Referral AS
SELECT TRY_CAST(NULLIF(TRIM(s.RecordSeq), '') AS int)     AS RecordSeq,
       NULLIF(TRIM(s.ReferralCode), '')                   AS ReferralCode,
       NULLIF(TRIM(s.EncounterCode), '')                  AS EncounterCode,
       NULLIF(TRIM(s.ConditionCode), '')                  AS ConditionCode,
       TRY_CAST(NULLIF(TRIM(s.ReferralDate), '') AS date) AS ReferralDate,
       TRY_CAST(NULLIF(TRIM(s.LinkageDate), '') AS date)  AS LinkageDate,
       NULLIF(TRIM(REPLACE(s.ReferralStatus, CHAR(13), '')), '') AS ReferralStatus
FROM stg.Referral AS s;
GO
CREATE OR ALTER VIEW stg.vw_Treatment AS
SELECT TRY_CAST(NULLIF(TRIM(s.RecordSeq), '') AS int)  AS RecordSeq,
       NULLIF(TRIM(s.TreatmentCode), '')               AS TreatmentCode,
       NULLIF(TRIM(s.EncounterCode), '')               AS EncounterCode,
       NULLIF(TRIM(s.ConditionCode), '')               AS ConditionCode,
       TRY_CAST(NULLIF(TRIM(s.StartDate), '') AS date) AS StartDate,
       TRY_CAST(NULLIF(TRIM(s.EndDate), '') AS date)   AS EndDate,
       NULLIF(TRIM(REPLACE(s.Outcome, CHAR(13), '')), '') AS TreatmentOutcome
FROM stg.Treatment AS s;
GO
PRINT '04 complete: staging loader and typed views are ready.';
GO
