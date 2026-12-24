"""Tests for the Sexual Health and Wellness module. Expected values are rebuilt in pandas from the raw files."""
import filecmp
import re
import subprocess
import sys
from pathlib import Path

import numpy as np
import pandas as pd
import pytest

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "python"))
from tsql_harness import batches, build  # noqa: E402

RAW = ROOT / "data/raw/clinic_101"
S, E = "2025-12-01", "2026-11-30"


@pytest.fixture(scope="module")
def w():
    return build(clinic=True)


@pytest.fixture(scope="module")
def defects():
    return pd.read_csv(ROOT / "data/answer_key/clinic_defects.csv", keep_default_na=False)


def good(name, defects):
    d = pd.read_csv(RAW / f"{name.lower()}.csv", dtype=str)
    k = defects[(defects.EntityName == name) & ~defects.RuleCode.isin(["CLN-05", "CLN-07", "CLN-09", "CLN-10"])]
    return d[~d.RecordSeq.astype(int).isin(k.RecordSeq)]


def test_generator_is_reproducible(tmp_path):
    subprocess.run([sys.executable, str(ROOT / "python/generate_clinic_data.py"), "--out", str(tmp_path)], check=True, capture_output=True)
    files = [p.relative_to(tmp_path) for p in tmp_path.rglob("*") if p.is_file()]
    assert len(files) == 20 and all(filecmp.cmp(tmp_path / f, ROOT / "data" / f, shallow=False) for f in files)


def test_every_defect_found_and_nothing_else(w, defects):
    got = w.con.execute("SELECT EntityName, RuleCode, RecordSeq FROM audit.DataQualityException WHERE BatchId = 101").fetchall()
    assert sorted(got) == sorted(("Clinic" + a, b, int(c)) for a, b, c in zip(defects.EntityName, defects.RuleCode, defects.RecordSeq))


def test_rows_reconcile(w, defects):
    for name in re.findall(r"\(\d+, N'(\w+)'\)", w.procs["etl.usp_LoadClinicStaging"]):
        assert w.con.execute(f"SELECT COUNT(*) FROM clinic.{name}").fetchone()[0] == len(good(name, defects)), name


def test_foreign_keys(w):
    n = 0
    for t in re.finditer(r"CREATE TABLE\s+(clinic\.\w+)\s*\((.*?)\n\)", "\n".join(batches(ROOT / "sql/11_clinic_tables.sql")), flags=re.S):
        for col, ref in re.findall(r"(\w+) \w+ NOT NULL CONSTRAINT FK_\w+ REFERENCES (\S+)", t.group(2)):
            assert w.con.execute(f"SELECT COUNT(*) FROM {t.group(1)} t WHERE NOT EXISTS (SELECT 1 FROM {ref} r WHERE r.{col} = t.{col})").fetchone()[0] == 0; n += 1
    assert n >= 28


def test_second_load_changes_nothing(w):
    snap = lambda: [w.con.execute(f"SELECT COUNT(*), SUM(hash(t)) FROM clinic.{n} t").fetchone() for n in ("Patient", "Appointment", "InfectionTest", "Pregnancy", "SurveyAnswer", "Dental")]
    a = snap(); w.load_clinic(RAW); assert snap() == a


def test_time_to_appointment(w, defects):
    d = good("Appointment", defects); d = d[(d.RequestedDate >= S) & (d.RequestedDate <= E)]
    days = (pd.to_datetime(d.ScheduledAt).dt.normalize() - pd.to_datetime(d.RequestedDate)).dt.days
    names = w.con.execute("SELECT ServiceCode, ServiceName, TargetDaysToVisit FROM clinic.Service").df().set_index("ServiceCode")
    got = w.report("usp_Report_ClinicAccess", S, E).set_index("ServiceName")
    for code, g in days.groupby(d.ServiceCode):
        r = got.loc[names.ServiceName[code]]
        assert r.Requests == len(g) and np.allclose([r.MedianDaysToVisit, r.P90DaysToVisit], np.percentile(g, [50, 90]))
        if pd.notna(r.WithinTargetPct): assert abs(r.WithinTargetPct - 100 * (g <= names.TargetDaysToVisit[code]).mean()) < .06


def test_visit_time_lapse(w, defects):
    d = good("Appointment", defects); warn = defects[defects.RuleCode == "CLN-05"].RecordSeq
    d = d[(d.AppointmentStatus == "Completed") & d.ScheduledAt.str[:10].between(S, E) & ~d.RecordSeq.astype(int).isin(warn)]
    m = lambda a, b: (pd.to_datetime(d[b]) - pd.to_datetime(d[a])).dt.total_seconds() / 60
    got = w.report("usp_Report_ClinicVisitTimeLapse", S, E); name = dict(w.con.execute("SELECT FacilityCode, FacilityName FROM dw.DimFacility").fetchall())
    want = pd.DataFrame({"s": d.FacilityCode.map(name), "wait": m("RegisteredAt", "RoomedAt"), "all": m("ArrivedAt", "CheckedOutAt")}).groupby("s").median()
    got = got.set_index("FacilityName"); assert np.allclose(got.MedianWaitingRoomMinutes, want.wait.reindex(got.index)) and np.allclose(got.MedianWholeVisitMinutes, want["all"].reindex(got.index))


