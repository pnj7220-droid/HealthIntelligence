/*==============================================================================
  Health Intelligence 360  |  02_schemas_and_tables.sql
  Purpose : Create schemas, staging tables, dimensions, facts, and audit tables.
  Safe to rerun: yes. Each object is created only when it is missing.

  Schemas
    stg    raw extracts, every column text, nothing trusted yet
    ref    small lookup lists
    dw     star schema (dimensions and facts)
    audit  pipeline history and data quality evidence
    etl    load procedures
    rpt    reporting views and procedures (the SSRS replacement layer)
    gov    data quality rules
    ops    supervisory workflow
    sec    row level security
==============================================================================*/
USE HealthIntelligence360;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO
IF SCHEMA_ID('stg')   IS NULL EXEC('CREATE SCHEMA stg AUTHORIZATION dbo;');
IF SCHEMA_ID('ref')   IS NULL EXEC('CREATE SCHEMA ref AUTHORIZATION dbo;');
IF SCHEMA_ID('dw')    IS NULL EXEC('CREATE SCHEMA dw AUTHORIZATION dbo;');
IF SCHEMA_ID('audit') IS NULL EXEC('CREATE SCHEMA audit AUTHORIZATION dbo;');
IF SCHEMA_ID('etl')   IS NULL EXEC('CREATE SCHEMA etl AUTHORIZATION dbo;');
IF SCHEMA_ID('rpt')   IS NULL EXEC('CREATE SCHEMA rpt AUTHORIZATION dbo;');
IF SCHEMA_ID('gov')   IS NULL EXEC('CREATE SCHEMA gov AUTHORIZATION dbo;');
IF SCHEMA_ID('ops')   IS NULL EXEC('CREATE SCHEMA ops AUTHORIZATION dbo;');
IF SCHEMA_ID('sec')   IS NULL EXEC('CREATE SCHEMA sec AUTHORIZATION dbo;');
GO

