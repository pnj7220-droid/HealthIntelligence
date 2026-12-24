"""Synthetic data for the Sexual Health and Wellness module of Health Intelligence 360.

A fictional clinic network (four of the existing fictional sites) offering sexual
health, HIV, reproductive, maternal and child, dental, immunization, behavioral and
social support services, 2024-01-01 to 2026-11-30. No real clinic informed any number.

Writes data/raw/clinic_101/*.csv, plus two answer keys:
  data/answer_key/clinic_ground_truth.json   patterns built into the data
  data/answer_key/clinic_defects.csv         every defect deliberately seeded

Usage:  python python/generate_clinic_data.py [--seed 48013] [--out data]
"""
import argparse
import json
from pathlib import Path

import numpy as np
import pandas as pd

START, END = pd.Timestamp("2024-01-01"), pd.Timestamp("2026-11-30")
SITES = ["F04", "F08", "F06", "F10"]            # two clinics, one mobile unit, one telehealth hub
SITE_P = [.44, .36, .11, .09]
# service: share, median days to appointment, minutes with the care team, walk-in share, possible by telehealth
SERVICES = {
    "STI": (.235, 3, 24, .55, 0), "HIVTEST": (.085, 1, 16, .60, 0), "HIVCARE": (.085, 7, 34, .05, 1),
    "PREP": (.080, 6, 28, .15, 1), "PEP": (.012, 0, 30, .90, 1), "HEPC": (.022, 9, 30, .05, 1),
    "FAMPLAN": (.085, 8, 30, .15, 1), "CERVICAL": (.030, 14, 26, .05, 0), "PRENATAL": (.060, 9, 32, .05, 0),
    "CHILD": (.065, 8, 26, .08, 0), "DENTAL": (.090, 26, 42, .08, 0), "IMMUNIZE": (.060, 2, 12, .50, 0),
    "BEHAVIOR": (.045, 13, 45, .05, 1), "HARMRED": (.020, 1, 15, .75, 0), "SOCIAL": (.026, 5, 30, .25, 1),
}
INFECTIONS = {"CT": .075, "NG": .045, "SYPH": .035, "TRICH": .06, "HIV": .006, "HCV": .02, "MPOX": .015}
TRUTH = {
    "same_day_access": {"site": "F04", "service": "STI", "start": "2025-07-01", "share_same_day": .60},
    "slow_rooming": {"site": "F08", "extra_minutes": 17},
    "longest_wait_service": "DENTAL",
    "no_show_log_odds_per_10_days": .35,
    "third_trimester_screen_gap": {"site": "F08", "rate": .62, "other_sites": .86},
    "faster_treatment_from": "2026-01-01",
    "lab_interface_outage": ["2026-08-10", "2026-08-14"],
    "penicillin_stockout": {"site": "F08", "month": "2025-03-01"},
    "survey_text_beats_email": True,
}


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--seed", type=int, default=48013); ap.add_argument("--out", default="data")
    a = ap.parse_args(); rng = np.random.default_rng(a.seed); out = Path(a.out)
    T = {}
    day = lambda n: pd.to_timedelta(np.asarray(n), unit="D")
    keep = lambda s: s.where(s <= END)                                    # nothing after the extract date
    choice = lambda v, n, p=None: rng.choice(v, n, p=None if p is None else np.array(p) / np.sum(p))
    seen_date = lambda f: f.SeenAt.dt.normalize()

    # People ----------------------------------------------------------------
    n = 14_000
    age = np.where(rng.random(n) < .10, rng.uniform(0, 13, n), 13 + rng.gamma(4.2, 5.0, n)).clip(0, 84)
    sex = choice(["Female", "Male"], n, [.53, .47])
    u = rng.random(n)
    pat = pd.DataFrame({"PatientCode": [f"WEL{i + 1:06d}" for i in range(n)],
                        "BirthDate": pd.Timestamp("2025-06-30") - day((age * 365.25).astype(int)), "Sex": sex,
                        "GenderIdentity": np.where(age < 13, "Not collected", np.where(u < .03, "Transgender or nonbinary", np.where(u < .06, "Not collected", np.where(sex == "Female", "Woman", "Man")))),
                        "RaceEthnicity": choice(["Asian", "Black or African American", "Hispanic or Latino", "White", "Multiracial", "American Indian or Alaska Native"], n, [.07, .30, .22, .34, .06, .01]),
                        "PreferredLanguage": choice(["English", "Spanish", "Other"], n, [.80, .15, .05]),
                        "InsuranceType": choice(["Medicaid", "Commercial", "Uninsured", "Medicare"], n, [.42, .28, .25, .05]),
                        "AreaCode": choice([f"VR-{101 + i}" for i in range(24)], n)})
    pat["BirthDate"] = pat.BirthDate.clip(upper=pd.Timestamp("2024-01-01"))
    T["Patient"] = pat
    adult, women, kids = (np.flatnonzero(m) for m in (age >= 16, (age >= 16) & (age < 48) & (sex == "Female"), age < 13))
    cervical = np.flatnonzero((age >= 23) & (age < 65) & (sex == "Female"))

    # Appointments and visit timestamps ---------------------------------------
    m = 46_000
    svc = choice(list(SERVICES), m, [v[0] for v in SERVICES.values()])
    days = pd.date_range(START, END); days = days[days.dayofweek < 5]
    want = pd.Series(days[rng.integers(0, len(days), m)])
    site = choice(SITES, m, SITE_P)
    tele = np.array([SERVICES[s][4] for s in svc], bool)
    site = np.where((site == "F10") & ~tele, choice(["F04", "F08"], m), site)
    site = np.where((site == "F06") & np.isin(svc, ["DENTAL", "CERVICAL", "PRENATAL"]), "F08", site)
    who = np.where(svc == "CHILD", rng.choice(kids, m), np.where(np.isin(svc, ["PRENATAL", "FAMPLAN"]), rng.choice(women, m),
                   np.where(svc == "CERVICAL", rng.choice(cervical, m), np.where(np.isin(svc, ["DENTAL", "IMMUNIZE"]), rng.integers(0, n, m), rng.choice(adult, m)))))
    med = np.array([SERVICES[s][1] for s in svc], float)
    lead = np.round(np.exp(rng.normal(np.log(med + .4), .62))).astype(int)
    walk = rng.random(m) < np.array([SERVICES[s][3] for s in svc])
    fix = TRUTH["same_day_access"]
    fast = (site == fix["site"]) & (svc == fix["service"]) & (want >= fix["start"]).to_numpy() & (rng.random(m) < fix["share_same_day"])
    lead = np.where(walk | fast, 0, lead)
    sched = want + day(lead); sched = sched + day(np.where(sched.dt.dayofweek == 5, 2, np.where(sched.dt.dayofweek == 6, 1, 0)))
    ap_ = pd.DataFrame({"AppointmentCode": [f"AP{i + 1:07d}" for i in range(m)], "PatientCode": pat.PatientCode.to_numpy()[who], "FacilityCode": site, "ServiceCode": svc,
                        "BookingChannel": np.where(walk, "Walk in", choice(["Phone", "Online", "Referral", "In person"], m, [.46, .30, .16, .08])), "RequestedDate": want,
                        "ScheduledAt": sched + pd.to_timedelta(8 * 60 + 15 * rng.integers(0, 34, m), unit="m")})
    real_lead = (sched - want).dt.days.to_numpy()
    p_ns = 1 / (1 + np.exp(-(-2.15 + TRUTH["no_show_log_odds_per_10_days"] * real_lead / 10)))
    r = rng.random(m); p_ns = np.where(walk, 0, p_ns)
    st = np.where(r < p_ns, "No show", np.where(r < p_ns + np.where(walk, 0, .08), "Cancelled", np.where(r < p_ns + np.where(walk, 0, .08) + np.where(walk, .045, .012), "Left without being seen", "Completed")))
    st = np.where(ap_.ScheduledAt > END, "Scheduled", st); ap_["AppointmentStatus"] = st
    mins = lambda x: pd.to_timedelta(np.maximum(1, np.round(x)).astype(int), unit="m")
    arr = ap_.ScheduledAt + pd.to_timedelta(rng.integers(-14, 7, m), unit="m")
    reg = arr + mins(rng.gamma(3, 2.4, m)); room = reg + mins(rng.gamma(3, 5.2, m) + (site == "F08") * TRUTH["slow_rooming"]["extra_minutes"])
    see = room + mins(rng.gamma(2.5, 3.2, m)); outt = see + mins(np.array([SERVICES[s][2] for s in svc]) * rng.normal(1, .2, m))
    came, done = np.isin(st, ["Completed", "Left without being seen"]), st == "Completed"
    for c, v, k in (("ArrivedAt", arr, came), ("RegisteredAt", reg, came), ("RoomedAt", room, done), ("SeenAt", see, done), ("CheckedOutAt", outt, done)):
        ap_[c] = v.where(k)
    T["Appointment"] = ap_
    vis = ap_[done].reset_index(drop=True); pick = lambda s, f=1.0: vis[np.isin(vis.ServiceCode, s) & (rng.random(len(vis)) < f)].reset_index(drop=True)

    # Infection tests --------------------------------------------------------
    v = pick(["STI", "HIVTEST", "PREP", "HIVCARE", "PRENATAL", "FAMPLAN"]); rows = []
    for inf, base in INFECTIONS.items():
        for spec in (["Urine or vaginal", "Throat", "Rectal"] if inf in ("CT", "NG") else ["Urine or vaginal"] if inf == "TRICH" else ["Lesion"] if inf == "MPOX" else ["Blood"]):
            p = {"STI": .82, "HIVTEST": .25, "PREP": .75, "HIVCARE": .45, "PRENATAL": .5, "FAMPLAN": .35}
            f = v.ServiceCode.map(p).to_numpy() * {"Throat": .42, "Rectal": .30, "Lesion": .02}.get(spec, 1)
            if inf in ("HIV",): f = np.where(v.ServiceCode == "HIVCARE", 0, np.where(v.ServiceCode == "HIVTEST", .98, f))
            if inf == "HCV": f = f * .35
            t = v[rng.random(len(v)) < f]
            pr = base * {"Throat": 1.15 if inf == "NG" else .55, "Rectal": 1.55}.get(spec, 1) * np.where(t.ServiceCode == "PRENATAL", .45, np.where(t.ServiceCode == "FAMPLAN", .6, 1)) * (12 if spec == "Lesion" else 1)
            rows.append(pd.DataFrame({"PatientCode": t.PatientCode, "FacilityCode": t.FacilityCode, "InfectionCode": inf, "SpecimenSite": spec, "CollectedDate": seen_date(t), "TestResult": np.where(rng.random(len(t)) < pr, "Positive", "Negative")}))
    t = pd.concat(rows).sort_values(["CollectedDate", "PatientCode", "InfectionCode", "SpecimenSite"]).reset_index(drop=True); k = len(t); posi = t.TestResult == "Positive"
    t.insert(0, "TestCode", [f"IT{i + 1:07d}" for i in range(k)])
    t["ResultDate"] = keep(t.CollectedDate + day(np.where(t.InfectionCode == "HIV", 0, 1 + rng.poisson(1.6, k))))
    note = keep(t.ResultDate + day(rng.poisson(1.3, k))).where(posi & (rng.random(k) < .96)); t["NotifiedDate"] = note
    scale = np.where(t.CollectedDate >= TRUTH["faster_treatment_from"], 2.6, 4.6)
    curable = t.InfectionCode.isin(["CT", "NG", "SYPH", "TRICH"]); same = rng.random(k) < .22
    t["TreatedDate"] = keep(pd.Series(np.where(same, t.CollectedDate, note + day(np.floor(rng.exponential(scale)).astype(int))))).where(posi & curable & note.notna() & (rng.random(k) < .94))
    T["InfectionTest"] = t[["TestCode", "PatientCode", "FacilityCode", "InfectionCode", "SpecimenSite", "CollectedDate", "ResultDate", "TestResult", "NotifiedDate", "TreatedDate"]]

    # HIV care after a new diagnosis -------------------------------------------
    h = t[posi & (t.InfectionCode == "HIV")].drop_duplicates("PatientCode").reset_index(drop=True); k = len(h)
    link = keep(h.CollectedDate + day(np.floor(rng.exponential(13, k)))).where(rng.random(k) < .93); art = keep(link + day(rng.poisson(3, k))).where(rng.random(k) < .95)
    T["HivCare"] = pd.DataFrame({"CaseCode": [f"HC{i + 1:05d}" for i in range(k)], "PatientCode": h.PatientCode, "FacilityCode": h.FacilityCode, "DiagnosisDate": h.CollectedDate, "LinkedDate": link,
                                 "TreatmentStartDate": art, "FirstSuppressedDate": keep(art + day(rng.integers(35, 150, k))).where(rng.random(k) < .86)})

    # PrEP and PEP -----------------------------------------------------------
    v = pick(["PREP", "STI"], .42); pep = pick(["PEP"]); k, j = len(v), len(pep)
    off = seen_date(v).where(rng.random(k) < .84); sta = keep(off + day(rng.poisson(2.5, k))).where(rng.random(k) < .58); inj = rng.random(k) < np.where(v.SeenAt >= "2025-10-01", .32, .08)
    stay = rng.exponential(np.where(inj, 420, 240), k)
    T["Prevention"] = pd.concat([pd.DataFrame({"PatientCode": v.PatientCode, "FacilityCode": v.FacilityCode, "PreventionType": np.where(inj, "PrEP injectable", "PrEP oral"), "AssessedDate": seen_date(v), "OfferedDate": off, "StartedDate": sta,
                                                "CoveredThrough": sta + day(np.maximum(30, stay).astype(int)), "HoursSinceExposure": np.nan}),
                                 pd.DataFrame({"PatientCode": pep.PatientCode, "FacilityCode": pep.FacilityCode, "PreventionType": "PEP", "AssessedDate": seen_date(pep), "OfferedDate": seen_date(pep), "StartedDate": seen_date(pep),
                                               "CoveredThrough": seen_date(pep) + day(np.full(j, 28)), "HoursSinceExposure": np.minimum(rng.gamma(2.6, 13, j), 110).round()})]).sort_values(["AssessedDate", "PatientCode"]).reset_index(drop=True)
    T["Prevention"].insert(0, "EpisodeCode", [f"PV{i + 1:06d}" for i in range(k + j)])

    # Partner services ---------------------------------------------------------
    x = t[posi & t.InfectionCode.isin(["SYPH", "HIV", "NG"]) & (rng.random(len(t)) < .55)].reset_index(drop=True); k = len(x)
    nm = rng.poisson(1.7, k); iv = keep(x.CollectedDate + day(3 + rng.poisson(5, k))).where(rng.random(k) < .78); nm = np.where(iv.isna(), 0, nm); nt = rng.binomial(nm, .74); te = rng.binomial(nt, .66)
    T["PartnerService"] = pd.DataFrame({"IndexCode": [f"PS{i + 1:05d}" for i in range(k)], "FacilityCode": x.FacilityCode, "InfectionCode": x.InfectionCode, "AssignedDate": x.CollectedDate + day(np.full(k, 2)), "InterviewedDate": iv,
                                        "PartnersNamed": nm, "PartnersNotified": nt, "PartnersTested": te, "PartnersTreated": rng.binomial(te, .35)})
    T["PartnerService"] = T["PartnerService"][T["PartnerService"].AssignedDate <= END]

    # Reproductive health -------------------------------------------------------
    v = pick(["FAMPLAN", "CERVICAL"]); k = len(v); d0 = seen_date(v); fp = (v.ServiceCode == "FAMPLAN").to_numpy()
    meth = np.where(fp & (rng.random(k) < .72), choice(["Implant", "IUD", "Injection", "Pill, patch or ring", "Condoms", "Emergency contraception"], k, [.16, .15, .20, .30, .12, .07]), "")
    gap = np.where(np.isin(meth, ["Implant", "IUD"]), np.where(rng.random(k) < .62, 0, rng.gamma(2, 7, k)), 0); due = np.where(fp, rng.random(k) < .28, True); scr = d0.where(due & (rng.random(k) < np.where(fp, .55, .95)))
    abn = (rng.random(k) < .11) & scr.notna()
    T["Reproductive"] = pd.DataFrame({"ReproductiveCode": [f"RH{i + 1:06d}" for i in range(k)], "PatientCode": v.PatientCode, "FacilityCode": v.FacilityCode, "VisitDate": d0, "PregnancyGoalsAsked": (rng.random(k) < .81).astype(int), "MethodRequested": meth,
                                      "MethodProvidedDate": keep(d0 + day(gap.astype(int))).where((meth != "") & (rng.random(k) < .93)), "CervicalScreenDue": due.astype(int), "CervicalScreenDate": scr, "AbnormalResult": abn.astype(int),
                                      "FollowUpDate": keep(d0 + day(rng.gamma(3, 16, k).astype(int))).where(abn & (rng.random(k) < .80))})

    # Pregnancy and infant ------------------------------------------------------
    v = pick(["PRENATAL"]).sort_values("SeenAt").drop_duplicates("PatientCode").reset_index(drop=True); k = len(v); d0 = seen_date(v)
    wk = np.clip(rng.gamma(4, 3.0, k), 5, 34).astype(int); gest = np.clip(np.round(39.2 - rng.gamma(1.1, 1.3, k)), 26, 41).astype(int); born = d0 + day((np.maximum(gest - wk, 1)) * 7)
    third = d0 + day(np.maximum(28 - wk, 0) * 7 + rng.integers(0, 21, k)); g = TRUTH["third_trimester_screen_gap"]; ok3 = rng.random(k) < np.where(v.FacilityCode == g["site"], g["rate"], g["other_sites"])
    bk = born <= END
    T["Pregnancy"] = pd.DataFrame({"PregnancyCode": [f"PG{i + 1:05d}" for i in range(k)], "PatientCode": v.PatientCode, "FacilityCode": v.FacilityCode, "FirstContactDate": d0, "FirstVisitWeek": wk,
                                   "FirstSyphilisScreenDate": d0.where(rng.random(k) < .94), "ThirdTrimesterScreenDate": keep(third.where(ok3 & (third < born))), "HivScreenDate": d0.where(rng.random(k) < .95), "DeliveryDate": born.where(bk),
                                   "GestationWeeks": pd.Series(gest).where(bk), "BirthWeightGrams": pd.Series(np.clip(3350 - (39 - gest) * 165 + rng.normal(0, 380, k), 700, 5000).round()).where(bk),
                                   "PostpartumVisitDate": keep(born + day(rng.integers(10, 80, k))).where(bk & (rng.random(k) < .77)), "InfantFirstVisitDate": keep(born + day(rng.integers(2, 13, k))).where(bk & (rng.random(k) < .89)),
                                   "BreastfeedingSixWeeks": pd.Series((rng.random(k) < .61).astype(float)).where(born + day(np.full(k, 42)) <= END)})
    v = pick(["CHILD"]); k = len(v); due = rng.random(k) < .55; con = due & (rng.random(k) < .14)
    T["ChildHealth"] = pd.DataFrame({"ChildVisitCode": [f"CH{i + 1:06d}" for i in range(k)], "PatientCode": v.PatientCode, "FacilityCode": v.FacilityCode, "VisitDate": seen_date(v), "DevelopmentScreenDue": due.astype(int), "DevelopmentScreenDone": (due & (rng.random(k) < .83)).astype(int),
                                     "LeadTestDue": (rng.random(k) < .3).astype(int), "LeadTestDone": 0, "ConcernFound": 0, "EarlyInterventionDate": pd.NaT})
    c = T["ChildHealth"]; c["LeadTestDone"] = (c.LeadTestDue.eq(1) & (rng.random(k) < .76)).astype(int); c["ConcernFound"] = (con & c.DevelopmentScreenDone.eq(1)).astype(int)
    c["EarlyInterventionDate"] = keep(c.VisitDate + day(rng.gamma(3, 9, k).astype(int))).where(c.ConcernFound.eq(1) & (rng.random(k) < .74))

    # Dental ---------------------------------------------------------------------
    v = pick(["DENTAL"]); k = len(v); d0 = seen_date(v); dec = rng.random(k) < .38; ag = (d0 - pd.to_datetime(v.PatientCode.map(pat.set_index("PatientCode").BirthDate))).dt.days / 365.25
    T["Dental"] = pd.DataFrame({"DentalCode": [f"DN{i + 1:06d}" for i in range(k)], "PatientCode": v.PatientCode, "FacilityCode": v.FacilityCode, "VisitDate": d0, "VisitReason": choice(["Routine exam and cleaning", "Urgent pain or swelling", "Planned treatment"], k, [.55, .20, .25]),
                                "UntreatedDecay": dec.astype(int), "FluorideApplied": (rng.random(k) < np.where(ag < 18, .82, .25)).astype(int), "SealantPlaced": ((ag >= 6) & (ag < 15) & (rng.random(k) < .47)).astype(int),
                                "TreatmentPlanDate": d0.where(dec), "TreatmentCompletedDate": keep(d0 + day(rng.gamma(2.4, 24, k).astype(int))).where(dec & (rng.random(k) < .70)), "TobaccoCounseled": (rng.random(k) < .58).astype(int)})

    # Immunization ----------------------------------------------------------------
    need = {"HPV": 3, "HEPA": 2, "HEPB": 3, "MPOX": 2, "TDAP": 1, "FLU": 1, "MENACWY": 1}
    v = pick(["IMMUNIZE", "STI", "PREP", "CHILD"], .42); k = len(v); vac = choice(list(need), k, [.22, .12, .16, .13, .10, .20, .07]); rows = []
    for q in range(1, 4):
        nd = np.array([need[z] for z in vac]) >= q; got = nd & (rng.random(k) < .80 ** (q - 1)) if q == 1 else got & nd & (rng.random(k) < .74)
        rows.append(pd.DataFrame({"PatientCode": v.PatientCode, "FacilityCode": v.FacilityCode, "VaccineCode": vac, "DoseNumber": q, "DosesNeeded": [need[z] for z in vac], "DoseDate": seen_date(v) + day(np.full(k, (q - 1) * 56))})[got])
    i_ = pd.concat(rows); i_ = i_[i_.DoseDate <= END].drop_duplicates(["PatientCode", "VaccineCode", "DoseNumber"]).sort_values(["DoseDate", "PatientCode", "VaccineCode", "DoseNumber"]).reset_index(drop=True); i_.insert(0, "DoseCode", [f"IM{i + 1:06d}" for i in range(len(i_))]); T["Immunization"] = i_

    # Behavioral, safety and social needs screening ---------------------------------
    kinds = {"Depression": (.45, .19, .78), "Alcohol and drug use": (.42, .17, .66), "Tobacco": (.5, .21, .70), "Partner safety": (.33, .05, .86), "Housing": (.35, .13, .58), "Food": (.35, .17, .64), "Transportation": (.35, .12, .55)}
    v = vis[vis.PatientCode.isin(pat.PatientCode[adult])]; rows = []
    for name, (f, p, u_) in kinds.items():
        q = v[rng.random(len(v)) < f * .45]; k = len(q); ps = rng.random(k) < p
        rows.append(pd.DataFrame({"PatientCode": q.PatientCode, "FacilityCode": q.FacilityCode, "ScreeningType": name, "ScreenedDate": seen_date(q), "IsPositive": ps.astype(int), "FollowUpDate": keep(seen_date(q) + day(rng.gamma(1.6, 8, k).astype(int))).where(ps & (rng.random(k) < u_))}))
    s = pd.concat(rows).sort_values(["ScreenedDate", "PatientCode", "ScreeningType"]).reset_index(drop=True); s.insert(0, "ScreeningCode", [f"SC{i + 1:07d}" for i in range(len(s))]); T["Screening"] = s

    # Patient surveys: linked to a site, service and week, never to a patient ---------
    v = vis[rng.random(len(vis)) < .34].reset_index(drop=True); k = len(v); lang = v.PatientCode.map(pat.set_index("PatientCode").PreferredLanguage); mode = choice(["Text message", "Email", "Paper or tablet"], k, [.45, .35, .20])
    back = rng.random(k) < np.select([mode == "Text message", mode == "Email"], [.37, .17], .44) * np.where(lang == "Other", .55, 1); week = seen_date(v) - day(v.SeenAt.dt.dayofweek)
    sv = pd.DataFrame({"InvitationCode": "", "FacilityCode": v.FacilityCode, "ServiceCode": v.ServiceCode, "SurveyCode": np.select([v.ServiceCode == "DENTAL", v.ServiceCode.isin(["PRENATAL", "CHILD"])], ["DENTAL", "FAMILY"], "VISIT"), "DeliveryMode": mode, "SurveyLanguage": lang,
                       "SentWeek": week, "CompletedDate": keep(week + day(6 + rng.poisson(3, k))).where(back)}); room_wait = ((v.RoomedAt - v.ArrivedAt).dt.total_seconds() / 60).to_numpy(); order = rng.permutation(k)
    sv, room_wait = sv.iloc[order].reset_index(drop=True), room_wait[order]; sv["InvitationCode"] = [f"SV{i + 1:06d}" for i in range(k)]; T["SurveyInvitation"] = sv
    core = {"Q01": 3.9, "Q02": 3.8, "Q03": 4.5, "Q04": 4.4, "Q05": 4.5, "Q06": 4.3, "Q07": 4.4, "Q08": 4.2, "Q09": 4.35, "Q10": 4.4}; extra = {"DENTAL": {"D01": 4.2, "D02": 3.9}, "FAMILY": {"M01": 4.4, "M02": 4.1}, "VISIT": {"S01": 4.4, "S02": 4.25}}
    d = sv[sv.CompletedDate.notna()]; w_ = room_wait[d.index]; mood = rng.normal(0, .35, len(d)); rows = []
    for q in [*core, "D01", "D02", "M01", "M02", "S01", "S02"]:
        sel = np.ones(len(d), bool) if q in core else (d.SurveyCode.map(lambda z: q in extra[z])).to_numpy(); mu = core.get(q) or next(e[q] for e in extra.values() if q in e)
        y = np.clip(np.round(mu + mood - (.026 * (w_ - 26) if q == "Q02" else 0) - (.02 * (d.ServiceCode == "DENTAL") * 25 if q == "Q01" else 0) + rng.normal(0, .75, len(d))), 1, 5); sel &= rng.random(len(d)) < .965
        rows.append(pd.DataFrame({"InvitationCode": d.InvitationCode, "QuestionCode": q, "Score": y.astype(int)})[sel])
    an = pd.concat(rows).sort_values(["InvitationCode", "QuestionCode"]).reset_index(drop=True); an.insert(0, "AnswerCode", [f"AN{i + 1:07d}" for i in range(len(an))]); an["AnsweredDate"] = an.InvitationCode.map(sv.set_index("InvitationCode").CompletedDate); T["SurveyAnswer"] = an

    # Workforce, supplies, interfaces, funding -----------------------------------------
    mon = pd.date_range(START, END, freq="MS"); rows = []
    roles = {"Clinician": 6, "Registered nurse": 7, "Medical assistant": 8, "Disease intervention specialist": 5, "Dental team": 4, "Behavioral health": 3, "Front desk": 5, "Community health worker": 4}
    for f, z in zip(SITES, (1.0, .85, .3, .35)):
        for role, b in roles.items():
            if (role == "Dental team" and f in ("F06", "F10")): continue
            bud = round(b * z * 2) / 2; vac_ = .22 if role in ("Registered nurse", "Dental team") else .10
            for q in mon:
                fil = round(max(.5, bud * (1 - np.clip(rng.normal(vac_, .05), 0, .5))) * 2) / 2; pe = max(1, int(np.ceil(fil)))
                rows.append([f, role, q, bud, min(fil, bud), round(max(0, (bud - fil) * 38 + rng.normal(6, 4)), 1), pe, rng.binomial(pe, .92)])
    T["Staffing"] = pd.DataFrame(rows, columns=["FacilityCode", "StaffRole", "MonthStart", "BudgetedFTE", "FilledFTE", "OvertimeHours", "TrainingDue", "TrainingDone"]); rows = []
    for f, z in zip(SITES[:3], (1.0, .85, .3)):
        for item, b in {"Benzathine penicillin doses": 40, "Rapid HIV tests": 260, "Condoms, cases": 30, "Naloxone kits": 70, "Hepatitis B vaccine doses": 45, "Mpox vaccine doses": 35, "Dental sealant kits": 25}.items():
            for q in mon:
                us = rng.poisson(b * z); o = TRUTH["penicillin_stockout"]; so = item.startswith("Benz") and f == o["site"] and str(q.date()) == o["month"]; rows.append([f, item, q, us, 0 if so else int(us * rng.uniform(.6, 1.9)), 11 if so else int(rng.random() < .02) * int(rng.integers(1, 4))])
    T["Supply"] = pd.DataFrame(rows, columns=["FacilityCode", "ItemName", "MonthStart", "UnitsUsed", "UnitsOnHand", "DaysOutOfStock"]); rows = []
    for name, (vol, rej, delay) in {"Laboratory results": (260, .012, 14), "Electronic case reports": (32, .03, 25), "Immunization registry": (70, .02, 40), "Health information exchange": (210, .015, 20), "Dental record system": (45, .025, 60), "Claims and eligibility": (150, .035, 90), "Patient survey platform": (30, .008, 180)}.items():
        for q in days:
            ex = rng.poisson(vol); down = name == "Laboratory results" and TRUTH["lab_interface_outage"][0] <= str(q.date()) <= TRUTH["lab_interface_outage"][1]; rc = 0 if down else rng.binomial(ex, .996); rows.append([name, q, ex, rc, rng.binomial(rc, 1 - rej), np.nan if down else round(rng.gamma(6, delay / 6), 1)])
    T["InterfaceDay"] = pd.DataFrame(rows, columns=["InterfaceName", "MessageDate", "MessagesExpected", "MessagesReceived", "MessagesAccepted", "AverageDelayMinutes"]); rows = []
    for name, (b, sp) in {"Sexual health prevention": (92000, .97), "HIV care and support": (121000, .95), "Family planning": (54000, .99), "Maternal and child health": (63000, .93), "Oral health": (47000, .82), "Behavioral health and harm reduction": (38000, 1.04)}.items():
        for q in mon: rows.append([name, q, b, round(b * rng.normal(sp, .05), 2)])
    T["Funding"] = pd.DataFrame(rows, columns=["FundName", "MonthStart", "BudgetAmount", "SpentAmount"])
    for k_, c, pre in (("Staffing", "StaffingCode", "SF"), ("Supply", "SupplyCode", "SU"), ("InterfaceDay", "InterfaceDayCode", "IF"), ("Funding", "FundingCode", "FN")):
        T[k_].insert(0, c, [f"{pre}{i + 1:05d}" for i in range(len(T[k_]))])

    # Seed defects, one per row at most, and write ---------------------------------------
    first_date = {"Appointment": "RequestedDate", "InfectionTest": "CollectedDate", "Prevention": "AssessedDate", "HivCare": "DiagnosisDate", "PartnerService": "AssignedDate", "Reproductive": "VisitDate", "Pregnancy": "FirstContactDate", "ChildHealth": "VisitDate", "Dental": "VisitDate",
                  "Immunization": "DoseDate", "Screening": "ScreenedDate", "SurveyInvitation": "SentWeek", "Staffing": "MonthStart", "Supply": "MonthStart", "InterfaceDay": "MessageDate", "Funding": "MonthStart"}
    log, lost = [], set(); folder = out / "raw" / "clinic_101"; folder.mkdir(parents=True, exist_ok=True)
    for name, df in T.items():
        df = df.reset_index(drop=True).copy()
        for c in df:
            if pd.api.types.is_datetime64_any_dtype(df[c]): df[c] = df[c].dt.strftime("%Y-%m-%d %H:%M:%S" if c.endswith("At") else "%Y-%m-%d")
            elif pd.api.types.is_float_dtype(df[c]) and (df[c].dropna() % 1 == 0).all() and not c.endswith(("FTE", "Amount", "Hours", "Minutes")): df[c] = df[c].astype("Int64")
        df = df.astype(object); df.insert(0, "RecordSeq", range(1, len(df) + 1)); free = np.ones(len(df), bool); code = df.columns[1]
        if name == "SurveyAnswer":
            o = df.InvitationCode.isin(lost).to_numpy(); free &= ~o; log += [[name, "CLN-08", q, b] for q, b in zip(df.RecordSeq[o], df[code][o])]

        def hit(rule, col, value, num, where=None):
            pool = np.flatnonzero(free if where is None else free & where); ix = rng.choice(pool, min(num, len(pool)), replace=False); free[ix] = False
            df.loc[ix, col] = value; log.extend([[name, rule, q, b] for q, b in zip(df.RecordSeq[ix], df[code][ix])]); return ix
        size = max(2, len(df) // 900)
        dupes = df.loc[rng.choice(len(df), size, replace=False)].copy(); free[dupes.index] = False
        if "PatientCode" in df and name != "Patient": hit("CLN-02", "PatientCode", "WEL999999", size)
        if "FacilityCode" in df and name not in ("Staffing", "Supply"): bad = hit("CLN-03", "FacilityCode", "F99", max(2, size // 2)); lost |= set(df[code][bad]) if name == "SurveyInvitation" else set()
        if name in first_date and name not in ("Staffing", "Supply", "Funding"): bad = hit("CLN-04", first_date[name], "2035-02-30", max(2, size // 2)); lost |= set(df[code][bad]) if name == "SurveyInvitation" else set()
        if name == "Appointment": hit("CLN-05", "SeenAt", "2024-01-01 00:05:00", size, (df.AppointmentStatus == "Completed").to_numpy() & (df.ScheduledAt > "2024-02").to_numpy())
        if name == "SurveyAnswer": hit("CLN-06", "Score", 9, size)
        if name == "InfectionTest": hit("CLN-07", "ResultDate", "2023-12-15", size)
        if name == "Patient": hit("CLN-09", "BirthDate", "unknown", 20); hit("CLN-10", "AreaCode", "ZZ-000", 15)
        dupes["RecordSeq"] = range(len(df) + 1, len(df) + len(dupes) + 1); log += [[name, "CLN-01", q, b] for q, b in zip(dupes.RecordSeq, dupes[code])]
        df = pd.concat([df, dupes]); df.to_csv(folder / f"{name.lower()}.csv", index=False, lineterminator="\n", encoding="ascii"); print(f"{len(df):>8,} rows  {name}")
    (out / "answer_key").mkdir(parents=True, exist_ok=True)
    pd.DataFrame(log, columns=["EntityName", "RuleCode", "RecordSeq", "BusinessKey"]).to_csv(out / "answer_key/clinic_defects.csv", index=False, lineterminator="\n")
    (out / "answer_key/clinic_ground_truth.json").write_text(json.dumps({"seed": a.seed, **TRUTH}, indent=2) + "\n"); print(len(log), "seeded defects")


if __name__ == "__main__":
    main()
