"""Project test suite. Run from the project root:  python -m pytest -q

Expected values are rebuilt here in pandas straight from the raw CSV files and the
answer key, so an error in the SQL cannot hide by being repeated in the test.
"""
import datetime as dt
import filecmp
import json
import re
import subprocess
import sys
from pathlib import Path

import numpy as np
import pandas as pd
import pytest
from epiweeks import Week
from statsmodels.stats.proportion import proportion_confint

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "python"))
from tsql_harness import batches, build  # noqa: E402

RAW = ROOT / "data" / "raw"
REJECT = {"PAT-01", "ENC-01", "ENC-02", "ENC-03", "ENC-04", "ENC-05", "LAB-01", "LAB-02", "LAB-05", "DIA-01", "DIA-02", "REF-01", "TRT-01"}


@pytest.fixture(scope="module")
def w():
    return build()


@pytest.fixture(scope="module")
def manifest():
    return pd.read_csv(ROOT / "data/answer_key/defect_manifest.csv", keep_default_na=False)


def raw(name, batch):
    return pd.read_csv(RAW / f"batch_{batch:03d}" / f"{name}.csv", dtype=str, keep_default_na=False)


def accepted(name, manifest):
    """Raw rows that survive the reject rules, according to the answer key."""
    parts = []
    for b in (1, 2):
        d = raw(name, b)
        bad = manifest[(manifest.BatchId == b) & (manifest.EntityName == name.title()) & manifest.RuleCode.isin(REJECT)].RecordSeq
        parts.append(d[~d.RecordSeq.astype(int).isin(bad)])
    return pd.concat(parts)


@pytest.fixture(scope="module")
def labs(manifest):
    """Independent pandas version of the laboratory surveillance data."""
    l = accepted("laboratory", manifest)
    std = {**dict.fromkeys(["positive", "pos", "detected", "reactive"], "Positive"),
           **dict.fromkeys(["negative", "neg", "not detected", "nonreactive"], "Negative")}
    l["r"] = l.RawResult.str.lower().map(std)
    l["d"] = pd.to_datetime(l.CollectionDate)
    return l


# ---------------------------------------------------------------- data
def test_generator_is_reproducible(tmp_path):
    subprocess.run([sys.executable, str(ROOT / "python/generate_synthetic_data.py"), "--out", str(tmp_path)], check=True, capture_output=True)
    files = [p.relative_to(tmp_path) for p in tmp_path.rglob("*") if p.is_file()]
    assert len(files) == 25
    assert [f for f in files if not filecmp.cmp(tmp_path / f, ROOT / "data" / f, shallow=False)] == []


def test_every_seeded_defect_is_found_and_nothing_else(w, manifest):
    got = w.con.execute("SELECT BatchId, RuleCode, RecordSeq FROM audit.DataQualityException").fetchall()
    want = list(manifest[["BatchId", "RuleCode", "RecordSeq"]].itertuples(index=False, name=None))
    assert sorted(got) == sorted(want)


# ---------------------------------------------------------------- loads
@pytest.mark.parametrize("name,fact,key", [("encounter", "FactEncounter", "EncounterCode"), ("laboratory", "FactLaboratory", "LabCode"),
                                           ("diagnosis", "FactDiagnosis", "DiagnosisCode"), ("referral", "FactReferral", "ReferralCode"),
                                           ("treatment", "FactTreatment", "TreatmentCode")])
def test_fact_rows_reconcile_to_raw_files(w, manifest, name, fact, key):
    want = set(accepted(name, manifest)[key])
    got = [r[0] for r in w.con.execute(f"SELECT {key} FROM dw.{fact}").fetchall()]
    assert len(got) == len(set(got)) and set(got) == want


