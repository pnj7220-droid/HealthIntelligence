/*==============================================================================
  Health Intelligence 360  |  07_ssrs_replacement.sql
  Purpose : Replace SQL Server Reporting Services with a small, governed reporting
            layer inside the database.

  SSRS feature                What replaces it here
  --------------------------  -------------------------------------------------
  Report Manager folder list  rpt.ReportCatalog
  RDL datasets                rpt.usp_Report_* procedures (version controlled)
  Report parameters           five standard parameters on every report
  Run report button           EXEC rpt.usp_RunReport
  Subscriptions               rpt.ReportSubscription + python/report_runner.py
  ExecutionLog3               rpt.ReportExecutionLog
  Export to Excel or CSV      python/report_runner.py
  Interactive layout          Power BI and Tableau on the rpt views

  Privacy: every person-level count from 1 to (@MinimumCell - 1) is returned as
  NULL with IsSuppressed = 1. The default of 11 suppresses counts of 1 to 10. This
  is primary suppression only; see governance/02_privacy_and_disclosure.md.
  Safe to rerun: yes.
==============================================================================*/
USE HealthIntelligence360;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO
IF OBJECT_ID('rpt.ReportCatalog', 'U') IS NULL
CREATE TABLE rpt.ReportCatalog (
    ReportCode    varchar(40)  NOT NULL CONSTRAINT PK_ReportCatalog PRIMARY KEY,
    ReportTitle   varchar(150) NOT NULL,
    ProcedureName sysname      NOT NULL,
    Purpose       varchar(300) NOT NULL,
    OwnerRole     varchar(60)  NOT NULL,
    IsActive      bit          NOT NULL CONSTRAINT DF_ReportCatalog_IsActive DEFAULT (1)
);
GO
IF OBJECT_ID('rpt.ReportSubscription', 'U') IS NULL
CREATE TABLE rpt.ReportSubscription (
    SubscriptionId int IDENTITY(1,1) NOT NULL CONSTRAINT PK_ReportSubscription PRIMARY KEY,
    SubscriptionName varchar(100) NOT NULL CONSTRAINT UQ_ReportSubscription_Name UNIQUE,
    ReportCode     varchar(40)  NOT NULL CONSTRAINT FK_ReportSubscription_Report REFERENCES rpt.ReportCatalog (ReportCode),
    Frequency      varchar(10)  NOT NULL CONSTRAINT CK_ReportSubscription_Frequency CHECK (Frequency IN ('Weekly', 'Monthly', 'Quarterly')),
    DateWindow     varchar(20)  NOT NULL CONSTRAINT CK_ReportSubscription_Window CHECK (DateWindow IN ('PriorMonth', 'YearToDate', 'Last12Months')),
    FacilityCode   varchar(10)  NULL,
    ConditionCode  varchar(10)  NULL,
    OutputFormat   varchar(5)   NOT NULL CONSTRAINT CK_ReportSubscription_Format CHECK (OutputFormat IN ('xlsx', 'csv')),
    IsActive       bit          NOT NULL CONSTRAINT DF_ReportSubscription_IsActive DEFAULT (1)
);
GO
IF OBJECT_ID('rpt.ReportExecutionLog', 'U') IS NULL
CREATE TABLE rpt.ReportExecutionLog (
    ExecutionId   bigint IDENTITY(1,1) NOT NULL CONSTRAINT PK_ReportExecutionLog PRIMARY KEY,
    ReportCode    varchar(40)    NOT NULL,
    RequestedBy   sysname        NOT NULL CONSTRAINT DF_ReportExecutionLog_RequestedBy DEFAULT (ORIGINAL_LOGIN()),
    StartDate     date           NULL,
    EndDate       date           NULL,
    FacilityCode  varchar(10)    NULL,
    ConditionCode varchar(10)    NULL,
    StartedAt     datetime2(3)   NOT NULL CONSTRAINT DF_ReportExecutionLog_StartedAt DEFAULT (SYSUTCDATETIME()),
    EndedAt       datetime2(3)   NULL,
    RowsReturned  int            NULL,
    RunStatus     varchar(10)    NOT NULL,
    ErrorMessage  nvarchar(4000) NULL
);
GO

