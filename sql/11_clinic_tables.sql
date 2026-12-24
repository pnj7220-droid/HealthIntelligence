/*==============================================================================
  Health Intelligence 360  |  11_clinic_tables.sql
  Module  : Sexual Health and Wellness (fictional clinic network)
  Purpose : Create the clinic schema, staging tables, 20 clinic tables and reference lists.
            Clinic tables hold sensitive services, so report readers get no access to
            the clinic schema. They see results only through the rpt procedures.
  Safe to rerun: yes.
==============================================================================*/
USE HealthIntelligence360;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET NOCOUNT ON;
GO
IF SCHEMA_ID('clinic') IS NULL EXEC('CREATE SCHEMA clinic AUTHORIZATION dbo;');
GO
IF OBJECT_ID('stg.ClinicPatient', 'U') IS NULL
CREATE TABLE stg.ClinicPatient (
    RecordSeq varchar(100) NULL,
    PatientCode varchar(100) NULL,
    BirthDate varchar(100) NULL,
    Sex varchar(100) NULL,
    GenderIdentity varchar(100) NULL,
    RaceEthnicity varchar(100) NULL,
    PreferredLanguage varchar(100) NULL,
    InsuranceType varchar(100) NULL,
    AreaCode varchar(100) NULL
);
GO
IF OBJECT_ID('stg.ClinicAppointment', 'U') IS NULL
CREATE TABLE stg.ClinicAppointment (
    RecordSeq varchar(100) NULL,
    AppointmentCode varchar(100) NULL,
    PatientCode varchar(100) NULL,
    FacilityCode varchar(100) NULL,
    ServiceCode varchar(100) NULL,
    BookingChannel varchar(100) NULL,
    RequestedDate varchar(100) NULL,
    ScheduledAt varchar(100) NULL,
    AppointmentStatus varchar(100) NULL,
    ArrivedAt varchar(100) NULL,
    RegisteredAt varchar(100) NULL,
    RoomedAt varchar(100) NULL,
    SeenAt varchar(100) NULL,
    CheckedOutAt varchar(100) NULL
);
GO
IF OBJECT_ID('stg.ClinicInfectionTest', 'U') IS NULL
CREATE TABLE stg.ClinicInfectionTest (
    RecordSeq varchar(100) NULL,
    TestCode varchar(100) NULL,
    PatientCode varchar(100) NULL,
    FacilityCode varchar(100) NULL,
    InfectionCode varchar(100) NULL,
    SpecimenSite varchar(100) NULL,
    CollectedDate varchar(100) NULL,
    ResultDate varchar(100) NULL,
    TestResult varchar(100) NULL,
    NotifiedDate varchar(100) NULL,
    TreatedDate varchar(100) NULL
);
GO
IF OBJECT_ID('stg.ClinicPrevention', 'U') IS NULL
CREATE TABLE stg.ClinicPrevention (
    RecordSeq varchar(100) NULL,
    EpisodeCode varchar(100) NULL,
    PatientCode varchar(100) NULL,
    FacilityCode varchar(100) NULL,
    PreventionType varchar(100) NULL,
    AssessedDate varchar(100) NULL,
    OfferedDate varchar(100) NULL,
    StartedDate varchar(100) NULL,
    CoveredThrough varchar(100) NULL,
    HoursSinceExposure varchar(100) NULL
);
GO
IF OBJECT_ID('stg.ClinicHivCare', 'U') IS NULL
CREATE TABLE stg.ClinicHivCare (
    RecordSeq varchar(100) NULL,
    CaseCode varchar(100) NULL,
    PatientCode varchar(100) NULL,
    FacilityCode varchar(100) NULL,
    DiagnosisDate varchar(100) NULL,
    LinkedDate varchar(100) NULL,
    TreatmentStartDate varchar(100) NULL,
    FirstSuppressedDate varchar(100) NULL
);
GO
IF OBJECT_ID('stg.ClinicPartnerService', 'U') IS NULL
CREATE TABLE stg.ClinicPartnerService (
    RecordSeq varchar(100) NULL,
    IndexCode varchar(100) NULL,
    FacilityCode varchar(100) NULL,
    InfectionCode varchar(100) NULL,
    AssignedDate varchar(100) NULL,
    InterviewedDate varchar(100) NULL,
    PartnersNamed varchar(100) NULL,
    PartnersNotified varchar(100) NULL,
    PartnersTested varchar(100) NULL,
    PartnersTreated varchar(100) NULL
);
GO
IF OBJECT_ID('stg.ClinicReproductive', 'U') IS NULL
CREATE TABLE stg.ClinicReproductive (
    RecordSeq varchar(100) NULL,
    ReproductiveCode varchar(100) NULL,
    PatientCode varchar(100) NULL,
    FacilityCode varchar(100) NULL,
    VisitDate varchar(100) NULL,
    PregnancyGoalsAsked varchar(100) NULL,
    MethodRequested varchar(100) NULL,
    MethodProvidedDate varchar(100) NULL,
    CervicalScreenDue varchar(100) NULL,
    CervicalScreenDate varchar(100) NULL,
    AbnormalResult varchar(100) NULL,
    FollowUpDate varchar(100) NULL
);
GO
IF OBJECT_ID('stg.ClinicPregnancy', 'U') IS NULL
CREATE TABLE stg.ClinicPregnancy (
    RecordSeq varchar(100) NULL,
    PregnancyCode varchar(100) NULL,
    PatientCode varchar(100) NULL,
    FacilityCode varchar(100) NULL,
    FirstContactDate varchar(100) NULL,
    FirstVisitWeek varchar(100) NULL,
    FirstSyphilisScreenDate varchar(100) NULL,
    ThirdTrimesterScreenDate varchar(100) NULL,
    HivScreenDate varchar(100) NULL,
    DeliveryDate varchar(100) NULL,
    GestationWeeks varchar(100) NULL,
    BirthWeightGrams varchar(100) NULL,
    PostpartumVisitDate varchar(100) NULL,
    InfantFirstVisitDate varchar(100) NULL,
    BreastfeedingSixWeeks varchar(100) NULL
);
GO
IF OBJECT_ID('stg.ClinicChildHealth', 'U') IS NULL
CREATE TABLE stg.ClinicChildHealth (
    RecordSeq varchar(100) NULL,
    ChildVisitCode varchar(100) NULL,
    PatientCode varchar(100) NULL,
    FacilityCode varchar(100) NULL,
    VisitDate varchar(100) NULL,
    DevelopmentScreenDue varchar(100) NULL,
    DevelopmentScreenDone varchar(100) NULL,
    LeadTestDue varchar(100) NULL,
    LeadTestDone varchar(100) NULL,
    ConcernFound varchar(100) NULL,
    EarlyInterventionDate varchar(100) NULL
);
GO
IF OBJECT_ID('stg.ClinicDental', 'U') IS NULL
CREATE TABLE stg.ClinicDental (
    RecordSeq varchar(100) NULL,
    DentalCode varchar(100) NULL,
    PatientCode varchar(100) NULL,
    FacilityCode varchar(100) NULL,
    VisitDate varchar(100) NULL,
    VisitReason varchar(100) NULL,
    UntreatedDecay varchar(100) NULL,
    FluorideApplied varchar(100) NULL,
    SealantPlaced varchar(100) NULL,
    TreatmentPlanDate varchar(100) NULL,
    TreatmentCompletedDate varchar(100) NULL,
    TobaccoCounseled varchar(100) NULL
);
GO
IF OBJECT_ID('stg.ClinicImmunization', 'U') IS NULL
CREATE TABLE stg.ClinicImmunization (
    RecordSeq varchar(100) NULL,
    DoseCode varchar(100) NULL,
    PatientCode varchar(100) NULL,
    FacilityCode varchar(100) NULL,
    VaccineCode varchar(100) NULL,
    DoseNumber varchar(100) NULL,
    DosesNeeded varchar(100) NULL,
    DoseDate varchar(100) NULL
);
GO
IF OBJECT_ID('stg.ClinicScreening', 'U') IS NULL
CREATE TABLE stg.ClinicScreening (
    RecordSeq varchar(100) NULL,
    ScreeningCode varchar(100) NULL,
    PatientCode varchar(100) NULL,
    FacilityCode varchar(100) NULL,
    ScreeningType varchar(100) NULL,
    ScreenedDate varchar(100) NULL,
    IsPositive varchar(100) NULL,
    FollowUpDate varchar(100) NULL
);
GO
IF OBJECT_ID('stg.ClinicSurveyInvitation', 'U') IS NULL
CREATE TABLE stg.ClinicSurveyInvitation (
    RecordSeq varchar(100) NULL,
    InvitationCode varchar(100) NULL,
    FacilityCode varchar(100) NULL,
    ServiceCode varchar(100) NULL,
    SurveyCode varchar(100) NULL,
    DeliveryMode varchar(100) NULL,
    SurveyLanguage varchar(100) NULL,
    SentWeek varchar(100) NULL,
    CompletedDate varchar(100) NULL
);
GO
IF OBJECT_ID('stg.ClinicSurveyAnswer', 'U') IS NULL
CREATE TABLE stg.ClinicSurveyAnswer (
    RecordSeq varchar(100) NULL,
    AnswerCode varchar(100) NULL,
    InvitationCode varchar(100) NULL,
    QuestionCode varchar(100) NULL,
    Score varchar(100) NULL,
    AnsweredDate varchar(100) NULL
);
GO
IF OBJECT_ID('stg.ClinicStaffing', 'U') IS NULL
CREATE TABLE stg.ClinicStaffing (
    RecordSeq varchar(100) NULL,
    StaffingCode varchar(100) NULL,
    FacilityCode varchar(100) NULL,
    StaffRole varchar(100) NULL,
    MonthStart varchar(100) NULL,
    BudgetedFTE varchar(100) NULL,
    FilledFTE varchar(100) NULL,
    OvertimeHours varchar(100) NULL,
    TrainingDue varchar(100) NULL,
    TrainingDone varchar(100) NULL
);
GO
IF OBJECT_ID('stg.ClinicSupply', 'U') IS NULL
CREATE TABLE stg.ClinicSupply (
    RecordSeq varchar(100) NULL,
    SupplyCode varchar(100) NULL,
    FacilityCode varchar(100) NULL,
    ItemName varchar(100) NULL,
    MonthStart varchar(100) NULL,
    UnitsUsed varchar(100) NULL,
    UnitsOnHand varchar(100) NULL,
    DaysOutOfStock varchar(100) NULL
);
GO
IF OBJECT_ID('stg.ClinicInterfaceDay', 'U') IS NULL
CREATE TABLE stg.ClinicInterfaceDay (
    RecordSeq varchar(100) NULL,
    InterfaceDayCode varchar(100) NULL,
    InterfaceName varchar(100) NULL,
    MessageDate varchar(100) NULL,
    MessagesExpected varchar(100) NULL,
    MessagesReceived varchar(100) NULL,
    MessagesAccepted varchar(100) NULL,
    AverageDelayMinutes varchar(100) NULL
);
GO
IF OBJECT_ID('stg.ClinicFunding', 'U') IS NULL
CREATE TABLE stg.ClinicFunding (
    RecordSeq varchar(100) NULL,
    FundingCode varchar(100) NULL,
    FundName varchar(100) NULL,
    MonthStart varchar(100) NULL,
    BudgetAmount varchar(100) NULL,
    SpentAmount varchar(100) NULL
);
GO
IF OBJECT_ID('clinic.Service', 'U') IS NULL
CREATE TABLE clinic.Service (
    ServiceKey   int IDENTITY(1,1) NOT NULL CONSTRAINT PK_ClinicService PRIMARY KEY,
    ServiceCode  varchar(10) NOT NULL CONSTRAINT UQ_ClinicService_Code UNIQUE,
    ServiceName  varchar(80) NOT NULL,
    ProgramGroup varchar(50) NOT NULL,
    TargetDaysToVisit int    NOT NULL
);
GO
IF OBJECT_ID('clinic.SurveyQuestion', 'U') IS NULL
CREATE TABLE clinic.SurveyQuestion (
    QuestionCode varchar(10)  NOT NULL CONSTRAINT PK_SurveyQuestion PRIMARY KEY,
    SurveyCode   varchar(10)  NOT NULL,
    Theme        varchar(40)  NOT NULL,
    QuestionText varchar(200) NOT NULL
);
GO
IF OBJECT_ID('clinic.Objective', 'U') IS NULL
CREATE TABLE clinic.Objective (
    MeasureCode   varchar(30)  NOT NULL CONSTRAINT PK_ClinicObjective PRIMARY KEY,
    FrameworkArea varchar(60)  NOT NULL,
    MeasureName   varchar(120) NOT NULL,
    TargetValue   decimal(9,2) NOT NULL,
    LowerIsBetter bit          NOT NULL,
    OwnerRole     varchar(60)  NOT NULL
);
GO
IF OBJECT_ID('clinic.Patient', 'U') IS NULL
CREATE TABLE clinic.Patient (
    PatientKey int IDENTITY(1,1) NOT NULL CONSTRAINT PK_ClinicPatient PRIMARY KEY,
    PatientCode varchar(20) NOT NULL CONSTRAINT UQ_ClinicPatient_Code UNIQUE,
    BirthDate date NULL,
    Sex varchar(20) NOT NULL,
    GenderIdentity varchar(40) NOT NULL,
    RaceEthnicity varchar(60) NOT NULL,
    PreferredLanguage varchar(20) NOT NULL,
    InsuranceType varchar(20) NOT NULL,
    AreaKey int NOT NULL CONSTRAINT FK_ClinicPatient_Area REFERENCES dw.DimGeography (AreaKey),
    BatchId int NOT NULL
);
GO
IF OBJECT_ID('clinic.Appointment', 'U') IS NULL
CREATE TABLE clinic.Appointment (
    AppointmentKey bigint IDENTITY(1,1) NOT NULL CONSTRAINT PK_ClinicAppointment PRIMARY KEY,
    AppointmentCode varchar(20) NOT NULL CONSTRAINT UQ_ClinicAppointment_Code UNIQUE,
    PatientKey int NOT NULL CONSTRAINT FK_ClinicAppointment_Patient REFERENCES clinic.Patient (PatientKey),
    FacilityKey int NOT NULL CONSTRAINT FK_ClinicAppointment_Facility REFERENCES dw.DimFacility (FacilityKey),
    ServiceKey int NOT NULL CONSTRAINT FK_ClinicAppointment_Service REFERENCES clinic.Service (ServiceKey),
    BookingChannel varchar(30) NOT NULL,
    RequestedDate date NOT NULL,
    ScheduledAt datetime2(0) NULL,
    AppointmentStatus varchar(30) NOT NULL,
    ArrivedAt datetime2(0) NULL,
    RegisteredAt datetime2(0) NULL,
    RoomedAt datetime2(0) NULL,
    SeenAt datetime2(0) NULL,
    CheckedOutAt datetime2(0) NULL,
    BatchId int NOT NULL
);
GO
IF OBJECT_ID('clinic.InfectionTest', 'U') IS NULL
CREATE TABLE clinic.InfectionTest (
    InfectionTestKey bigint IDENTITY(1,1) NOT NULL CONSTRAINT PK_ClinicInfectionTest PRIMARY KEY,
    TestCode varchar(20) NOT NULL CONSTRAINT UQ_ClinicInfectionTest_Code UNIQUE,
    PatientKey int NOT NULL CONSTRAINT FK_ClinicInfectionTest_Patient REFERENCES clinic.Patient (PatientKey),
    FacilityKey int NOT NULL CONSTRAINT FK_ClinicInfectionTest_Facility REFERENCES dw.DimFacility (FacilityKey),
    InfectionCode varchar(10) NOT NULL,
    SpecimenSite varchar(30) NOT NULL,
    CollectedDate date NOT NULL,
    ResultDate date NULL,
    TestResult varchar(20) NOT NULL,
    NotifiedDate date NULL,
    TreatedDate date NULL,
    BatchId int NOT NULL
);
GO
IF OBJECT_ID('clinic.Prevention', 'U') IS NULL
CREATE TABLE clinic.Prevention (
    PreventionKey bigint IDENTITY(1,1) NOT NULL CONSTRAINT PK_ClinicPrevention PRIMARY KEY,
    EpisodeCode varchar(20) NOT NULL CONSTRAINT UQ_ClinicPrevention_Code UNIQUE,
    PatientKey int NOT NULL CONSTRAINT FK_ClinicPrevention_Patient REFERENCES clinic.Patient (PatientKey),
    FacilityKey int NOT NULL CONSTRAINT FK_ClinicPrevention_Facility REFERENCES dw.DimFacility (FacilityKey),
    PreventionType varchar(30) NOT NULL,
    AssessedDate date NOT NULL,
    OfferedDate date NULL,
    StartedDate date NULL,
    CoveredThrough date NULL,
    HoursSinceExposure int NULL,
    BatchId int NOT NULL
);
GO
IF OBJECT_ID('clinic.HivCare', 'U') IS NULL
CREATE TABLE clinic.HivCare (
    HivCareKey bigint IDENTITY(1,1) NOT NULL CONSTRAINT PK_ClinicHivCare PRIMARY KEY,
    CaseCode varchar(20) NOT NULL CONSTRAINT UQ_ClinicHivCare_Code UNIQUE,
    PatientKey int NOT NULL CONSTRAINT FK_ClinicHivCare_Patient REFERENCES clinic.Patient (PatientKey),
    FacilityKey int NOT NULL CONSTRAINT FK_ClinicHivCare_Facility REFERENCES dw.DimFacility (FacilityKey),
    DiagnosisDate date NOT NULL,
    LinkedDate date NULL,
    TreatmentStartDate date NULL,
    FirstSuppressedDate date NULL,
    BatchId int NOT NULL
);
GO
IF OBJECT_ID('clinic.PartnerService', 'U') IS NULL
CREATE TABLE clinic.PartnerService (
    PartnerServiceKey bigint IDENTITY(1,1) NOT NULL CONSTRAINT PK_ClinicPartnerService PRIMARY KEY,
    IndexCode varchar(20) NOT NULL CONSTRAINT UQ_ClinicPartnerService_Code UNIQUE,
    FacilityKey int NOT NULL CONSTRAINT FK_ClinicPartnerService_Facility REFERENCES dw.DimFacility (FacilityKey),
    InfectionCode varchar(10) NOT NULL,
    AssignedDate date NOT NULL,
    InterviewedDate date NULL,
    PartnersNamed int NULL,
    PartnersNotified int NULL,
    PartnersTested int NULL,
    PartnersTreated int NULL,
    BatchId int NOT NULL
);
GO
IF OBJECT_ID('clinic.Reproductive', 'U') IS NULL
CREATE TABLE clinic.Reproductive (
    ReproductiveKey bigint IDENTITY(1,1) NOT NULL CONSTRAINT PK_ClinicReproductive PRIMARY KEY,
    ReproductiveCode varchar(20) NOT NULL CONSTRAINT UQ_ClinicReproductive_Code UNIQUE,
    PatientKey int NOT NULL CONSTRAINT FK_ClinicReproductive_Patient REFERENCES clinic.Patient (PatientKey),
    FacilityKey int NOT NULL CONSTRAINT FK_ClinicReproductive_Facility REFERENCES dw.DimFacility (FacilityKey),
    VisitDate date NOT NULL,
    PregnancyGoalsAsked tinyint NULL,
    MethodRequested varchar(40) NULL,
    MethodProvidedDate date NULL,
    CervicalScreenDue tinyint NULL,
    CervicalScreenDate date NULL,
    AbnormalResult tinyint NULL,
    FollowUpDate date NULL,
    BatchId int NOT NULL
);
GO
IF OBJECT_ID('clinic.Pregnancy', 'U') IS NULL
CREATE TABLE clinic.Pregnancy (
    PregnancyKey bigint IDENTITY(1,1) NOT NULL CONSTRAINT PK_ClinicPregnancy PRIMARY KEY,
    PregnancyCode varchar(20) NOT NULL CONSTRAINT UQ_ClinicPregnancy_Code UNIQUE,
    PatientKey int NOT NULL CONSTRAINT FK_ClinicPregnancy_Patient REFERENCES clinic.Patient (PatientKey),
    FacilityKey int NOT NULL CONSTRAINT FK_ClinicPregnancy_Facility REFERENCES dw.DimFacility (FacilityKey),
    FirstContactDate date NOT NULL,
    FirstVisitWeek int NULL,
    FirstSyphilisScreenDate date NULL,
    ThirdTrimesterScreenDate date NULL,
    HivScreenDate date NULL,
    DeliveryDate date NULL,
    GestationWeeks int NULL,
    BirthWeightGrams int NULL,
    PostpartumVisitDate date NULL,
    InfantFirstVisitDate date NULL,
    BreastfeedingSixWeeks tinyint NULL,
    BatchId int NOT NULL
);
GO
IF OBJECT_ID('clinic.ChildHealth', 'U') IS NULL
CREATE TABLE clinic.ChildHealth (
    ChildHealthKey bigint IDENTITY(1,1) NOT NULL CONSTRAINT PK_ClinicChildHealth PRIMARY KEY,
    ChildVisitCode varchar(20) NOT NULL CONSTRAINT UQ_ClinicChildHealth_Code UNIQUE,
    PatientKey int NOT NULL CONSTRAINT FK_ClinicChildHealth_Patient REFERENCES clinic.Patient (PatientKey),
    FacilityKey int NOT NULL CONSTRAINT FK_ClinicChildHealth_Facility REFERENCES dw.DimFacility (FacilityKey),
    VisitDate date NOT NULL,
    DevelopmentScreenDue tinyint NULL,
    DevelopmentScreenDone tinyint NULL,
    LeadTestDue tinyint NULL,
    LeadTestDone tinyint NULL,
    ConcernFound tinyint NULL,
    EarlyInterventionDate date NULL,
    BatchId int NOT NULL
);
GO
IF OBJECT_ID('clinic.Dental', 'U') IS NULL
CREATE TABLE clinic.Dental (
    DentalKey bigint IDENTITY(1,1) NOT NULL CONSTRAINT PK_ClinicDental PRIMARY KEY,
    DentalCode varchar(20) NOT NULL CONSTRAINT UQ_ClinicDental_Code UNIQUE,
    PatientKey int NOT NULL CONSTRAINT FK_ClinicDental_Patient REFERENCES clinic.Patient (PatientKey),
    FacilityKey int NOT NULL CONSTRAINT FK_ClinicDental_Facility REFERENCES dw.DimFacility (FacilityKey),
    VisitDate date NOT NULL,
    VisitReason varchar(40) NOT NULL,
    UntreatedDecay tinyint NULL,
    FluorideApplied tinyint NULL,
    SealantPlaced tinyint NULL,
    TreatmentPlanDate date NULL,
    TreatmentCompletedDate date NULL,
    TobaccoCounseled tinyint NULL,
    BatchId int NOT NULL
);
GO
IF OBJECT_ID('clinic.Immunization', 'U') IS NULL
CREATE TABLE clinic.Immunization (
    ImmunizationKey bigint IDENTITY(1,1) NOT NULL CONSTRAINT PK_ClinicImmunization PRIMARY KEY,
    DoseCode varchar(20) NOT NULL CONSTRAINT UQ_ClinicImmunization_Code UNIQUE,
    PatientKey int NOT NULL CONSTRAINT FK_ClinicImmunization_Patient REFERENCES clinic.Patient (PatientKey),
    FacilityKey int NOT NULL CONSTRAINT FK_ClinicImmunization_Facility REFERENCES dw.DimFacility (FacilityKey),
    VaccineCode varchar(10) NOT NULL,
    DoseNumber int NULL,
    DosesNeeded int NULL,
    DoseDate date NOT NULL,
    BatchId int NOT NULL
);
GO
IF OBJECT_ID('clinic.Screening', 'U') IS NULL
CREATE TABLE clinic.Screening (
    ScreeningKey bigint IDENTITY(1,1) NOT NULL CONSTRAINT PK_ClinicScreening PRIMARY KEY,
    ScreeningCode varchar(20) NOT NULL CONSTRAINT UQ_ClinicScreening_Code UNIQUE,
    PatientKey int NOT NULL CONSTRAINT FK_ClinicScreening_Patient REFERENCES clinic.Patient (PatientKey),
    FacilityKey int NOT NULL CONSTRAINT FK_ClinicScreening_Facility REFERENCES dw.DimFacility (FacilityKey),
    ScreeningType varchar(30) NOT NULL,
    ScreenedDate date NOT NULL,
    IsPositive tinyint NULL,
    FollowUpDate date NULL,
    BatchId int NOT NULL
);
GO
IF OBJECT_ID('clinic.SurveyInvitation', 'U') IS NULL
CREATE TABLE clinic.SurveyInvitation (
    InvitationKey bigint IDENTITY(1,1) NOT NULL CONSTRAINT PK_ClinicSurveyInvitation PRIMARY KEY,
    InvitationCode varchar(20) NOT NULL CONSTRAINT UQ_ClinicSurveyInvitation_Code UNIQUE,
    FacilityKey int NOT NULL CONSTRAINT FK_ClinicSurveyInvitation_Facility REFERENCES dw.DimFacility (FacilityKey),
    ServiceKey int NOT NULL CONSTRAINT FK_ClinicSurveyInvitation_Service REFERENCES clinic.Service (ServiceKey),
    SurveyCode varchar(10) NOT NULL,
    DeliveryMode varchar(30) NOT NULL,
    SurveyLanguage varchar(20) NOT NULL,
    SentWeek date NOT NULL,
    CompletedDate date NULL,
    BatchId int NOT NULL
);
GO
IF OBJECT_ID('clinic.SurveyAnswer', 'U') IS NULL
CREATE TABLE clinic.SurveyAnswer (
    SurveyAnswerKey bigint IDENTITY(1,1) NOT NULL CONSTRAINT PK_ClinicSurveyAnswer PRIMARY KEY,
    AnswerCode varchar(20) NOT NULL CONSTRAINT UQ_ClinicSurveyAnswer_Code UNIQUE,
    InvitationKey bigint NOT NULL CONSTRAINT FK_ClinicSurveyAnswer_Invitation REFERENCES clinic.SurveyInvitation (InvitationKey),
    QuestionCode varchar(10) NOT NULL,
    Score int NOT NULL,
    AnsweredDate date NULL,
    BatchId int NOT NULL
);
GO
IF OBJECT_ID('clinic.Staffing', 'U') IS NULL
CREATE TABLE clinic.Staffing (
    StaffingKey bigint IDENTITY(1,1) NOT NULL CONSTRAINT PK_ClinicStaffing PRIMARY KEY,
    StaffingCode varchar(20) NOT NULL CONSTRAINT UQ_ClinicStaffing_Code UNIQUE,
    FacilityKey int NOT NULL CONSTRAINT FK_ClinicStaffing_Facility REFERENCES dw.DimFacility (FacilityKey),
    StaffRole varchar(50) NOT NULL,
    MonthStart date NOT NULL,
    BudgetedFTE decimal(6,2) NULL,
    FilledFTE decimal(6,2) NULL,
    OvertimeHours decimal(8,1) NULL,
    TrainingDue int NULL,
    TrainingDone int NULL,
    BatchId int NOT NULL
);
GO
IF OBJECT_ID('clinic.Supply', 'U') IS NULL
CREATE TABLE clinic.Supply (
    SupplyKey bigint IDENTITY(1,1) NOT NULL CONSTRAINT PK_ClinicSupply PRIMARY KEY,
    SupplyCode varchar(20) NOT NULL CONSTRAINT UQ_ClinicSupply_Code UNIQUE,
    FacilityKey int NOT NULL CONSTRAINT FK_ClinicSupply_Facility REFERENCES dw.DimFacility (FacilityKey),
    ItemName varchar(60) NOT NULL,
    MonthStart date NOT NULL,
    UnitsUsed int NULL,
    UnitsOnHand int NULL,
    DaysOutOfStock int NULL,
    BatchId int NOT NULL
);
GO
IF OBJECT_ID('clinic.InterfaceDay', 'U') IS NULL
CREATE TABLE clinic.InterfaceDay (
    InterfaceDayKey bigint IDENTITY(1,1) NOT NULL CONSTRAINT PK_ClinicInterfaceDay PRIMARY KEY,
    InterfaceDayCode varchar(20) NOT NULL CONSTRAINT UQ_ClinicInterfaceDay_Code UNIQUE,
    InterfaceName varchar(60) NOT NULL,
    MessageDate date NOT NULL,
    MessagesExpected int NULL,
    MessagesReceived int NULL,
    MessagesAccepted int NULL,
    AverageDelayMinutes decimal(9,1) NULL,
    BatchId int NOT NULL
);
GO
IF OBJECT_ID('clinic.Funding', 'U') IS NULL
CREATE TABLE clinic.Funding (
    FundingKey bigint IDENTITY(1,1) NOT NULL CONSTRAINT PK_ClinicFunding PRIMARY KEY,
    FundingCode varchar(20) NOT NULL CONSTRAINT UQ_ClinicFunding_Code UNIQUE,
    FundName varchar(60) NOT NULL,
    MonthStart date NOT NULL,
    BudgetAmount decimal(12,2) NULL,
    SpentAmount decimal(12,2) NULL,
    BatchId int NOT NULL
);
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_ClinicAppointment_Report' AND object_id = OBJECT_ID('clinic.Appointment'))
    CREATE INDEX IX_ClinicAppointment_Report ON clinic.Appointment (RequestedDate, FacilityKey, ServiceKey) INCLUDE (ScheduledAt, AppointmentStatus);
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_ClinicInfectionTest_Report' AND object_id = OBJECT_ID('clinic.InfectionTest'))
    CREATE INDEX IX_ClinicInfectionTest_Report ON clinic.InfectionTest (CollectedDate, InfectionCode) INCLUDE (SpecimenSite, TestResult, ResultDate, NotifiedDate, TreatedDate, PatientKey, FacilityKey);
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_ClinicScreening_Report' AND object_id = OBJECT_ID('clinic.Screening'))
    CREATE INDEX IX_ClinicScreening_Report ON clinic.Screening (ScreenedDate, ScreeningType) INCLUDE (IsPositive, FollowUpDate, FacilityKey);
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_ClinicSurveyAnswer_Report' AND object_id = OBJECT_ID('clinic.SurveyAnswer'))
    CREATE INDEX IX_ClinicSurveyAnswer_Report ON clinic.SurveyAnswer (InvitationKey) INCLUDE (QuestionCode, Score);
