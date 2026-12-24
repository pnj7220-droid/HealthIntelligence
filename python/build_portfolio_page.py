"""Builds docs/index.html, a self-contained page for GitHub Pages. Every number on it is read from project output.

Usage: python python/build_portfolio_page.py   (after the exports and both statistics scripts)
"""
import json
from pathlib import Path

import numpy as np
import pandas as pd
from statsmodels.stats.proportion import proportion_confint

ROOT = Path(__file__).resolve().parents[1]
D = ROOT / "data/dashboard_ready"


def main():
    geo = json.loads((ROOT / "data/gis/veridia_areas.geojson").read_text())
    rates = pd.read_csv(D / "tableau/area_rates.csv")
    r = rates[(rates.ConditionName == "Type 2 diabetes mellitus") & (rates.ReportYear == 2025)].set_index("AreaCode")
    areas = [{"name": f["properties"]["AreaName"], "region": f["properties"]["RegionName"], "ring": f["geometry"]["coordinates"][0],
              "rate": float(r.AgeAdjustedRatePer100k[f["id"]]), "lo": float(r.LowerCI[f["id"]]), "hi": float(r.UpperCI[f["id"]]), "q": int(r.DeprivationQuintile[f["id"]])} for f in geo["features"]]

    s = pd.read_csv(D / "tableau/surveillance_monthly.csv").groupby(["ConditionName", "MonthStart"])[["TotalTests", "PositiveTests"]].sum().reset_index()
    lo, hi = proportion_confint(s.PositiveTests, s.TotalTests, method="wilson")
    hide = s.PositiveTests.between(1, 10) | (s.TotalTests - s.PositiveTests).between(1, 10)
    s["p"], s["lo"], s["hi"] = (np.where(hide, np.nan, 100 * v).round(1) for v in (s.PositiveTests / s.TotalTests, lo, hi))
    n = lambda v: None if pd.isna(v) else float(v)
    series = {c: [[m, int(t), n(p), n(a), n(b)] for m, t, p, a, b in zip(g.MonthStart, g.TotalTests, g.p, g.lo, g.hi)] for c, g in s.groupby("ConditionName")}

    f = pd.read_csv(D / "tableau/referral_linkage.csv")
    f = f[(f.HasNinetyDaysFollowUp == 1) & (f.ReferralStatus != "Needs review")]
    f["nav"] = f.FacilityCode.isin(["F02", "F05", "F08"]); f["post"] = f.ReferralDate >= "2025-01-01"; f["k"] = f.DaysToLinkage <= 30
    link = [[("Navigation sites" if a else "Other sites"), ("From January 2025" if b else "Before January 2025"), int(len(g)), round(100 * g.k.mean(), 1)] for (a, b), g in f.groupby(["nav", "post"])]

    e = pd.read_csv(D / "tableau/facility_monthly.csv").groupby("FacilityName")[["WaitMinutesTotal", "Encounters"]].sum()
    waits = sorted([[k, round(v.WaitMinutesTotal / v.Encounters, 1), int(v.Encounters)] for k, v in e.iterrows()], key=lambda x: -x[1])

    est = pd.read_csv(ROOT / "results/python_estimates.csv")
    names = pd.read_csv(D / "powerbi/DimCondition.csv").set_index("ConditionCode").ConditionName
    forest = [[names.get(t.term, "Navigation program (hazard ratio)"), t.exp_estimate, t.exp_low, t.exp_high, float(np.exp(t.built_in_value))]
              for t in est.itertuples() if "trend" not in t.term]
    q = pd.read_csv(D / "powerbi/DataQuality.csv")
    q = q[(q.BatchId == 2) & (q.RuleStatus == "Breach")].sort_values("FailureRatePct", ascending=False)
    dq = q[["RuleCode", "RuleName", "RecordsTested", "RecordsFailed", "FailureRatePct", "ThresholdPct", "Severity"]].round(2).values.tolist()
    data = dict(areas=areas, series=series, link=link, waits=waits, forest=[[a] + [round(float(x), 3) for x in b] for a, *b in forest], dq=dq)
    html = (ROOT / "python/portfolio_template.html").read_text(encoding="utf-8").replace("/*DATA*/", json.dumps(data, separators=(",", ":")))
    (ROOT / "docs/index.html").write_text(html, encoding="utf-8")
    print("docs/index.html written,", len(html) // 1024, "KB")


if __name__ == "__main__":
    main()
