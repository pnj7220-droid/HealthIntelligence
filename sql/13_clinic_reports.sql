/*==============================================================================
  Health Intelligence 360  |  13_clinic_reports.sql
  Module  : Sexual Health and Wellness (fictional clinic network)
  Purpose : 26 reports across the six areas of the Enterprise Health Intelligence
            Framework, registered in rpt.ReportCatalog and run with rpt.usp_RunReport.
  Privacy : counts from 1 to (@MinimumCell - 1) are withheld, and so is any part whose
            remainder is that small. Survey answers are never linked to a patient.
  Targets : illustrative. Set your own with each program lead in clinic.Objective.
  Safe to rerun: yes.
==============================================================================*/
USE HealthIntelligence360;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET NOCOUNT ON;
GO
/* Show a total only when it is zero or large enough */
CREATE OR ALTER FUNCTION rpt.fn_ShowCount (@Total int, @Cell int)
RETURNS int
AS
BEGIN
    RETURN CASE WHEN @Total = 0 OR @Total >= @Cell THEN @Total END;
END;
GO
/* Show part of a total only when neither the part nor the remainder is small */
CREATE OR ALTER FUNCTION rpt.fn_ShowPart (@Part int, @Total int, @Cell int)
RETURNS int
AS
BEGIN
    RETURN CASE WHEN @Total >= @Cell AND (@Part = 0 OR @Part >= @Cell) AND (@Total - @Part = 0 OR @Total - @Part >= @Cell) THEN @Part END;
END;
GO
CREATE OR ALTER FUNCTION rpt.fn_ShowPct (@Part int, @Total int, @Cell int)
RETURNS float
AS
BEGIN
    RETURN CASE WHEN @Total >= @Cell AND (@Part = 0 OR @Part >= @Cell) AND (@Total - @Part = 0 OR @Total - @Part >= @Cell) THEN ROUND(100.0 * CAST(@Part AS float) / @Total, 1) END;
END;
GO
/* One row per eligible event for each headline measure. ReadyDate is the day the
   outcome can fairly be judged, so recent events never drag a rate down. */
CREATE OR ALTER VIEW clinic.vw_MeasureEvent AS
SELECT 'ACCESS_ON_TARGET' AS MeasureCode, x.FacilityKey, x.RequestedDate AS EventDate, x.RequestedDate AS ReadyDate, CAST(1 AS float) AS EligibleValue,
       CAST(CASE WHEN DATEDIFF(DAY, x.RequestedDate, x.ScheduledAt) <= s.TargetDaysToVisit THEN 1 ELSE 0 END AS float) AS MetValue
FROM clinic.Appointment AS x INNER JOIN clinic.Service AS s ON s.ServiceKey = x.ServiceKey
UNION ALL
SELECT 'NO_SHOW', x.FacilityKey, CAST(x.ScheduledAt AS date), CAST(x.ScheduledAt AS date), CAST(1 AS float), CAST(CASE WHEN x.AppointmentStatus = 'No show' THEN 1 ELSE 0 END AS float)
FROM clinic.Appointment AS x WHERE x.BookingChannel <> 'Walk in' AND x.AppointmentStatus IN ('Completed', 'No show', 'Left without being seen')
UNION ALL
SELECT 'VISIT_90_MIN', x.FacilityKey, CAST(x.ScheduledAt AS date), CAST(x.ScheduledAt AS date), CAST(1 AS float), CAST(CASE WHEN DATEDIFF(MINUTE, x.ArrivedAt, x.CheckedOutAt) <= 90 THEN 1 ELSE 0 END AS float)
FROM clinic.Appointment AS x WHERE x.AppointmentStatus = 'Completed' AND x.CheckedOutAt IS NOT NULL
UNION ALL
SELECT 'STI_TREATED_7D', x.FacilityKey, x.ResultDate, DATEADD(DAY, 7, x.ResultDate), CAST(1 AS float), CAST(CASE WHEN x.TreatedDate <= DATEADD(DAY, 7, x.ResultDate) THEN 1 ELSE 0 END AS float)
FROM clinic.InfectionTest AS x WHERE x.TestResult = 'Positive' AND x.InfectionCode IN ('CT', 'NG', 'SYPH', 'TRICH') AND x.ResultDate IS NOT NULL
UNION ALL
SELECT 'HIV_LINKED_30D', x.FacilityKey, x.DiagnosisDate, DATEADD(DAY, 30, x.DiagnosisDate), CAST(1 AS float), CAST(CASE WHEN x.LinkedDate <= DATEADD(DAY, 30, x.DiagnosisDate) THEN 1 ELSE 0 END AS float)
FROM clinic.HivCare AS x
UNION ALL
SELECT 'PREP_START', x.FacilityKey, x.OfferedDate, DATEADD(DAY, 30, x.OfferedDate), CAST(1 AS float), CAST(CASE WHEN x.StartedDate <= DATEADD(DAY, 30, x.OfferedDate) THEN 1 ELSE 0 END AS float)
FROM clinic.Prevention AS x WHERE x.PreventionType <> 'PEP' AND x.OfferedDate IS NOT NULL
UNION ALL
SELECT 'SYPHILIS_3RD_TRIM', x.FacilityKey, x.DeliveryDate, x.DeliveryDate, CAST(1 AS float), CAST(CASE WHEN x.ThirdTrimesterScreenDate IS NOT NULL THEN 1 ELSE 0 END AS float)
FROM clinic.Pregnancy AS x WHERE x.DeliveryDate IS NOT NULL AND x.GestationWeeks >= 32
UNION ALL
SELECT 'DENTAL_COMPLETE', x.FacilityKey, x.TreatmentPlanDate, DATEADD(DAY, 90, x.TreatmentPlanDate), CAST(1 AS float), CAST(CASE WHEN x.TreatmentCompletedDate <= DATEADD(DAY, 90, x.TreatmentPlanDate) THEN 1 ELSE 0 END AS float)
FROM clinic.Dental AS x WHERE x.TreatmentPlanDate IS NOT NULL
UNION ALL
SELECT 'SCREEN_FOLLOWUP', x.FacilityKey, x.ScreenedDate, DATEADD(DAY, 30, x.ScreenedDate), CAST(1 AS float), CAST(CASE WHEN x.FollowUpDate <= DATEADD(DAY, 30, x.ScreenedDate) THEN 1 ELSE 0 END AS float)
FROM clinic.Screening AS x WHERE x.IsPositive = 1
UNION ALL
SELECT 'SURVEY_TOP_BOX', i.FacilityKey, x.AnsweredDate, x.AnsweredDate, CAST(1 AS float), CAST(CASE WHEN x.Score >= 4 THEN 1 ELSE 0 END AS float)
FROM clinic.SurveyAnswer AS x INNER JOIN clinic.SurveyInvitation AS i ON i.InvitationKey = x.InvitationKey WHERE x.QuestionCode = 'Q10'
UNION ALL
SELECT 'SURVEY_RESPONSE', x.FacilityKey, x.SentWeek, DATEADD(DAY, 21, x.SentWeek), CAST(1 AS float), CAST(CASE WHEN x.CompletedDate IS NOT NULL THEN 1 ELSE 0 END AS float)
FROM clinic.SurveyInvitation AS x
UNION ALL
SELECT 'VACANCY', x.FacilityKey, x.MonthStart, x.MonthStart, CAST(x.BudgetedFTE AS float), CAST(x.BudgetedFTE - x.FilledFTE AS float)
FROM clinic.Staffing AS x
UNION ALL
SELECT 'INTERFACE_ACCEPT', NULL, x.MessageDate, x.MessageDate, CAST(x.MessagesExpected AS float), CAST(x.MessagesAccepted AS float)
FROM clinic.InterfaceDay AS x;
GO
CREATE OR ALTER VIEW clinic.vw_ProgramEvent AS
SELECT 'Reproductive health' AS ProgramGroup, 1 AS MeasureOrder, 'Asked about pregnancy goals' AS MeasureName, x.FacilityKey, x.VisitDate AS EventDate, x.VisitDate AS ReadyDate, CAST(x.PregnancyGoalsAsked AS int) AS IsMet
FROM clinic.Reproductive AS x
UNION ALL SELECT 'Reproductive health', 2, 'Requested method provided the same day', x.FacilityKey, x.VisitDate, x.VisitDate, CASE WHEN x.MethodProvidedDate = x.VisitDate THEN 1 ELSE 0 END
FROM clinic.Reproductive AS x WHERE x.MethodRequested IS NOT NULL
UNION ALL SELECT 'Reproductive health', 3, 'Requested implant or IUD provided the same day', x.FacilityKey, x.VisitDate, x.VisitDate, CASE WHEN x.MethodProvidedDate = x.VisitDate THEN 1 ELSE 0 END
FROM clinic.Reproductive AS x WHERE x.MethodRequested IN ('Implant', 'IUD')
UNION ALL SELECT 'Reproductive health', 4, 'Cervical screening done when due', x.FacilityKey, x.VisitDate, x.VisitDate, CASE WHEN x.CervicalScreenDate IS NOT NULL THEN 1 ELSE 0 END
FROM clinic.Reproductive AS x WHERE x.CervicalScreenDue = 1
UNION ALL SELECT 'Reproductive health', 5, 'Abnormal screen followed up within 90 days', x.FacilityKey, x.VisitDate, DATEADD(DAY, 90, x.VisitDate), CASE WHEN x.FollowUpDate <= DATEADD(DAY, 90, x.VisitDate) THEN 1 ELSE 0 END
FROM clinic.Reproductive AS x WHERE x.AbnormalResult = 1
UNION ALL SELECT 'Maternal and child health', 1, 'First prenatal visit by week 13', x.FacilityKey, x.FirstContactDate, x.FirstContactDate, CASE WHEN x.FirstVisitWeek <= 13 THEN 1 ELSE 0 END
FROM clinic.Pregnancy AS x
UNION ALL SELECT 'Maternal and child health', 2, 'Syphilis screening at first visit', x.FacilityKey, x.FirstContactDate, x.FirstContactDate, CASE WHEN x.FirstSyphilisScreenDate IS NOT NULL THEN 1 ELSE 0 END
FROM clinic.Pregnancy AS x
UNION ALL SELECT 'Maternal and child health', 3, 'HIV screening during pregnancy', x.FacilityKey, x.FirstContactDate, x.FirstContactDate, CASE WHEN x.HivScreenDate IS NOT NULL THEN 1 ELSE 0 END
FROM clinic.Pregnancy AS x
UNION ALL SELECT 'Maternal and child health', 4, 'Syphilis screening in the third trimester', x.FacilityKey, x.DeliveryDate, x.DeliveryDate, CASE WHEN x.ThirdTrimesterScreenDate IS NOT NULL THEN 1 ELSE 0 END
FROM clinic.Pregnancy AS x WHERE x.DeliveryDate IS NOT NULL AND x.GestationWeeks >= 32
UNION ALL SELECT 'Maternal and child health', 5, 'Born before 37 weeks', x.FacilityKey, x.DeliveryDate, x.DeliveryDate, CASE WHEN x.GestationWeeks < 37 THEN 1 ELSE 0 END
FROM clinic.Pregnancy AS x WHERE x.DeliveryDate IS NOT NULL
UNION ALL SELECT 'Maternal and child health', 6, 'Birth weight under 2,500 grams', x.FacilityKey, x.DeliveryDate, x.DeliveryDate, CASE WHEN x.BirthWeightGrams < 2500 THEN 1 ELSE 0 END
FROM clinic.Pregnancy AS x WHERE x.DeliveryDate IS NOT NULL AND x.BirthWeightGrams IS NOT NULL
UNION ALL SELECT 'Maternal and child health', 7, 'Postpartum visit within 84 days', x.FacilityKey, x.DeliveryDate, DATEADD(DAY, 84, x.DeliveryDate), CASE WHEN x.PostpartumVisitDate <= DATEADD(DAY, 84, x.DeliveryDate) THEN 1 ELSE 0 END
FROM clinic.Pregnancy AS x WHERE x.DeliveryDate IS NOT NULL
UNION ALL SELECT 'Maternal and child health', 8, 'Infant first visit within 7 days', x.FacilityKey, x.DeliveryDate, DATEADD(DAY, 7, x.DeliveryDate), CASE WHEN x.InfantFirstVisitDate <= DATEADD(DAY, 7, x.DeliveryDate) THEN 1 ELSE 0 END
FROM clinic.Pregnancy AS x WHERE x.DeliveryDate IS NOT NULL
UNION ALL SELECT 'Maternal and child health', 9, 'Breastfeeding at six weeks', x.FacilityKey, x.DeliveryDate, DATEADD(DAY, 42, x.DeliveryDate), CAST(x.BreastfeedingSixWeeks AS int)
FROM clinic.Pregnancy AS x WHERE x.BreastfeedingSixWeeks IS NOT NULL
UNION ALL SELECT 'Maternal and child health', 10, 'Developmental screening done when due', x.FacilityKey, x.VisitDate, x.VisitDate, CAST(x.DevelopmentScreenDone AS int)
FROM clinic.ChildHealth AS x WHERE x.DevelopmentScreenDue = 1
UNION ALL SELECT 'Maternal and child health', 11, 'Blood lead test done when due', x.FacilityKey, x.VisitDate, x.VisitDate, CAST(x.LeadTestDone AS int)
FROM clinic.ChildHealth AS x WHERE x.LeadTestDue = 1
UNION ALL SELECT 'Maternal and child health', 12, 'Developmental concern linked to early intervention within 45 days', x.FacilityKey, x.VisitDate, DATEADD(DAY, 45, x.VisitDate), CASE WHEN x.EarlyInterventionDate <= DATEADD(DAY, 45, x.VisitDate) THEN 1 ELSE 0 END
FROM clinic.ChildHealth AS x WHERE x.ConcernFound = 1
UNION ALL SELECT 'Oral health', 1, 'Visits for urgent pain or swelling', x.FacilityKey, x.VisitDate, x.VisitDate, CASE WHEN x.VisitReason = 'Urgent pain or swelling' THEN 1 ELSE 0 END
FROM clinic.Dental AS x
UNION ALL SELECT 'Oral health', 2, 'Untreated decay found', x.FacilityKey, x.VisitDate, x.VisitDate, CAST(x.UntreatedDecay AS int)
FROM clinic.Dental AS x
UNION ALL SELECT 'Oral health', 3, 'Treatment plan completed within 90 days', x.FacilityKey, x.VisitDate, DATEADD(DAY, 90, x.TreatmentPlanDate), CASE WHEN x.TreatmentCompletedDate <= DATEADD(DAY, 90, x.TreatmentPlanDate) THEN 1 ELSE 0 END
FROM clinic.Dental AS x WHERE x.TreatmentPlanDate IS NOT NULL
UNION ALL SELECT 'Oral health', 4, 'Fluoride applied, under age 18', x.FacilityKey, x.VisitDate, x.VisitDate, CAST(x.FluorideApplied AS int)
FROM clinic.Dental AS x INNER JOIN clinic.Patient AS p ON p.PatientKey = x.PatientKey WHERE DATEADD(YEAR, 18, p.BirthDate) > x.VisitDate
UNION ALL SELECT 'Oral health', 5, 'Tobacco counseling given', x.FacilityKey, x.VisitDate, x.VisitDate, CAST(x.TobaccoCounseled AS int)
FROM clinic.Dental AS x
UNION ALL SELECT 'Wellness screening', CASE x.ScreeningType WHEN 'Depression' THEN 1 WHEN 'Alcohol and drug use' THEN 3 WHEN 'Tobacco' THEN 5 WHEN 'Partner safety' THEN 7 WHEN 'Housing' THEN 9 WHEN 'Food' THEN 11 ELSE 13 END,
       CONCAT(x.ScreeningType, ': screened positive'), x.FacilityKey, x.ScreenedDate, x.ScreenedDate, CAST(x.IsPositive AS int)