/* 1. Monthly positivity with Wilson 95 percent confidence limits */
CREATE OR ALTER PROCEDURE rpt.usp_Report_MonthlyPositivity
    @StartDate date, @EndDate date, @FacilityCode varchar(10) = NULL,
    @ConditionCode varchar(10) = NULL, @MinimumCell int = 11
AS
BEGIN
    SET NOCOUNT ON;
    WITH Monthly AS (
        SELECT v.MonthStart, v.ConditionName,
               SUM(v.IsInterpretable) AS TotalTests, SUM(v.IsPositive) AS PositiveTests
        FROM rpt.vw_LaboratorySurveillance AS v
        WHERE v.TestDate >= @StartDate AND v.TestDate <= @EndDate
          AND (@FacilityCode IS NULL OR v.FacilityCode = @FacilityCode)
          AND (@ConditionCode IS NULL OR v.ConditionCode = @ConditionCode)
        GROUP BY v.MonthStart, v.ConditionName
    ),
    Flagged AS (
        SELECT m.MonthStart, m.ConditionName, m.TotalTests, m.PositiveTests,
               CAST(m.TotalTests AS float) AS n,
               CAST(m.PositiveTests AS float) / NULLIF(m.TotalTests, 0) AS p,
               CASE WHEN (m.PositiveTests > 0 AND m.PositiveTests < @MinimumCell)
                      OR (m.TotalTests - m.PositiveTests > 0 AND m.TotalTests - m.PositiveTests < @MinimumCell)
                    THEN 1 ELSE 0 END AS IsSuppressed
        FROM Monthly AS m
    )
    SELECT f.MonthStart, f.ConditionName, f.TotalTests,
           CASE WHEN f.IsSuppressed = 0 THEN f.PositiveTests END AS PositiveTests,
           CASE WHEN f.IsSuppressed = 0 THEN ROUND(100.0 * f.p, 2) END AS PositivityPct,
           CASE WHEN f.IsSuppressed = 0 THEN
               ROUND(100.0 * (f.p + 3.8416 / (2 * f.n) - 1.96 * SQRT(f.p * (1 - f.p) / f.n + 3.8416 / (4 * f.n * f.n))) / (1 + 3.8416 / f.n), 2) END AS LowerCI,
           CASE WHEN f.IsSuppressed = 0 THEN
               ROUND(100.0 * (f.p + 3.8416 / (2 * f.n) + 1.96 * SQRT(f.p * (1 - f.p) / f.n + 3.8416 / (4 * f.n * f.n))) / (1 + 3.8416 / f.n), 2) END AS UpperCI,
           f.IsSuppressed
    FROM Flagged AS f
    WHERE f.TotalTests > 0
    ORDER BY f.ConditionName, f.MonthStart;
END;
GO

/* 2. Year over year. Each year is counted over the same calendar span (1 January to
      the month and day of @EndDate), so a part year is never compared with a full one. */
CREATE OR ALTER PROCEDURE rpt.usp_Report_YearOverYear
    @StartDate date, @EndDate date, @FacilityCode varchar(10) = NULL,
    @ConditionCode varchar(10) = NULL, @MinimumCell int = 11
AS
BEGIN
    SET NOCOUNT ON;
    WITH Yearly AS (
        SELECT v.FacilityName, v.CalendarYear, COUNT(*) AS Encounters,
               AVG(CAST(v.WaitMinutes AS float)) AS MeanWaitMinutes
        FROM rpt.vw_EncounterActivity AS v
        WHERE v.CalendarYear >= YEAR(@StartDate) AND v.EncounterDate <= @EndDate
          AND MONTH(v.EncounterDate) * 100 + DAY(v.EncounterDate) <= MONTH(@EndDate) * 100 + DAY(@EndDate)
          AND (@FacilityCode IS NULL OR v.FacilityCode = @FacilityCode)
        GROUP BY v.FacilityName, v.CalendarYear
    ),
    Compared AS (
        SELECT y.FacilityName, y.CalendarYear, y.Encounters, y.MeanWaitMinutes,
               LAG(y.Encounters) OVER (PARTITION BY y.FacilityName ORDER BY y.CalendarYear) AS PriorEncounters
        FROM Yearly AS y
    )
    SELECT c.FacilityName, c.CalendarYear,
           CASE WHEN c.Encounters >= @MinimumCell THEN c.Encounters END AS Encounters,
           CASE WHEN c.PriorEncounters >= @MinimumCell THEN c.PriorEncounters END AS PriorYearSamePeriod,
           CASE WHEN c.Encounters >= @MinimumCell AND c.PriorEncounters >= @MinimumCell
                THEN ROUND(100.0 * (c.Encounters - c.PriorEncounters) / c.PriorEncounters, 1) END AS ChangePct,
           ROUND(c.MeanWaitMinutes, 1) AS MeanWaitMinutes
    FROM Compared AS c
    ORDER BY c.FacilityName, c.CalendarYear;
