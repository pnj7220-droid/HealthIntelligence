"""Health Intelligence 360: reproducible synthetic health data generator.

Creates two extract batches for a fictional jurisdiction (the Commonwealth of
Veridia). No real person, facility, place or employer record is used as input.

  batch_001  initial load        encounters 2022-01-01 to 2026-09-30
  batch_002  incremental load    encounters 2026-10-01 to 2026-11-30, plus
                                 patient changes and late referral updates

Two answer keys are written beside the extracts so every downstream result can
be checked against something known:

  data/answer_key/ground_truth.json    effect sizes built into the data
  data/answer_key/defect_manifest.csv  every defect deliberately seeded

Usage:  python python/generate_synthetic_data.py [--seed 36024] [--out data]
"""
from __future__ import annotations

import argparse
import json
from pathlib import Path

import numpy as np
import pandas as pd

START = pd.Timestamp("2022-01-01")
BATCH2_START = pd.Timestamp("2026-10-01")
END = pd.Timestamp("2026-11-30")
N_PATIENTS = 28_000
N_ENCOUNTERS = 100_000
AGE_GROUPS = ["0-17", "18-34", "35-49", "50-64", "65+"]

REGIONS = ["Northreach", "Lakemoor", "Eastvale", "Southmarch"]
AREA_NAMES = [
    "Alder Point", "Birch Hollow", "Cedar Run", "Dunmere", "Elkridge Flats", "Fernway",
    "Gray Harbor", "Hazel Bend", "Ironwood", "Juniper Falls", "Kestrel Bay", "Larkspur",
    "Maple Crossing", "Nettle Creek", "Oakhaven", "Pinecrest", "Quarry Hill", "Rosewater",
    "Sable Ridge", "Thornbury", "Umber Valley", "Violet Springs", "Willow Glen", "Yarrow Heights",
]
# code, name, group, ICD-10-CM, reportable, target turnaround days,
# base logit, deprivation log-odds per quintile, age log-odds per decade, seasonal amplitude
CONDITIONS = [
    ("FLU", "Influenza", "Respiratory", "J11.1", 1, 2, -2.10, 0.05, 0.00, 1.10),
    ("COV", "COVID-19", "Respiratory", "U07.1", 1, 2, -1.90, 0.05, 0.05, 0.60),
    ("RSV", "Respiratory syncytial virus", "Respiratory", "B97.4", 0, 2, -2.40, 0.05, 0.00, 1.20),
    ("HCV", "Hepatitis C, chronic", "Infectious", "B18.2", 1, 5, -3.30, 0.30, 0.05, 0.00),
    ("LTB", "Latent tuberculosis infection", "Infectious", "Z22.7", 0, 4, -3.00, 0.22, 0.08, 0.00),
    ("PBB", "Elevated blood lead level", "Environmental", "R78.71", 1, 5, -3.20, 0.35, 0.00, 0.00),
    ("DM2", "Type 2 diabetes mellitus", "Chronic", "E11.9", 0, 3, -2.00, 0.18, 0.30, 0.00),
    ("CKD", "Chronic kidney disease", "Chronic", "N18.9", 0, 3, -2.70, 0.15, 0.40, 0.00),
]
REFERRABLE = ["HCV", "LTB", "PBB", "DM2", "CKD"]
NAVIGATION_SITES = ["F02", "F05", "F08"]
NAVIGATION_START = pd.Timestamp("2025-01-01")
NAVIGATION_HR = 1.60
OUTBREAK = {"region": "Northreach", "condition": "FLU",
            "start": pd.Timestamp("2025-05-04"), "end": pd.Timestamp("2025-05-31"),
            "logit": 2.60, "testing_multiplier": 5.0}
SLOW_LAB = {"facility": "F04", "start": pd.Timestamp("2024-07-01"),
            "end": pd.Timestamp("2024-09-30"), "extra_days": 4}
CHRONIC_DX_LOG_RATE = 0.16  # diagnoses made at chronic care visits, per deprivation quintile
LONG_WAIT = {"facility": "F07", "extra_minutes": 14}


def expit(x):
    return 1.0 / (1.0 + np.exp(-x))


