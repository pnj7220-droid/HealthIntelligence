"""Exports every Sexual Health and Wellness report to CSV, for the dashboards.

Values come from sql/13_clinic_reports.sql, run through tsql_harness.py, with small
counts already withheld. Usage:  python python/export_clinic_reports.py
"""
import re

import pandas as pd

from tsql_harness import ROOT, build

OUT = ROOT / "data" / "dashboard_ready" / "clinic"
LONG = {"CLINIC_REPEAT_INFECTION", "CLINIC_IMMUNIZATION", "CLINIC_STRATEGIC_TREND", "CLINIC_SUPPLY", "CLINIC_HIV_LINKAGE", "CLINIC_PARTNER_SERVICES", "CLINIC_FUNDING"}  # need more than 12 months


def tidy(d):
    for c in d.columns:
        if pd.api.types.is_datetime64_any_dtype(d[c]): d[c] = d[c].dt.strftime("%Y-%m-%d")
        elif pd.api.types.is_float_dtype(d[c]): d[c] = d[c].astype("Int64") if (d[c].dropna() % 1 == 0).all() else d[c].round(2)
    return d


def main():
    w = build(clinic=True); OUT.mkdir(parents=True, exist_ok=True)
    for code, proc in w.con.execute("SELECT ReportCode, ProcedureName FROM rpt.ReportCatalog WHERE ReportCode LIKE 'CLINIC%' ORDER BY 1").fetchall():
        start = "2024-01-01" if code in LONG else "2025-12-01"
        parts = []
        for site, name in [(None, "All sites")] + w.con.execute("SELECT FacilityCode, FacilityName FROM dw.DimFacility WHERE FacilityCode IN ('F04','F06','F08','F10') ORDER BY 1").fetchall():
            d = w.report(proc, start, "2026-11-30", facility=site); d.insert(0, "Site", name); parts.append(d)
            if not re.search("@FacilityCode IS NULL", w.procs["rpt." + proc]): break      # network-wide report
        d = pd.concat([p for p in parts if len(p)], ignore_index=True); d.insert(1, "PeriodStart", start); d.insert(2, "PeriodEnd", "2026-11-30")
        tidy(d).to_csv(OUT / f"{code.lower()}.csv", index=False, lineterminator="\n"); print(f"{len(d):>5} rows  {code.lower()}.csv")
    m = w.con.execute("""SELECT f.FacilityCode, s.ServiceName, s.ProgramGroup, date_trunc('month', x.RequestedDate)::date AS MonthStart, COUNT(*)::int Requests, SUM(DATE_DIFF('day', x.RequestedDate, x.ScheduledAt))::int TotalDaysToVisit,
        SUM(CASE WHEN x.AppointmentStatus = 'Completed' THEN 1 ELSE 0 END)::int Completed, SUM(CASE WHEN x.AppointmentStatus = 'No show' THEN 1 ELSE 0 END)::int NoShows
        FROM clinic.Appointment x JOIN clinic.Service s USING (ServiceKey) JOIN dw.DimFacility f ON f.FacilityKey = x.FacilityKey GROUP BY ALL ORDER BY 1, 2, 4""").df()
    tidy(m).to_csv(OUT / "appointments_monthly.csv", index=False, lineterminator="\n")


if __name__ == "__main__":
    main()