END;
GO

/* 3. Linkage to care. Only referrals with at least 90 days of observation by
      @EndDate are counted, so recent referrals do not drag the rate down. */
CREATE OR ALTER PROCEDURE rpt.usp_Report_LinkageToCare
    @StartDate date, @EndDate date, @FacilityCode varchar(10) = NULL,
    @ConditionCode varchar(10) = NULL, @MinimumCell int = 11
AS
BEGIN
    SET NOCOUNT ON;
    WITH Eligible AS (
        SELECT v.FacilityName, v.ConditionName, v.DaysToLinkage
        FROM rpt.vw_ReferralLinkage AS v
        WHERE v.ReferralDate >= @StartDate
          AND v.ReferralDate <= DATEADD(DAY, -90, @EndDate)
          AND v.ReferralStatus <> 'Needs review'
          AND (@FacilityCode IS NULL OR v.FacilityCode = @FacilityCode)
          AND (@ConditionCode IS NULL OR v.ConditionCode = @ConditionCode)
    ),
    Summary AS (
        SELECT e.FacilityName, e.ConditionName, COUNT(*) AS Referrals,
               SUM(CASE WHEN e.DaysToLinkage <= 30 THEN 1 ELSE 0 END) AS Linked30,
               SUM(CASE WHEN e.DaysToLinkage <= 90 THEN 1 ELSE 0 END) AS Linked90
        FROM Eligible AS e
        GROUP BY e.FacilityName, e.ConditionName
    )
    SELECT s.FacilityName, s.ConditionName,
           CASE WHEN s.Referrals >= @MinimumCell THEN s.Referrals END AS Referrals,
           CASE WHEN s.Linked30 = 0 OR s.Linked30 >= @MinimumCell THEN s.Linked30 END AS LinkedWithin30Days,
           CASE WHEN s.Linked90 = 0 OR s.Linked90 >= @MinimumCell THEN s.Linked90 END AS LinkedWithin90Days,
           CASE WHEN s.Referrals >= @MinimumCell AND (s.Linked30 = 0 OR s.Linked30 >= @MinimumCell)
                THEN ROUND(100.0 * s.Linked30 / s.Referrals, 1) END AS Linked30Pct,
           CASE WHEN s.Referrals >= @MinimumCell AND (s.Linked90 = 0 OR s.Linked90 >= @MinimumCell)
                THEN ROUND(100.0 * s.Linked90 / s.Referrals, 1) END AS Linked90Pct,
           CASE WHEN s.Referrals < @MinimumCell OR (s.Linked30 > 0 AND s.Linked30 < @MinimumCell)
                  OR (s.Linked90 > 0 AND s.Linked90 < @MinimumCell) THEN 1 ELSE 0 END AS IsSuppressed
    FROM Summary AS s
    ORDER BY s.FacilityName, s.ConditionName;
END;
GO

/* 4. Facility performance: volume against capacity, waits, laboratory timeliness */
CREATE OR ALTER PROCEDURE rpt.usp_Report_FacilityPerformance
    @StartDate date, @EndDate date, @FacilityCode varchar(10) = NULL,
    @ConditionCode varchar(10) = NULL, @MinimumCell int = 11