GO
INSERT INTO clinic.Service (ServiceCode, ServiceName, ProgramGroup, TargetDaysToVisit)
SELECT v.ServiceCode, v.ServiceName, v.ProgramGroup, v.TargetDaysToVisit
FROM (VALUES
    ('STI', 'STI screening and treatment', 'Sexual health', 3),
    ('HIVTEST', 'HIV testing and counseling', 'Sexual health', 2),
    ('HIVCARE', 'HIV primary care', 'HIV care and prevention', 7),
    ('PREP', 'PrEP start and follow up', 'HIV care and prevention', 7),
    ('PEP', 'PEP, urgent HIV prevention', 'HIV care and prevention', 0),
    ('HEPC', 'Hepatitis C evaluation and treatment', 'HIV care and prevention', 10),
    ('FAMPLAN', 'Family planning', 'Reproductive health', 7),
    ('CERVICAL', 'Cervical and anal cancer screening', 'Reproductive health', 14),
    ('PRENATAL', 'Prenatal and postpartum care', 'Maternal and child health', 7),
    ('CHILD', 'Infant and child health', 'Maternal and child health', 7),
    ('DENTAL', 'Dental care', 'Oral health', 14),
    ('IMMUNIZE', 'Vaccination', 'Prevention and wellness', 3),
    ('BEHAVIOR', 'Behavioral health', 'Prevention and wellness', 10),
    ('HARMRED', 'Harm reduction and naloxone', 'Prevention and wellness', 1),
    ('SOCIAL', 'Case management and social support', 'Prevention and wellness', 7)
) AS v (ServiceCode, ServiceName, ProgramGroup, TargetDaysToVisit)
WHERE NOT EXISTS (SELECT 1 FROM clinic.Service AS t WHERE t.ServiceCode = v.ServiceCode);
GO
INSERT INTO clinic.SurveyQuestion (QuestionCode, SurveyCode, Theme, QuestionText)
SELECT v.QuestionCode, v.SurveyCode, v.Theme, v.QuestionText
FROM (VALUES
    ('Q01', 'ALL', 'Access', 'I was able to get an appointment as soon as I needed one.'),
    ('Q02', 'ALL', 'Waiting time', 'The time I spent waiting today was reasonable.'),
    ('Q03', 'ALL', 'Respect', 'Staff treated me with respect.'),
    ('Q04', 'ALL', 'Privacy', 'I felt my privacy was protected.'),
    ('Q05', 'ALL', 'Respect', 'I felt welcome here as the person I am.'),
    ('Q06', 'ALL', 'Communication', 'Things were explained in a way I could understand.'),
    ('Q07', 'ALL', 'Communication', 'I had enough say in decisions about my care.'),
    ('Q08', 'ALL', 'Follow through', 'I know what happens next and how to get my results.'),
    ('Q09', 'ALL', 'Overall', 'I got the help I came for.'),
    ('Q10', 'ALL', 'Overall', 'I would recommend this clinic to someone I care about.'),
    ('S01', 'VISIT', 'Comfort', 'I felt comfortable talking about my sexual health.'),
    ('S02', 'VISIT', 'Prevention', 'I was told about ways to protect my health that fit my life.'),
    ('D01', 'DENTAL', 'Comfort', 'The dental team kept me as comfortable as possible.'),
    ('D02', 'DENTAL', 'Cost and plan', 'I understood my treatment plan and any cost.'),
    ('M01', 'FAMILY', 'Family support', 'My questions about pregnancy, feeding or my child were answered.'),
    ('M02', 'FAMILY', 'Family support', 'I was connected to other help my family needed.')
) AS v (QuestionCode, SurveyCode, Theme, QuestionText)
WHERE NOT EXISTS (SELECT 1 FROM clinic.SurveyQuestion AS t WHERE t.QuestionCode = v.QuestionCode);
GO
INSERT INTO clinic.Objective (MeasureCode, FrameworkArea, MeasureName, TargetValue, LowerIsBetter, OwnerRole)
SELECT v.MeasureCode, v.FrameworkArea, v.MeasureName, v.TargetValue, v.LowerIsBetter, v.OwnerRole
FROM (VALUES
    ('ACCESS_ON_TARGET', 'Operational and workforce analytics', 'Appointments scheduled within the service target, percent', 75, 0, 'Clinic operations manager'),
    ('NO_SHOW', 'Operational and workforce analytics', 'No-show rate among booked appointments, percent', 12, 1, 'Clinic operations manager'),
    ('VISIT_90_MIN', 'Operational and workforce analytics', 'Completed visits finished within 90 minutes, percent', 85, 0, 'Clinic operations manager'),
    ('STI_TREATED_7D', 'Epidemiological and clinical intelligence', 'Curable infections treated within 7 days of result, percent', 85, 0, 'Sexual health lead'),
    ('HIV_LINKED_30D', 'Epidemiological and clinical intelligence', 'New HIV diagnoses linked to care within 30 days, percent', 90, 0, 'HIV services lead'),
    ('PREP_START', 'Epidemiological and clinical intelligence', 'People offered PrEP who start, percent', 60, 0, 'HIV services lead'),
    ('SYPHILIS_3RD_TRIM', 'Epidemiological and clinical intelligence', 'Pregnancies with third trimester syphilis screening, percent', 90, 0, 'Maternal and child health lead'),
    ('DENTAL_COMPLETE', 'Epidemiological and clinical intelligence', 'Dental treatment plans completed within 90 days, percent', 65, 0, 'Dental director'),
    ('SCREEN_FOLLOWUP', 'Epidemiological and clinical intelligence', 'Positive wellness screens followed up within 30 days, percent', 70, 0, 'Behavioral health lead'),
    ('SURVEY_TOP_BOX', 'Executive performance', 'Survey answers of 4 or 5 on would recommend, percent', 85, 0, 'Patient experience lead'),
    ('SURVEY_RESPONSE', 'Executive performance', 'Survey response rate, percent', 30, 0, 'Patient experience lead'),
    ('VACANCY', 'Operational and workforce analytics', 'Vacant share of budgeted positions, percent', 10, 1, 'Workforce lead'),
    ('INTERFACE_ACCEPT', 'Data integration and interoperability', 'Expected interface messages accepted, percent', 97, 0, 'Data engineer')
) AS v (MeasureCode, FrameworkArea, MeasureName, TargetValue, LowerIsBetter, OwnerRole)
WHERE NOT EXISTS (SELECT 1 FROM clinic.Objective AS t WHERE t.MeasureCode = v.MeasureCode);
GO
INSERT INTO gov.DataQualityRule (RuleCode, EntityName, RuleName, QualityDimension, Severity, ThresholdPct, StewardRole, Treatment)
SELECT v.RuleCode, v.EntityName, v.RuleName, v.QualityDimension, v.Severity, v.ThresholdPct, v.StewardRole, v.Treatment
FROM (VALUES
    ('CLN-01', 'Clinic', 'Duplicate record code in extract', 'Uniqueness', 'Reject', 0.5, 'Clinic data steward', 'Keep the first record, quarantine the rest'),
    ('CLN-02', 'Clinic', 'Patient not found', 'Consistency', 'Reject', 0.25, 'Clinic data steward', 'Quarantine'),
    ('CLN-03', 'Clinic', 'Site or service not found', 'Consistency', 'Reject', 0.25, 'Clinic data steward', 'Quarantine'),
    ('CLN-04', 'Clinic', 'Main date missing, invalid or in the future', 'Validity', 'Reject', 0.25, 'Clinic data steward', 'Quarantine'),
    ('CLN-05', 'Clinic', 'Visit times out of order', 'Consistency', 'Warn', 0.25, 'Clinic data steward', 'Load the visit with all visit times blank'),
    ('CLN-06', 'Clinic', 'Survey score outside 1 to 5', 'Validity', 'Reject', 0.25, 'Clinic data steward', 'Quarantine'),
    ('CLN-07', 'Clinic', 'Result dated before collection', 'Consistency', 'Warn', 0.25, 'Clinic data steward', 'Load with a blank result date'),
    ('CLN-08', 'Clinic', 'Survey invitation not found', 'Consistency', 'Reject', 0.5, 'Clinic data steward', 'Quarantine'),
    ('CLN-09', 'Clinic', 'Birth date missing or invalid', 'Validity', 'Warn', 0.5, 'Clinic data steward', 'Load with a blank birth date'),
    ('CLN-10', 'Clinic', 'Area code not found', 'Consistency', 'Warn', 0.5, 'Clinic data steward', 'Load against the Unknown area')
) AS v (RuleCode, EntityName, RuleName, QualityDimension, Severity, ThresholdPct, StewardRole, Treatment)
WHERE NOT EXISTS (SELECT 1 FROM gov.DataQualityRule AS t WHERE t.RuleCode = v.RuleCode);
GO
PRINT '11 complete: clinic tables and reference lists are ready.';
GO
