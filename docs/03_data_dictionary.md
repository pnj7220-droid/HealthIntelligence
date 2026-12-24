# Data dictionary

Generated from the table scripts. Staging tables mirror the CSV files, with every column as text, and are not repeated here.

## ref.ResultCodeMap

| Column | Type | Null | Notes |
|---|---|---|---|
| RawResultLower | varchar(100) | No |  |
| StandardResult | varchar(20) | No |  |

## gov.DataQualityRule

| Column | Type | Null | Notes |
|---|---|---|---|
| RuleCode | varchar(10) | No |  |
| EntityName | varchar(30) | No |  |
| RuleName | varchar(150) | No |  |
| QualityDimension | varchar(20) | No |  |
| Severity | varchar(10) | No |  |
| ThresholdPct | decimal(5,2) | No | Highest acceptable failure rate |
| StewardRole | varchar(60) | No |  |
| Treatment | varchar(200) | No |  |

## dw.DimDate

| Column | Type | Null | Notes |
|---|---|---|---|
| DateKey | int | No | Date as yyyymmdd |
| FullDate | date | No |  |
| CalendarYear | smallint | No |  |
| QuarterNumber | tinyint | No |  |
| MonthNumber | tinyint | No |  |
| MonthShort | char(3) | No |  |
| MonthStart | date | No |  |
| DayOfMonth | tinyint | No |  |
| WeekdayNumber | tinyint | No |  |
| IsWeekend | bit | No |  |
| FiscalYear | smallint | No | Fiscal year starting 1 July |
| MMWRYear | smallint | No | Year that holds the Wednesday of the week |
| MMWRWeek | tinyint | No | CDC epidemiological week (Sunday to Saturday) |

## dw.DimGeography

| Column | Type | Null | Notes |
|---|---|---|---|
| AreaKey | int | No | Surrogate key |
| AreaCode | varchar(10) | No |  |
| AreaName | varchar(100) | No |  |
| RegionName | varchar(100) | No |  |
| RuralUrban | varchar(20) | No |  |
| DeprivationQuintile | tinyint | Yes | 1 least deprived to 5 most deprived |
| CentroidLongitude | decimal(9,4) | Yes |  |
| CentroidLatitude | decimal(9,4) | Yes |  |

## dw.DimFacility

| Column | Type | Null | Notes |
|---|---|---|---|
| FacilityKey | int | No | Surrogate key |
| FacilityCode | varchar(10) | No |  |
| FacilityName | varchar(150) | No |  |
| FacilityType | varchar(100) | No |  |
| AreaKey | int | No | Area of residence; -1 is Unknown. References dw.DimGeography |
| OpenDate | date | Yes |  |
| MonthlyCapacity | int | Yes | Planned encounters per month |

## dw.DimProvider

| Column | Type | Null | Notes |
|---|---|---|---|
| ProviderKey | int | No | Surrogate key |
| ProviderCode | varchar(10) | No |  |
| ProviderRole | varchar(100) | No |  |
| FacilityKey | int | No | References dw.DimFacility |

## dw.DimCondition

| Column | Type | Null | Notes |
|---|---|---|---|
| ConditionKey | int | No | Surrogate key |
| ConditionCode | varchar(10) | No |  |
| ConditionName | varchar(100) | No |  |
| ConditionGroup | varchar(50) | No |  |
| ICD10Code | varchar(10) | No |  |
| IsReportable | bit | No |  |
| TargetTurnaroundDays | int | Yes |  |

## dw.DimPatient

| Column | Type | Null | Notes |
|---|---|---|---|
| PatientKey | int | No | Surrogate key |
| PatientCode | varchar(20) | No |  |
| BirthDate | date | Yes |  |
| Sex | varchar(10) | No |  |
| RaceEthnicity | varchar(60) | No | Synthetic, assigned independently of outcomes |
| InsuranceType | varchar(20) | No |  |
| AreaKey | int | No | Area of residence; -1 is Unknown. References dw.DimGeography |
| EffectiveFrom | date | No | First day this patient version applies |
| EffectiveTo | date | No | First day it no longer applies (exclusive) |
| IsCurrent | bit | No | 1 for the version in force now |
| BatchId | int | No | Batch that last wrote the row |