AS
BEGIN
    SET NOCOUNT ON;
    WITH Visits AS (
        SELECT v.FacilityCode, v.FacilityName, v.MonthStart, MAX(v.MonthlyCapacity) AS MonthlyCapacity,
               COUNT(*) AS Encounters, SUM(CAST(v.WaitMinutes AS float)) AS WaitTotal
        FROM rpt.vw_EncounterActivity AS v
        WHERE v.EncounterDate >= @StartDate AND v.EncounterDate <= @EndDate
          AND (@FacilityCode IS NULL OR v.FacilityCode = @FacilityCode)
        GROUP BY v.FacilityCode, v.FacilityName, v.MonthStart
    ),
    VisitTotals AS (
        SELECT m.FacilityCode, m.FacilityName, COUNT(*) AS ActiveMonths, SUM(m.Encounters) AS Encounters,
               SUM(m.MonthlyCapacity) AS CapacityTotal, SUM(m.WaitTotal) / SUM(m.Encounters) AS MeanWaitMinutes
        FROM Visits AS m
        GROUP BY m.FacilityCode, m.FacilityName
    ),
    Labs AS (
        SELECT l.FacilityCode, COUNT(*) AS TimedTests,
               SUM(CASE WHEN l.TurnaroundDays <= l.TargetTurnaroundDays THEN 1 ELSE 0 END) AS OnTimeTests
        FROM rpt.vw_LaboratorySurveillance AS l
        WHERE l.TestDate >= @StartDate AND l.TestDate <= @EndDate AND l.TurnaroundDays IS NOT NULL
          AND (@ConditionCode IS NULL OR l.ConditionCode = @ConditionCode)
        GROUP BY l.FacilityCode
    )
    SELECT t.FacilityCode, t.FacilityName,
           CASE WHEN t.Encounters >= @MinimumCell THEN t.Encounters END AS Encounters,
           ROUND(100.0 * t.Encounters / NULLIF(t.CapacityTotal, 0), 1) AS CapacityUsedPct,
           ROUND(t.MeanWaitMinutes, 1) AS MeanWaitMinutes,
           CASE WHEN b.TimedTests >= @MinimumCell THEN b.TimedTests END AS TimedTests,
           CASE WHEN b.TimedTests >= @MinimumCell THEN ROUND(100.0 * b.OnTimeTests / b.TimedTests, 1) END AS OnTimeLabPct,
           RANK() OVER (ORDER BY t.MeanWaitMinutes) AS WaitRank
    FROM VisitTotals AS t
    LEFT JOIN Labs AS b ON b.FacilityCode = t.FacilityCode
    ORDER BY t.FacilityCode;
END;
GO

/* 5. Data quality scorecard for the latest batch. The date parameters are accepted
      for a uniform interface and do not filter this report. */
CREATE OR ALTER PROCEDURE rpt.usp_Report_DataQuality
    @StartDate date, @EndDate date, @FacilityCode varchar(10) = NULL,
    @ConditionCode varchar(10) = NULL, @MinimumCell int = 11
AS
BEGIN
    SET NOCOUNT ON;
    SELECT q.BatchId, q.EntityName, q.RuleCode, q.RuleName, q.QualityDimension, q.Severity,
           q.RecordsTested, q.RecordsFailed, q.FailureRatePct, q.ThresholdPct, q.RuleStatus, q.StewardRole
    FROM rpt.vw_DataQualityScorecard AS q
    WHERE q.BatchId = (SELECT MAX(z.BatchId) FROM audit.AuditDataQuality AS z WHERE z.BatchId < 101)
    ORDER BY CASE q.RuleStatus WHEN 'Breach' THEN 1 WHEN 'Within' THEN 2 ELSE 3 END, q.RuleCode;
END;
GO

/* 6. Age standardized rates by area: people diagnosed at least once in the window per
      100,000 average population, directly standardized to the 2024 population of all
      areas combined. Limits use a normal approximation. Weights and populations are float
      on purpose: decimal arithmetic would round these very small quotients to zero. */
CREATE OR ALTER PROCEDURE rpt.usp_Report_AgeStandardizedRates
    @StartDate date, @EndDate date, @FacilityCode varchar(10) = NULL,
    @ConditionCode varchar(10) = NULL, @MinimumCell int = 11