def build_reference(rng):
    """24 hexagon areas centred on 0N 0E so they cannot be mistaken for a real place."""
    rows = []
    for i, name in enumerate(AREA_NAMES):
        col, row = i % 6, i // 6
        lon = (col + (0.5 if row % 2 else 0.0)) * 0.30 - 0.90
        lat = 0.45 - row * 0.26
        region = REGIONS[(0 if col < 3 else 1) + (0 if row < 2 else 2)]
        gradient = 0.55 * col + 0.75 * row + rng.normal(0, 0.55)
        rows.append([f"VR-{101 + i}", name, region, gradient, round(lon, 4), round(lat, 4)])
    geo = pd.DataFrame(rows, columns=["AreaCode", "AreaName", "RegionName", "g",
                                      "CentroidLongitude", "CentroidLatitude"])
    geo["DeprivationQuintile"] = pd.qcut(geo["g"].rank(method="first"), 5, labels=False) + 1
    geo["RuralUrban"] = np.where(geo.index % 6 < 2, "Rural", np.where(geo.index % 6 < 4, "Suburban", "Urban"))
    geo = geo[["AreaCode", "AreaName", "RegionName", "RuralUrban", "DeprivationQuintile",
               "CentroidLongitude", "CentroidLatitude"]]

    fac_area = [1, 4, 8, 10, 13, 15, 17, 18, 21, 23]
    fac_type = ["Community clinic", "Hospital outpatient", "Community clinic", "Public health clinic",
                "Community clinic", "Mobile unit", "Hospital outpatient", "Public health clinic",
                "Community clinic", "Telehealth hub"]
    fac = pd.DataFrame({
        "FacilityCode": [f"F{i + 1:02d}" for i in range(10)],
        "FacilityName": [f"{AREA_NAMES[a]} {t}" for a, t in zip(fac_area, fac_type)],
        "FacilityType": fac_type,
        "AreaCode": [f"VR-{101 + a}" for a in fac_area],
        "OpenDate": ["2009-05-04", "1998-03-02", "2012-09-10", "2001-01-15", "2015-06-01",
                     "2019-04-08", "1994-10-03", "2006-02-20", "2011-08-15", "2020-07-06"],
        "MonthlyCapacity": [240, 415, 215, 290, 200, 140, 365, 275, 205, 190],
    })
    prov = pd.DataFrame({
        "ProviderCode": [f"P{i + 1:03d}" for i in range(80)],
        "ProviderRole": rng.choice(["Physician", "Nurse practitioner", "Physician assistant",
                                    "Registered nurse"], 80, p=[.35, .30, .15, .20]),
        "FacilityCode": [f"F{(i % 10) + 1:02d}" for i in range(80)],
    })
    cond = pd.DataFrame([c[:6] for c in CONDITIONS],
                        columns=["ConditionCode", "ConditionName", "ConditionGroup", "ICD10Code",
                                 "IsReportable", "TargetTurnaroundDays"])
    age_mix = np.array([.225, .225, .195, .190, .165])
    pop = []
    base = rng.integers(16_000, 78_000, len(geo))
    growth = rng.normal(0.004, 0.006, len(geo))
    for a in range(len(geo)):
        mix = rng.dirichlet(age_mix * 400)
        for y in range(2022, 2027):
            for g in range(5):
                n = base[a] * (1 + growth[a]) ** (y - 2022) * mix[g]
                f = 0.5 + (0.0 if g < 4 else 0.055)
                pop.append([geo.AreaCode[a], y, AGE_GROUPS[g], "Female", int(round(n * f))])
                pop.append([geo.AreaCode[a], y, AGE_GROUPS[g], "Male", int(round(n * (1 - f)))])
    pop = pd.DataFrame(pop, columns=["AreaCode", "PopulationYear", "AgeGroup", "Sex", "PopulationCount"])
    return geo, fac, prov, cond, pop