## dw.FactEncounter

| Column | Type | Null | Notes |
|---|---|---|---|
| EncounterKey | bigint | No | Surrogate key |
| EncounterCode | varchar(20) | No |  |
| PatientKey | int | No | References dw.DimPatient |
| FacilityKey | int | No | References dw.DimFacility |
| ProviderKey | int | No | References dw.DimProvider |
| AreaKey | int | No | Area of residence; -1 is Unknown. References dw.DimGeography |
| EncounterDateKey | int | No | References dw.DimDate |
| EncounterDate | date | No |  |
| VisitType | varchar(30) | No |  |
| AgeYears | smallint | Yes | Completed years on the encounter date |
| AgeGroup | varchar(10) | No | 0-17, 18-34, 35-49, 50-64, 65+, Unknown |
| DurationMinutes | int | Yes |  |
| WaitMinutes | int | Yes | Minutes from arrival to being seen |
| BatchId | int | No | Batch that last wrote the row |

## dw.FactLaboratory

| Column | Type | Null | Notes |
|---|---|---|---|
| LaboratoryKey | bigint | No | Surrogate key |
| LabCode | varchar(20) | No |  |
| EncounterKey | bigint | No | References dw.FactEncounter |
| ConditionKey | int | No | References dw.DimCondition |
| CollectionDateKey | int | No | References dw.DimDate |
| CollectionDate | date | No |  |
| ResultDate | date | Yes |  |
| TurnaroundDays | int | Yes | Days from collection to result |
| TestResult | varchar(20) | No | Positive, Negative, Indeterminate or Unknown |
| BatchId | int | No | Batch that last wrote the row |

## dw.FactDiagnosis

| Column | Type | Null | Notes |
|---|---|---|---|
| DiagnosisKey | bigint | No | Surrogate key |
| DiagnosisCode | varchar(20) | No |  |
| EncounterKey | bigint | No | References dw.FactEncounter |
| ConditionKey | int | No | References dw.DimCondition |
| DiagnosisDateKey | int | No | References dw.DimDate |
| DiagnosisDate | date | No |  |
| DiagnosisRank | int | Yes |  |
| BatchId | int | No | Batch that last wrote the row |

## dw.FactReferral

| Column | Type | Null | Notes |
|---|---|---|---|
| ReferralKey | bigint | No | Surrogate key |
| ReferralCode | varchar(20) | No |  |
| EncounterKey | bigint | No | References dw.FactEncounter |
| ConditionKey | int | No | References dw.DimCondition |
| ReferralDateKey | int | No | References dw.DimDate |
| ReferralDate | date | No |  |
| LinkageDate | date | Yes |  |
| DaysToLinkage | int | Yes | Days from referral to first linked visit |
| ReferralStatus | varchar(30) | No | Open, Linked, Closed not linked, Needs review |
| BatchId | int | No | Batch that last wrote the row |

## dw.FactTreatment

| Column | Type | Null | Notes |
|---|---|---|---|
| TreatmentKey | bigint | No | Surrogate key |
| TreatmentCode | varchar(20) | No |  |
| EncounterKey | bigint | No | References dw.FactEncounter |
| ConditionKey | int | No | References dw.DimCondition |
| StartDateKey | int | No | References dw.DimDate |
| StartDate | date | No |  |
| EndDate | date | Yes |  |
| TreatmentOutcome | varchar(30) | No |  |
| BatchId | int | No | Batch that last wrote the row |

## dw.FactPopulation

| Column | Type | Null | Notes |
|---|---|---|---|
| AreaKey | int | No | Area of residence; -1 is Unknown. References dw.DimGeography |
| PopulationYear | smallint | No |  |
| AgeGroup | varchar(10) | No | 0-17, 18-34, 35-49, 50-64, 65+, Unknown |
| Sex | varchar(10) | No |  |
| PopulationCount | int | No |  |

## audit.AuditETL

| Column | Type | Null | Notes |
|---|---|---|---|
| AuditKey | bigint | No | Surrogate key |
| BatchId | int | No | Batch that last wrote the row |
| StepName | varchar(100) | No |  |
| StepStatus | varchar(10) | No |  |
| StartedAt | datetime2(3) | No |  |
| EndedAt | datetime2(3) | Yes |  |
| RowsInserted | int | Yes |  |
| RowsUpdated | int | Yes |  |
| ErrorMessage | nvarchar(4000) | Yes |  |