AS
BEGIN
    SET NOCOUNT ON;
    WITH YearDays AS (
        SELECT d.CalendarYear, COUNT(*) AS DaysInWindow
        FROM dw.DimDate AS d
        WHERE d.FullDate >= @StartDate AND d.FullDate <= @EndDate
        GROUP BY d.CalendarYear
    ),
    WindowDays AS (
        SELECT SUM(y.DaysInWindow) AS TotalDays FROM YearDays AS y
    ),
    AveragePopulation AS (
        SELECT p.AreaKey, p.AgeGroup, SUM(CAST(p.PopulationCount AS float) * y.DaysInWindow) / MAX(w.TotalDays) AS Population
        FROM dw.FactPopulation AS p
        INNER JOIN YearDays AS y ON y.CalendarYear = p.PopulationYear
        CROSS JOIN WindowDays AS w
        GROUP BY p.AreaKey, p.AgeGroup
    ),
    StandardWeights AS (
        SELECT s.AgeGroup, CAST(SUM(s.PopulationCount) AS float) / SUM(SUM(s.PopulationCount)) OVER () AS AgeWeight
        FROM dw.FactPopulation AS s
        WHERE s.PopulationYear = 2024
        GROUP BY s.AgeGroup
    ),
    FirstDiagnosis AS (
        SELECT p.PatientCode, x.ConditionKey, e.AreaKey, e.AgeGroup,
               ROW_NUMBER() OVER (PARTITION BY p.PatientCode, x.ConditionKey ORDER BY x.DiagnosisDate, x.DiagnosisKey) AS SeqNo
        FROM dw.FactDiagnosis AS x
        INNER JOIN dw.FactEncounter AS e ON e.EncounterKey = x.EncounterKey
        INNER JOIN dw.DimPatient    AS p ON p.PatientKey = e.PatientKey
        INNER JOIN dw.DimFacility   AS f ON f.FacilityKey = e.FacilityKey
        WHERE x.DiagnosisDate >= @StartDate AND x.DiagnosisDate <= @EndDate
          AND e.AreaKey <> -1 AND e.AgeGroup <> 'Unknown'
          AND (@FacilityCode IS NULL OR f.FacilityCode = @FacilityCode)
    ),
    People AS (
        SELECT d.ConditionKey, d.AreaKey, d.AgeGroup, COUNT(*) AS Cases
        FROM FirstDiagnosis AS d
        WHERE d.SeqNo = 1
        GROUP BY d.ConditionKey, d.AreaKey, d.AgeGroup
    ),
    Strata AS (
        SELECT c.ConditionName, a.AreaKey, a.Population, w.AgeWeight, COALESCE(n.Cases, 0) AS Cases
        FROM dw.DimCondition AS c
        CROSS JOIN AveragePopulation AS a
        INNER JOIN StandardWeights AS w ON w.AgeGroup = a.AgeGroup
        LEFT JOIN People AS n ON n.ConditionKey = c.ConditionKey AND n.AreaKey = a.AreaKey AND n.AgeGroup = a.AgeGroup
        WHERE (@ConditionCode IS NULL OR c.ConditionCode = @ConditionCode)
    ),
    Rates AS (
        SELECT s.ConditionName, s.AreaKey, SUM(s.Cases) AS Cases,
               100000.0 * SUM(s.Cases) / SUM(s.Population) AS CrudeRate,
               100000.0 * SUM(s.AgeWeight * s.Cases / s.Population) AS AdjustedRate,
               100000.0 * SQRT(SUM(s.AgeWeight * s.AgeWeight * s.Cases / (s.Population * s.Population))) AS StandardError
        FROM Strata AS s
        GROUP BY s.ConditionName, s.AreaKey
    )
    SELECT r.ConditionName, g.AreaCode, g.AreaName, g.RegionName, g.DeprivationQuintile,
           CASE WHEN r.Cases = 0 OR r.Cases >= @MinimumCell THEN r.Cases END AS PeopleDiagnosed,
           CASE WHEN r.Cases = 0 OR r.Cases >= @MinimumCell THEN ROUND(r.CrudeRate, 1) END AS CrudeRatePer100k,
           CASE WHEN r.Cases = 0 OR r.Cases >= @MinimumCell THEN ROUND(r.AdjustedRate, 1) END AS AgeAdjustedRatePer100k,
           CASE WHEN r.Cases = 0 OR r.Cases >= @MinimumCell
                THEN ROUND(CASE WHEN r.AdjustedRate - 1.96 * r.StandardError < 0 THEN 0 ELSE r.AdjustedRate - 1.96 * r.StandardError END, 1) END AS LowerCI,
           CASE WHEN r.Cases = 0 OR r.Cases >= @MinimumCell THEN ROUND(r.AdjustedRate + 1.96 * r.StandardError, 1) END AS UpperCI,
           CASE WHEN r.Cases > 0 AND r.Cases < @MinimumCell THEN 1 ELSE 0 END AS IsSuppressed
    FROM Rates AS r
    INNER JOIN dw.DimGeography AS g ON g.AreaKey = r.AreaKey
    ORDER BY r.ConditionName, g.AreaCode;