def build_clean(rng, geo, fac, prov, pop):
    # Patients -------------------------------------------------------------
    p24 = pop[pop.PopulationYear == 2024]
    w = p24.PopulationCount.to_numpy() / p24.PopulationCount.sum()
    pick = p24.iloc[rng.choice(len(p24), N_PATIENTS, p=w)].reset_index(drop=True)
    lo = pick.AgeGroup.map({"0-17": 0, "18-34": 18, "35-49": 35, "50-64": 50, "65+": 65}).to_numpy()
    hi = pick.AgeGroup.map({"0-17": 17, "18-34": 34, "35-49": 49, "50-64": 64, "65+": 91}).to_numpy()
    age24 = lo + rng.random(N_PATIENTS) * (hi - lo + 0.99)
    birth = pd.Timestamp("2024-06-30") - pd.to_timedelta((age24 * 365.25).astype(int), unit="D")
    birth = pd.Series(np.minimum(birth.values, np.datetime64("2021-12-31")))
    pat = pd.DataFrame({
        "PatientCode": [f"SYN{i + 1:07d}" for i in range(N_PATIENTS)],
        "BirthDate": birth, "Sex": pick.Sex.to_numpy(),
        # Assigned independently of every outcome: no disparity by this field is built in.
        "RaceEthnicity": rng.choice(
            ["American Indian or Alaska Native", "Asian", "Black or African American",
             "Hispanic or Latino", "Middle Eastern or North African",
             "Native Hawaiian or Pacific Islander", "White", "Multiracial"],
            N_PATIENTS, p=[.02, .07, .17, .19, .02, .01, .47, .05]),
        "InsuranceType": rng.choice(["Commercial", "Medicaid", "Medicare", "Uninsured"],
                                    N_PATIENTS, p=[.46, .27, .17, .10]),
        "AreaCode": pick.AreaCode.to_numpy()})
    gx = geo.set_index("AreaCode")
    fx = gx.loc[fac.AreaCode, ["CentroidLongitude", "CentroidLatitude"]].to_numpy()
    axy = gx.loc[pat.AreaCode, ["CentroidLongitude", "CentroidLatitude"]].to_numpy()
    d = np.sqrt(((axy[:, None, :] - fx[None]) ** 2).sum(2))
    pull = fac.MonthlyCapacity.to_numpy() * np.exp(-d / 0.35)
    cum = np.cumsum(pull / pull.sum(1, keepdims=True), axis=1)
    home = (rng.random((N_PATIENTS, 1)) > cum).sum(1).clip(0, 9)

    # Encounters -----------------------------------------------------------
    days = pd.date_range(START, END)
    dow = np.array([1.15, 1.10, 1.05, 1.05, .95, .22, .08])[days.dayofweek]
    trend = 1 + 0.10 * (np.arange(len(days)) / 365.25)
    season = 1 + 0.12 * np.cos(2 * np.pi * (days.dayofyear - 20) / 365.25)
    wt = (dow * trend * season).to_numpy() if hasattr(dow * trend * season, "to_numpy") else dow * trend * season
    dt = np.sort(rng.choice(len(days), N_ENCOUNTERS, p=wt / wt.sum()))
    freq = rng.gamma(1.1, 1.0, N_PATIENTS)
    pi = rng.choice(N_PATIENTS, N_ENCOUNTERS, p=freq / freq.sum())
    fi = np.where(rng.random(N_ENCOUNTERS) < .86, home[pi], rng.integers(0, 10, N_ENCOUNTERS))
    wait = rng.gamma(5.0, 4.2, N_ENCOUNTERS) + (fi == 6) * LONG_WAIT["extra_minutes"]
    enc = pd.DataFrame({
        "EncounterCode": [f"E{i + 1:08d}" for i in range(N_ENCOUNTERS)],
        "PatientCode": pat.PatientCode.to_numpy()[pi],
        "FacilityCode": fac.FacilityCode.to_numpy()[fi],
        "ProviderCode": [f"P{f + 1 + 10 * k:03d}" for f, k in zip(fi, rng.integers(0, 8, N_ENCOUNTERS))],
        "EncounterDate": days[dt],
        "VisitType": rng.choice(["Preventive", "Acute", "Chronic care", "Follow-up", "Telehealth"],
                                N_ENCOUNTERS, p=[.27, .28, .21, .15, .09]),
        "DurationMinutes": np.clip(rng.normal(26, 8, N_ENCOUNTERS), 8, 75).round().astype(int),
        "WaitMinutes": wait.round().astype(int)})

    # Laboratory -----------------------------------------------------------
    e = enc.copy()
    e["q"] = gx.DeprivationQuintile.reindex(pat.AreaCode.to_numpy()[pi]).to_numpy()
    e["region"] = gx.RegionName.reindex(pat.AreaCode.to_numpy()[pi]).to_numpy()
    e["age"] = (e.EncounterDate - pat.BirthDate.to_numpy()[pi]).dt.days / 365.25
    winter = np.cos(2 * np.pi * (e.EncounterDate.dt.dayofyear - 25) / 365.25).to_numpy()
    acute = (e.VisitType == "Acute").to_numpy()
    base_p = {"FLU": .045, "COV": .05, "RSV": .025, "HCV": .085, "LTB": .075, "PBB": .055, "DM2": .115, "CKD": .08}
    labs = []
    for c in CONDITIONS:
        code, _, grp, _, _, tat, b0, bq, ba, amp = c
        p = np.full(len(e), base_p[code])
        if grp == "Respiratory":
            p = p * (1 + .8 * winter) * np.where(acute, 2.6, .55)
        if code == "PBB":
            p = np.where(e.age < 18, .30, .012)
        if code in ("DM2", "CKD"):
            p = np.where(e.age < 18, .01, p)
        if code == OUTBREAK["condition"]:
            surge = (e.region == OUTBREAK["region"]) & e.EncounterDate.between(OUTBREAK["start"], OUTBREAK["end"])
            p = p * np.where(surge, OUTBREAK["testing_multiplier"], 1.0)
        m = rng.random(len(e)) < np.clip(p, 0, .9)
        t = e[m]
        eta = b0 + bq * (t.q - 3) + ba * (t.age - 45) / 10 + amp * winter[m]
        if code == OUTBREAK["condition"]:
            hit = (t.region == OUTBREAK["region"]) & t.EncounterDate.between(OUTBREAK["start"], OUTBREAK["end"])
            eta = eta + hit * OUTBREAK["logit"]
        u = rng.random(len(t))
        res = np.where(u < .008, "Indeterminate", np.where(rng.random(len(t)) < expit(eta), "Positive", "Negative"))
        delay = rng.poisson(max(tat - 1, 1), len(t))
        slow = (t.FacilityCode == SLOW_LAB["facility"]) & t.EncounterDate.between(SLOW_LAB["start"], SLOW_LAB["end"])
        delay = delay + slow.to_numpy() * SLOW_LAB["extra_days"]
        labs.append(pd.DataFrame({"EncounterCode": t.EncounterCode, "ConditionCode": code,
                                  "CollectionDate": t.EncounterDate,
                                  "ResultDate": t.EncounterDate + pd.to_timedelta(delay, unit="D"),
                                  "Result": res}))
    lab = pd.concat(labs).sort_values(["CollectionDate", "EncounterCode", "ConditionCode"]).reset_index(drop=True)
    lab.insert(0, "LabCode", [f"L{i + 1:08d}" for i in range(len(lab))])

    # Diagnoses, referrals, treatments ------------------------------------
    pos = lab[lab.Result == "Positive"].merge(enc[["EncounterCode", "FacilityCode"]], on="EncounterCode")
    dx = pos[rng.random(len(pos)) < .94]
    dx = pd.DataFrame({"EncounterCode": dx.EncounterCode, "ConditionCode": dx.ConditionCode,
                       "DiagnosisDate": dx.ResultDate})
    q_enc = gx.DeprivationQuintile.reindex(pat.AreaCode.to_numpy()[pi]).to_numpy()
    p_chron = np.clip(.45 * np.exp(CHRONIC_DX_LOG_RATE * (q_enc - 3)), 0, .95)
    chron = enc[(enc.VisitType == "Chronic care").to_numpy() & (rng.random(len(enc)) < p_chron)]
    dx2 = pd.DataFrame({"EncounterCode": chron.EncounterCode,
                        "ConditionCode": rng.choice(["DM2", "CKD"], len(chron), p=[.68, .32]),
                        "DiagnosisDate": chron.EncounterDate})
    dx = pd.concat([dx, dx2]).drop_duplicates(["EncounterCode", "ConditionCode"])
    dx = dx.sort_values(["DiagnosisDate", "EncounterCode", "ConditionCode"]).reset_index(drop=True)
    dx.insert(0, "DiagnosisCode", [f"D{i + 1:08d}" for i in range(len(dx))])
    dx["DiagnosisRank"] = dx.groupby("EncounterCode").cumcount() + 1

    r = pos[pos.ConditionCode.isin(REFERRABLE)].copy()
    r["ReferralDate"] = r.ResultDate + pd.to_timedelta(rng.integers(0, 4, len(r)), unit="D")
    nav = (r.FacilityCode.isin(NAVIGATION_SITES) & (r.ReferralDate >= NAVIGATION_START)).to_numpy()
    rate = 0.028 * np.where(nav, NAVIGATION_HR, 1.0)
    tt = np.ceil(rng.exponential(1 / rate)).astype(int)
    linked = tt <= 180
    r["LinkageDate"] = pd.Series(r.ReferralDate + pd.to_timedelta(tt, unit="D"), index=r.index).where(linked)
    ref = r.sort_values(["ReferralDate", "EncounterCode"]).reset_index(drop=True)
    ref = ref[["EncounterCode", "ConditionCode", "ReferralDate", "LinkageDate"]]
    ref.insert(0, "ReferralCode", [f"R{i + 1:07d}" for i in range(len(ref))])

    t = ref[ref.LinkageDate.notna()]
    t = t[rng.random(len(t)) < .82]
    s = t.LinkageDate + pd.to_timedelta(rng.integers(0, 15, len(t)), unit="D")
    dur = t.ConditionCode.map({"HCV": 84, "LTB": 120, "PBB": 60, "DM2": 180, "CKD": 180}).to_numpy() \
        + rng.integers(-10, 25, len(t))
    trt = pd.DataFrame({"EncounterCode": t.EncounterCode, "ConditionCode": t.ConditionCode, "StartDate": s,
                        "EndDate": s + pd.to_timedelta(dur, unit="D"),
                        "Outcome": rng.choice(["Completed", "Discontinued", "Transferred"], len(t), p=[.76, .18, .06])})
    trt = trt.sort_values(["StartDate", "EncounterCode"]).reset_index(drop=True)
    trt.insert(0, "TreatmentCode", [f"T{i + 1:07d}" for i in range(len(trt))])
    return pat, enc, lab, dx, ref, trt