FROM clinic.Screening AS x
UNION ALL SELECT 'Wellness screening', CASE x.ScreeningType WHEN 'Depression' THEN 2 WHEN 'Alcohol and drug use' THEN 4 WHEN 'Tobacco' THEN 6 WHEN 'Partner safety' THEN 8 WHEN 'Housing' THEN 10 WHEN 'Food' THEN 12 ELSE 14 END,
       CONCAT(x.ScreeningType, ': positive screen followed up within 30 days'), x.FacilityKey, x.ScreenedDate, DATEADD(DAY, 30, x.ScreenedDate), CASE WHEN x.FollowUpDate <= DATEADD(DAY, 30, x.ScreenedDate) THEN 1 ELSE 0 END
FROM clinic.Screening AS x WHERE x.IsPositive = 1;
GO
/* Area 1 Executive performance. Clinic executive scorecard */
CREATE OR ALTER PROCEDURE rpt.usp_Report_ClinicScorecard
    @StartDate date, @EndDate date, @FacilityCode varchar(10) = NULL,
    @ConditionCode varchar(10) = NULL, @MinimumCell int = 11
AS
BEGIN
    SET NOCOUNT ON;
    WITH Totals AS (
        SELECT m.MeasureCode,
               SUM(CASE WHEN m.EventDate >= @StartDate AND m.ReadyDate <= @EndDate THEN m.MetValue ELSE 0 END) AS NowMet,
               SUM(CASE WHEN m.EventDate >= @StartDate AND m.ReadyDate <= @EndDate THEN m.EligibleValue ELSE 0 END) AS NowEligible,
               SUM(CASE WHEN m.EventDate >= DATEADD(YEAR, -1, @StartDate) AND m.ReadyDate <= DATEADD(YEAR, -1, @EndDate) THEN m.MetValue ELSE 0 END) AS PriorMet,
               SUM(CASE WHEN m.EventDate >= DATEADD(YEAR, -1, @StartDate) AND m.ReadyDate <= DATEADD(YEAR, -1, @EndDate) THEN m.EligibleValue ELSE 0 END) AS PriorEligible
        FROM clinic.vw_MeasureEvent AS m
        LEFT JOIN dw.DimFacility AS f ON f.FacilityKey = m.FacilityKey
        WHERE (@FacilityCode IS NULL OR f.FacilityCode = @FacilityCode)
        GROUP BY m.MeasureCode
    ),
    Rates AS (
        SELECT o.FrameworkArea, o.MeasureCode, o.MeasureName, o.TargetValue, o.LowerIsBetter, o.OwnerRole,
               CASE WHEN o.MeasureCode IN ('VACANCY', 'INTERFACE_ACCEPT') THEN ROUND(100.0 * t.NowMet / NULLIF(t.NowEligible, 0), 1)
                    ELSE rpt.fn_ShowPct(CAST(t.NowMet AS int), CAST(t.NowEligible AS int), @MinimumCell) END AS CurrentPct,
               CASE WHEN o.MeasureCode IN ('VACANCY', 'INTERFACE_ACCEPT') THEN ROUND(100.0 * t.PriorMet / NULLIF(t.PriorEligible, 0), 1)
                    ELSE rpt.fn_ShowPct(CAST(t.PriorMet AS int), CAST(t.PriorEligible AS int), @MinimumCell) END AS PriorYearPct
        FROM clinic.Objective AS o
        INNER JOIN Totals AS t ON t.MeasureCode = o.MeasureCode
    )
    SELECT r.FrameworkArea, r.MeasureCode, r.MeasureName, r.CurrentPct, r.PriorYearPct,
           ROUND(r.CurrentPct - r.PriorYearPct, 1) AS ChangePoints, r.TargetValue,
           CASE WHEN r.CurrentPct IS NULL THEN 'Too few to show'
                WHEN (r.LowerIsBetter = 1 AND r.CurrentPct <= r.TargetValue) OR (r.LowerIsBetter = 0 AND r.CurrentPct >= r.TargetValue) THEN 'Met'
                WHEN ABS(r.CurrentPct - r.TargetValue) <= 5 THEN 'Close' ELSE 'Off target' END AS TargetStatus,
           r.OwnerRole
    FROM Rates AS r
    ORDER BY r.FrameworkArea, r.MeasureCode;