END;
GO

/* 7. Weekly aberration screen. A week is flagged when positives exceed the mean plus
      three standard deviations of eight baseline weeks, leaving a two week gap so a
      building outbreak does not hide itself. At least five positives are required. */
CREATE OR ALTER PROCEDURE rpt.usp_Report_SurveillanceAlerts
    @StartDate date, @EndDate date, @FacilityCode varchar(10) = NULL,
    @ConditionCode varchar(10) = NULL, @MinimumCell int = 11
AS
BEGIN
    SET NOCOUNT ON;
    WITH Weeks AS (
        SELECT d.MMWRYear, d.MMWRWeek, MIN(d.FullDate) AS WeekStart, MAX(d.FullDate) AS WeekEnd
        FROM dw.DimDate AS d
        WHERE d.FullDate <= @EndDate
        GROUP BY d.MMWRYear, d.MMWRWeek
        HAVING COUNT(*) = 7
    ),
    Positives AS (
        SELECT v.MMWRYear, v.MMWRWeek, v.RegionName, v.ConditionName, SUM(v.IsPositive) AS PositiveTests
        FROM rpt.vw_LaboratorySurveillance AS v
        WHERE (@FacilityCode IS NULL OR v.FacilityCode = @FacilityCode)
          AND (@ConditionCode IS NULL OR v.ConditionCode = @ConditionCode)
        GROUP BY v.MMWRYear, v.MMWRWeek, v.RegionName, v.ConditionName
    ),
    Grid AS (
        SELECT w.MMWRYear, w.MMWRWeek, w.WeekStart, r.RegionName, c.ConditionName
        FROM Weeks AS w
        CROSS JOIN (SELECT DISTINCT g.RegionName FROM dw.DimGeography AS g WHERE g.AreaKey <> -1) AS r
        CROSS JOIN (SELECT k.ConditionName FROM dw.DimCondition AS k
                    WHERE @ConditionCode IS NULL OR k.ConditionCode = @ConditionCode) AS c
        WHERE w.WeekStart >= CAST('20220102' AS date)
    ),
    Series AS (
        SELECT g.MMWRYear, g.MMWRWeek, g.WeekStart, g.RegionName, g.ConditionName,
               COALESCE(p.PositiveTests, 0) AS PositiveTests
        FROM Grid AS g
        LEFT JOIN Positives AS p ON p.MMWRYear = g.MMWRYear AND p.MMWRWeek = g.MMWRWeek
                                AND p.RegionName = g.RegionName AND p.ConditionName = g.ConditionName
    ),
    Baseline AS (
        SELECT s.MMWRYear, s.MMWRWeek, s.WeekStart, s.RegionName, s.ConditionName, s.PositiveTests,
               AVG(CAST(s.PositiveTests AS float)) OVER (PARTITION BY s.RegionName, s.ConditionName ORDER BY s.WeekStart
                    ROWS BETWEEN 10 PRECEDING AND 3 PRECEDING) AS BaselineMean,
               STDEV(CAST(s.PositiveTests AS float)) OVER (PARTITION BY s.RegionName, s.ConditionName ORDER BY s.WeekStart
                    ROWS BETWEEN 10 PRECEDING AND 3 PRECEDING) AS BaselineSD,
               COUNT(*) OVER (PARTITION BY s.RegionName, s.ConditionName ORDER BY s.WeekStart
                    ROWS BETWEEN 10 PRECEDING AND 3 PRECEDING) AS BaselineWeeks
        FROM Series AS s
    )
    SELECT b.MMWRYear, b.MMWRWeek, b.WeekStart, b.RegionName, b.ConditionName,
           CASE WHEN b.PositiveTests >= @MinimumCell THEN b.PositiveTests END AS PositiveTests,
           ROUND(b.BaselineMean, 2) AS BaselineMean,
           ROUND(b.BaselineMean + 3 * CASE WHEN b.BaselineSD < 1 THEN 1 ELSE b.BaselineSD END, 2) AS AlertThreshold,
           CASE WHEN b.PositiveTests < @MinimumCell THEN 1 ELSE 0 END AS IsSuppressed
    FROM Baseline AS b
    WHERE b.BaselineWeeks = 8
      AND b.WeekStart >= @StartDate
      AND b.PositiveTests >= 5
      AND b.PositiveTests > b.BaselineMean + 3 * CASE WHEN b.BaselineSD < 1 THEN 1 ELSE b.BaselineSD END
    ORDER BY b.WeekStart, b.RegionName, b.ConditionName;
