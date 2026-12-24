"""Exports dashboard-ready files for Power BI, Tableau and the statistical scripts.

All values come from the project's own T-SQL views and reports (run through
tsql_harness.py). Files join on readable codes, not surrogate keys, and are sorted,
so rebuilding produces byte-identical output.

Usage:  python python/export_dashboard_data.py
"""
from pathlib import Path

import pandas as pd

from tsql_harness import ROOT, build

OUT = ROOT / "data" / "dashboard_ready"


def save(df: pd.DataFrame, rel: str, sort: list[str]):
    path = OUT / rel
    path.parent.mkdir(parents=True, exist_ok=True)
    df = df.sort_values(sort, kind="stable").reset_index(drop=True)
    for c in df.columns:
        if pd.api.types.is_datetime64_any_dtype(df[c]):
            df[c] = df[c].dt.strftime("%Y-%m-%d")
        elif pd.api.types.is_float_dtype(df[c]) and (df[c].dropna() % 1 == 0).all():
            df[c] = df[c].astype("Int64")
        elif pd.api.types.is_float_dtype(df[c]):
            df[c] = df[c].round(4)
    df.to_csv(path, index=False, lineterminator="\n")
    print(f"{len(df):>8,} rows  data/dashboard_ready/{rel}")


def main():
    w = build()
    q = lambda s: w.con.execute(s).df()

    # Power BI: a clean star. No patient code and no birth date leave the warehouse.
    save(q("SELECT DateKey, FullDate, CalendarYear, QuarterNumber, MonthNumber, MonthShort, MonthStart, IsWeekend, FiscalYear, MMWRYear, MMWRWeek FROM dw.DimDate WHERE FullDate BETWEEN '2022-01-01' AND '2026-12-31'"), "powerbi/DimDate.csv", ["DateKey"])
    save(q("SELECT AreaCode, AreaName, RegionName, RuralUrban, DeprivationQuintile, CentroidLongitude::double CentroidLongitude, CentroidLatitude::double CentroidLatitude FROM dw.DimGeography"), "powerbi/DimGeography.csv", ["AreaCode"])
    save(q("SELECT f.FacilityCode, f.FacilityName, f.FacilityType, g.AreaCode AS FacilityAreaCode, f.MonthlyCapacity FROM dw.DimFacility f JOIN dw.DimGeography g USING (AreaKey) WHERE f.FacilityKey <> -1"), "powerbi/DimFacility.csv", ["FacilityCode"])
    save(q("SELECT ConditionCode, ConditionName, ConditionGroup, ICD10Code, IsReportable, TargetTurnaroundDays FROM dw.DimCondition"), "powerbi/DimCondition.csv", ["ConditionCode"])
    dims = """JOIN dw.DimPatient p ON p.PatientKey = e.PatientKey JOIN dw.DimFacility f ON f.FacilityKey = e.FacilityKey
              JOIN dw.DimGeography g ON g.AreaKey = e.AreaKey"""
    who = "f.FacilityCode, g.AreaCode, e.AgeGroup, p.Sex, p.RaceEthnicity, p.InsuranceType"
    save(q(f"SELECT e.EncounterCode, e.EncounterDateKey AS DateKey, {who}, e.VisitType, e.DurationMinutes, e.WaitMinutes FROM dw.FactEncounter e {dims}"), "powerbi/FactEncounter.csv", ["EncounterCode"])
    save(q(f"SELECT l.LabCode, l.CollectionDateKey AS DateKey, c.ConditionCode, {who}, l.TestResult, l.TurnaroundDays FROM dw.FactLaboratory l JOIN dw.FactEncounter e USING (EncounterKey) JOIN dw.DimCondition c ON c.ConditionKey = l.ConditionKey {dims}"), "powerbi/FactLaboratory.csv", ["LabCode"])
    save(q(f"SELECT x.DiagnosisCode, x.DiagnosisDateKey AS DateKey, c.ConditionCode, {who} FROM dw.FactDiagnosis x JOIN dw.FactEncounter e USING (EncounterKey) JOIN dw.DimCondition c ON c.ConditionKey = x.ConditionKey {dims}"), "powerbi/FactDiagnosis.csv", ["DiagnosisCode"])
    save(q(f"SELECT r.ReferralCode, r.ReferralDateKey AS DateKey, r.ReferralDate, c.ConditionCode, {who}, r.DaysToLinkage, r.ReferralStatus FROM dw.FactReferral r JOIN dw.FactEncounter e USING (EncounterKey) JOIN dw.DimCondition c ON c.ConditionKey = r.ConditionKey {dims}"), "powerbi/FactReferral.csv", ["ReferralCode"])
    save(q("SELECT g.AreaCode, p.PopulationYear, p.AgeGroup, p.Sex, p.PopulationCount FROM dw.FactPopulation p JOIN dw.DimGeography g USING (AreaKey)"), "powerbi/FactPopulation.csv", ["AreaCode", "PopulationYear", "AgeGroup", "Sex"])
    save(q("SELECT BatchId, EntityName, RuleCode, RuleName, QualityDimension, Severity, RecordsTested, RecordsFailed, FailureRatePct::double FailureRatePct, ThresholdPct::double ThresholdPct, RuleStatus, StewardRole FROM rpt.vw_DataQualityScorecard"), "powerbi/DataQuality.csv", ["BatchId", "RuleCode"])

    # Tableau: one flat file per dashboard.
    m = q("""SELECT MonthStart, ConditionCode, ConditionName, ConditionGroup, RegionName, DeprivationQuintile,
             SUM(IsInterpretable)::int TotalTests, SUM(IsPositive)::int PositiveTests FROM rpt.vw_LaboratorySurveillance GROUP BY ALL""")
    save(m, "tableau/surveillance_monthly.csv", ["MonthStart", "ConditionCode", "RegionName", "DeprivationQuintile"])
    save(q("""SELECT MMWRYear, MMWRWeek, MIN(TestDate) AS FirstTestDate, RegionName, ConditionName, SUM(IsInterpretable)::int TotalTests, SUM(IsPositive)::int PositiveTests
              FROM rpt.vw_LaboratorySurveillance WHERE ConditionGroup = 'Respiratory' AND RegionName <> 'Unknown' GROUP BY ALL"""), "tableau/respiratory_weekly.csv", ["MMWRYear", "MMWRWeek", "RegionName", "ConditionName"])
    save(q("""SELECT MonthStart, FacilityCode, FacilityName, FacilityType, MonthlyCapacity, VisitType, COUNT(*)::int Encounters, SUM(WaitMinutes)::int WaitMinutesTotal,
              SUM(CASE WHEN WaitMinutes > 30 THEN 1 ELSE 0 END)::int WaitsOver30 FROM rpt.vw_EncounterActivity GROUP BY ALL"""), "tableau/facility_monthly.csv", ["MonthStart", "FacilityCode", "VisitType"])
    save(q("""SELECT ReferralDate, ConditionName, FacilityCode, FacilityName, RegionName, DeprivationQuintile, AgeGroup, DaysToLinkage, ReferralStatus,
              CASE WHEN ReferralDate <= DATE '2026-09-01' THEN 1 ELSE 0 END AS HasNinetyDaysFollowUp FROM rpt.vw_ReferralLinkage"""), "tableau/referral_linkage.csv", ["ReferralDate", "FacilityCode", "ConditionName", "DaysToLinkage", "AgeGroup", "RegionName", "DeprivationQuintile"])
    rates = []
    for y in range(2022, 2027):
        end = f"{y}-12-31" if y < 2026 else "2026-11-30"
        d = w.report("usp_Report_AgeStandardizedRates", f"{y}-01-01", end)
        d.insert(0, "ReportYear", y); d.insert(1, "PeriodEnd", end); rates.append(d)
    save(pd.concat(rates), "tableau/area_rates.csv", ["ReportYear", "ConditionName", "AreaCode"])
    save(w.report("usp_Report_SurveillanceAlerts", "2022-01-01", "2026-11-30", cell=5), "tableau/surveillance_alerts.csv", ["WeekStart", "RegionName", "ConditionName"])

    # Inputs for the statistical scripts. PersonId is a new random-order number, not the patient code.
    a = q("""SELECT dense_rank() OVER (ORDER BY md5(p.PatientCode)) AS PersonId, c.ConditionCode, l.CollectionDate, e.AgeYears, p.Sex, p.RaceEthnicity,
             g.AreaCode, g.DeprivationQuintile, CASE WHEN l.TestResult = 'Positive' THEN 1 ELSE 0 END AS Positive
             FROM dw.FactLaboratory l JOIN dw.FactEncounter e USING (EncounterKey) JOIN dw.DimPatient p ON p.PatientKey = e.PatientKey
             JOIN dw.DimGeography g ON g.AreaKey = e.AreaKey JOIN dw.DimCondition c ON c.ConditionKey = l.ConditionKey
             WHERE l.TestResult IN ('Positive','Negative') AND e.AgeYears IS NOT NULL AND g.AreaKey <> -1""")
    save(a, "statistics/test_level.csv", ["CollectionDate", "ConditionCode", "PersonId", "Positive"])
    r = q("""SELECT r.ReferralDate, c.ConditionCode, f.FacilityCode,
             CASE WHEN r.DaysToLinkage <= 180 THEN 1 ELSE 0 END AS Linked,
             LEAST(COALESCE(r.DaysToLinkage, 180), 180, DATE_DIFF('day', r.ReferralDate, DATE '2026-11-30')) AS FollowUpDays
             FROM dw.FactReferral r JOIN dw.FactEncounter e USING (EncounterKey) JOIN dw.DimFacility f ON f.FacilityKey = e.FacilityKey
             JOIN dw.DimCondition c ON c.ConditionKey = r.ConditionKey WHERE r.ReferralStatus <> 'Needs review'""")
    save(r[r.FollowUpDays > 0], "statistics/referral_survival.csv", ["ReferralDate", "FacilityCode", "ConditionCode", "FollowUpDays", "Linked"])
    save(q("SELECT EncounterDate, COUNT(*)::int Encounters FROM dw.FactEncounter GROUP BY 1"), "statistics/daily_encounters.csv", ["EncounterDate"])


if __name__ == "__main__":
    main()