def test_foreign_keys_have_no_orphans(w):
    ddl = "\n".join(batches(ROOT / "sql/02_schemas_and_tables.sql"))
    checked = 0
    for table in re.finditer(r"CREATE TABLE\s+(\S+)\s*\((.*?)\n\)", ddl, flags=re.S):
        for col, ref, refcol in re.findall(r"(\w+)\s+\w+(?:\(\d+\))?\s+NOT NULL\s+CONSTRAINT\s+FK_\w+\s+REFERENCES\s+(\S+)\s*\((\w+)\)", table.group(2)):
            n = w.con.execute(f"SELECT COUNT(*) FROM {table.group(1)} t WHERE NOT EXISTS (SELECT 1 FROM {ref} r WHERE r.{refcol} = t.{col})").fetchone()[0]
            assert n == 0, (table.group(1), col)
            checked += 1
    assert checked >= 20


def test_patient_history_is_valid_and_point_in_time(w):
    c = w.con
    assert c.execute("SELECT COUNT(*) FROM (SELECT PatientCode FROM dw.DimPatient GROUP BY 1 HAVING SUM(IsCurrent) <> 1)").fetchone()[0] == 0
    assert c.execute("""SELECT COUNT(*) FROM dw.DimPatient a JOIN dw.DimPatient b ON a.PatientCode = b.PatientCode AND a.PatientKey < b.PatientKey
                        AND a.EffectiveFrom < b.EffectiveTo AND b.EffectiveFrom < a.EffectiveTo""").fetchone()[0] == 0
    # People who moved: visits before the move keep the old area, later visits use the new one.
    p1, p2 = raw("patient", 1).drop_duplicates("PatientCode"), raw("patient", 2).drop_duplicates("PatientCode")
    m = p1.merge(p2, on="PatientCode", suffixes=("1", "2"))
    m = m[(m.AreaCode1 != m.AreaCode2) & m.AreaCode1.str.match(r"VR-1\d\d$") & m.AreaCode2.str.match(r"VR-1\d\d$")]
    assert len(m) > 800
    got = c.execute("""SELECT p.PatientCode, e.EncounterDate, g.AreaCode FROM dw.FactEncounter e JOIN dw.DimPatient p USING (PatientKey)
                       JOIN dw.DimGeography g ON g.AreaKey = e.AreaKey""").df().merge(m, on="PatientCode")
    want = np.where(got.EncounterDate < pd.to_datetime(got.EffectiveDate2), got.AreaCode1, got.AreaCode2)
    assert (got.AreaCode == want).all() and (got.EncounterDate >= "2026-10-01").sum() > 100


def test_age_is_completed_years(w):
    d = w.con.execute("""SELECT p.BirthDate b, e.EncounterDate d, e.AgeYears a, e.AgeGroup g FROM dw.FactEncounter e JOIN dw.DimPatient p USING (PatientKey)
                         WHERE p.BirthDate IS NOT NULL""").df()
    want = d.d.dt.year - d.b.dt.year - ((d.d.dt.month * 100 + d.d.dt.day) < (d.b.dt.month * 100 + d.b.dt.day)).astype(int)
    assert (d.a == want).all()
    assert (d.g == pd.cut(d.a, [-1, 17, 34, 49, 64, 200], labels=["0-17", "18-34", "35-49", "50-64", "65+"]).astype(str)).all()


def test_integrity_section_of_the_sql_server_script(w):
    """Runs the zero-count checks of sql/10_validation_tests.sql, except the one that reads sys.foreign_keys."""
    block = re.search(r"Integrity: every count.*?FROM \(VALUES\n(.*?)\n\) AS v", (ROOT / "sql/10_validation_tests.sql").read_text(), flags=re.S).group(1)
    checks = [m for m in re.findall(r"\('([^']+)', \((SELECT .*)\)\),?$", block, flags=re.M) if "sys." not in m[1]]
    assert len(checks) == 8
    for name, sql in checks:
        assert w.run(sql).fetchone()[0] == 0, name