END;
GO

/* Catalog and starter subscriptions */
INSERT INTO rpt.ReportCatalog (ReportCode, ReportTitle, ProcedureName, Purpose, OwnerRole)
SELECT v.ReportCode, v.ReportTitle, v.ProcedureName, v.Purpose, v.OwnerRole
FROM (VALUES
    ('MONTHLY_POSITIVITY',  'Monthly test positivity',        N'usp_Report_MonthlyPositivity',      'Positivity by month and condition with confidence limits', 'Epidemiology lead'),
    ('YEAR_OVER_YEAR',      'Year over year activity',        N'usp_Report_YearOverYear',           'Same period comparison of encounters and waits by facility', 'Performance lead'),
    ('LINKAGE_TO_CARE',     'Linkage to care',                N'usp_Report_LinkageToCare',          'Share of referrals linked within 30 and 90 days', 'Care coordination lead'),
    ('FACILITY_PERFORMANCE','Facility performance',           N'usp_Report_FacilityPerformance',    'Volume against capacity, waits and laboratory timeliness', 'Performance lead'),
    ('DATA_QUALITY',        'Data quality scorecard',         N'usp_Report_DataQuality',            'Rule results for the latest batch, breaches first', 'Data governance lead'),
    ('AGE_STANDARDIZED',    'Age standardized diagnosis rates',N'usp_Report_AgeStandardizedRates',  'Area rates adjusted for age structure', 'Epidemiology lead'),
    ('SURVEILLANCE_ALERTS', 'Weekly surveillance alerts',     N'usp_Report_SurveillanceAlerts',     'Weeks where positives exceed the expected range', 'Epidemiology lead')
) AS v (ReportCode, ReportTitle, ProcedureName, Purpose, OwnerRole)
WHERE NOT EXISTS (SELECT 1 FROM rpt.ReportCatalog AS t WHERE t.ReportCode = v.ReportCode);
GO
INSERT INTO rpt.ReportSubscription (SubscriptionName, ReportCode, Frequency, DateWindow, FacilityCode, ConditionCode, OutputFormat)
SELECT v.SubscriptionName, v.ReportCode, v.Frequency, v.DateWindow, NULL, NULL, v.OutputFormat
FROM (VALUES
    ('Weekly surveillance alerts',      'SURVEILLANCE_ALERTS',  'Weekly',    'Last12Months', 'csv'),
    ('Weekly data quality scorecard',   'DATA_QUALITY',         'Weekly',    'PriorMonth',   'xlsx'),
    ('Monthly positivity',              'MONTHLY_POSITIVITY',   'Monthly',   'Last12Months', 'xlsx'),
    ('Monthly facility performance',    'FACILITY_PERFORMANCE', 'Monthly',   'PriorMonth',   'xlsx'),
    ('Monthly year over year',          'YEAR_OVER_YEAR',       'Monthly',   'YearToDate',   'xlsx'),
    ('Quarterly linkage to care',       'LINKAGE_TO_CARE',      'Quarterly', 'Last12Months', 'xlsx'),
    ('Quarterly standardized rates',    'AGE_STANDARDIZED',     'Quarterly', 'Last12Months', 'xlsx')
) AS v (SubscriptionName, ReportCode, Frequency, DateWindow, OutputFormat)
WHERE NOT EXISTS (SELECT 1 FROM rpt.ReportSubscription AS t WHERE t.SubscriptionName = v.SubscriptionName);
GO

/* Single entry point. Only procedures registered in rpt.ReportCatalog can run, the
   name is quoted, and values travel as typed parameters, so SQL injection is not
   possible through this procedure. Every run is logged. */