def split_batches(rng, pat, enc, lab, dx, ref, trt):
    """What each extract would have contained on its own extraction date."""
    out = {}
    first = enc.groupby("PatientCode").EncounterDate.min()
    pat = pat[pat.PatientCode.isin(first.index)].copy()
    pat["first"] = pat.PatientCode.map(first)
    p1 = pat[pat["first"] < BATCH2_START].copy()
    p1["EffectiveDate"] = p1["first"]
    p2 = pat[pat["first"] >= BATCH2_START].copy()
    p2["EffectiveDate"] = p2["first"]
    movers = p1.sample(900, random_state=11).copy()
    movers["EffectiveDate"] = BATCH2_START
    areas = np.sort(pat.AreaCode.unique())
    new = rng.choice(areas, len(movers))
    movers["AreaCode"] = np.where(new == movers.AreaCode, areas[(np.searchsorted(areas, new) + 1) % len(areas)], new)
    unchanged = p1[~p1.PatientCode.isin(movers.PatientCode)].sample(600, random_state=12)
    cols = ["PatientCode", "BirthDate", "Sex", "RaceEthnicity", "InsuranceType", "AreaCode", "EffectiveDate"]
    out["patient"] = (p1[cols], pd.concat([p2, movers, unchanged])[cols].sort_values("PatientCode"))

    e1 = enc[enc.EncounterDate < BATCH2_START]
    e2 = enc[enc.EncounterDate >= BATCH2_START]
    out["encounter"] = (e1, e2)
    s1 = set(e1.EncounterCode)

    def cut(df, asof, start, ends):
        d = df[df[start] < asof].copy()
        for c in ends:
            d[c] = d[c].where(d[c] < asof)
        return d

    asof1, asof2 = BATCH2_START, END + np.timedelta64(1, "D")
    l1 = lab[lab.EncounterCode.isin(s1)].copy()
    l1 = l1[l1.ResultDate < asof1]
    l2 = lab[~lab.LabCode.isin(l1.LabCode) & (lab.ResultDate < asof2)]
    out["laboratory"] = (l1, l2)
    d1 = dx[dx.EncounterCode.isin(s1) & (dx.DiagnosisDate < asof1)]
    d2 = dx[~dx.DiagnosisCode.isin(d1.DiagnosisCode) & (dx.DiagnosisDate < asof2)]
    out["diagnosis"] = (d1, d2)

    def status(d, asof):
        d = d.copy()
        age = (asof - d.ReferralDate).dt.days
        d["ReferralStatus"] = np.where(d.LinkageDate.notna(), "Linked", np.where(age > 180, "Closed not linked", "Open"))
        return d
    r1 = status(cut(ref, asof1, "ReferralDate", ["LinkageDate"]), asof1)
    r2 = status(cut(ref, asof2, "ReferralDate", ["LinkageDate"]), asof2)
    chg = r2.merge(r1[["ReferralCode", "LinkageDate", "ReferralStatus"]], on="ReferralCode", how="left", suffixes=("", "_o"))
    keep = chg.ReferralStatus_o.isna() | (chg.ReferralStatus != chg.ReferralStatus_o)
    out["referral"] = (r1, r2[keep.to_numpy()])

    def outcome(d):
        d = d.copy()
        d["Outcome"] = d.Outcome.where(d.EndDate.notna(), "In progress")
        return d
    t1 = outcome(cut(trt, asof1, "StartDate", ["EndDate"]))
    t2 = outcome(cut(trt, asof2, "StartDate", ["EndDate"]))
    chg = t2.merge(t1[["TreatmentCode", "Outcome"]], on="TreatmentCode", how="left", suffixes=("", "_o"))
    out["treatment"] = (t1, t2[(chg.Outcome_o.isna() | (chg.Outcome != chg.Outcome_o)).to_numpy()])
    return out