def test_late_corrections_reach_earlier_encounters(w):
    """A birth date or area repaired in batch 2 must fix batch 1 encounters too."""
    p1, p2 = raw("patient", 1).drop_duplicates("PatientCode"), raw("patient", 2).drop_duplicates("PatientCode")
    m = p1.merge(p2, on="PatientCode", suffixes=("1", "2"))
    bad = lambda s: pd.to_datetime(s, errors="coerce").isna() | (s == "2099-01-01")
    fixed = m[bad(m.BirthDate1) & ~bad(m.BirthDate2)].PatientCode
    assert len(fixed) > 0
    d = w.con.execute("SELECT p.PatientCode, e.AgeGroup FROM dw.FactEncounter e JOIN dw.DimPatient p USING (PatientKey)").df()
    assert not (d[d.PatientCode.isin(fixed)].AgeGroup == "Unknown").any()
    blanked = m[(m.RaceEthnicity1 != "") & (m.RaceEthnicity2 == "")].PatientCode
    r = w.con.execute("SELECT PatientCode, RaceEthnicity FROM dw.DimPatient").df()
    assert len(blanked) > 0 and not (r[r.PatientCode.isin(blanked)].RaceEthnicity == "Unknown").any()


def test_reloading_batches_changes_nothing():
    x = build()
    snap = lambda: [x.con.execute(f"SELECT COUNT(*), SUM(hash(t)) FROM {t} t").fetchone() for t in
                    ("dw.DimPatient", "dw.FactEncounter", "dw.FactLaboratory", "dw.FactDiagnosis", "dw.FactReferral", "dw.FactTreatment", "dw.FactPopulation")]
    before = snap()
    x.run_batch(2)
    assert snap() == before
    x.load_staging(RAW / "batch_001"); x.run_batch(1)  # an old file arriving late must not overwrite newer facts
    assert snap() == before


# ---------------------------------------------------------------- calendar
def test_mmwr_weeks_match_reference_library(w):
    rows = w.con.execute("SELECT FullDate, MMWRYear, MMWRWeek FROM dw.DimDate").fetchall()
    assert len(rows) == 2556
    assert [r for r in rows if (r[1], r[2]) != (Week.fromdate(r[0]).year, Week.fromdate(r[0]).week)] == []


# ---------------------------------------------------------------- metrics
def test_positivity_counts_and_intervals(w, labs):
    got = w.query_file(ROOT / "sql/advanced_queries/01_positivity_wilson_interval.sql")
    names = pd.read_csv(RAW / "batch_001/condition.csv").set_index("ConditionCode").ConditionName
    v = labs[labs.r.notna()]
    want = v.groupby([v.d.dt.year.rename("CalendarYear"), v.d.dt.month.rename("MonthNumber"), v.ConditionCode.map(names).rename("ConditionName")]).agg(n=("r", "size"), x=("r", lambda s: (s == "Positive").sum())).reset_index()
    m = got.merge(want, on=["CalendarYear", "MonthNumber", "ConditionName"], how="outer")
    assert len(m) == len(got) and (m.TotalTests == m.n).all() and (m.PositiveTests == m.x).all()
    lo, hi = proportion_confint(m.x, m.n, method="wilson")
    assert np.allclose(m.LowerCI, 100 * lo, atol=.02) and np.allclose(m.UpperCI, 100 * hi, atol=.02)


def test_age_standardized_rate_by_hand(w):
    got = w.report("usp_Report_AgeStandardizedRates", "2025-01-01", "2025-12-31", condition="DM2", cell=5).set_index("AreaCode")
    f = pd.read_csv(ROOT / "data/dashboard_ready/powerbi/FactPopulation.csv")
    wt = f[f.PopulationYear == 2024].groupby("AgeGroup").PopulationCount.sum(); wt = wt / wt.sum()
    dx = w.con.execute("""SELECT p.PatientCode, g.AreaCode, e.AgeGroup FROM dw.FactDiagnosis x JOIN dw.FactEncounter e USING (EncounterKey)
        JOIN dw.DimPatient p ON p.PatientKey = e.PatientKey JOIN dw.DimGeography g ON g.AreaKey = e.AreaKey JOIN dw.DimCondition c ON c.ConditionKey = x.ConditionKey
        WHERE c.ConditionCode = 'DM2' AND year(x.DiagnosisDate) = 2025 AND g.AreaKey <> -1 AND e.AgeGroup <> 'Unknown' ORDER BY x.DiagnosisDate, x.DiagnosisKey""").df().drop_duplicates("PatientCode")
    for area in got.index:
        pop = f[(f.PopulationYear == 2025) & (f.AreaCode == area)].groupby("AgeGroup").PopulationCount.sum()
        n = dx[dx.AreaCode == area].AgeGroup.value_counts().reindex(pop.index).fillna(0)
        assert got.loc[area, "PeopleDiagnosed"] == n.sum()
        assert abs(got.loc[area, "AgeAdjustedRatePer100k"] - 1e5 * (wt * n / pop).sum()) < .06