END;
GO
/* Area 1 Executive performance. Patient survey results */
CREATE OR ALTER PROCEDURE rpt.usp_Report_ClinicSurveyThemes
    @StartDate date, @EndDate date, @FacilityCode varchar(10) = NULL,
    @ConditionCode varchar(10) = NULL, @MinimumCell int = 11
AS
BEGIN
    SET NOCOUNT ON;
    WITH Counted AS (
        SELECT q.QuestionCode, q.Theme, q.QuestionText, COUNT(*) AS Answers, AVG(CAST(x.Score AS float)) AS MeanScore, SUM(CASE WHEN x.Score >= 4 THEN 1 ELSE 0 END) AS TopTwo
        FROM clinic.SurveyAnswer AS x
        INNER JOIN clinic.SurveyInvitation AS i ON i.InvitationKey = x.InvitationKey
        INNER JOIN clinic.SurveyQuestion AS q ON q.QuestionCode = x.QuestionCode
        INNER JOIN dw.DimFacility AS f ON f.FacilityKey = i.FacilityKey
        WHERE x.AnsweredDate >= @StartDate AND x.AnsweredDate <= @EndDate AND (@FacilityCode IS NULL OR f.FacilityCode = @FacilityCode)
        GROUP BY q.QuestionCode, q.Theme, q.QuestionText
    )
    SELECT c.QuestionCode, c.Theme, c.QuestionText, rpt.fn_ShowCount(c.Answers, @MinimumCell) AS Answers,
           CASE WHEN c.Answers >= @MinimumCell THEN ROUND(c.MeanScore, 2) END AS MeanScore, rpt.fn_ShowPct(c.TopTwo, c.Answers, @MinimumCell) AS AgreePct
    FROM Counted AS c
    ORDER BY c.QuestionCode;
END;
GO
/* Area 2 Data integration. Data exchange reliability */
CREATE OR ALTER PROCEDURE rpt.usp_Report_ClinicInterfaces
    @StartDate date, @EndDate date, @FacilityCode varchar(10) = NULL,
    @ConditionCode varchar(10) = NULL, @MinimumCell int = 11
AS
BEGIN
    SET NOCOUNT ON;
    SELECT x.InterfaceName, SUM(x.MessagesExpected) AS MessagesExpected, SUM(x.MessagesReceived) AS MessagesReceived, SUM(x.MessagesAccepted) AS MessagesAccepted,
           ROUND(100.0 * SUM(x.MessagesReceived) / NULLIF(SUM(x.MessagesExpected), 0), 2) AS ReceivedPct,
           ROUND(100.0 * SUM(x.MessagesAccepted) / NULLIF(SUM(x.MessagesReceived), 0), 2) AS AcceptedPct,
           ROUND(AVG(CAST(x.AverageDelayMinutes AS float)), 1) AS MeanDelayMinutes,
           SUM(CASE WHEN x.MessagesExpected > 0 AND x.MessagesReceived = 0 THEN 1 ELSE 0 END) AS SilentDays,
           MAX(CASE WHEN x.MessagesExpected > 0 AND x.MessagesReceived = 0 THEN x.MessageDate END) AS LastSilentDay
    FROM clinic.InterfaceDay AS x
    WHERE x.MessageDate >= @StartDate AND x.MessageDate <= @EndDate
    GROUP BY x.InterfaceName
    ORDER BY x.InterfaceName;
END;
GO
/* Area 3 Clinical intelligence. Infection positivity by body site */
CREATE OR ALTER PROCEDURE rpt.usp_Report_ClinicInfections
    @StartDate date, @EndDate date, @FacilityCode varchar(10) = NULL,
    @ConditionCode varchar(10) = NULL, @MinimumCell int = 11
AS
BEGIN
    SET NOCOUNT ON;
    WITH Counted AS (
        SELECT x.InfectionCode, x.SpecimenSite, COUNT(*) AS Tests, SUM(CASE WHEN x.TestResult = 'Positive' THEN 1 ELSE 0 END) AS Positives
        FROM clinic.InfectionTest AS x
        INNER JOIN dw.DimFacility AS f ON f.FacilityKey = x.FacilityKey
        WHERE x.CollectedDate >= @StartDate AND x.CollectedDate <= @EndDate AND x.TestResult IN ('Positive', 'Negative') AND (@FacilityCode IS NULL OR f.FacilityCode = @FacilityCode)
        GROUP BY x.InfectionCode, x.SpecimenSite
    )
    SELECT c.InfectionCode, c.SpecimenSite, rpt.fn_ShowCount(c.Tests, @MinimumCell) AS Tests,
           rpt.fn_ShowPart(c.Positives, c.Tests, @MinimumCell) AS Positives,
           rpt.fn_ShowPct(c.Positives, c.Tests, @MinimumCell) AS PositivityPct
    FROM Counted AS c
    ORDER BY c.InfectionCode, c.SpecimenSite;
END;
GO
/* Area 3 Clinical intelligence. Infections a urine-only approach would miss */
CREATE OR ALTER PROCEDURE rpt.usp_Report_ClinicMissedByUrine
    @StartDate date, @EndDate date, @FacilityCode varchar(10) = NULL,
    @ConditionCode varchar(10) = NULL, @MinimumCell int = 11
AS
BEGIN
    SET NOCOUNT ON;
    WITH PersonDay AS (
        SELECT x.InfectionCode, x.PatientKey, x.CollectedDate,
               MAX(CASE WHEN x.SpecimenSite = 'Urine or vaginal' THEN 1 ELSE 0 END) AS HadGenital,
               MAX(CASE WHEN x.SpecimenSite IN ('Throat', 'Rectal') THEN 1 ELSE 0 END) AS HadOther,
               MAX(CASE WHEN x.SpecimenSite = 'Urine or vaginal' AND x.TestResult = 'Positive' THEN 1 ELSE 0 END) AS GenitalPositive,
               MAX(CASE WHEN x.TestResult = 'Positive' THEN 1 ELSE 0 END) AS AnyPositive
        FROM clinic.InfectionTest AS x
        INNER JOIN dw.DimFacility AS f ON f.FacilityKey = x.FacilityKey
        WHERE x.CollectedDate >= @StartDate AND x.CollectedDate <= @EndDate AND x.InfectionCode IN ('CT', 'NG') AND (@FacilityCode IS NULL OR f.FacilityCode = @FacilityCode)
        GROUP BY x.InfectionCode, x.PatientKey, x.CollectedDate
    ),
    Counted AS (
        SELECT d.InfectionCode, COUNT(*) AS TestedAtBoth, SUM(d.AnyPositive) AS WithInfection, SUM(d.AnyPositive - d.GenitalPositive) AS MissedByUrine
        FROM PersonDay AS d
        WHERE d.HadGenital = 1 AND d.HadOther = 1
        GROUP BY d.InfectionCode
    )
    SELECT c.InfectionCode, rpt.fn_ShowCount(c.TestedAtBoth, @MinimumCell) AS TestedAtBoth, rpt.fn_ShowPart(c.WithInfection, c.TestedAtBoth, @MinimumCell) AS WithInfection,
           rpt.fn_ShowPart(c.MissedByUrine, c.WithInfection, @MinimumCell) AS MissedByUrineOnly, rpt.fn_ShowPct(c.MissedByUrine, c.WithInfection, @MinimumCell) AS MissedPct
    FROM Counted AS c
    ORDER BY c.InfectionCode;
END;
GO
/* Area 3 Clinical intelligence. Time from test to treatment */
CREATE OR ALTER PROCEDURE rpt.usp_Report_ClinicTreatmentTimeLapse
    @StartDate date, @EndDate date, @FacilityCode varchar(10) = NULL,
    @ConditionCode varchar(10) = NULL, @MinimumCell int = 11
AS
BEGIN
    SET NOCOUNT ON;
    WITH Lapse AS (
        SELECT x.InfectionCode,
               COUNT(*) OVER (PARTITION BY x.InfectionCode) AS Positives,
               SUM(CASE WHEN x.TreatedDate <= DATEADD(DAY, 7, x.ResultDate) THEN 1 ELSE 0 END) OVER (PARTITION BY x.InfectionCode) AS Treated7,
               SUM(CASE WHEN x.TreatedDate <= DATEADD(DAY, 14, x.ResultDate) THEN 1 ELSE 0 END) OVER (PARTITION BY x.InfectionCode) AS Treated14,
               PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY CAST(DATEDIFF(DAY, x.CollectedDate, x.ResultDate) AS float)) OVER (PARTITION BY x.InfectionCode) AS TestToResult,
               PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY CAST(DATEDIFF(DAY, x.ResultDate, x.NotifiedDate) AS float)) OVER (PARTITION BY x.InfectionCode) AS ResultToNotified,
               PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY CAST(DATEDIFF(DAY, x.CollectedDate, x.TreatedDate) AS float)) OVER (PARTITION BY x.InfectionCode) AS TestToTreatment,
               PERCENTILE_CONT(0.9) WITHIN GROUP (ORDER BY CAST(DATEDIFF(DAY, x.CollectedDate, x.TreatedDate) AS float)) OVER (PARTITION BY x.InfectionCode) AS TestToTreatmentP90
        FROM clinic.InfectionTest AS x
        INNER JOIN dw.DimFacility AS f ON f.FacilityKey = x.FacilityKey
        WHERE x.TestResult = 'Positive' AND x.InfectionCode IN ('CT', 'NG', 'SYPH', 'TRICH')
          AND x.ResultDate >= @StartDate AND x.ResultDate <= DATEADD(DAY, -14, @EndDate) AND (@FacilityCode IS NULL OR f.FacilityCode = @FacilityCode)
    )
    SELECT DISTINCT p.InfectionCode, rpt.fn_ShowCount(p.Positives, @MinimumCell) AS Positives,
           CASE WHEN p.Positives >= @MinimumCell THEN p.TestToResult END AS MedianDaysTestToResult,
           CASE WHEN p.Positives >= @MinimumCell THEN p.ResultToNotified END AS MedianDaysResultToNotified,
           CASE WHEN p.Positives >= @MinimumCell THEN p.TestToTreatment END AS MedianDaysTestToTreatment,
           CASE WHEN p.Positives >= @MinimumCell THEN p.TestToTreatmentP90 END AS P90DaysTestToTreatment,
           rpt.fn_ShowPct(p.Treated7, p.Positives, @MinimumCell) AS TreatedWithin7DaysPct,
           rpt.fn_ShowPct(p.Treated14, p.Positives, @MinimumCell) AS TreatedWithin14DaysPct
    FROM Lapse AS p
    ORDER BY p.InfectionCode;
