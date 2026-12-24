/*==============================================================================
  Health Intelligence 360  |  03_reference_data.sql
  Purpose : Load the calendar, "Unknown" members, result code map and quality rules.
  Safe to rerun: yes. Only missing rows are added.
==============================================================================*/
USE HealthIntelligence360;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET NOCOUNT ON;
GO
/* Calendar, 2021-01-01 to 2027-12-31, built as one set (no loop).
   MMWR weeks run Sunday to Saturday and belong to the year that holds their
   Wednesday. 1900-01-07 was a Sunday, so the arithmetic does not depend on the
   server DATEFIRST or language setting. */
WITH Digits AS (
    SELECT d.n FROM (VALUES (0),(1),(2),(3),(4),(5),(6),(7),(8),(9)) AS d (n)
),
Numbers AS (
    SELECT a.n + 10 * b.n + 100 * c.n + 1000 * e.n AS n
    FROM Digits AS a CROSS JOIN Digits AS b CROSS JOIN Digits AS c CROSS JOIN Digits AS e
),
Days AS (
    SELECT DATEADD(DAY, num.n, CAST('20210101' AS date)) AS d
    FROM Numbers AS num
    WHERE num.n <= DATEDIFF(DAY, CAST('20210101' AS date), CAST('20271231' AS date))
),
Weeks AS (
    SELECT dy.d,
           DATEDIFF(DAY, CAST('19000107' AS date), dy.d) % 7 AS SundayOffset,
           DATEADD(DAY, 3 - (DATEDIFF(DAY, CAST('19000107' AS date), dy.d) % 7), dy.d) AS WeekWednesday
    FROM Days AS dy
)
INSERT INTO dw.DimDate (DateKey, FullDate, CalendarYear, QuarterNumber, MonthNumber, MonthShort, MonthStart,
                        DayOfMonth, WeekdayNumber, IsWeekend, FiscalYear, MMWRYear, MMWRWeek)
SELECT YEAR(w.d) * 10000 + MONTH(w.d) * 100 + DAY(w.d),
       w.d,
       YEAR(w.d),
       (MONTH(w.d) + 2) / 3,
       MONTH(w.d),
       SUBSTRING('JanFebMarAprMayJunJulAugSepOctNovDec', MONTH(w.d) * 3 - 2, 3),
       DATEFROMPARTS(YEAR(w.d), MONTH(w.d), 1),
       DAY(w.d),
       w.SundayOffset + 1,
       CASE WHEN w.SundayOffset IN (0, 6) THEN 1 ELSE 0 END,
       CASE WHEN MONTH(w.d) >= 7 THEN YEAR(w.d) + 1 ELSE YEAR(w.d) END,
       YEAR(w.WeekWednesday),
       DATEDIFF(DAY, DATEFROMPARTS(YEAR(w.WeekWednesday), 1, 1), w.WeekWednesday) / 7 + 1
FROM Weeks AS w
WHERE NOT EXISTS (SELECT 1 FROM dw.DimDate AS t WHERE t.FullDate = w.d);
GO

/* Unknown members */
IF NOT EXISTS (SELECT 1 FROM dw.DimGeography WHERE AreaKey = -1)
BEGIN
    SET IDENTITY_INSERT dw.DimGeography ON;
    INSERT INTO dw.DimGeography (AreaKey, AreaCode, AreaName, RegionName, RuralUrban, DeprivationQuintile, CentroidLongitude, CentroidLatitude)
    VALUES (-1, 'UNKNOWN', 'Unknown', 'Unknown', 'Unknown', NULL, NULL, NULL);
    SET IDENTITY_INSERT dw.DimGeography OFF;
END;
GO
IF NOT EXISTS (SELECT 1 FROM dw.DimFacility WHERE FacilityKey = -1)
BEGIN
    SET IDENTITY_INSERT dw.DimFacility ON;
    INSERT INTO dw.DimFacility (FacilityKey, FacilityCode, FacilityName, FacilityType, AreaKey, OpenDate, MonthlyCapacity)
    VALUES (-1, 'UNKNOWN', 'Unknown', 'Unknown', -1, NULL, NULL);
    SET IDENTITY_INSERT dw.DimFacility OFF;
END;
GO
IF NOT EXISTS (SELECT 1 FROM dw.DimProvider WHERE ProviderKey = -1)
BEGIN
    SET IDENTITY_INSERT dw.DimProvider ON;
    INSERT INTO dw.DimProvider (ProviderKey, ProviderCode, ProviderRole, FacilityKey)
    VALUES (-1, 'UNKNOWN', 'Unknown', -1);
    SET IDENTITY_INSERT dw.DimProvider OFF;
END;
GO

