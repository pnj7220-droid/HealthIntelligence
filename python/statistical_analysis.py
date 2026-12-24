"""Statistical analyses with results checked against the effects built into the data.

Usage:  python python/statistical_analysis.py      (after export_dashboard_data.py)
Writes: results/python_estimates.csv, results/forecast.csv, results/statistical_summary.json
"""
import json
import warnings
from pathlib import Path

import numpy as np
import pandas as pd
import statsmodels.api as sm
import statsmodels.formula.api as smf
from scipy import stats
from statsmodels.tsa.holtwinters import ExponentialSmoothing

ROOT = Path(__file__).resolve().parents[1]
D = ROOT / "data" / "dashboard_ready"
R = ROOT / "results"
TRUTH = json.loads((ROOT / "data/answer_key/ground_truth.json").read_text())
rows = []


def add(analysis, term, est, se, truth=None, scale="log odds"):
    lo, hi = est - 1.96 * se, est + 1.96 * se
    rows.append(dict(analysis=analysis, term=term, scale=scale, estimate=est, std_error=se, ci_low=lo, ci_high=hi,
                     exp_estimate=np.exp(est), exp_low=np.exp(lo), exp_high=np.exp(hi), built_in_value=truth,
                     interval_contains_truth=None if truth is None else bool(lo <= truth <= hi)))


def test_level():
    t = pd.read_csv(D / "statistics/test_level.csv", parse_dates=["CollectionDate"])
    doy = 2 * np.pi * (t.CollectionDate.dt.dayofyear - 25) / 365.25
    return t.assign(q=t.DeprivationQuintile - 3, age10=(t.AgeYears - 45) / 10, cosine=np.cos(doy), sine=np.sin(doy),
                    outbreak=((t.CollectionDate >= TRUTH["outbreak"]["start"]) & (t.CollectionDate <= TRUTH["outbreak"]["end"])
                              & (t.ConditionCode == "FLU") & t.AreaCode.isin(north())).astype(int))


def north():
    g = pd.read_csv(D / "powerbi/DimGeography.csv")
    return set(g[g.RegionName == TRUTH["outbreak"]["region"]].AreaCode)


def positivity_models(t):
    """1. Logistic regression per condition, standard errors clustered on person."""
    for code, d in t.groupby("ConditionCode"):
        f = "Positive ~ q + age10 + cosine + sine" + (" + outbreak" if code == "FLU" else "")
        m = smf.glm(f, d, family=sm.families.Binomial()).fit(cov_type="cluster", cov_kwds={"groups": d.PersonId})
        add("Positivity by deprivation", code, m.params["q"], m.bse["q"], TRUTH["deprivation_log_odds_per_quintile"][code])


def null_check(t):
    """2. A deliberate negative control: race and ethnicity has no built in effect."""
    d = t[t.RaceEthnicity != "Unknown"]
    base = "Positive ~ C(ConditionCode) * (q + age10 + cosine) + outbreak"
    m0 = smf.glm(base, d, family=sm.families.Binomial()).fit()
    m1 = smf.glm(base + " + C(RaceEthnicity)", d, family=sm.families.Binomial()).fit()
    lr, df = 2 * (m1.llf - m0.llf), int(m1.df_model - m0.df_model)
    return {"likelihood_ratio": round(lr, 2), "df": df, "p_value": round(float(stats.chi2.sf(lr, df)), 3)}