/*------------------------------ STAGING ---------------------------------------
  Column order matches the CSV files exactly because BULK INSERT maps by position.
------------------------------------------------------------------------------*/
IF OBJECT_ID('stg.Geography', 'U') IS NULL
CREATE TABLE stg.Geography (
    AreaCode varchar(50) NULL, AreaName varchar(100) NULL, RegionName varchar(100) NULL,
    RuralUrban varchar(50) NULL, DeprivationQuintile varchar(50) NULL,
    CentroidLongitude varchar(50) NULL, CentroidLatitude varchar(50) NULL
);
GO
IF OBJECT_ID('stg.Facility', 'U') IS NULL
CREATE TABLE stg.Facility (
    FacilityCode varchar(50) NULL, FacilityName varchar(150) NULL, FacilityType varchar(100) NULL,
    AreaCode varchar(50) NULL, OpenDate varchar(50) NULL, MonthlyCapacity varchar(50) NULL
);
GO
IF OBJECT_ID('stg.Provider', 'U') IS NULL
CREATE TABLE stg.Provider (
    ProviderCode varchar(50) NULL, ProviderRole varchar(100) NULL, FacilityCode varchar(50) NULL
);
GO
IF OBJECT_ID('stg.Condition', 'U') IS NULL
CREATE TABLE stg.Condition (
    ConditionCode varchar(50) NULL, ConditionName varchar(100) NULL, ConditionGroup varchar(50) NULL,
    ICD10Code varchar(50) NULL, IsReportable varchar(50) NULL, TargetTurnaroundDays varchar(50) NULL
);
GO
IF OBJECT_ID('stg.Population', 'U') IS NULL
CREATE TABLE stg.Population (
    AreaCode varchar(50) NULL, PopulationYear varchar(50) NULL, AgeGroup varchar(50) NULL,
    Sex varchar(50) NULL, PopulationCount varchar(50) NULL
);
GO
IF OBJECT_ID('stg.Patient', 'U') IS NULL
CREATE TABLE stg.Patient (
    RecordSeq varchar(50) NULL, PatientCode varchar(50) NULL, BirthDate varchar(50) NULL,
    Sex varchar(50) NULL, RaceEthnicity varchar(100) NULL, InsuranceType varchar(50) NULL,
    AreaCode varchar(50) NULL, EffectiveDate varchar(50) NULL
);
GO
IF OBJECT_ID('stg.Encounter', 'U') IS NULL
CREATE TABLE stg.Encounter (
    RecordSeq varchar(50) NULL, EncounterCode varchar(50) NULL, PatientCode varchar(50) NULL,
    FacilityCode varchar(50) NULL, ProviderCode varchar(50) NULL, EncounterDate varchar(50) NULL,
    VisitType varchar(50) NULL, DurationMinutes varchar(50) NULL, WaitMinutes varchar(50) NULL,
    ExtractedAt varchar(50) NULL
);
GO
IF OBJECT_ID('stg.Laboratory', 'U') IS NULL
CREATE TABLE stg.Laboratory (
    RecordSeq varchar(50) NULL, LabCode varchar(50) NULL, EncounterCode varchar(50) NULL,
    ConditionCode varchar(50) NULL, CollectionDate varchar(50) NULL, ResultDate varchar(50) NULL,
    RawResult varchar(100) NULL, ExtractedAt varchar(50) NULL
);
GO
IF OBJECT_ID('stg.Diagnosis', 'U') IS NULL
CREATE TABLE stg.Diagnosis (
    RecordSeq varchar(50) NULL, DiagnosisCode varchar(50) NULL, EncounterCode varchar(50) NULL,
    ConditionCode varchar(50) NULL, DiagnosisDate varchar(50) NULL, DiagnosisRank varchar(50) NULL
);
GO
IF OBJECT_ID('stg.Referral', 'U') IS NULL
CREATE TABLE stg.Referral (
    RecordSeq varchar(50) NULL, ReferralCode varchar(50) NULL, EncounterCode varchar(50) NULL,
    ConditionCode varchar(50) NULL, ReferralDate varchar(50) NULL, LinkageDate varchar(50) NULL,
    ReferralStatus varchar(50) NULL
);
GO
IF OBJECT_ID('stg.Treatment', 'U') IS NULL
CREATE TABLE stg.Treatment (
    RecordSeq varchar(50) NULL, TreatmentCode varchar(50) NULL, EncounterCode varchar(50) NULL,
    ConditionCode varchar(50) NULL, StartDate varchar(50) NULL, EndDate varchar(50) NULL,
    Outcome varchar(50) NULL
);
GO

/*------------------------------ REFERENCE AND GOVERNANCE --------------------*/
IF OBJECT_ID('ref.ResultCodeMap', 'U') IS NULL
CREATE TABLE ref.ResultCodeMap (
    RawResultLower varchar(100) NOT NULL CONSTRAINT PK_ResultCodeMap PRIMARY KEY,
    StandardResult varchar(20)  NOT NULL
        CONSTRAINT CK_ResultCodeMap_Standard CHECK (StandardResult IN ('Positive', 'Negative', 'Indeterminate'))
);
GO
IF OBJECT_ID('gov.DataQualityRule', 'U') IS NULL
CREATE TABLE gov.DataQualityRule (
    RuleCode         varchar(10)  NOT NULL CONSTRAINT PK_DataQualityRule PRIMARY KEY,
    EntityName       varchar(30)  NOT NULL,
    RuleName         varchar(150) NOT NULL,
    QualityDimension varchar(20)  NOT NULL,
    Severity         varchar(10)  NOT NULL CONSTRAINT CK_DataQualityRule_Severity CHECK (Severity IN ('Reject', 'Warn')),
    ThresholdPct     decimal(5,2) NOT NULL,
    StewardRole      varchar(60)  NOT NULL,
    Treatment        varchar(200) NOT NULL
);
GO