def test_treatment_time(w, defects):
    d = good("InfectionTest", defects); bad = defects[defects.RuleCode == "CLN-07"].RecordSeq; d = d[~d.RecordSeq.astype(int).isin(bad)]
    d = d[(d.TestResult == "Positive") & d.InfectionCode.isin(["CT", "NG", "SYPH", "TRICH"]) & d.ResultDate.between(S, "2026-11-16")]
    got = w.report("usp_Report_ClinicTreatmentTimeLapse", S, E).set_index("InfectionCode")
    for c, g in d.groupby("InfectionCode"):
        dt = {k: pd.to_datetime(g[k]) for k in ("CollectedDate", "ResultDate", "TreatedDate")}
        assert got.Positives[c] == len(g) and got.MedianDaysTestToTreatment[c] == (dt["TreatedDate"] - dt["CollectedDate"]).dt.days.median()
        assert abs(got.TreatedWithin7DaysPct[c] - 100 * ((dt["TreatedDate"] - dt["ResultDate"]).dt.days <= 7).mean()) < .06


def test_survey_scores(w, defects):
    a = good("SurveyAnswer", defects); a = a[a.AnsweredDate.between(S, E)]; g = a.Score.astype(int).groupby(a.QuestionCode)
    got = w.report("usp_Report_ClinicSurveyThemes", S, E).set_index("QuestionCode")
    assert len(got) == 16 and np.allclose(got.MeanScore, g.mean().round(2), atol=.006) and np.allclose(got.AgreePct, g.apply(lambda s: 100 * (s >= 4).mean()), atol=.06)


def test_planted_patterns(w):
    r = lambda p, **k: w.report("usp_Report_" + p, S, E, **k)
    assert r("ClinicAccess").set_index("ServiceName").MedianDaysToVisit.idxmax() == "Dental care"
    n = r("ClinicNoShowByLead").NoShowPct; assert n.is_monotonic_increasing and n.iloc[-1] > 2 * n.iloc[0]
    v = r("ClinicVisitTimeLapse").set_index("FacilityName"); assert v.MedianWaitingRoomMinutes.idxmax().startswith("Sable Ridge")
    third = [r("ClinicMaternalChild", facility=f).set_index("MeasureOrder").MetPct[4] for f in ("F08", "F04")]; assert third[1] - third[0] > 12
    i = r("ClinicInterfaces").set_index("InterfaceName"); assert i.SilentDays["Laboratory results"] == 5 and i.SilentDays.sum() == 5
    s = w.report("usp_Report_ClinicSupply", "2024-01-01", E); s = s[s.FacilityName.str.startswith("Sable") & s.ItemName.str.startswith("Benz")]; assert s.DaysOutOfStock.iloc[0] >= 11
    q = r("ClinicSurveyResponse"); q = q[q.SurveyLanguage == "English"].set_index("DeliveryMode").ResponsePct; assert q["Text message"] > 1.5 * q["Email"]
    a = [w.report("usp_Report_ClinicAccess", x, y, facility="F04").set_index("ServiceName").SameDayPct["STI screening and treatment"] for x, y in (("2024-07-01", "2025-06-30"), ("2025-07-01", "2026-06-30"))]; assert a[1] - a[0] > 15


COUNTS = ["Tests", "Positives", "TestedAtBoth", "WithInfection", "MissedByUrineOnly", "PeopleWithInfection", "Assessed", "Offered", "Started", "Eligible", "Reached", "Met", "IndexCases", "PartnersNamed", "PeopleStarted", "Requests", "BookedVisits", "Visits", "Answers", "Invited"]


def test_no_small_person_counts(w):
    seen = 0
    for p in [k[4:] for k in w.procs if "usp_Report_Clinic" in k]:
        for f in (None, "F06", "F10"):
            for start in (S, "2024-01-01"):
                d = w.report(p, start, E, facility=f)
                for c in set(COUNTS) & set(d.columns): assert not d[c].dropna().astype(float).between(1, 10).any(), (p, c); seen += 1
                if {"Eligible", "MetPct"} <= set(d.columns):
                    x = d.dropna(subset=["MetPct", "Eligible"]); left = x.Eligible.astype(float) * (1 - x.MetPct / 100); assert not left.between(.5, 10.4).any(), p
    assert seen > 60
    h = w.report("usp_Report_ClinicScorecard", S, E).set_index("MeasureCode"); assert pd.isna(h.CurrentPct["HIV_LINKED_30D"]) and h.TargetStatus["HIV_LINKED_30D"] == "Too few to show"


def test_catalog_covers_all_six_areas(w):
    c = w.con.execute("SELECT ProcedureName, Purpose FROM rpt.ReportCatalog WHERE ReportCode LIKE 'CLINIC%'").fetchall()
    assert len(c) == 26 and {p[5] for _, p in c} == set("123456") and all("rpt." + n in w.procs for n, _ in c)
    for f in (ROOT / "data/dashboard_ready/clinic").glob("clinic_*.csv"): assert len(pd.read_csv(f)) > 0


def test_validation_script_numbers(w):
    t = (ROOT / "sql/14_clinic_validation_tests.sql").read_text(); rows = re.findall(r"'(\d+)', \(SELECT COUNT\(\*\) FROM (\S+?)( WHERE BatchId = 101)?\)", t)
    assert len(rows) == 19 and all(int(n) == w.con.execute(f"SELECT COUNT(*) FROM {tb}{wh}").fetchone()[0] for n, tb, wh in rows)
    z = re.search(r"must be zero.*?FROM \(VALUES\n(.*?)\n\) AS v", t, flags=re.S).group(1)
    for name, sql in re.findall(r"\('([^']+)', \((SELECT .*)\)\),?$", z, flags=re.M): assert w.run(sql).fetchone()[0] == 0, name