## audit.DataQualityException

| Column | Type | Null | Notes |
|---|---|---|---|
| ExceptionKey | bigint | No | Surrogate key |
| BatchId | int | No | Batch that last wrote the row |
| EntityName | varchar(30) | No |  |
| RuleCode | varchar(10) | No | References gov.DataQualityRule |
| RecordSeq | int | No | Row number within the extract file |
| BusinessKey | varchar(50) | Yes |  |
| IsRejected | bit | No | 1 if the row was quarantined |

## audit.AuditDataQuality

| Column | Type | Null | Notes |
|---|---|---|---|
| BatchId | int | No | Batch that last wrote the row |
| RuleCode | varchar(10) | No | References gov.DataQualityRule |
| RecordsTested | int | No |  |
| RecordsFailed | int | No |  |
| FailureRatePct | decimal(7,3) | No |  |
| RuleStatus | varchar(10) | No | Pass, Within threshold, or Breach |

## rpt.ReportCatalog

| Column | Type | Null | Notes |
|---|---|---|---|
| ReportCode | varchar(40) | No |  |
| ReportTitle | varchar(150) | No |  |
| ProcedureName | sysname | No |  |
| Purpose | varchar(300) | No |  |
| OwnerRole | varchar(60) | No |  |
| IsActive | bit | No |  |

## rpt.ReportSubscription

| Column | Type | Null | Notes |
|---|---|---|---|
| SubscriptionId | int | No | Surrogate key |
| SubscriptionName | varchar(100) | No |  |
| ReportCode | varchar(40) | No | References rpt.ReportCatalog |
| Frequency | varchar(10) | No |  |
| DateWindow | varchar(20) | No |  |
| FacilityCode | varchar(10) | Yes |  |
| ConditionCode | varchar(10) | Yes |  |
| OutputFormat | varchar(5) | No |  |
| IsActive | bit | No |  |

## rpt.ReportExecutionLog

| Column | Type | Null | Notes |
|---|---|---|---|
| ExecutionId | bigint | No | Surrogate key |
| ReportCode | varchar(40) | No |  |
| RequestedBy | sysname | No |  |
| StartDate | date | Yes |  |
| EndDate | date | Yes |  |
| FacilityCode | varchar(10) | Yes |  |
| ConditionCode | varchar(10) | Yes |  |
| StartedAt | datetime2(3) | No |  |
| EndedAt | datetime2(3) | Yes |  |
| RowsReturned | int | Yes |  |
| RunStatus | varchar(10) | No |  |
| ErrorMessage | nvarchar(4000) | Yes |  |

## ops.StaffMember

| Column | Type | Null | Notes |
|---|---|---|---|
| StaffId | int | No | Surrogate key |
| StaffCode | varchar(10) | No |  |
| RoleTitle | varchar(80) | No |  |
| IsSupervisor | bit | No |  |
| WeeklyHours | decimal(4,1) | No |  |
| ProjectSharePct | decimal(5,2) | No |  |
| IsActive | bit | No |  |

## ops.WorkRequest

| Column | Type | Null | Notes |
|---|---|---|---|
| RequestId | int | No | Surrogate key |
| RequestTitle | varchar(150) | No |  |
| RequesterUnit | varchar(80) | No |  |
| PriorityLevel | tinyint | No |  |
| ReceivedDate | date | No |  |
| DueDate | date | No |  |
| EstimatedHours | decimal(6,1) | No |  |
| HoursSpent | decimal(6,1) | No |  |
| AuthorId | int | No | References ops.StaffMember |
| WorkStage | varchar(20) | No |  |
| ReleasedDate | date | Yes |  |

## ops.ApprovalTransition

| Column | Type | Null | Notes |
|---|---|---|---|
| FromStage | varchar(20) | No |  |
| ToStage | varchar(20) | No |  |
| RequiresSupervisor | bit | No |  |
| AuthorMayAct | bit | No |  |

## ops.ApprovalHistory