END;
GO
/* Area 3 Clinical intelligence. Retesting and repeat infection */
CREATE OR ALTER PROCEDURE rpt.usp_Report_ClinicRepeatInfection
    @StartDate date, @EndDate date, @FacilityCode varchar(10) = NULL,
    @ConditionCode varchar(10) = NULL, @MinimumCell int = 11
AS
BEGIN
    SET NOCOUNT ON;
    WITH FirstPositive AS (
        SELECT x.InfectionCode, x.PatientKey, MIN(x.CollectedDate) AS IndexDate
        FROM clinic.InfectionTest AS x
        INNER JOIN dw.DimFacility AS f ON f.FacilityKey = x.FacilityKey
        WHERE x.TestResult = 'Positive' AND x.InfectionCode IN ('CT', 'NG', 'SYPH', 'TRICH')
          AND x.CollectedDate >= @StartDate AND x.CollectedDate <= DATEADD(DAY, -365, @EndDate) AND (@FacilityCode IS NULL OR f.FacilityCode = @FacilityCode)
        GROUP BY x.InfectionCode, x.PatientKey
    ),
    Later AS (
        SELECT p.InfectionCode, p.PatientKey,
               MAX(CASE WHEN DATEDIFF(DAY, p.IndexDate, t.CollectedDate) BETWEEN 60 AND 180 THEN 1 ELSE 0 END) AS Retested,
               MAX(CASE WHEN DATEDIFF(DAY, p.IndexDate, t.CollectedDate) BETWEEN 30 AND 365 AND t.TestResult = 'Positive' THEN 1 ELSE 0 END) AS RepeatPositive
        FROM FirstPositive AS p
        LEFT JOIN clinic.InfectionTest AS t ON t.PatientKey = p.PatientKey AND t.InfectionCode = p.InfectionCode
        GROUP BY p.InfectionCode, p.PatientKey
    ),
    Counted AS (
        SELECT l.InfectionCode, COUNT(*) AS People, SUM(l.Retested) AS Retested, SUM(l.RepeatPositive) AS RepeatPositive
        FROM Later AS l
        GROUP BY l.InfectionCode
    )
    SELECT c.InfectionCode, rpt.fn_ShowCount(c.People, @MinimumCell) AS PeopleWithInfection,
           rpt.fn_ShowPct(c.Retested, c.People, @MinimumCell) AS RetestedPct, rpt.fn_ShowPct(c.RepeatPositive, c.People, @MinimumCell) AS RepeatWithin12MonthsPct
    FROM Counted AS c
    ORDER BY c.InfectionCode;
END;
GO
/* Area 3 Clinical intelligence. PrEP and PEP */
CREATE OR ALTER PROCEDURE rpt.usp_Report_ClinicPrevention
    @StartDate date, @EndDate date, @FacilityCode varchar(10) = NULL,
    @ConditionCode varchar(10) = NULL, @MinimumCell int = 11
AS
BEGIN
    SET NOCOUNT ON;
    WITH Counted AS (
        SELECT x.PreventionType, COUNT(*) AS Assessed,
               SUM(CASE WHEN x.OfferedDate IS NOT NULL THEN 1 ELSE 0 END) AS Offered,
               SUM(CASE WHEN x.StartedDate IS NOT NULL THEN 1 ELSE 0 END) AS Started,
               SUM(CASE WHEN x.StartedDate <= DATEADD(DAY, -90, @EndDate) THEN 1 ELSE 0 END) AS Eligible90,
               SUM(CASE WHEN x.StartedDate <= DATEADD(DAY, -90, @EndDate) AND x.CoveredThrough >= DATEADD(DAY, 90, x.StartedDate) THEN 1 ELSE 0 END) AS Covered90,
               SUM(CASE WHEN x.StartedDate <= DATEADD(DAY, -180, @EndDate) THEN 1 ELSE 0 END) AS Eligible180,
               SUM(CASE WHEN x.StartedDate <= DATEADD(DAY, -180, @EndDate) AND x.CoveredThrough >= DATEADD(DAY, 180, x.StartedDate) THEN 1 ELSE 0 END) AS Covered180,
               SUM(CASE WHEN x.PreventionType = 'PEP' AND x.HoursSinceExposure <= 72 THEN 1 ELSE 0 END) AS Within72
        FROM clinic.Prevention AS x
        INNER JOIN dw.DimFacility AS f ON f.FacilityKey = x.FacilityKey
        WHERE x.AssessedDate >= @StartDate AND x.AssessedDate <= @EndDate AND (@FacilityCode IS NULL OR f.FacilityCode = @FacilityCode)
        GROUP BY x.PreventionType
    )
    SELECT c.PreventionType, rpt.fn_ShowCount(c.Assessed, @MinimumCell) AS Assessed, rpt.fn_ShowPart(c.Offered, c.Assessed, @MinimumCell) AS Offered,
           rpt.fn_ShowPart(c.Started, c.Offered, @MinimumCell) AS Started, rpt.fn_ShowPct(c.Offered, c.Assessed, @MinimumCell) AS OfferedPct,
           rpt.fn_ShowPct(c.Started, c.Offered, @MinimumCell) AS StartedPct,
           CASE WHEN c.PreventionType <> 'PEP' THEN rpt.fn_ShowPct(c.Covered90, c.Eligible90, @MinimumCell) END AS StillCovered90DaysPct,
           CASE WHEN c.PreventionType <> 'PEP' THEN rpt.fn_ShowPct(c.Covered180, c.Eligible180, @MinimumCell) END AS StillCovered180DaysPct,
           CASE WHEN c.PreventionType = 'PEP' THEN rpt.fn_ShowPct(c.Within72, c.Assessed, @MinimumCell) END AS StartedWithin72HoursPct
    FROM Counted AS c
    ORDER BY c.PreventionType;
END;
GO
/* Area 3 Clinical intelligence. HIV linkage and suppression */
CREATE OR ALTER PROCEDURE rpt.usp_Report_ClinicHivCare
    @StartDate date, @EndDate date, @FacilityCode varchar(10) = NULL,
    @ConditionCode varchar(10) = NULL, @MinimumCell int = 11
AS
BEGIN
    SET NOCOUNT ON;
    WITH Counted AS (
        SELECT COUNT(*) AS Diagnosed,
               SUM(CASE WHEN x.DiagnosisDate <= DATEADD(DAY, -30, @EndDate) THEN 1 ELSE 0 END) AS Eligible30,
               SUM(CASE WHEN x.DiagnosisDate <= DATEADD(DAY, -30, @EndDate) AND x.LinkedDate <= DATEADD(DAY, 30, x.DiagnosisDate) THEN 1 ELSE 0 END) AS Linked30,
               SUM(CASE WHEN x.DiagnosisDate <= DATEADD(DAY, -30, @EndDate) AND x.TreatmentStartDate <= DATEADD(DAY, 30, x.DiagnosisDate) THEN 1 ELSE 0 END) AS Treated30,
               SUM(CASE WHEN x.DiagnosisDate <= DATEADD(DAY, -180, @EndDate) THEN 1 ELSE 0 END) AS Eligible180,
               SUM(CASE WHEN x.DiagnosisDate <= DATEADD(DAY, -180, @EndDate) AND x.FirstSuppressedDate <= DATEADD(DAY, 180, x.DiagnosisDate) THEN 1 ELSE 0 END) AS Suppressed180
        FROM clinic.HivCare AS x
        INNER JOIN dw.DimFacility AS f ON f.FacilityKey = x.FacilityKey
        WHERE x.DiagnosisDate >= @StartDate AND x.DiagnosisDate <= @EndDate AND (@FacilityCode IS NULL OR f.FacilityCode = @FacilityCode)
    )
    SELECT v.StepOrder, v.CareStep, rpt.fn_ShowCount(v.Eligible, @MinimumCell) AS Eligible, rpt.fn_ShowPart(v.Reached, v.Eligible, @MinimumCell) AS Reached,
           rpt.fn_ShowPct(v.Reached, v.Eligible, @MinimumCell) AS ReachedPct
    FROM Counted AS c
    CROSS APPLY (VALUES (1, 'Diagnosed', c.Diagnosed, c.Diagnosed), (2, 'Linked to care within 30 days', c.Eligible30, c.Linked30),
                        (3, 'Started treatment within 30 days', c.Eligible30, c.Treated30), (4, 'Virally suppressed within 180 days', c.Eligible180, c.Suppressed180)) AS v (StepOrder, CareStep, Eligible, Reached)
    ORDER BY v.StepOrder;
END;
GO
/* Area 3 Clinical intelligence. Partner services */
CREATE OR ALTER PROCEDURE rpt.usp_Report_ClinicPartnerServices
    @StartDate date, @EndDate date, @FacilityCode varchar(10) = NULL,
    @ConditionCode varchar(10) = NULL, @MinimumCell int = 11
AS
BEGIN
    SET NOCOUNT ON;
    WITH Counted AS (
        SELECT x.InfectionCode, COUNT(*) AS IndexCases, SUM(CASE WHEN x.InterviewedDate IS NOT NULL THEN 1 ELSE 0 END) AS Interviewed,
               SUM(x.PartnersNamed) AS Named, SUM(x.PartnersNotified) AS Notified, SUM(x.PartnersTested) AS Tested, SUM(x.PartnersTreated) AS Treated
        FROM clinic.PartnerService AS x
        INNER JOIN dw.DimFacility AS f ON f.FacilityKey = x.FacilityKey
        WHERE x.AssignedDate >= @StartDate AND x.AssignedDate <= @EndDate AND (@FacilityCode IS NULL OR f.FacilityCode = @FacilityCode)
        GROUP BY x.InfectionCode
    )
    SELECT c.InfectionCode, rpt.fn_ShowCount(c.IndexCases, @MinimumCell) AS IndexCases, rpt.fn_ShowPct(c.Interviewed, c.IndexCases, @MinimumCell) AS InterviewedPct,
           rpt.fn_ShowCount(c.Named, @MinimumCell) AS PartnersNamed, rpt.fn_ShowPct(c.Notified, c.Named, @MinimumCell) AS NotifiedPct,
           rpt.fn_ShowPct(c.Tested, c.Notified, @MinimumCell) AS TestedPct, rpt.fn_ShowPct(c.Treated, c.Tested, @MinimumCell) AS TreatedPct
    FROM Counted AS c
    ORDER BY c.InfectionCode;