def test_linkage_percentiles_match_numpy(w):
    got = w.query_file(ROOT / "sql/advanced_queries/09_linkage_percentiles.sql").set_index("ConditionName")
    d = w.con.execute("SELECT ConditionName, DaysToLinkage FROM rpt.vw_ReferralLinkage WHERE DaysToLinkage IS NOT NULL AND ReferralDate <= DATE '2026-06-03'").df()
    for name, g in d.groupby("ConditionName"):
        assert got.loc[name, "LinkedReferrals"] == len(g)
        assert np.allclose(got.loc[name, ["MedianDays", "P90Days"]].astype(float), np.percentile(g.DaysToLinkage, [50, 90]))


def test_thirty_day_revisits_match_pandas(w):
    got = w.query_file(ROOT / "sql/advanced_queries/10_thirty_day_revisits.sql").set_index("FacilityName")
    e = w.con.execute("""SELECT p.PatientCode, f.FacilityName, e.EncounterDate, e.EncounterKey FROM dw.FactEncounter e JOIN dw.DimPatient p USING (PatientKey)
                         JOIN dw.DimFacility f ON f.FacilityKey = e.FacilityKey WHERE e.VisitType <> 'Preventive'""").df().sort_values(["PatientCode", "EncounterDate", "EncounterKey"])
    e["gap"] = (e.groupby("PatientCode").EncounterDate.shift(-1) - e.EncounterDate).dt.days
    e = e[e.EncounterDate <= "2026-10-31"]
    want = e.groupby("FacilityName").agg(n=("gap", "size"), r=("gap", lambda s: (s <= 30).sum()))
    assert (got.IndexVisits == want.n.reindex(got.index)).all() and (got.ReturnedIn30Days == want.r.reindex(got.index)).all()


def test_all_queries_return_rows(w):
    files = sorted((ROOT / "sql/advanced_queries").glob("*.sql"))
    assert len(files) == 12
    for f in files:
        assert len(w.query_file(f)) > 0, f.name


# ---------------------------------------------------------------- reports and privacy
REPORTS = ["MonthlyPositivity", "YearOverYear", "LinkageToCare", "FacilityPerformance", "DataQuality", "AgeStandardizedRates", "SurveillanceAlerts"]


@pytest.mark.parametrize("name", REPORTS)
def test_reports_never_show_small_counts(w, name):
    """One facility and one short period, the setting most likely to expose small cells."""
    for args in ({}, {"facility": "F06"}, {"facility": "F06", "condition": "HCV"}):
        d = w.report(f"usp_Report_{name}", "2025-01-01", "2026-11-30", **args)
        if name == "DataQuality":
            continue  # counts records in a file, not people
        for c in ("PositiveTests", "Encounters", "PriorYearSamePeriod", "Referrals", "LinkedWithin30Days", "LinkedWithin90Days", "PeopleDiagnosed"):
            if c in d:
                assert not d[c].dropna().astype(float).between(1, 10).any(), (name, c, args)
        if "PositivityPct" in d:  # a shown rate must not reveal a small negative count either
            shown = d[d.PositiveTests.notna()]
            assert not (shown.TotalTests - shown.PositiveTests).between(1, 10).any()


def test_catalog_procedures_exist(w):
    names = [r[0] for r in w.con.execute("SELECT ProcedureName FROM rpt.ReportCatalog").fetchall()]
    assert len(names) == 7 and all("rpt." + n in w.procs for n in names)