| Column | Type | Null | Notes |
|---|---|---|---|
| HistoryId | bigint | No | Surrogate key |
| RequestId | int | No | References ops.WorkRequest |
| FromStage | varchar(20) | No |  |
| ToStage | varchar(20) | No |  |
| ActorId | int | No | References ops.StaffMember |
| ReviewNote | nvarchar(500) | Yes |  |
| ActedAt | datetime2(3) | No |  |

# Clinic module

## clinic.Service

| Column | Type | Null | Notes |
|---|---|---|---|
| ServiceKey | int | No | Surrogate key |
| ServiceCode | varchar(10) | No |  |
| ServiceName | varchar(80) | No |  |
| ProgramGroup | varchar(50) | No |  |
| TargetDaysToVisit | int | No |  |

## clinic.SurveyQuestion

| Column | Type | Null | Notes |
|---|---|---|---|
| QuestionCode | varchar(10) | No |  |
| SurveyCode | varchar(10) | No |  |
| Theme | varchar(40) | No |  |
| QuestionText | varchar(200) | No |  |

## clinic.Objective

| Column | Type | Null | Notes |
|---|---|---|---|
| MeasureCode | varchar(30) | No |  |
| FrameworkArea | varchar(60) | No |  |
| MeasureName | varchar(120) | No |  |
| TargetValue | decimal(9,2) | No |  |
| LowerIsBetter | bit | No |  |
| OwnerRole | varchar(60) | No |  |

## clinic.Patient

| Column | Type | Null | Notes |
|---|---|---|---|
| PatientKey | int | No | Surrogate key |
| PatientCode | varchar(20) | No |  |
| BirthDate | date | Yes |  |
| Sex | varchar(20) | No |  |
| GenderIdentity | varchar(40) | No |  |
| RaceEthnicity | varchar(60) | No |  |
| PreferredLanguage | varchar(20) | No |  |
| InsuranceType | varchar(20) | No |  |
| AreaKey | int | No | References dw.DimGeography |
| BatchId | int | No |  |

## clinic.Appointment

| Column | Type | Null | Notes |
|---|---|---|---|
| AppointmentKey | bigint | No | Surrogate key |
| AppointmentCode | varchar(20) | No |  |
| PatientKey | int | No | References clinic.Patient |
| FacilityKey | int | No | References dw.DimFacility |
| ServiceKey | int | No | References clinic.Service |
| BookingChannel | varchar(30) | No |  |
| RequestedDate | date | No |  |
| ScheduledAt | datetime2(0) | Yes |  |
| AppointmentStatus | varchar(30) | No |  |
| ArrivedAt | datetime2(0) | Yes |  |
| RegisteredAt | datetime2(0) | Yes |  |
| RoomedAt | datetime2(0) | Yes |  |
| SeenAt | datetime2(0) | Yes |  |
| CheckedOutAt | datetime2(0) | Yes |  |
| BatchId | int | No |  |

## clinic.InfectionTest

| Column | Type | Null | Notes |
|---|---|---|---|
| InfectionTestKey | bigint | No | Surrogate key |
| TestCode | varchar(20) | No |  |
| PatientKey | int | No | References clinic.Patient |
| FacilityKey | int | No | References dw.DimFacility |
| InfectionCode | varchar(10) | No |  |
| SpecimenSite | varchar(30) | No |  |
| CollectedDate | date | No |  |
| ResultDate | date | Yes |  |
| TestResult | varchar(20) | No |  |
| NotifiedDate | date | Yes |  |
| TreatedDate | date | Yes |  |
| BatchId | int | No |  |

## clinic.Prevention

| Column | Type | Null | Notes |
|---|---|---|---|
| PreventionKey | bigint | No | Surrogate key |
| EpisodeCode | varchar(20) | No |  |
| PatientKey | int | No | References clinic.Patient |
| FacilityKey | int | No | References dw.DimFacility |
| PreventionType | varchar(30) | No |  |
| AssessedDate | date | No |  |
| OfferedDate | date | Yes |  |
| StartedDate | date | Yes |  |
| CoveredThrough | date | Yes |  |
| HoursSinceExposure | int | Yes |  |
| BatchId | int | No |  |

## clinic.HivCare