END;
GO
/* Area 3 Clinical intelligence. Reproductive health */
CREATE OR ALTER PROCEDURE rpt.usp_Report_ClinicReproductive
    @StartDate date, @EndDate date, @FacilityCode varchar(10) = NULL,
    @ConditionCode varchar(10) = NULL, @MinimumCell int = 11
AS
BEGIN
    SET NOCOUNT ON;
    WITH Counted AS (
        SELECT x.MeasureOrder, x.MeasureName, COUNT(*) AS Eligible, SUM(x.IsMet) AS Met
        FROM clinic.vw_ProgramEvent AS x
        INNER JOIN dw.DimFacility AS f ON f.FacilityKey = x.FacilityKey
        WHERE x.ProgramGroup = 'Reproductive health' AND x.EventDate >= @StartDate AND x.ReadyDate <= @EndDate AND (@FacilityCode IS NULL OR f.FacilityCode = @FacilityCode)
        GROUP BY x.MeasureOrder, x.MeasureName
    )
    SELECT c.MeasureOrder, c.MeasureName, rpt.fn_ShowCount(c.Eligible, @MinimumCell) AS Eligible,
           rpt.fn_ShowPart(c.Met, c.Eligible, @MinimumCell) AS Met, rpt.fn_ShowPct(c.Met, c.Eligible, @MinimumCell) AS MetPct
    FROM Counted AS c
    ORDER BY c.MeasureOrder;
END;
GO
/* Area 3 Clinical intelligence. Maternal and child health */
CREATE OR ALTER PROCEDURE rpt.usp_Report_ClinicMaternalChild
    @StartDate date, @EndDate date, @FacilityCode varchar(10) = NULL,
    @ConditionCode varchar(10) = NULL, @MinimumCell int = 11
AS
BEGIN
    SET NOCOUNT ON;
    WITH Counted AS (
        SELECT x.MeasureOrder, x.MeasureName, COUNT(*) AS Eligible, SUM(x.IsMet) AS Met
        FROM clinic.vw_ProgramEvent AS x
        INNER JOIN dw.DimFacility AS f ON f.FacilityKey = x.FacilityKey
        WHERE x.ProgramGroup = 'Maternal and child health' AND x.EventDate >= @StartDate AND x.ReadyDate <= @EndDate AND (@FacilityCode IS NULL OR f.FacilityCode = @FacilityCode)
        GROUP BY x.MeasureOrder, x.MeasureName
    )
    SELECT c.MeasureOrder, c.MeasureName, rpt.fn_ShowCount(c.Eligible, @MinimumCell) AS Eligible,
           rpt.fn_ShowPart(c.Met, c.Eligible, @MinimumCell) AS Met, rpt.fn_ShowPct(c.Met, c.Eligible, @MinimumCell) AS MetPct
    FROM Counted AS c
    ORDER BY c.MeasureOrder;
END;
GO
/* Area 3 Clinical intelligence. Dental care */
CREATE OR ALTER PROCEDURE rpt.usp_Report_ClinicDental
    @StartDate date, @EndDate date, @FacilityCode varchar(10) = NULL,
    @ConditionCode varchar(10) = NULL, @MinimumCell int = 11
AS
BEGIN
    SET NOCOUNT ON;
    WITH Counted AS (
        SELECT x.MeasureOrder, x.MeasureName, COUNT(*) AS Eligible, SUM(x.IsMet) AS Met
        FROM clinic.vw_ProgramEvent AS x
        INNER JOIN dw.DimFacility AS f ON f.FacilityKey = x.FacilityKey
        WHERE x.ProgramGroup = 'Oral health' AND x.EventDate >= @StartDate AND x.ReadyDate <= @EndDate AND (@FacilityCode IS NULL OR f.FacilityCode = @FacilityCode)
        GROUP BY x.MeasureOrder, x.MeasureName
    )
    SELECT c.MeasureOrder, c.MeasureName, rpt.fn_ShowCount(c.Eligible, @MinimumCell) AS Eligible,
           rpt.fn_ShowPart(c.Met, c.Eligible, @MinimumCell) AS Met, rpt.fn_ShowPct(c.Met, c.Eligible, @MinimumCell) AS MetPct
    FROM Counted AS c
    ORDER BY c.MeasureOrder;
END;
GO
/* Area 3 Clinical intelligence. Behavioral health, safety and social needs */
CREATE OR ALTER PROCEDURE rpt.usp_Report_ClinicWellnessScreening
    @StartDate date, @EndDate date, @FacilityCode varchar(10) = NULL,
    @ConditionCode varchar(10) = NULL, @MinimumCell int = 11
AS
BEGIN
    SET NOCOUNT ON;
    WITH Counted AS (
        SELECT x.MeasureOrder, x.MeasureName, COUNT(*) AS Eligible, SUM(x.IsMet) AS Met
        FROM clinic.vw_ProgramEvent AS x
        INNER JOIN dw.DimFacility AS f ON f.FacilityKey = x.FacilityKey
        WHERE x.ProgramGroup = 'Wellness screening' AND x.EventDate >= @StartDate AND x.ReadyDate <= @EndDate AND (@FacilityCode IS NULL OR f.FacilityCode = @FacilityCode)
        GROUP BY x.MeasureOrder, x.MeasureName
    )
    SELECT c.MeasureOrder, c.MeasureName, rpt.fn_ShowCount(c.Eligible, @MinimumCell) AS Eligible,
           rpt.fn_ShowPart(c.Met, c.Eligible, @MinimumCell) AS Met, rpt.fn_ShowPct(c.Met, c.Eligible, @MinimumCell) AS MetPct
    FROM Counted AS c
    ORDER BY c.MeasureOrder;
END;
GO
/* Area 3 Clinical intelligence. Vaccine series completion */
CREATE OR ALTER PROCEDURE rpt.usp_Report_ClinicImmunization
    @StartDate date, @EndDate date, @FacilityCode varchar(10) = NULL,
    @ConditionCode varchar(10) = NULL, @MinimumCell int = 11
AS
BEGIN
    SET NOCOUNT ON;
    WITH Series AS (
        SELECT x.VaccineCode, x.PatientKey, MIN(CASE WHEN x.DoseNumber = 1 THEN x.DoseDate END) AS FirstDose, MAX(x.DosesNeeded) AS DosesNeeded,
               MAX(CASE WHEN x.DoseNumber = x.DosesNeeded THEN x.DoseDate END) AS FinalDose
        FROM clinic.Immunization AS x
        INNER JOIN dw.DimFacility AS f ON f.FacilityKey = x.FacilityKey
        WHERE (@FacilityCode IS NULL OR f.FacilityCode = @FacilityCode)
        GROUP BY x.VaccineCode, x.PatientKey
    ),
    Counted AS (
        SELECT s.VaccineCode, MAX(s.DosesNeeded) AS DosesNeeded, COUNT(*) AS Started,
               SUM(CASE WHEN s.FirstDose <= DATEADD(DAY, -365, @EndDate) THEN 1 ELSE 0 END) AS Eligible,
               SUM(CASE WHEN s.FirstDose <= DATEADD(DAY, -365, @EndDate) AND s.FinalDose <= DATEADD(DAY, 365, s.FirstDose) THEN 1 ELSE 0 END) AS Finished
        FROM Series AS s
        WHERE s.FirstDose >= @StartDate AND s.FirstDose <= @EndDate
        GROUP BY s.VaccineCode
    )
    SELECT c.VaccineCode, c.DosesNeeded, rpt.fn_ShowCount(c.Started, @MinimumCell) AS PeopleStarted,
           CASE WHEN c.DosesNeeded > 1 THEN rpt.fn_ShowPct(c.Finished, c.Eligible, @MinimumCell) END AS FinishedWithin12MonthsPct
    FROM Counted AS c
    ORDER BY c.VaccineCode;
END;
GO
/* Area 4 Operations and workforce. Time to appointment by service */
CREATE OR ALTER PROCEDURE rpt.usp_Report_ClinicAccess
    @StartDate date, @EndDate date, @FacilityCode varchar(10) = NULL,
    @ConditionCode varchar(10) = NULL, @MinimumCell int = 11