VARIANTS = {"Positive": ["Positive", "POS", "positive", "Detected", "Reactive"],
            "Negative": ["Negative", "NEG", "negative", "Not detected", "Nonreactive"],
            "Indeterminate": ["Indeterminate", "Equivocal", "Inconclusive"]}


def seed_defects(rng, out, manifest):
    """Turn clean frames into raw extracts with realistic, fully logged defects."""
    raw = {}
    for b in (0, 1):
        scale = 1.0 if b == 0 else 0.08
        k = lambda n: max(2, int(round(n * scale)))
        used = {}

        def log(entity, rule, df):
            manifest.extend([[b + 1, entity, rule, int(s), str(x)] for s, x in zip(df.RecordSeq, df.iloc[:, 1])])

        def take(entity, df, n):
            free = df.index.difference(used.setdefault(entity, pd.Index([], dtype="int64")))
            pick = pd.Index(rng.choice(free, n, replace=False))
            used[entity] = used[entity].append(pick)
            return pick

        # Patients
        p = out["patient"][b].reset_index(drop=True).copy()
        for c in ("BirthDate", "EffectiveDate"):
            p[c] = pd.to_datetime(p[c]).dt.strftime("%Y-%m-%d")
        dup = p.loc[take("patient", p, k(60))]
        p.insert(0, "RecordSeq", range(1, len(p) + 1))
        dup = dup.copy()
        dup.insert(0, "RecordSeq", range(len(p) + 1, len(p) + len(dup) + 1))
        i = take("patient", p, k(45)); p.loc[i, "BirthDate"] = rng.choice(["1890-13-40", "unknown", "2099-01-01"], len(i)); log("Patient", "PAT-02", p.loc[i])
        i = take("patient", p, k(520)); p.loc[i, "RaceEthnicity"] = ""; log("Patient", "PAT-03", p.loc[i])
        i = take("patient", p, k(40)); p.loc[i, "AreaCode"] = rng.choice(["VR-999", "ZZ"], len(i)); log("Patient", "PAT-04", p.loc[i])
        p = pd.concat([p, dup]); log("Patient", "PAT-01", dup)
        raw[("patient", b)] = p

        # Encounters
        e = out["encounter"][b].reset_index(drop=True).copy()
        e["ExtractedAt"] = (e.EncounterDate + np.timedelta64(1, "D")).dt.strftime("%Y-%m-%d") + " 02:15:00"
        e["EncounterDate"] = e.EncounterDate.dt.strftime("%Y-%m-%d")
        e = e.astype({"DurationMinutes": object, "WaitMinutes": object})
        dup = e.loc[take("encounter", e, k(420))].copy()
        dup["ExtractedAt"] = "2021-12-31 02:15:00"   # older copy: the newer extract must win
        e.insert(0, "RecordSeq", range(1, len(e) + 1))
        dup.insert(0, "RecordSeq", range(len(e) + 1, len(e) + len(dup) + 1))
        bad_enc = []
        i = take("encounter", e, k(90)); log("Encounter", "ENC-01", e.loc[i]); bad_enc += list(e.loc[i, "EncounterCode"]); e.loc[i, "EncounterCode"] = ""
        for m in manifest:
            if m[0] == b + 1 and m[2] == "ENC-01":
                m[4] = ""
        i = take("encounter", e, k(110)); e.loc[i, "EncounterDate"] = rng.choice(["2031-07-04", "2024-02-31", "not recorded"], len(i)); log("Encounter", "ENC-03", e.loc[i]); bad_enc += list(e.loc[i, "EncounterCode"])
        i = take("encounter", e, k(75)); e.loc[i, "PatientCode"] = [f"SYN99{n:05d}" for n in range(len(i))]; log("Encounter", "ENC-04", e.loc[i]); bad_enc += list(e.loc[i, "EncounterCode"])
        i = take("encounter", e, k(50)); e.loc[i, "FacilityCode"] = "F99"; log("Encounter", "ENC-05", e.loc[i]); bad_enc += list(e.loc[i, "EncounterCode"])
        i = take("encounter", e, k(640)); e.loc[i, "VisitType"] = ""; log("Encounter", "ENC-06", e.loc[i])
        e = pd.concat([e, dup]); log("Encounter", "ENC-02", dup)
        raw[("encounter", b)] = e
        used.setdefault("bad", {})
        raw[("bad", b)] = set(bad_enc) | (raw[("bad", 0)] if b else set())
        bad = raw[("bad", b)]

        # Laboratory
        l = out["laboratory"][b].reset_index(drop=True).copy()
        v = l.Result.to_numpy(); u = rng.random(len(l)); r2 = l.Result.copy().astype(object)
        for key, alts in VARIANTS.items():
            m = v == key
            a = np.where(u[m] < .70, alts[0], np.array(alts)[rng.integers(0, len(alts), m.sum())])
            r2[m] = a
        l["RawResult"] = r2
        l = l.drop(columns="Result")
        l["ExtractedAt"] = (l.ResultDate + np.timedelta64(1, "D")).dt.strftime("%Y-%m-%d") + " 03:30:00"
        cdt = l.CollectionDate.copy()
        for c in ("CollectionDate", "ResultDate"):
            l[c] = l[c].dt.strftime("%Y-%m-%d")
        l.insert(0, "RecordSeq", range(1, len(l) + 1))
        orphan = l.EncounterCode.isin(bad); used["lab"] = l.index[orphan]
        log("Laboratory", "LAB-02", l[orphan])
        dup = l.loc[take("lab", l, k(260))].copy(); dup["ExtractedAt"] = "2021-12-31 03:30:00"
        dup["RecordSeq"] = range(len(l) + 1, len(l) + len(dup) + 1)
        i = take("lab", l, k(130)); l.loc[i, "RawResult"] = rng.choice(["QNS", "see note", "???"], len(i)); log("Laboratory", "LAB-03", l.loc[i])
        i = take("lab", l, k(95)); l.loc[i, "ResultDate"] = (cdt.loc[i] - np.timedelta64(6, "D")).dt.strftime("%Y-%m-%d"); log("Laboratory", "LAB-04", l.loc[i])
        i = take("lab", l, k(55)); l.loc[i, "CollectionDate"] = "00/00/0000"; log("Laboratory", "LAB-05", l.loc[i])
        l = pd.concat([l, dup]); log("Laboratory", "LAB-01", dup)
        raw[("laboratory", b)] = l[["RecordSeq", "LabCode", "EncounterCode", "ConditionCode", "CollectionDate",
                                    "ResultDate", "RawResult", "ExtractedAt"]]

        # Diagnosis, referral, treatment
        d = out["diagnosis"][b].reset_index(drop=True).copy()
        d["DiagnosisDate"] = d.DiagnosisDate.dt.strftime("%Y-%m-%d")
        d.insert(0, "RecordSeq", range(1, len(d) + 1))
        orphan = d.EncounterCode.isin(bad); used["dx"] = d.index[orphan]; log("Diagnosis", "DIA-02", d[orphan])
        dup = d.loc[take("dx", d, k(150))].copy(); dup["RecordSeq"] = range(len(d) + 1, len(d) + len(dup) + 1)
        raw[("diagnosis", b)] = pd.concat([d, dup]); log("Diagnosis", "DIA-01", dup)

        r = out["referral"][b].reset_index(drop=True).copy()
        r.insert(0, "RecordSeq", range(1, len(r) + 1))
        orphan = r.EncounterCode.isin(bad); used["ref"] = r.index[orphan]; log("Referral", "REF-01", r[orphan])
        linked = r[r.LinkageDate.notna() & ~orphan]
        i = pd.Index(rng.choice(linked.index, k(35), replace=False)); r.loc[i, "LinkageDate"] = r.loc[i, "ReferralDate"] - np.timedelta64(9, "D")
        for c in ("ReferralDate", "LinkageDate"):
            r[c] = pd.to_datetime(r[c]).dt.strftime("%Y-%m-%d")
        log("Referral", "REF-02", r.loc[i]); raw[("referral", b)] = r

        t = out["treatment"][b].reset_index(drop=True).copy()
        for c in ("StartDate", "EndDate"):
            t[c] = t[c].dt.strftime("%Y-%m-%d")
        t.insert(0, "RecordSeq", range(1, len(t) + 1))
        orphan = t.EncounterCode.isin(bad); log("Treatment", "TRT-01", t[orphan]); raw[("treatment", b)] = t
    return raw