| Column | Type | Null | Notes |
|---|---|---|---|
| HivCareKey | bigint | No | Surrogate key |
| CaseCode | varchar(20) | No |  |
| PatientKey | int | No | References clinic.Patient |
| FacilityKey | int | No | References dw.DimFacility |
| DiagnosisDate | date | No |  |
| LinkedDate | date | Yes |  |
| TreatmentStartDate | date | Yes |  |
| FirstSuppressedDate | date | Yes |  |
| BatchId | int | No |  |

## clinic.PartnerService

| Column | Type | Null | Notes |
|---|---|---|---|
| PartnerServiceKey | bigint | No | Surrogate key |
| IndexCode | varchar(20) | No |  |
| FacilityKey | int | No | References dw.DimFacility |
| InfectionCode | varchar(10) | No |  |
| AssignedDate | date | No |  |
| InterviewedDate | date | Yes |  |
| PartnersNamed | int | Yes |  |
| PartnersNotified | int | Yes |  |
| PartnersTested | int | Yes |  |
| PartnersTreated | int | Yes |  |
| BatchId | int | No |  |

## clinic.Reproductive

| Column | Type | Null | Notes |
|---|---|---|---|
| ReproductiveKey | bigint | No | Surrogate key |
| ReproductiveCode | varchar(20) | No |  |
| PatientKey | int | No | References clinic.Patient |
| FacilityKey | int | No | References dw.DimFacility |
| VisitDate | date | No |  |
| PregnancyGoalsAsked | tinyint | Yes |  |
| MethodRequested | varchar(40) | Yes |  |
| MethodProvidedDate | date | Yes |  |
| CervicalScreenDue | tinyint | Yes |  |
| CervicalScreenDate | date | Yes |  |
| AbnormalResult | tinyint | Yes |  |
| FollowUpDate | date | Yes |  |
| BatchId | int | No |  |

## clinic.Pregnancy

| Column | Type | Null | Notes |
|---|---|---|---|
| PregnancyKey | bigint | No | Surrogate key |
| PregnancyCode | varchar(20) | No |  |
| PatientKey | int | No | References clinic.Patient |
| FacilityKey | int | No | References dw.DimFacility |
| FirstContactDate | date | No |  |
| FirstVisitWeek | int | Yes |  |
| FirstSyphilisScreenDate | date | Yes |  |
| ThirdTrimesterScreenDate | date | Yes |  |
| HivScreenDate | date | Yes |  |
| DeliveryDate | date | Yes |  |
| GestationWeeks | int | Yes |  |
| BirthWeightGrams | int | Yes |  |
| PostpartumVisitDate | date | Yes |  |
| InfantFirstVisitDate | date | Yes |  |
| BreastfeedingSixWeeks | tinyint | Yes |  |
| BatchId | int | No |  |

## clinic.ChildHealth

| Column | Type | Null | Notes |
|---|---|---|---|
| ChildHealthKey | bigint | No | Surrogate key |
| ChildVisitCode | varchar(20) | No |  |
| PatientKey | int | No | References clinic.Patient |
| FacilityKey | int | No | References dw.DimFacility |
| VisitDate | date | No |  |
| DevelopmentScreenDue | tinyint | Yes |  |
| DevelopmentScreenDone | tinyint | Yes |  |
| LeadTestDue | tinyint | Yes |  |
| LeadTestDone | tinyint | Yes |  |
| ConcernFound | tinyint | Yes |  |
| EarlyInterventionDate | date | Yes |  |
| BatchId | int | No |  |

## clinic.Dental

| Column | Type | Null | Notes |
|---|---|---|---|
| DentalKey | bigint | No | Surrogate key |
| DentalCode | varchar(20) | No |  |
| PatientKey | int | No | References clinic.Patient |
| FacilityKey | int | No | References dw.DimFacility |
| VisitDate | date | No |  |
| VisitReason | varchar(40) | No |  |
| UntreatedDecay | tinyint | Yes |  |
| FluorideApplied | tinyint | Yes |  |
| SealantPlaced | tinyint | Yes |  |
| TreatmentPlanDate | date | Yes |  |
| TreatmentCompletedDate | date | Yes |  |
| TobaccoCounseled | tinyint | Yes |  |
| BatchId | int | No |  |