/*------------------------------ DIMENSIONS -----------------------------------
  Key -1 in every dimension is the "Unknown" member, so a fact row never needs a
  NULL dimension key and inner joins never silently lose records.
------------------------------------------------------------------------------*/
IF OBJECT_ID('dw.DimDate', 'U') IS NULL
CREATE TABLE dw.DimDate (
    DateKey       int         NOT NULL CONSTRAINT PK_DimDate PRIMARY KEY,
    FullDate      date        NOT NULL CONSTRAINT UQ_DimDate_FullDate UNIQUE,
    CalendarYear  smallint    NOT NULL,
    QuarterNumber tinyint     NOT NULL,
    MonthNumber   tinyint     NOT NULL,
    MonthShort    char(3)     NOT NULL,
    MonthStart    date        NOT NULL,
    DayOfMonth    tinyint     NOT NULL,
    WeekdayNumber tinyint     NOT NULL,
    IsWeekend     bit         NOT NULL,
    FiscalYear    smallint    NOT NULL,
    MMWRYear      smallint    NOT NULL,
    MMWRWeek      tinyint     NOT NULL
);
GO
IF OBJECT_ID('dw.DimGeography', 'U') IS NULL
CREATE TABLE dw.DimGeography (
    AreaKey             int IDENTITY(1,1) NOT NULL CONSTRAINT PK_DimGeography PRIMARY KEY,
    AreaCode            varchar(10)  NOT NULL CONSTRAINT UQ_DimGeography_AreaCode UNIQUE,
    AreaName            varchar(100) NOT NULL,
    RegionName          varchar(100) NOT NULL,
    RuralUrban          varchar(20)  NOT NULL,
    DeprivationQuintile tinyint      NULL,
    CentroidLongitude   decimal(9,4) NULL,
    CentroidLatitude    decimal(9,4) NULL
);
GO
IF OBJECT_ID('dw.DimFacility', 'U') IS NULL
CREATE TABLE dw.DimFacility (
    FacilityKey     int IDENTITY(1,1) NOT NULL CONSTRAINT PK_DimFacility PRIMARY KEY,
    FacilityCode    varchar(10)  NOT NULL CONSTRAINT UQ_DimFacility_FacilityCode UNIQUE,
    FacilityName    varchar(150) NOT NULL,
    FacilityType    varchar(100) NOT NULL,
    AreaKey         int          NOT NULL CONSTRAINT FK_DimFacility_Geography REFERENCES dw.DimGeography (AreaKey),
    OpenDate        date         NULL,
    MonthlyCapacity int          NULL
);
GO
IF OBJECT_ID('dw.DimProvider', 'U') IS NULL
CREATE TABLE dw.DimProvider (
    ProviderKey  int IDENTITY(1,1) NOT NULL CONSTRAINT PK_DimProvider PRIMARY KEY,
    ProviderCode varchar(10)  NOT NULL CONSTRAINT UQ_DimProvider_ProviderCode UNIQUE,
    ProviderRole varchar(100) NOT NULL,
    FacilityKey  int          NOT NULL CONSTRAINT FK_DimProvider_Facility REFERENCES dw.DimFacility (FacilityKey)
);
GO
IF OBJECT_ID('dw.DimCondition', 'U') IS NULL
CREATE TABLE dw.DimCondition (
    ConditionKey         int IDENTITY(1,1) NOT NULL CONSTRAINT PK_DimCondition PRIMARY KEY,
    ConditionCode        varchar(10)  NOT NULL CONSTRAINT UQ_DimCondition_ConditionCode UNIQUE,
    ConditionName        varchar(100) NOT NULL,
    ConditionGroup       varchar(50)  NOT NULL,
    ICD10Code            varchar(10)  NOT NULL,
    IsReportable         bit          NOT NULL,
    TargetTurnaroundDays int          NULL
);
GO
/* Type 2 slowly changing dimension: a new row is added when a patient moves area
   or changes coverage, so past encounters keep the attributes true at the time.
   EffectiveTo is exclusive. */