AS
BEGIN
    SET NOCOUNT ON;
    WITH Lead AS (
        SELECT s.ServiceName, s.TargetDaysToVisit, x.AppointmentStatus, x.BookingChannel, DATEDIFF(DAY, x.RequestedDate, x.ScheduledAt) AS DaysToVisit,
               PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY CAST(DATEDIFF(DAY, x.RequestedDate, x.ScheduledAt) AS float)) OVER (PARTITION BY s.ServiceName) AS MedianDays,
               PERCENTILE_CONT(0.9) WITHIN GROUP (ORDER BY CAST(DATEDIFF(DAY, x.RequestedDate, x.ScheduledAt) AS float)) OVER (PARTITION BY s.ServiceName) AS P90Days
        FROM clinic.Appointment AS x
        INNER JOIN clinic.Service AS s ON s.ServiceKey = x.ServiceKey
        INNER JOIN dw.DimFacility AS f ON f.FacilityKey = x.FacilityKey
        WHERE x.RequestedDate >= @StartDate AND x.RequestedDate <= @EndDate AND (@FacilityCode IS NULL OR f.FacilityCode = @FacilityCode)
    ),
    Counted AS (
        SELECT l.ServiceName, MAX(l.TargetDaysToVisit) AS TargetDays, COUNT(*) AS Requests, MAX(l.MedianDays) AS MedianDays, MAX(l.P90Days) AS P90Days,
               SUM(CASE WHEN l.DaysToVisit = 0 THEN 1 ELSE 0 END) AS SameDay, SUM(CASE WHEN l.DaysToVisit <= l.TargetDaysToVisit THEN 1 ELSE 0 END) AS OnTarget,
               SUM(CASE WHEN l.BookingChannel <> 'Walk in' AND l.AppointmentStatus IN ('Completed', 'No show', 'Left without being seen') THEN 1 ELSE 0 END) AS Booked,
               SUM(CASE WHEN l.AppointmentStatus = 'No show' THEN 1 ELSE 0 END) AS NoShows,
               SUM(CASE WHEN l.AppointmentStatus IN ('Completed', 'Left without being seen') THEN 1 ELSE 0 END) AS Arrived,
               SUM(CASE WHEN l.AppointmentStatus = 'Left without being seen' THEN 1 ELSE 0 END) AS LeftUnseen
        FROM Lead AS l
        GROUP BY l.ServiceName
    )
    SELECT c.ServiceName, rpt.fn_ShowCount(c.Requests, @MinimumCell) AS Requests, c.TargetDays,
           CASE WHEN c.Requests >= @MinimumCell THEN c.MedianDays END AS MedianDaysToVisit, CASE WHEN c.Requests >= @MinimumCell THEN c.P90Days END AS P90DaysToVisit,
           rpt.fn_ShowPct(c.SameDay, c.Requests, @MinimumCell) AS SameDayPct, rpt.fn_ShowPct(c.OnTarget, c.Requests, @MinimumCell) AS WithinTargetPct,
           rpt.fn_ShowPct(c.NoShows, c.Booked, @MinimumCell) AS NoShowPct, rpt.fn_ShowPct(c.LeftUnseen, c.Arrived, @MinimumCell) AS LeftUnseenPct
    FROM Counted AS c
    ORDER BY c.ServiceName;
END;
GO
/* Area 4 Operations and workforce. No-shows by days waited */
CREATE OR ALTER PROCEDURE rpt.usp_Report_ClinicNoShowByLead
    @StartDate date, @EndDate date, @FacilityCode varchar(10) = NULL,
    @ConditionCode varchar(10) = NULL, @MinimumCell int = 11
AS
BEGIN
    SET NOCOUNT ON;
    WITH Banded AS (
        SELECT CASE WHEN DATEDIFF(DAY, x.RequestedDate, x.ScheduledAt) <= 1 THEN 1 WHEN DATEDIFF(DAY, x.RequestedDate, x.ScheduledAt) <= 7 THEN 2
                    WHEN DATEDIFF(DAY, x.RequestedDate, x.ScheduledAt) <= 14 THEN 3 WHEN DATEDIFF(DAY, x.RequestedDate, x.ScheduledAt) <= 28 THEN 4 ELSE 5 END AS BandOrder,
               CASE WHEN x.AppointmentStatus = 'No show' THEN 1 ELSE 0 END AS IsNoShow
        FROM clinic.Appointment AS x
        INNER JOIN dw.DimFacility AS f ON f.FacilityKey = x.FacilityKey
        WHERE x.RequestedDate >= @StartDate AND x.RequestedDate <= @EndDate AND x.BookingChannel <> 'Walk in' AND x.AppointmentStatus IN ('Completed', 'No show', 'Left without being seen') AND (@FacilityCode IS NULL OR f.FacilityCode = @FacilityCode)
    )
    SELECT b.BandOrder, CASE b.BandOrder WHEN 1 THEN '0 to 1 day' WHEN 2 THEN '2 to 7 days' WHEN 3 THEN '8 to 14 days' WHEN 4 THEN '15 to 28 days' ELSE 'More than 28 days' END AS DaysWaited,
           rpt.fn_ShowCount(COUNT(*), @MinimumCell) AS BookedVisits, rpt.fn_ShowPct(SUM(b.IsNoShow), COUNT(*), @MinimumCell) AS NoShowPct
    FROM Banded AS b
    GROUP BY b.BandOrder
    ORDER BY b.BandOrder;
END;
GO
/* Area 4 Operations and workforce. Visit time lapse */
CREATE OR ALTER PROCEDURE rpt.usp_Report_ClinicVisitTimeLapse
    @StartDate date, @EndDate date, @FacilityCode varchar(10) = NULL,
    @ConditionCode varchar(10) = NULL, @MinimumCell int = 11
AS
BEGIN
    SET NOCOUNT ON;
    WITH Lapse AS (
        SELECT f.FacilityName, COUNT(*) OVER (PARTITION BY f.FacilityName) AS Visits,
               PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY CAST(DATEDIFF(MINUTE, x.ArrivedAt, x.RegisteredAt) AS float)) OVER (PARTITION BY f.FacilityName) AS Registration,
               PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY CAST(DATEDIFF(MINUTE, x.RegisteredAt, x.RoomedAt) AS float)) OVER (PARTITION BY f.FacilityName) AS WaitingRoom,
               PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY CAST(DATEDIFF(MINUTE, x.RoomedAt, x.SeenAt) AS float)) OVER (PARTITION BY f.FacilityName) AS WaitingInRoom,
               PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY CAST(DATEDIFF(MINUTE, x.SeenAt, x.CheckedOutAt) AS float)) OVER (PARTITION BY f.FacilityName) AS WithCareTeam,
               PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY CAST(DATEDIFF(MINUTE, x.ArrivedAt, x.CheckedOutAt) AS float)) OVER (PARTITION BY f.FacilityName) AS WholeVisit,
               PERCENTILE_CONT(0.9) WITHIN GROUP (ORDER BY CAST(DATEDIFF(MINUTE, x.ArrivedAt, x.CheckedOutAt) AS float)) OVER (PARTITION BY f.FacilityName) AS WholeVisitP90
        FROM clinic.Appointment AS x
        INNER JOIN dw.DimFacility AS f ON f.FacilityKey = x.FacilityKey
        WHERE CAST(x.ScheduledAt AS date) >= @StartDate AND CAST(x.ScheduledAt AS date) <= @EndDate AND x.AppointmentStatus = 'Completed' AND x.CheckedOutAt IS NOT NULL AND (@FacilityCode IS NULL OR f.FacilityCode = @FacilityCode)
    )
    SELECT DISTINCT p.FacilityName, p.Visits, p.Registration AS MedianRegistrationMinutes, p.WaitingRoom AS MedianWaitingRoomMinutes, p.WaitingInRoom AS MedianInRoomWaitMinutes,
           p.WithCareTeam AS MedianCareTeamMinutes, p.WholeVisit AS MedianWholeVisitMinutes, p.WholeVisitP90 AS P90WholeVisitMinutes
    FROM Lapse AS p
    WHERE p.Visits >= @MinimumCell
    ORDER BY p.FacilityName;
END;
GO
/* Area 4 Operations and workforce. Workforce */
CREATE OR ALTER PROCEDURE rpt.usp_Report_ClinicWorkforce
    @StartDate date, @EndDate date, @FacilityCode varchar(10) = NULL,
    @ConditionCode varchar(10) = NULL, @MinimumCell int = 11
AS
BEGIN
    SET NOCOUNT ON;
    SELECT x.StaffRole, ROUND(AVG(CAST(x.BudgetedFTE AS float)) * COUNT(DISTINCT x.FacilityKey), 1) AS BudgetedFTE, ROUND(AVG(CAST(x.FilledFTE AS float)) * COUNT(DISTINCT x.FacilityKey), 1) AS FilledFTE,
           ROUND(100.0 * (1 - SUM(CAST(x.FilledFTE AS float)) / NULLIF(SUM(CAST(x.BudgetedFTE AS float)), 0)), 1) AS VacancyPct,
           ROUND(SUM(CAST(x.OvertimeHours AS float)) / COUNT(DISTINCT x.MonthStart), 1) AS OvertimeHoursPerMonth,
           ROUND(100.0 * SUM(x.TrainingDone) / NULLIF(SUM(x.TrainingDue), 0), 1) AS TrainingCurrentPct
    FROM clinic.Staffing AS x
    INNER JOIN dw.DimFacility AS f ON f.FacilityKey = x.FacilityKey
    WHERE x.MonthStart >= @StartDate AND x.MonthStart <= @EndDate AND (@FacilityCode IS NULL OR f.FacilityCode = @FacilityCode)
    GROUP BY x.StaffRole
    ORDER BY x.StaffRole;
END;
GO
/* Area 4 Operations and workforce. Critical supplies */
CREATE OR ALTER PROCEDURE rpt.usp_Report_ClinicSupply
    @StartDate date, @EndDate date, @FacilityCode varchar(10) = NULL,
    @ConditionCode varchar(10) = NULL, @MinimumCell int = 11
AS
BEGIN
    SET NOCOUNT ON;
    WITH Ranked AS (
        SELECT f.FacilityName, x.ItemName, x.MonthStart, x.UnitsOnHand, x.DaysOutOfStock,
               AVG(CAST(x.UnitsUsed AS float)) OVER (PARTITION BY x.FacilityKey, x.ItemName) AS MeanMonthlyUse,
               ROW_NUMBER() OVER (PARTITION BY x.FacilityKey, x.ItemName ORDER BY x.MonthStart DESC) AS Recency
        FROM clinic.Supply AS x
        INNER JOIN dw.DimFacility AS f ON f.FacilityKey = x.FacilityKey
        WHERE x.MonthStart >= @StartDate AND x.MonthStart <= @EndDate AND (@FacilityCode IS NULL OR f.FacilityCode = @FacilityCode)
    )
    SELECT r.FacilityName, r.ItemName, ROUND(MAX(r.MeanMonthlyUse), 1) AS MeanMonthlyUse, MAX(CASE WHEN r.Recency = 1 THEN r.UnitsOnHand END) AS LatestOnHand,
           ROUND(MAX(CASE WHEN r.Recency = 1 THEN r.UnitsOnHand / NULLIF(r.MeanMonthlyUse, 0) END), 2) AS MonthsOfSupply,
           SUM(r.DaysOutOfStock) AS DaysOutOfStock, MAX(CASE WHEN r.DaysOutOfStock > 0 THEN r.MonthStart END) AS LastStockoutMonth
    FROM Ranked AS r
    GROUP BY r.FacilityName, r.ItemName
    ORDER BY r.FacilityName, r.ItemName;
