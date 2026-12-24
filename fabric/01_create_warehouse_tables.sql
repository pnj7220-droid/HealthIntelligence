/*==============================================================================
  Health Intelligence 360  |  fabric/01_create_warehouse_tables.sql
  Target  : Microsoft Fabric Data Warehouse (not SQL Server)
  Status  : IMPLEMENTATION TEMPLATE, never run in a Fabric tenant. Column names, order, sizes and
            NOT NULL rules are tested against the CSV files. NOT ENFORCED is Fabric syntax.
  Differences from the SQL Server version: varchar instead of nvarchar, no tinyint,
  no identity keys (rows join on codes), and keys declared NOT ENFORCED.
  Column order matches the CSV files in data/dashboard_ready/powerbi.
==============================================================================*/
CREATE SCHEMA hi;
GO
CREATE TABLE hi.DimDate (DateKey int NOT NULL, FullDate date NOT NULL, CalendarYear smallint NOT NULL, QuarterNumber smallint NOT NULL,
    MonthNumber smallint NOT NULL, MonthShort varchar(3) NOT NULL, MonthStart date NOT NULL, IsWeekend smallint NOT NULL,
    FiscalYear smallint NOT NULL, MMWRYear smallint NOT NULL, MMWRWeek smallint NOT NULL);
CREATE TABLE hi.DimGeography (AreaCode varchar(10) NOT NULL, AreaName varchar(100) NOT NULL, RegionName varchar(100) NOT NULL, RuralUrban varchar(20) NOT NULL,
    DeprivationQuintile smallint NULL, CentroidLongitude decimal(9,4) NULL, CentroidLatitude decimal(9,4) NULL);
CREATE TABLE hi.DimFacility (FacilityCode varchar(10) NOT NULL, FacilityName varchar(150) NOT NULL, FacilityType varchar(100) NOT NULL,
    FacilityAreaCode varchar(10) NOT NULL, MonthlyCapacity int NULL);
CREATE TABLE hi.DimCondition (ConditionCode varchar(10) NOT NULL, ConditionName varchar(100) NOT NULL, ConditionGroup varchar(50) NOT NULL,
    ICD10Code varchar(10) NOT NULL, IsReportable smallint NOT NULL, TargetTurnaroundDays int NULL);
CREATE TABLE hi.FactEncounter (EncounterCode varchar(20) NOT NULL, DateKey int NOT NULL, FacilityCode varchar(10) NOT NULL, AreaCode varchar(10) NOT NULL,
    AgeGroup varchar(10) NOT NULL, Sex varchar(10) NOT NULL, RaceEthnicity varchar(60) NOT NULL, InsuranceType varchar(20) NOT NULL,
    VisitType varchar(30) NOT NULL, DurationMinutes int NULL, WaitMinutes int NULL);
CREATE TABLE hi.FactLaboratory (LabCode varchar(20) NOT NULL, DateKey int NOT NULL, ConditionCode varchar(10) NOT NULL, FacilityCode varchar(10) NOT NULL,
    AreaCode varchar(10) NOT NULL, AgeGroup varchar(10) NOT NULL, Sex varchar(10) NOT NULL, RaceEthnicity varchar(60) NOT NULL,
    InsuranceType varchar(20) NOT NULL, TestResult varchar(20) NOT NULL, TurnaroundDays int NULL);
CREATE TABLE hi.FactDiagnosis (DiagnosisCode varchar(20) NOT NULL, DateKey int NOT NULL, ConditionCode varchar(10) NOT NULL, FacilityCode varchar(10) NOT NULL,
    AreaCode varchar(10) NOT NULL, AgeGroup varchar(10) NOT NULL, Sex varchar(10) NOT NULL, RaceEthnicity varchar(60) NOT NULL, InsuranceType varchar(20) NOT NULL);
CREATE TABLE hi.FactReferral (ReferralCode varchar(20) NOT NULL, DateKey int NOT NULL, ReferralDate date NOT NULL, ConditionCode varchar(10) NOT NULL,
    FacilityCode varchar(10) NOT NULL, AreaCode varchar(10) NOT NULL, AgeGroup varchar(10) NOT NULL, Sex varchar(10) NOT NULL,
    RaceEthnicity varchar(60) NOT NULL, InsuranceType varchar(20) NOT NULL, DaysToLinkage int NULL, ReferralStatus varchar(30) NOT NULL);
CREATE TABLE hi.FactPopulation (AreaCode varchar(10) NOT NULL, PopulationYear smallint NOT NULL, AgeGroup varchar(10) NOT NULL, Sex varchar(10) NOT NULL, PopulationCount int NOT NULL);
CREATE TABLE hi.DataQuality (BatchId int NOT NULL, EntityName varchar(30) NOT NULL, RuleCode varchar(10) NOT NULL, RuleName varchar(150) NOT NULL,
    QualityDimension varchar(20) NOT NULL, Severity varchar(10) NOT NULL, RecordsTested int NOT NULL, RecordsFailed int NOT NULL,
    FailureRatePct decimal(9,4) NOT NULL, ThresholdPct decimal(9,4) NOT NULL, RuleStatus varchar(10) NOT NULL, StewardRole varchar(60) NOT NULL);
CREATE TABLE hi.LoadAudit (LoadId varchar(50) NOT NULL, TableName varchar(100) NOT NULL, RowsLoaded bigint NOT NULL, LoadedAt datetime2(6) NOT NULL);
GO
ALTER TABLE hi.DimDate      ADD CONSTRAINT PK_DimDate      PRIMARY KEY NONCLUSTERED (DateKey)       NOT ENFORCED;
ALTER TABLE hi.DimGeography ADD CONSTRAINT PK_DimGeography PRIMARY KEY NONCLUSTERED (AreaCode)      NOT ENFORCED;
ALTER TABLE hi.DimFacility  ADD CONSTRAINT PK_DimFacility  PRIMARY KEY NONCLUSTERED (FacilityCode)  NOT ENFORCED;
ALTER TABLE hi.DimCondition ADD CONSTRAINT PK_DimCondition PRIMARY KEY NONCLUSTERED (ConditionCode) NOT ENFORCED;
GO