IF OBJECT_ID('dw.DimPatient', 'U') IS NULL
CREATE TABLE dw.DimPatient (
    PatientKey    int IDENTITY(1,1) NOT NULL CONSTRAINT PK_DimPatient PRIMARY KEY,
    PatientCode   varchar(20)  NOT NULL,
    BirthDate     date         NULL,
    Sex           varchar(10)  NOT NULL,
    RaceEthnicity varchar(60)  NOT NULL,
    InsuranceType varchar(20)  NOT NULL,
    AreaKey       int          NOT NULL CONSTRAINT FK_DimPatient_Geography REFERENCES dw.DimGeography (AreaKey),
    EffectiveFrom date         NOT NULL,
    EffectiveTo   date         NOT NULL,
    IsCurrent     bit          NOT NULL,
    BatchId       int          NOT NULL,
    CONSTRAINT UQ_DimPatient_Version UNIQUE (PatientCode, EffectiveFrom),
    CONSTRAINT CK_DimPatient_Dates CHECK (EffectiveTo > EffectiveFrom)
);
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'UX_DimPatient_OneCurrent' AND object_id = OBJECT_ID('dw.DimPatient'))
    CREATE UNIQUE INDEX UX_DimPatient_OneCurrent ON dw.DimPatient (PatientCode) WHERE IsCurrent = 1;
GO