def hex_geojson(geo):
    """Pointy-top hexagon per area, for Tableau (GeoJSON) and other GIS tools."""
    feats = []
    for g in geo.itertuples():
        ang = np.deg2rad(np.arange(30, 391, 60))
        ring = [[round(g.CentroidLongitude + .173 * np.cos(a), 5), round(g.CentroidLatitude + .173 * np.sin(a), 5)] for a in ang]
        feats.append({"type": "Feature", "id": g.AreaCode,
                      "properties": {"AreaCode": g.AreaCode, "AreaName": g.AreaName, "RegionName": g.RegionName},
                      "geometry": {"type": "Polygon", "coordinates": [ring]}})
    return {"type": "FeatureCollection", "features": feats}


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--seed", type=int, default=36024)
    ap.add_argument("--out", default="data")
    a = ap.parse_args()
    out = Path(a.out)
    rng = np.random.default_rng(a.seed)
    geo, fac, prov, cond, pop = build_reference(rng)
    clean = build_clean(rng, geo, fac, prov, pop)
    batches = split_batches(rng, *clean)
    manifest: list = []
    raw = seed_defects(rng, batches, manifest)

    def save(df, path):
        path.parent.mkdir(parents=True, exist_ok=True)
        df.to_csv(path, index=False, lineterminator="\n", encoding="ascii")

    for b in (0, 1):
        folder = out / "raw" / f"batch_{b + 1:03d}"
        for name, df in (("geography", geo), ("facility", fac), ("provider", prov), ("condition", cond), ("population", pop)):
            save(df, folder / f"{name}.csv")
        for name in ("patient", "encounter", "laboratory", "diagnosis", "referral", "treatment"):
            save(raw[(name, b)], folder / f"{name}.csv")
    save(pd.DataFrame(manifest, columns=["BatchId", "EntityName", "RuleCode", "RecordSeq", "BusinessKey"]),
         out / "answer_key" / "defect_manifest.csv")
    (out / "gis").mkdir(parents=True, exist_ok=True)
    (out / "gis" / "veridia_areas.geojson").write_text(json.dumps(hex_geojson(geo)), encoding="ascii")
    truth = {"seed": a.seed,
             "deprivation_log_odds_per_quintile": {c[0]: c[7] for c in CONDITIONS},
             "age_log_odds_per_decade": {c[0]: c[8] for c in CONDITIONS},
             "chronic_visit_diagnosis_log_rate_per_quintile": CHRONIC_DX_LOG_RATE,
             "race_ethnicity_effect": "none: assigned independently of all outcomes",
             "navigation_program": {"facilities": NAVIGATION_SITES, "start": str(NAVIGATION_START.date()),
                                    "linkage_hazard_ratio": NAVIGATION_HR},
             "outbreak": {k: str(v.date()) if hasattr(v, "date") else v for k, v in OUTBREAK.items()},
             "slow_laboratory": {k: str(v.date()) if hasattr(v, "date") else v for k, v in SLOW_LAB.items()},
             "long_wait_facility": LONG_WAIT}
    (out / "answer_key" / "ground_truth.json").write_text(json.dumps(truth, indent=2) + "\n", encoding="ascii")
    for f in sorted((out / "raw").rglob("*.csv")):
        print(f"{sum(1 for _ in open(f)) - 1:>8,} rows  {f}")
    print(f"{len(manifest):,} seeded defects logged")


if __name__ == "__main__":
    main()