## clinic.Immunization

| Column | Type | Null | Notes |
|---|---|---|---|
| ImmunizationKey | bigint | No | Surrogate key |
| DoseCode | varchar(20) | No |  |
| PatientKey | int | No | References clinic.Patient |
| FacilityKey | int | No | References dw.DimFacility |
| VaccineCode | varchar(10) | No |  |
| DoseNumber | int | Yes |  |
| DosesNeeded | int | Yes |  |
| DoseDate | date | No |  |
| BatchId | int | No |  |

## clinic.Screening

| Column | Type | Null | Notes |
|---|---|---|---|
| ScreeningKey | bigint | No | Surrogate key |
| ScreeningCode | varchar(20) | No |  |
| PatientKey | int | No | References clinic.Patient |
| FacilityKey | int | No | References dw.DimFacility |
| ScreeningType | varchar(30) | No |  |
| ScreenedDate | date | No |  |
| IsPositive | tinyint | Yes |  |
| FollowUpDate | date | Yes |  |
| BatchId | int | No |  |

## clinic.SurveyInvitation

| Column | Type | Null | Notes |
|---|---|---|---|
| InvitationKey | bigint | No | Surrogate key |
| InvitationCode | varchar(20) | No |  |
| FacilityKey | int | No | References dw.DimFacility |
| ServiceKey | int | No | References clinic.Service |
| SurveyCode | varchar(10) | No |  |
| DeliveryMode | varchar(30) | No |  |
| SurveyLanguage | varchar(20) | No |  |
| SentWeek | date | No |  |
| CompletedDate | date | Yes |  |
| BatchId | int | No |  |

## clinic.SurveyAnswer

| Column | Type | Null | Notes |
|---|---|---|---|
| SurveyAnswerKey | bigint | No | Surrogate key |
| AnswerCode | varchar(20) | No |  |
| InvitationKey | bigint | No | References clinic.SurveyInvitation |
| QuestionCode | varchar(10) | No |  |
| Score | int | No |  |
| AnsweredDate | date | Yes |  |
| BatchId | int | No |  |

## clinic.Staffing

| Column | Type | Null | Notes |
|---|---|---|---|
| StaffingKey | bigint | No | Surrogate key |
| StaffingCode | varchar(20) | No |  |
| FacilityKey | int | No | References dw.DimFacility |
| StaffRole | varchar(50) | No |  |
| MonthStart | date | No |  |
| BudgetedFTE | decimal(6,2) | Yes |  |
| FilledFTE | decimal(6,2) | Yes |  |
| OvertimeHours | decimal(8,1) | Yes |  |
| TrainingDue | int | Yes |  |
| TrainingDone | int | Yes |  |
| BatchId | int | No |  |

## clinic.Supply

| Column | Type | Null | Notes |
|---|---|---|---|
| SupplyKey | bigint | No | Surrogate key |
| SupplyCode | varchar(20) | No |  |
| FacilityKey | int | No | References dw.DimFacility |
| ItemName | varchar(60) | No |  |
| MonthStart | date | No |  |
| UnitsUsed | int | Yes |  |
| UnitsOnHand | int | Yes |  |
| DaysOutOfStock | int | Yes |  |
| BatchId | int | No |  |

## clinic.InterfaceDay

| Column | Type | Null | Notes |
|---|---|---|---|
| InterfaceDayKey | bigint | No | Surrogate key |
| InterfaceDayCode | varchar(20) | No |  |
| InterfaceName | varchar(60) | No |  |
| MessageDate | date | No |  |
| MessagesExpected | int | Yes |  |
| MessagesReceived | int | Yes |  |
| MessagesAccepted | int | Yes |  |
| AverageDelayMinutes | decimal(9,1) | Yes |  |
| BatchId | int | No |  |

## clinic.Funding

| Column | Type | Null | Notes |
|---|---|---|---|
| FundingKey | bigint | No | Surrogate key |
| FundingCode | varchar(20) | No |  |
| FundName | varchar(60) | No |  |
| MonthStart | date | No |  |
| BudgetAmount | decimal(12,2) | Yes |  |
| SpentAmount | decimal(12,2) | Yes |  |
| BatchId | int | No |  |