def navigation_program():
    """3. Difference in differences Cox model for the patient navigation program."""
    r = pd.read_csv(D / "statistics/referral_survival.csv", parse_dates=["ReferralDate"])
    nav = TRUTH["navigation_program"]
    r["site"] = r.FacilityCode.isin(nav["facilities"]).astype(int)
    r["post"] = (r.ReferralDate >= nav["start"]).astype(int)
    r["site_post"] = r.site * r.post
    m = sm.PHReg(r.FollowUpDays, r[["site", "post", "site_post"]], status=r.Linked, strata=r.ConditionCode, ties="efron").fit()
    add("Navigation program", "hazard ratio, site by period", m.params[2], m.bse[2], np.log(nav["linkage_hazard_ratio"]), "log hazard")
    # Pre period trend check: did the two groups already differ in direction before launch?
    pre = r[r.post == 0].copy()
    pre["years"] = (pre.ReferralDate - pd.Timestamp("2022-01-01")).dt.days / 365.25
    pre["site_years"] = pre.site * pre.years
    p = sm.PHReg(pre.FollowUpDays, pre[["site", "years", "site_years"]], status=pre.Linked, strata=pre.ConditionCode, ties="efron").fit()
    add("Navigation program", "pre period trend difference per year", p.params[2], p.bse[2], 0.0, "log hazard")


def moran():
    """4. Global Moran's I on age adjusted diabetes rates, 9,999 permutations."""
    a = pd.read_csv(D / "tableau/area_rates.csv")
    a = a[(a.ConditionName == "Type 2 diabetes mellitus") & (a.ReportYear == 2025)].set_index("AreaCode")
    g = pd.read_csv(D / "powerbi/DimGeography.csv").set_index("AreaCode").loc[a.index]
    xy = g[["CentroidLongitude", "CentroidLatitude"]].to_numpy()
    dist = np.sqrt(((xy[:, None] - xy[None]) ** 2).sum(2))
    w = ((dist > 0) & (dist < 0.34)).astype(float)
    w /= w.sum(1, keepdims=True)
    y = a.AgeAdjustedRatePer100k.to_numpy(float)
    if np.isnan(y).any():
        raise ValueError("A suppressed rate would bias Moran's I")
    z = y - y.mean()
    stat = lambda v: len(v) / w.sum() * (v @ w @ v) / (v @ v)
    rng = np.random.default_rng(2025)
    null = np.array([stat(rng.permutation(z)) for _ in range(9999)])
    return {"areas": len(y), "moran_i": round(stat(z), 3), "expected_if_random": round(-1 / (len(y) - 1), 3),
            "p_value": round((1 + (null >= stat(z)).sum()) / 10000, 4)}


def forecast():
    """5. Monthly encounters: train to October 2025, test on the next 12 months, compare with a naive rule."""
    e = pd.read_csv(D / "statistics/daily_encounters.csv", parse_dates=["EncounterDate"]).set_index("EncounterDate").Encounters
    m = e.resample("MS").sum().loc["2022-01":"2026-10"]
    train, test = m[:-12], m[-12:]
    fit = ExponentialSmoothing(train, trend="add", seasonal="add", seasonal_periods=12, initialization_method="estimated").fit()
    pred = fit.forecast(12)
    naive = pd.Series(train[-12:].to_numpy(), index=test.index)
    out = pd.DataFrame({"actual": test, "holt_winters": pred.round(0), "same_month_last_year": naive})
    out.index.name = "month"; out.to_csv(R / "forecast.csv", lineterminator="\n")
    mape = lambda p: round(float((abs(p - test) / test).mean() * 100), 2)
    return {"holt_winters_mape_pct": mape(pred), "naive_mape_pct": mape(naive)}


def main():
    R.mkdir(exist_ok=True)
    warnings.filterwarnings("ignore")
    t = test_level()
    positivity_models(t); navigation_program()
    pd.DataFrame(rows).round(5).to_csv(R / "python_estimates.csv", index=False, lineterminator="\n")
    summary = {"negative_control_race_ethnicity": null_check(t), "moran_diabetes_2025": moran(), "forecast": forecast(),
               "tests_analyzed": len(t)}
    (R / "statistical_summary.json").write_text(json.dumps(summary, indent=2) + "\n")
    print(pd.DataFrame(rows)[["analysis", "term", "exp_estimate", "exp_low", "exp_high", "built_in_value", "interval_contains_truth"]].round(3).to_string(index=False))
    print(json.dumps(summary, indent=2))


if __name__ == "__main__":
    main()