END;
GO
/* Area 4 Operations and workforce. Access by patient group */
CREATE OR ALTER PROCEDURE rpt.usp_Report_ClinicEquity
    @StartDate date, @EndDate date, @FacilityCode varchar(10) = NULL,
    @ConditionCode varchar(10) = NULL, @MinimumCell int = 11
AS
BEGIN
    SET NOCOUNT ON;
    WITH Grouped AS (
        SELECT v.Characteristic, v.GroupName, DATEDIFF(DAY, x.RequestedDate, x.ScheduledAt) AS DaysToVisit,
               CASE WHEN x.BookingChannel <> 'Walk in' AND x.AppointmentStatus IN ('Completed', 'No show', 'Left without being seen') THEN 1 ELSE 0 END AS IsBooked,
               CASE WHEN x.AppointmentStatus = 'No show' THEN 1 ELSE 0 END AS IsNoShow
        FROM clinic.Appointment AS x
        INNER JOIN clinic.Patient AS p ON p.PatientKey = x.PatientKey
        INNER JOIN dw.DimFacility AS f ON f.FacilityKey = x.FacilityKey
        CROSS APPLY (VALUES ('Language', p.PreferredLanguage), ('Insurance', p.InsuranceType), ('Race and ethnicity', p.RaceEthnicity), ('Gender', p.GenderIdentity)) AS v (Characteristic, GroupName)
        WHERE x.RequestedDate >= @StartDate AND x.RequestedDate <= @EndDate AND (@FacilityCode IS NULL OR f.FacilityCode = @FacilityCode)
    )
    SELECT g.Characteristic, g.GroupName, rpt.fn_ShowCount(COUNT(*), @MinimumCell) AS Requests,
           CASE WHEN COUNT(*) >= @MinimumCell THEN ROUND(AVG(CAST(g.DaysToVisit AS float)), 1) END AS MeanDaysToVisit,
           rpt.fn_ShowPct(SUM(g.IsNoShow), SUM(g.IsBooked), @MinimumCell) AS NoShowPct
    FROM Grouped AS g
    GROUP BY g.Characteristic, g.GroupName
    ORDER BY g.Characteristic, g.GroupName;
END;
GO
/* Area 5 Data governance. Patient survey response */
CREATE OR ALTER PROCEDURE rpt.usp_Report_ClinicSurveyResponse
    @StartDate date, @EndDate date, @FacilityCode varchar(10) = NULL,
    @ConditionCode varchar(10) = NULL, @MinimumCell int = 11
AS
BEGIN
    SET NOCOUNT ON;
    SELECT x.DeliveryMode, x.SurveyLanguage, rpt.fn_ShowCount(COUNT(*), @MinimumCell) AS Invited,
           rpt.fn_ShowPct(SUM(CASE WHEN x.CompletedDate IS NOT NULL THEN 1 ELSE 0 END), COUNT(*), @MinimumCell) AS ResponsePct
    FROM clinic.SurveyInvitation AS x
    INNER JOIN dw.DimFacility AS f ON f.FacilityKey = x.FacilityKey
    WHERE x.SentWeek >= @StartDate AND x.SentWeek <= DATEADD(DAY, -21, @EndDate) AND (@FacilityCode IS NULL OR f.FacilityCode = @FacilityCode)
    GROUP BY x.DeliveryMode, x.SurveyLanguage
    ORDER BY x.DeliveryMode, x.SurveyLanguage;
END;
GO
/* Area 5 Data governance. Clinic data quality scorecard */
CREATE OR ALTER PROCEDURE rpt.usp_Report_ClinicDataQuality
    @StartDate date, @EndDate date, @FacilityCode varchar(10) = NULL,
    @ConditionCode varchar(10) = NULL, @MinimumCell int = 11
AS
BEGIN
    SET NOCOUNT ON;
    SELECT q.BatchId, q.RuleCode, q.RuleName, q.QualityDimension, q.Severity, q.RecordsTested, q.RecordsFailed, q.FailureRatePct, q.ThresholdPct, q.RuleStatus
    FROM rpt.vw_DataQualityScorecard AS q
    WHERE q.EntityName = 'Clinic' AND q.BatchId = (SELECT MAX(z.BatchId) FROM audit.AuditDataQuality AS z WHERE z.BatchId >= 101)
    ORDER BY CASE q.RuleStatus WHEN 'Breach' THEN 1 WHEN 'Within' THEN 2 ELSE 3 END, q.RuleCode;
END;
GO
/* Area 6 Strategy. Progress toward objectives */
CREATE OR ALTER PROCEDURE rpt.usp_Report_ClinicStrategicTrend
    @StartDate date, @EndDate date, @FacilityCode varchar(10) = NULL,
    @ConditionCode varchar(10) = NULL, @MinimumCell int = 11
AS
BEGIN
    SET NOCOUNT ON;
    WITH Quarterly AS (
        SELECT m.MeasureCode, YEAR(m.EventDate) AS ReportYear, (MONTH(m.EventDate) + 2) / 3 AS ReportQuarter, SUM(m.MetValue) AS Met, SUM(m.EligibleValue) AS Eligible
        FROM clinic.vw_MeasureEvent AS m
        LEFT JOIN dw.DimFacility AS f ON f.FacilityKey = m.FacilityKey
        WHERE m.EventDate >= @StartDate AND m.ReadyDate <= @EndDate AND (@FacilityCode IS NULL OR f.FacilityCode = @FacilityCode)
        GROUP BY m.MeasureCode, YEAR(m.EventDate), (MONTH(m.EventDate) + 2) / 3
    )
    SELECT o.FrameworkArea, o.MeasureCode, o.MeasureName, q.ReportYear, q.ReportQuarter,
           CASE WHEN o.MeasureCode IN ('VACANCY', 'INTERFACE_ACCEPT') THEN ROUND(100.0 * q.Met / NULLIF(q.Eligible, 0), 1)
                ELSE rpt.fn_ShowPct(CAST(q.Met AS int), CAST(q.Eligible AS int), @MinimumCell) END AS ResultPct, o.TargetValue
    FROM Quarterly AS q
    INNER JOIN clinic.Objective AS o ON o.MeasureCode = q.MeasureCode
    ORDER BY o.MeasureCode, q.ReportYear, q.ReportQuarter;
END;
GO
/* Area 6 Strategy. Demand and care team hours needed */
CREATE OR ALTER PROCEDURE rpt.usp_Report_ClinicDemand
    @StartDate date, @EndDate date, @FacilityCode varchar(10) = NULL,
    @ConditionCode varchar(10) = NULL, @MinimumCell int = 11
AS
BEGIN
    SET NOCOUNT ON;
    WITH Demand AS (
        SELECT s.ServiceName, COUNT(*) AS Requests, SUM(CASE WHEN x.AppointmentStatus = 'Completed' THEN 1 ELSE 0 END) AS Completed,
               AVG(CAST(DATEDIFF(MINUTE, x.SeenAt, x.CheckedOutAt) AS float)) AS CareMinutes
        FROM clinic.Appointment AS x
        INNER JOIN clinic.Service AS s ON s.ServiceKey = x.ServiceKey
        INNER JOIN dw.DimFacility AS f ON f.FacilityKey = x.FacilityKey
        WHERE x.RequestedDate >= @StartDate AND x.RequestedDate <= @EndDate AND (@FacilityCode IS NULL OR f.FacilityCode = @FacilityCode)
        GROUP BY s.ServiceName
    )
    SELECT d.ServiceName, ROUND(7.0 * d.Requests / (DATEDIFF(DAY, @StartDate, @EndDate) + 1), 1) AS RequestsPerWeek,
           rpt.fn_ShowPct(d.Completed, d.Requests, @MinimumCell) AS CompletedPct, ROUND(d.CareMinutes, 1) AS MeanCareMinutes,
           ROUND(7.0 * d.Requests / (DATEDIFF(DAY, @StartDate, @EndDate) + 1) * d.CareMinutes / 60 / 0.85, 1) AS CareHoursNeededPerWeek
    FROM Demand AS d
    WHERE d.Requests >= @MinimumCell
    ORDER BY d.ServiceName;
END;
GO
/* Area 6 Strategy. Funding use */
CREATE OR ALTER PROCEDURE rpt.usp_Report_ClinicFunding
    @StartDate date, @EndDate date, @FacilityCode varchar(10) = NULL,
    @ConditionCode varchar(10) = NULL, @MinimumCell int = 11
AS
BEGIN
    SET NOCOUNT ON;
    SELECT x.FundName, CAST(SUM(x.BudgetAmount) AS float) AS BudgetAmount, CAST(SUM(x.SpentAmount) AS float) AS SpentAmount,
           ROUND(100.0 * CAST(SUM(x.SpentAmount) AS float) / NULLIF(CAST(SUM(x.BudgetAmount) AS float), 0), 1) AS SpentPct,
           CAST(SUM(x.BudgetAmount) - SUM(x.SpentAmount) AS float) AS UnspentAmount
    FROM clinic.Funding AS x
    WHERE x.MonthStart >= @StartDate AND x.MonthStart <= @EndDate
    GROUP BY x.FundName
    ORDER BY x.FundName;