/*------------------------------ FACTS ---------------------------------------*/
IF OBJECT_ID('dw.FactEncounter', 'U') IS NULL
CREATE TABLE dw.FactEncounter (
    EncounterKey     bigint IDENTITY(1,1) NOT NULL CONSTRAINT PK_FactEncounter PRIMARY KEY,
    EncounterCode    varchar(20) NOT NULL CONSTRAINT UQ_FactEncounter_EncounterCode UNIQUE,
    PatientKey       int         NOT NULL CONSTRAINT FK_FactEncounter_Patient   REFERENCES dw.DimPatient (PatientKey),
    FacilityKey      int         NOT NULL CONSTRAINT FK_FactEncounter_Facility  REFERENCES dw.DimFacility (FacilityKey),
    ProviderKey      int         NOT NULL CONSTRAINT FK_FactEncounter_Provider  REFERENCES dw.DimProvider (ProviderKey),
    AreaKey          int         NOT NULL CONSTRAINT FK_FactEncounter_Geography REFERENCES dw.DimGeography (AreaKey),
    EncounterDateKey int         NOT NULL CONSTRAINT FK_FactEncounter_Date      REFERENCES dw.DimDate (DateKey),
    EncounterDate    date        NOT NULL,
    VisitType        varchar(30) NOT NULL,
    AgeYears         smallint    NULL,
    AgeGroup         varchar(10) NOT NULL,
    DurationMinutes  int         NULL,
    WaitMinutes      int         NULL,
    BatchId          int         NOT NULL
);
GO
IF OBJECT_ID('dw.FactLaboratory', 'U') IS NULL
CREATE TABLE dw.FactLaboratory (
    LaboratoryKey     bigint IDENTITY(1,1) NOT NULL CONSTRAINT PK_FactLaboratory PRIMARY KEY,
    LabCode           varchar(20) NOT NULL CONSTRAINT UQ_FactLaboratory_LabCode UNIQUE,
    EncounterKey      bigint      NOT NULL CONSTRAINT FK_FactLaboratory_Encounter REFERENCES dw.FactEncounter (EncounterKey),
    ConditionKey      int         NOT NULL CONSTRAINT FK_FactLaboratory_Condition REFERENCES dw.DimCondition (ConditionKey),
    CollectionDateKey int         NOT NULL CONSTRAINT FK_FactLaboratory_Date      REFERENCES dw.DimDate (DateKey),
    CollectionDate    date        NOT NULL,
    ResultDate        date        NULL,
    TurnaroundDays    int         NULL,
    TestResult        varchar(20) NOT NULL
        CONSTRAINT CK_FactLaboratory_Result CHECK (TestResult IN ('Positive', 'Negative', 'Indeterminate', 'Unknown')),
    BatchId           int         NOT NULL
);
GO
IF OBJECT_ID('dw.FactDiagnosis', 'U') IS NULL
CREATE TABLE dw.FactDiagnosis (
    DiagnosisKey     bigint IDENTITY(1,1) NOT NULL CONSTRAINT PK_FactDiagnosis PRIMARY KEY,
    DiagnosisCode    varchar(20) NOT NULL CONSTRAINT UQ_FactDiagnosis_DiagnosisCode UNIQUE,
    EncounterKey     bigint      NOT NULL CONSTRAINT FK_FactDiagnosis_Encounter REFERENCES dw.FactEncounter (EncounterKey),
    ConditionKey     int         NOT NULL CONSTRAINT FK_FactDiagnosis_Condition REFERENCES dw.DimCondition (ConditionKey),
    DiagnosisDateKey int         NOT NULL CONSTRAINT FK_FactDiagnosis_Date      REFERENCES dw.DimDate (DateKey),
    DiagnosisDate    date        NOT NULL,
    DiagnosisRank    int         NULL,
    BatchId          int         NOT NULL
);
GO
IF OBJECT_ID('dw.FactReferral', 'U') IS NULL
CREATE TABLE dw.FactReferral (
    ReferralKey     bigint IDENTITY(1,1) NOT NULL CONSTRAINT PK_FactReferral PRIMARY KEY,
    ReferralCode    varchar(20) NOT NULL CONSTRAINT UQ_FactReferral_ReferralCode UNIQUE,
    EncounterKey    bigint      NOT NULL CONSTRAINT FK_FactReferral_Encounter REFERENCES dw.FactEncounter (EncounterKey),
    ConditionKey    int         NOT NULL CONSTRAINT FK_FactReferral_Condition REFERENCES dw.DimCondition (ConditionKey),
    ReferralDateKey int         NOT NULL CONSTRAINT FK_FactReferral_Date      REFERENCES dw.DimDate (DateKey),
    ReferralDate    date        NOT NULL,
    LinkageDate     date        NULL,
    DaysToLinkage   int         NULL,
    ReferralStatus  varchar(30) NOT NULL,
    BatchId         int         NOT NULL,
    CONSTRAINT CK_FactReferral_Dates CHECK (LinkageDate IS NULL OR LinkageDate >= ReferralDate)
);
GO
IF OBJECT_ID('dw.FactTreatment', 'U') IS NULL
CREATE TABLE dw.FactTreatment (
    TreatmentKey     bigint IDENTITY(1,1) NOT NULL CONSTRAINT PK_FactTreatment PRIMARY KEY,
    TreatmentCode    varchar(20) NOT NULL CONSTRAINT UQ_FactTreatment_TreatmentCode UNIQUE,
    EncounterKey     bigint      NOT NULL CONSTRAINT FK_FactTreatment_Encounter REFERENCES dw.FactEncounter (EncounterKey),
    ConditionKey     int         NOT NULL CONSTRAINT FK_FactTreatment_Condition REFERENCES dw.DimCondition (ConditionKey),
    StartDateKey     int         NOT NULL CONSTRAINT FK_FactTreatment_Date      REFERENCES dw.DimDate (DateKey),
    StartDate        date        NOT NULL,
    EndDate          date        NULL,
    TreatmentOutcome varchar(30) NOT NULL,
    BatchId          int         NOT NULL
);
GO
IF OBJECT_ID('dw.FactPopulation', 'U') IS NULL
CREATE TABLE dw.FactPopulation (
    AreaKey         int         NOT NULL CONSTRAINT FK_FactPopulation_Geography REFERENCES dw.DimGeography (AreaKey),
    PopulationYear  smallint    NOT NULL,
    AgeGroup        varchar(10) NOT NULL,
    Sex             varchar(10) NOT NULL,
    PopulationCount int         NOT NULL CONSTRAINT CK_FactPopulation_Count CHECK (PopulationCount >= 0),
    CONSTRAINT PK_FactPopulation PRIMARY KEY (AreaKey, PopulationYear, AgeGroup, Sex)
);
GO