/* Result code map: raw laboratory wording to one standard vocabulary */
INSERT INTO ref.ResultCodeMap (RawResultLower, StandardResult)
SELECT v.RawResultLower, v.StandardResult
FROM (VALUES
    ('positive', 'Positive'), ('pos', 'Positive'), ('detected', 'Positive'), ('reactive', 'Positive'),
    ('negative', 'Negative'), ('neg', 'Negative'), ('not detected', 'Negative'), ('nonreactive', 'Negative'),
    ('indeterminate', 'Indeterminate'), ('equivocal', 'Indeterminate'), ('inconclusive', 'Indeterminate')
) AS v (RawResultLower, StandardResult)
WHERE NOT EXISTS (SELECT 1 FROM ref.ResultCodeMap AS t WHERE t.RawResultLower = v.RawResultLower);
GO

/* Data quality rules. Reject = the row is quarantined. Warn = the row loads after a documented repair. */
INSERT INTO gov.DataQualityRule (RuleCode, EntityName, RuleName, QualityDimension, Severity, ThresholdPct, StewardRole, Treatment)
SELECT v.RuleCode, v.EntityName, v.RuleName, v.QualityDimension, v.Severity, v.ThresholdPct, v.StewardRole, v.Treatment
FROM (VALUES
    ('PAT-01', 'Patient',    'Duplicate patient code in extract',             'Uniqueness',   'Reject', 0.50, 'Registration data steward', 'Keep the first record, quarantine the rest'),
    ('PAT-02', 'Patient',    'Birth date missing, invalid or in the future',  'Validity',     'Warn',   0.50, 'Registration data steward', 'Load with NULL birth date and Unknown age group'),
    ('PAT-03', 'Patient',    'Race or ethnicity missing',                     'Completeness', 'Warn',   2.00, 'Registration data steward', 'Load as Unknown and report completeness'),
    ('PAT-04', 'Patient',    'Area code not found in geography',              'Consistency',  'Warn',   0.50, 'Registration data steward', 'Load against the Unknown area'),
    ('ENC-01', 'Encounter',  'Encounter code missing',                        'Completeness', 'Reject', 0.25, 'Clinical data steward',     'Quarantine'),
    ('ENC-02', 'Encounter',  'Duplicate encounter code in extract',           'Uniqueness',   'Reject', 0.50, 'Clinical data steward',     'Keep the most recent extract, quarantine the rest'),
    ('ENC-03', 'Encounter',  'Encounter date invalid or outside calendar',    'Validity',     'Reject', 0.25, 'Clinical data steward',     'Quarantine'),
    ('ENC-04', 'Encounter',  'Patient not found',                             'Consistency',  'Reject', 0.25, 'Clinical data steward',     'Quarantine'),
    ('ENC-05', 'Encounter',  'Facility not found',                            'Consistency',  'Reject', 0.25, 'Clinical data steward',     'Quarantine'),
    ('ENC-06', 'Encounter',  'Visit type missing',                            'Completeness', 'Warn',   1.00, 'Clinical data steward',     'Load as Unknown'),
    ('LAB-01', 'Laboratory', 'Duplicate laboratory code in extract',          'Uniqueness',   'Reject', 0.75, 'Laboratory data steward',   'Keep the most recent extract, quarantine the rest'),
    ('LAB-02', 'Laboratory', 'Encounter not found',                           'Consistency',  'Reject', 0.50, 'Laboratory data steward',   'Quarantine'),
    ('LAB-03', 'Laboratory', 'Result text not in the result code map',        'Validity',     'Warn',   0.50, 'Laboratory data steward',   'Load as Unknown, excluded from positivity denominators'),
    ('LAB-04', 'Laboratory', 'Result date earlier than collection date',      'Consistency',  'Warn',   0.25, 'Laboratory data steward',   'Load with NULL result date and turnaround'),
    ('LAB-05', 'Laboratory', 'Collection date missing or invalid',            'Validity',     'Reject', 0.25, 'Laboratory data steward',   'Quarantine'),
    ('DIA-01', 'Diagnosis',  'Duplicate diagnosis code in extract',           'Uniqueness',   'Reject', 1.00, 'Clinical data steward',     'Keep the first record, quarantine the rest'),
    ('DIA-02', 'Diagnosis',  'Encounter not found',                           'Consistency',  'Reject', 0.50, 'Clinical data steward',     'Quarantine'),
    ('REF-01', 'Referral',   'Encounter not found',                           'Consistency',  'Reject', 0.50, 'Care coordination steward', 'Quarantine'),
    ('REF-02', 'Referral',   'Linkage date earlier than referral date',       'Consistency',  'Warn',   1.00, 'Care coordination steward', 'Load with NULL linkage date, status Needs review'),
    ('TRT-01', 'Treatment',  'Encounter not found',                           'Consistency',  'Reject', 0.50, 'Care coordination steward', 'Quarantine')
) AS v (RuleCode, EntityName, RuleName, QualityDimension, Severity, ThresholdPct, StewardRole, Treatment)
WHERE NOT EXISTS (SELECT 1 FROM gov.DataQualityRule AS t WHERE t.RuleCode = v.RuleCode);
GO
PRINT '03 complete: reference data loaded.';
GO