CREATE OR ALTER PROCEDURE rpt.usp_RunReport
    @ReportCode    varchar(40),
    @StartDate     date,
    @EndDate       date,
    @FacilityCode  varchar(10) = NULL,
    @ConditionCode varchar(10) = NULL,
    @MinimumCell   int = 11
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @ProcedureName sysname, @Sql nvarchar(max), @ExecutionId bigint, @Rows int;

    SELECT @ProcedureName = c.ProcedureName
    FROM rpt.ReportCatalog AS c
    WHERE c.ReportCode = @ReportCode AND c.IsActive = 1;

    IF @ProcedureName IS NULL
        THROW 50030, 'Unknown or inactive report code. See rpt.ReportCatalog.', 1;
    IF @StartDate IS NULL OR @EndDate IS NULL OR @StartDate > @EndDate
        THROW 50031, 'Supply @StartDate and @EndDate, with the start on or before the end.', 1;
    IF @MinimumCell IS NULL OR @MinimumCell < 5
        THROW 50032, 'The minimum cell size cannot be set below 5.', 1;
    IF @FacilityCode IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dw.DimFacility AS f WHERE f.FacilityCode = @FacilityCode)
        THROW 50033, 'Unknown facility code. See dw.DimFacility.', 1;
    IF @ConditionCode IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dw.DimCondition AS k WHERE k.ConditionCode = @ConditionCode)
        THROW 50034, 'Unknown condition code. See dw.DimCondition.', 1;

    INSERT INTO rpt.ReportExecutionLog (ReportCode, StartDate, EndDate, FacilityCode, ConditionCode, RunStatus)
    VALUES (@ReportCode, @StartDate, @EndDate, @FacilityCode, @ConditionCode, 'Running');
    SET @ExecutionId = SCOPE_IDENTITY();

    BEGIN TRY
        SET @Sql = N'EXEC rpt.' + QUOTENAME(@ProcedureName)
                 + N' @StartDate = @s, @EndDate = @e, @FacilityCode = @f, @ConditionCode = @c, @MinimumCell = @m;'
                 + N' SET @r = @@ROWCOUNT;';
        EXEC sys.sp_executesql @Sql,
             N'@s date, @e date, @f varchar(10), @c varchar(10), @m int, @r int OUTPUT',
             @s = @StartDate, @e = @EndDate, @f = @FacilityCode, @c = @ConditionCode, @m = @MinimumCell, @r = @Rows OUTPUT;

        UPDATE rpt.ReportExecutionLog
        SET EndedAt = SYSUTCDATETIME(), RowsReturned = @Rows, RunStatus = 'Succeeded'
        WHERE ExecutionId = @ExecutionId;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() = -1 ROLLBACK TRANSACTION;
        UPDATE rpt.ReportExecutionLog
        SET EndedAt = SYSUTCDATETIME(), RunStatus = 'Failed', ErrorMessage = ERROR_MESSAGE()
        WHERE ExecutionId = @ExecutionId;
        THROW;
    END CATCH;
END;
GO

/* Turns subscriptions into concrete date ranges for the report runner */
CREATE OR ALTER PROCEDURE rpt.usp_GetSubscriptions
    @Frequency varchar(10),
    @AsOfDate  date = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET @AsOfDate = COALESCE(@AsOfDate, CAST(SYSDATETIME() AS date));
    DECLARE @MonthStart date = DATEFROMPARTS(YEAR(@AsOfDate), MONTH(@AsOfDate), 1);
    DECLARE @PriorMonthEnd date = DATEADD(DAY, -1, @MonthStart);

    SELECT s.SubscriptionId, s.SubscriptionName, s.ReportCode, c.ReportTitle, s.FacilityCode, s.ConditionCode, s.OutputFormat,
           CASE s.DateWindow
                WHEN 'PriorMonth'   THEN DATEADD(MONTH, -1, @MonthStart)
                WHEN 'YearToDate'   THEN DATEFROMPARTS(YEAR(@PriorMonthEnd) - 1, 1, 1)
                WHEN 'Last12Months' THEN DATEADD(MONTH, -12, @MonthStart)
           END AS StartDate,
           @PriorMonthEnd AS EndDate
    FROM rpt.ReportSubscription AS s
    INNER JOIN rpt.ReportCatalog AS c ON c.ReportCode = s.ReportCode AND c.IsActive = 1
    WHERE s.IsActive = 1 AND s.Frequency = @Frequency
    ORDER BY s.SubscriptionId;
END;
GO
PRINT '07 complete: reporting layer is ready. Try: EXEC rpt.usp_RunReport ''MONTHLY_POSITIVITY'', ''20260101'', ''20261130'';';
GO