/*------------------------------ AUDIT ---------------------------------------*/
IF OBJECT_ID('audit.AuditETL', 'U') IS NULL
CREATE TABLE audit.AuditETL (
    AuditKey     bigint IDENTITY(1,1) NOT NULL CONSTRAINT PK_AuditETL PRIMARY KEY,
    BatchId      int            NOT NULL,
    StepName     varchar(100)   NOT NULL,
    StepStatus   varchar(10)    NOT NULL CONSTRAINT CK_AuditETL_Status CHECK (StepStatus IN ('Running', 'Succeeded', 'Failed')),
    StartedAt    datetime2(3)   NOT NULL CONSTRAINT DF_AuditETL_StartedAt DEFAULT (SYSUTCDATETIME()),
    EndedAt      datetime2(3)   NULL,
    RowsInserted int            NULL,
    RowsUpdated  int            NULL,
    ErrorMessage nvarchar(4000) NULL
);
GO
IF OBJECT_ID('audit.DataQualityException', 'U') IS NULL
CREATE TABLE audit.DataQualityException (
    ExceptionKey bigint IDENTITY(1,1) NOT NULL CONSTRAINT PK_DataQualityException PRIMARY KEY,
    BatchId      int         NOT NULL,
    EntityName   varchar(30) NOT NULL,
    RuleCode     varchar(10) NOT NULL CONSTRAINT FK_DataQualityException_Rule REFERENCES gov.DataQualityRule (RuleCode),
    RecordSeq    int         NOT NULL,
    BusinessKey  varchar(50) NULL,
    IsRejected   bit         NOT NULL
);
GO
IF OBJECT_ID('audit.AuditDataQuality', 'U') IS NULL
CREATE TABLE audit.AuditDataQuality (
    BatchId        int          NOT NULL,
    RuleCode       varchar(10)  NOT NULL CONSTRAINT FK_AuditDataQuality_Rule REFERENCES gov.DataQualityRule (RuleCode),
    RecordsTested  int          NOT NULL,
    RecordsFailed  int          NOT NULL,
    FailureRatePct decimal(7,3) NOT NULL,
    RuleStatus     varchar(10)  NOT NULL,
    CONSTRAINT PK_AuditDataQuality PRIMARY KEY (BatchId, RuleCode)
);
GO

/*------------------------------ INDEXES -------------------------------------*/
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_FactEncounter_DateFacility' AND object_id = OBJECT_ID('dw.FactEncounter'))
    CREATE INDEX IX_FactEncounter_DateFacility ON dw.FactEncounter (EncounterDate, FacilityKey) INCLUDE (PatientKey, AreaKey, AgeGroup, WaitMinutes);
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_FactLaboratory_ConditionDate' AND object_id = OBJECT_ID('dw.FactLaboratory'))
    CREATE INDEX IX_FactLaboratory_ConditionDate ON dw.FactLaboratory (ConditionKey, CollectionDate) INCLUDE (TestResult, EncounterKey, TurnaroundDays);
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_FactLaboratory_Encounter' AND object_id = OBJECT_ID('dw.FactLaboratory'))
    CREATE INDEX IX_FactLaboratory_Encounter ON dw.FactLaboratory (EncounterKey);
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_FactReferral_Date' AND object_id = OBJECT_ID('dw.FactReferral'))
    CREATE INDEX IX_FactReferral_Date ON dw.FactReferral (ReferralDate, ConditionKey) INCLUDE (EncounterKey, LinkageDate, DaysToLinkage);
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_DataQualityException_Batch' AND object_id = OBJECT_ID('audit.DataQualityException'))
    CREATE INDEX IX_DataQualityException_Batch ON audit.DataQualityException (BatchId, EntityName, RecordSeq) INCLUDE (IsRejected, RuleCode);
GO
PRINT '02 complete: schemas, tables and indexes are ready.';
GO
