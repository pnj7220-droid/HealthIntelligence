"""Builds docs/clinic.html from data/dashboard_ready/clinic. Usage: python python/build_clinic_page.py"""
import json
from pathlib import Path

import pandas as pd

ROOT = Path(__file__).resolve().parents[1]
C = ROOT / "data/dashboard_ready/clinic"


def main():
    data = {}
    for f in sorted(C.glob("clinic_*.csv")):
        d = pd.read_csv(f).drop(columns=["PeriodStart", "PeriodEnd"])
        data[f.stem[7:]] = {"c": list(d.columns), "r": json.loads(d.to_json(orient="values"))}
    html = (ROOT / "python/clinic_template.html").read_text(encoding="utf-8").replace("/*DATA*/", json.dumps(data, separators=(",", ":")))
    (ROOT / "docs/clinic.html").write_text(html, encoding="utf-8")
    print("docs/clinic.html written,", len(html) // 1024, "KB")


if __name__ == "__main__":
    main()
