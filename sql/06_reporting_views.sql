/*==============================================================================
  Health Intelligence 360  |  06_reporting_views.sql
  Purpose : One governed definition of each subject area. Power BI, Tableau and the
            report procedures all read these views, so a metric has one meaning.
  Safe to rerun: yes (CREATE OR ALTER).
  Privacy : views carry no patient code and no birth date.
==============================================================================*/
USE HealthIntelligence360;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO
/* One row per laboratory test */
CREATE OR ALTER VIEW rpt.vw_LaboratorySurveillance AS
SELECT l.LaboratoryKey, l.CollectionDate AS TestDate, d.MonthStart, d.CalendarYear, d.MonthNumber,
       d.MMWRYear, d.MMWRWeek,
       c.ConditionCode, c.ConditionName, c.ConditionGroup, c.IsReportable, c.TargetTurnaroundDays,
       f.FacilityCode, f.FacilityName, g.AreaCode, g.AreaName, g.RegionName, g.RuralUrban, g.DeprivationQuintile,
       e.AgeGroup, p.Sex, p.RaceEthnicity, p.InsuranceType,
       l.TestResult, l.TurnaroundDays,
       CASE WHEN l.TestResult IN ('Positive', 'Negative') THEN 1 ELSE 0 END AS IsInterpretable,
       CASE WHEN l.TestResult = 'Positive' THEN 1 ELSE 0 END                AS IsPositive
FROM dw.FactLaboratory AS l
INNER JOIN dw.FactEncounter AS e ON e.EncounterKey = l.EncounterKey
INNER JOIN dw.DimPatient    AS p ON p.PatientKey = e.PatientKey
INNER JOIN dw.DimFacility   AS f ON f.FacilityKey = e.FacilityKey
INNER JOIN dw.DimGeography  AS g ON g.AreaKey = e.AreaKey
INNER JOIN dw.DimCondition  AS c ON c.ConditionKey = l.ConditionKey
INNER JOIN dw.DimDate       AS d ON d.DateKey = l.CollectionDateKey;
GO
/* One row per encounter */
CREATE OR ALTER VIEW rpt.vw_EncounterActivity AS
SELECT e.EncounterKey, e.EncounterDate, d.MonthStart, d.CalendarYear, d.MonthNumber,
       f.FacilityCode, f.FacilityName, f.FacilityType, f.MonthlyCapacity, pr.ProviderRole,
       g.AreaCode, g.AreaName, g.RegionName, g.DeprivationQuintile,
       e.VisitType, e.AgeGroup, p.Sex, p.InsuranceType, e.DurationMinutes, e.WaitMinutes
FROM dw.FactEncounter AS e
INNER JOIN dw.DimPatient   AS p  ON p.PatientKey = e.PatientKey
INNER JOIN dw.DimFacility  AS f  ON f.FacilityKey = e.FacilityKey
INNER JOIN dw.DimProvider  AS pr ON pr.ProviderKey = e.ProviderKey
INNER JOIN dw.DimGeography AS g  ON g.AreaKey = e.AreaKey
INNER JOIN dw.DimDate      AS d  ON d.DateKey = e.EncounterDateKey;
GO
/* One row per referral */
CREATE OR ALTER VIEW rpt.vw_ReferralLinkage AS
SELECT r.ReferralKey, r.ReferralDate, d.MonthStart, d.CalendarYear,
       c.ConditionCode, c.ConditionName, f.FacilityCode, f.FacilityName,
       g.AreaCode, g.RegionName, g.DeprivationQuintile, e.AgeGroup, p.Sex, p.InsuranceType,
       r.LinkageDate, r.DaysToLinkage, r.ReferralStatus
FROM dw.FactReferral AS r
INNER JOIN dw.FactEncounter AS e ON e.EncounterKey = r.EncounterKey
INNER JOIN dw.DimPatient    AS p ON p.PatientKey = e.PatientKey
INNER JOIN dw.DimFacility   AS f ON f.FacilityKey = e.FacilityKey
INNER JOIN dw.DimGeography  AS g ON g.AreaKey = e.AreaKey
INNER JOIN dw.DimCondition  AS c ON c.ConditionKey = r.ConditionKey
INNER JOIN dw.DimDate       AS d ON d.DateKey = r.ReferralDateKey;
GO
/* One row per diagnosis */
CREATE OR ALTER VIEW rpt.vw_DiagnosisActivity AS
SELECT x.DiagnosisKey, x.DiagnosisDate, d.MonthStart, d.CalendarYear,
       c.ConditionCode, c.ConditionName, c.ConditionGroup, f.FacilityCode, f.FacilityName,
       g.AreaCode, g.AreaName, g.RegionName, g.DeprivationQuintile, e.AgeGroup, p.Sex, x.DiagnosisRank
FROM dw.FactDiagnosis AS x
INNER JOIN dw.FactEncounter AS e ON e.EncounterKey = x.EncounterKey
INNER JOIN dw.DimPatient    AS p ON p.PatientKey = e.PatientKey
INNER JOIN dw.DimFacility   AS f ON f.FacilityKey = e.FacilityKey
INNER JOIN dw.DimGeography  AS g ON g.AreaKey = e.AreaKey
INNER JOIN dw.DimCondition  AS c ON c.ConditionKey = x.ConditionKey
INNER JOIN dw.DimDate       AS d ON d.DateKey = x.DiagnosisDateKey;
GO
CREATE OR ALTER VIEW rpt.vw_DataQualityScorecard AS
SELECT q.BatchId, r.EntityName, q.RuleCode, r.RuleName, r.QualityDimension, r.Severity,
       q.RecordsTested, q.RecordsFailed, q.FailureRatePct, r.ThresholdPct, q.RuleStatus,
       r.StewardRole, r.Treatment
FROM audit.AuditDataQuality AS q
INNER JOIN gov.DataQualityRule AS r ON r.RuleCode = q.RuleCode;
GO
CREATE OR ALTER VIEW rpt.vw_PipelineRuns AS
SELECT a.AuditKey, a.BatchId, a.StepName, a.StepStatus, a.StartedAt, a.EndedAt,
       DATEDIFF(MILLISECOND, a.StartedAt, a.EndedAt) AS DurationMs,
       a.RowsInserted, a.RowsUpdated, a.ErrorMessage
FROM audit.AuditETL AS a;
GO
PRINT '06 complete: reporting views are ready.';
GO