END;
GO
INSERT INTO rpt.ReportCatalog (ReportCode, ReportTitle, ProcedureName, Purpose, OwnerRole)
SELECT v.ReportCode, v.ReportTitle, v.ProcedureName, v.Purpose, v.OwnerRole
FROM (VALUES
    ('CLINIC_SCORECARD', 'Clinic executive scorecard', N'usp_Report_ClinicScorecard', 'Area 1 Executive performance: Thirteen headline measures against target and the same period last year', 'Clinic director'),
    ('CLINIC_SURVEY_RESULTS', 'Patient survey results', N'usp_Report_ClinicSurveyThemes', 'Area 1 Executive performance: Average score and share answering 4 or 5 for every question', 'Patient experience lead'),
    ('CLINIC_INTERFACES', 'Data exchange reliability', N'usp_Report_ClinicInterfaces', 'Area 2 Data integration: Messages expected, received and accepted, delay and silent days by interface', 'Data engineer'),
    ('CLINIC_INFECTIONS', 'Infection positivity by body site', N'usp_Report_ClinicInfections', 'Area 3 Clinical intelligence: Tests and positivity by infection and specimen site', 'Sexual health lead'),
    ('CLINIC_MISSED_BY_URINE', 'Infections a urine-only approach would miss', N'usp_Report_ClinicMissedByUrine', 'Area 3 Clinical intelligence: Chlamydia and gonorrhea found only in the throat or rectum among people tested at both', 'Sexual health lead'),
    ('CLINIC_TREATMENT_TIME', 'Time from test to treatment', N'usp_Report_ClinicTreatmentTimeLapse', 'Area 3 Clinical intelligence: Median days at each step and share treated within 7 and 14 days, curable infections', 'Sexual health lead'),
    ('CLINIC_REPEAT_INFECTION', 'Retesting and repeat infection', N'usp_Report_ClinicRepeatInfection', 'Area 3 Clinical intelligence: People retested about three months after a positive, and repeat positives within 12 months', 'Sexual health lead'),
    ('CLINIC_PREP_PEP', 'PrEP and PEP', N'usp_Report_ClinicPrevention', 'Area 3 Clinical intelligence: Offer, start and persistence, and PEP started within 72 hours', 'HIV services lead'),
    ('CLINIC_HIV_LINKAGE', 'HIV linkage and suppression', N'usp_Report_ClinicHivCare', 'Area 3 Clinical intelligence: New diagnoses linked, treated and virally suppressed, with enough follow up time for each step', 'HIV services lead'),
    ('CLINIC_PARTNER_SERVICES', 'Partner services', N'usp_Report_ClinicPartnerServices', 'Area 3 Clinical intelligence: Interviews, and partners named, notified, tested and treated', 'Disease intervention lead'),
    ('CLINIC_REPRODUCTIVE', 'Reproductive health', N'usp_Report_ClinicReproductive', 'Area 3 Clinical intelligence: Pregnancy goals, same day methods, cancer screening and follow up', 'Family planning lead'),
    ('CLINIC_MATERNAL_CHILD', 'Maternal and child health', N'usp_Report_ClinicMaternalChild', 'Area 3 Clinical intelligence: Prenatal timing, infection screening, birth outcomes, postpartum and child development', 'Maternal and child health lead'),
    ('CLINIC_DENTAL', 'Dental care', N'usp_Report_ClinicDental', 'Area 3 Clinical intelligence: Urgent visits, decay, prevention and completion of treatment plans', 'Dental director'),
    ('CLINIC_WELLNESS', 'Behavioral health, safety and social needs', N'usp_Report_ClinicWellnessScreening', 'Area 3 Clinical intelligence: Positive screens and follow up within 30 days', 'Behavioral health lead'),
    ('CLINIC_IMMUNIZATION', 'Vaccine series completion', N'usp_Report_ClinicImmunization', 'Area 3 Clinical intelligence: People starting a series and finishing within 12 months', 'Immunization lead'),
    ('CLINIC_ACCESS', 'Time to appointment by service', N'usp_Report_ClinicAccess', 'Area 4 Operations and workforce: Days from request to visit, same day access, no-shows and people who left unseen', 'Clinic operations manager'),
    ('CLINIC_NO_SHOW_BY_WAIT', 'No-shows by days waited', N'usp_Report_ClinicNoShowByLead', 'Area 4 Operations and workforce: Whether longer waits go with more missed visits', 'Clinic operations manager'),
    ('CLINIC_VISIT_TIME', 'Visit time lapse', N'usp_Report_ClinicVisitTimeLapse', 'Area 4 Operations and workforce: Median minutes at each stage from arrival to checkout', 'Clinic operations manager'),
    ('CLINIC_WORKFORCE', 'Workforce', N'usp_Report_ClinicWorkforce', 'Area 4 Operations and workforce: Vacancy, overtime and training by role', 'Workforce lead'),
    ('CLINIC_SUPPLY', 'Critical supplies', N'usp_Report_ClinicSupply', 'Area 4 Operations and workforce: Months of supply on hand and days out of stock', 'Clinic operations manager'),
    ('CLINIC_EQUITY', 'Access by patient group', N'usp_Report_ClinicEquity', 'Area 4 Operations and workforce: Whether some groups wait longer or miss more visits', 'Health equity lead'),
    ('CLINIC_SURVEY_RESPONSE', 'Patient survey response', N'usp_Report_ClinicSurveyResponse', 'Area 5 Data governance: Response rate by delivery method and language, to show whose voice is missing', 'Patient experience lead'),
    ('CLINIC_DATA_QUALITY', 'Clinic data quality scorecard', N'usp_Report_ClinicDataQuality', 'Area 5 Data governance: Rule results for the latest clinic batch, breaches first', 'Data governance lead'),
    ('CLINIC_STRATEGIC_TREND', 'Progress toward objectives', N'usp_Report_ClinicStrategicTrend', 'Area 6 Strategy: Quarterly result for every objective against its target', 'Clinic director'),
    ('CLINIC_DEMAND', 'Demand and care team hours needed', N'usp_Report_ClinicDemand', 'Area 6 Strategy: Weekly requests by service and the care team hours to meet them at 85 percent scheduled time', 'Clinic director'),
    ('CLINIC_FUNDING', 'Funding use', N'usp_Report_ClinicFunding', 'Area 6 Strategy: Budget, spending and projected year end position by fund', 'Finance lead')
) AS v (ReportCode, ReportTitle, ProcedureName, Purpose, OwnerRole)
WHERE NOT EXISTS (SELECT 1 FROM rpt.ReportCatalog AS t WHERE t.ReportCode = v.ReportCode);
GO
INSERT INTO rpt.ReportSubscription (SubscriptionName, ReportCode, Frequency, DateWindow, FacilityCode, ConditionCode, OutputFormat)
SELECT v.SubscriptionName, v.ReportCode, v.Frequency, v.DateWindow, NULL, NULL, v.OutputFormat
FROM (VALUES
    ('Clinic weekly access',              'CLINIC_ACCESS',          'Weekly',    'PriorMonth',   'xlsx'),
    ('Clinic weekly data exchange',       'CLINIC_INTERFACES',      'Weekly',    'PriorMonth',   'csv'),
    ('Clinic monthly scorecard',          'CLINIC_SCORECARD',       'Monthly',   'Last12Months', 'xlsx'),
    ('Clinic monthly visit time',         'CLINIC_VISIT_TIME',      'Monthly',   'PriorMonth',   'xlsx'),
    ('Clinic monthly patient survey',     'CLINIC_SURVEY_RESULTS',  'Monthly',   'Last12Months', 'xlsx'),
    ('Clinic quarterly objectives',       'CLINIC_STRATEGIC_TREND', 'Quarterly', 'Last12Months', 'xlsx')
) AS v (SubscriptionName, ReportCode, Frequency, DateWindow, OutputFormat)
WHERE NOT EXISTS (SELECT 1 FROM rpt.ReportSubscription AS t WHERE t.SubscriptionName = v.SubscriptionName);
GO
/* Access: the clinic schema is closed to report readers and general analysts. */
GRANT SELECT ON SCHEMA::clinic TO hi360_supervisor;
DENY  SELECT ON SCHEMA::clinic TO hi360_report_reader;
GO
DROP SECURITY POLICY IF EXISTS sec.ClinicPolicy;
GO
CREATE OR ALTER FUNCTION sec.fn_ClinicFilter (@FacilityKey int)
RETURNS TABLE
WITH SCHEMABINDING
AS
RETURN
    SELECT 1 AS IsAllowed
    WHERE USER_NAME() = 'dbo' OR IS_ROLEMEMBER('db_owner') = 1 OR IS_ROLEMEMBER('hi360_supervisor') = 1 OR IS_ROLEMEMBER('hi360_etl') = 1
       OR EXISTS (SELECT 1 FROM sec.FacilityAccess AS a WHERE a.UserName = USER_NAME() AND a.FacilityKey = @FacilityKey);
GO
CREATE SECURITY POLICY sec.ClinicPolicy
    ADD FILTER PREDICATE sec.fn_ClinicFilter(FacilityKey) ON clinic.Appointment,
    ADD FILTER PREDICATE sec.fn_ClinicFilter(FacilityKey) ON clinic.InfectionTest,
    ADD FILTER PREDICATE sec.fn_ClinicFilter(FacilityKey) ON clinic.Prevention,
    ADD FILTER PREDICATE sec.fn_ClinicFilter(FacilityKey) ON clinic.HivCare,
    ADD FILTER PREDICATE sec.fn_ClinicFilter(FacilityKey) ON clinic.PartnerService,
    ADD FILTER PREDICATE sec.fn_ClinicFilter(FacilityKey) ON clinic.Reproductive,
    ADD FILTER PREDICATE sec.fn_ClinicFilter(FacilityKey) ON clinic.Pregnancy,
    ADD FILTER PREDICATE sec.fn_ClinicFilter(FacilityKey) ON clinic.ChildHealth,
    ADD FILTER PREDICATE sec.fn_ClinicFilter(FacilityKey) ON clinic.Dental,
    ADD FILTER PREDICATE sec.fn_ClinicFilter(FacilityKey) ON clinic.Immunization,
    ADD FILTER PREDICATE sec.fn_ClinicFilter(FacilityKey) ON clinic.Screening,
    ADD FILTER PREDICATE sec.fn_ClinicFilter(FacilityKey) ON clinic.SurveyInvitation,
    ADD FILTER PREDICATE sec.fn_ClinicFilter(FacilityKey) ON clinic.Staffing,
    ADD FILTER PREDICATE sec.fn_ClinicFilter(FacilityKey) ON clinic.Supply
    WITH (STATE = ON, SCHEMABINDING = ON);
GO
PRINT '13 complete: clinic reports are registered. Try: EXEC rpt.usp_RunReport ''CLINIC_SCORECARD'', ''20251201'', ''20261130'';';
GO