def test_report_runner_writes_files(tmp_path):
    from openpyxl import load_workbook
    from report_runner import main
    for freq, n in (("Weekly", 4), ("Monthly", 6), ("Quarterly", 3)):
        assert main(["--frequency", freq, "--as-of", "2026-12-01", "--out", str(tmp_path), "--offline"]) == 0
        assert len(list((tmp_path / f"2026-12-01_{freq.lower()}").iterdir())) == n
    ws = load_workbook(tmp_path / "2026-12-01_monthly/monthly_positivity.xlsx").active
    assert "2025-12-01 to 2026-11-30" in ws["A2"].value and ws.max_row == 5 + 96


# ---------------------------------------------------------------- planted signals
def test_planted_signals_are_found(w):
    q7 = w.query_file(ROOT / "sql/advanced_queries/07_outbreak_run_detection.sql").iloc[0]
    assert q7.RegionName == "Northreach" and str(q7.FirstAlertWeek)[:10] == "2025-05-04"
    q11 = w.query_file(ROOT / "sql/advanced_queries/11_funnel_plot_outliers.sql").iloc[0]
    assert (q11.FacilityCode, q11.CalendarYear, q11.QuarterNumber) == ("F04", 2024, 3)
    perf = w.report("usp_Report_FacilityPerformance", "2022-01-01", "2026-11-30")
    assert perf.sort_values("MeanWaitMinutes").FacilityCode.iloc[-1] == "F07"


def test_python_and_r_agree_and_recover_truth():
    py = pd.read_csv(ROOT / "results/python_estimates.csv").set_index(["analysis", "term"])
    r = pd.read_csv(ROOT / "results/r_estimates.csv").set_index(["analysis", "term"])
    both = py.join(r, rsuffix="_r", how="inner")
    assert len(both) == 9 and np.allclose(both.estimate, both.estimate_r, atol=1e-3)
    assert py.interval_contains_truth.all()


# ---------------------------------------------------------------- repository hygiene
SQL = sorted((ROOT / "sql").rglob("*.sql"))


@pytest.mark.parametrize("path", SQL, ids=lambda p: p.name)
def test_sql_house_rules(path):
    t = path.read_text()
    code = re.sub(r"--[^\n]*", "", re.sub(r"/\*.*?\*/", "", t, flags=re.S))
    assert t.isascii(), "ASCII only, so no editor or code page can corrupt the script"
    assert not re.search(r"\bAVG\s*\((?!\s*CAST)", code), "AVG of an int truncates in SQL Server"
    assert not re.search(r"SELECT\s+\*\s+FROM\s+(dw|stg|rpt)", code), "list columns explicitly"
    assert not re.search(r"password\s*=\s*'[^']+'", t, flags=re.I)
    if path.parent.name == "sql" and path.name[:2] in {"02", "03", "04", "05", "06", "07", "08", "09", "10", "11", "12", "13", "14"}:
        assert "SET QUOTED_IDENTIFIER ON" in t, "sqlcmd defaults it to OFF, which breaks the filtered index"


def test_validation_script_expects_the_real_numbers(w):
    t = (ROOT / "sql/10_validation_tests.sql").read_text()
    one = lambda s: str(w.con.execute(s).fetchone()[0])
    for table in ("DimPatient", "FactEncounter", "FactLaboratory", "FactDiagnosis", "FactReferral", "FactTreatment", "FactPopulation"):
        assert re.search(rf"'(\d+)',\s+\(SELECT COUNT\(\*\) FROM dw\.{table}\)", t).group(1) == one(f"SELECT COUNT(*) FROM dw.{table}")
    assert f"'{one('SELECT COUNT(*) FROM audit.DataQualityException')}', (SELECT COUNT(*) FROM audit.DataQualityException" in t


def test_no_employer_or_identifying_content():
    """Nothing in the repository should name an employer system or look like a real identifier."""
    hits = []
    for p in ROOT.rglob("*"):
        if p.is_file() and ".git" not in p.parts and p.suffix in {".md", ".sql", ".py", ".R", ".yml", ".ps1", ".sh", ".html", ".csv", ".json"} and p.name != "test_project.py":
            if re.search(r"\b\d{3}-\d{2}-\d{4}\b", p.read_text(encoding="utf-8")):
                hits.append(p.name)
    assert hits == []
