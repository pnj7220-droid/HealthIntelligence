"""Scheduled report delivery without SSRS.

Reads rpt.ReportSubscription, runs each report through rpt.usp_RunReport, and saves
formatted Excel or CSV files into a dated folder.

  Against SQL Server (needs pyodbc and the Microsoft ODBC driver):
    set HI360_ODBC to a connection string, for example
      Driver={ODBC Driver 18 for SQL Server};Server=localhost;Database=HealthIntelligence360;Trusted_Connection=yes;TrustServerCertificate=yes
    python python/report_runner.py --frequency Monthly

  Without SQL Server (runs the same report SQL through tsql_harness.py):
    python python/report_runner.py --frequency Monthly --as-of 2026-12-01 --offline

Email is deliberately not automated. Point --out at a secured shared folder, or add
Database Mail once your organization has approved recipients and content.
"""
from __future__ import annotations

import argparse
import csv
import datetime as dt
import os
import re
import sys
from decimal import Decimal
from pathlib import Path

from openpyxl import Workbook
from openpyxl.styles import Alignment, Font, PatternFill
from openpyxl.utils import get_column_letter


class SqlServerSource:
    def __init__(self):
        conn = os.environ.get("HI360_ODBC")
        if not conn:
            sys.exit("Set the HI360_ODBC environment variable to your connection string first.")
        import pyodbc  # imported here so offline use does not need it
        self.con = pyodbc.connect(conn, autocommit=True)

    def _rows(self, sql, *args):
        cur = self.con.cursor().execute(sql, *args)
        while cur.description is None and cur.nextset():
            pass
        cols, rows = [c[0] for c in cur.description], [list(r) for r in cur.fetchall()]
        while cur.nextset():  # let the procedure finish, so its log row is closed
            pass
        return cols, rows

    def subscriptions(self, frequency, as_of):
        cols, rows = self._rows("EXEC rpt.usp_GetSubscriptions @Frequency = ?, @AsOfDate = ?", frequency, as_of)
        return [dict(zip(cols, r)) for r in rows]

    def report(self, s):
        return self._rows("EXEC rpt.usp_RunReport @ReportCode = ?, @StartDate = ?, @EndDate = ?, @FacilityCode = ?, @ConditionCode = ?",
                          s["ReportCode"], s["StartDate"], s["EndDate"], s["FacilityCode"], s["ConditionCode"])


class OfflineSource:
    def __init__(self):
        from tsql_harness import build
        self.w = build(clinic=True)

    def subscriptions(self, frequency, as_of):
        month_start = as_of.replace(day=1)
        body = re.search(r"(SELECT s\.SubscriptionId.*?);", self.w.procs["rpt.usp_GetSubscriptions"], flags=re.S).group(1)
        d = self.w.run(body, {"MonthStart": month_start, "PriorMonthEnd": month_start - dt.timedelta(days=1), "Frequency": frequency}).df()
        rows = d.astype(object).where(d.notna(), None).to_dict("records")
        for r in rows:
            r["StartDate"], r["EndDate"] = (str(r[k])[:10] for k in ("StartDate", "EndDate"))
        return rows

    def report(self, s):
        proc = self.w.con.execute("SELECT ProcedureName FROM rpt.ReportCatalog WHERE ReportCode = ?", [s["ReportCode"]]).fetchone()[0]
        d = self.w.report(proc, s["StartDate"], s["EndDate"], s["FacilityCode"], s["ConditionCode"])
        return list(d.columns), d.astype(object).where(d.notna(), None).values.tolist()


def tidy(v):
    if isinstance(v, Decimal):
        v = float(v)
    if hasattr(v, "to_pydatetime"):
        v = v.to_pydatetime()
    if isinstance(v, dt.datetime) and v.time() == dt.time():
        v = v.date()
    if hasattr(v, "item"):
        v = v.item()
    return int(v) if isinstance(v, float) and v.is_integer() else v


def label(name):
    """AgeAdjustedRatePer100k > Age Adjusted Rate Per 100k"""
    return re.sub(r"(?<=[a-z])(?=[A-Z0-9])", " ", name).replace("Pct", "%").replace("  ", " ")


def write_xlsx(path, title, s, cols, rows):
    wb = Workbook(); ws = wb.active; ws.title = "Report"
    ws["A1"] = title; ws["A1"].font = Font(size=16, bold=True, color="1F3A4D")
    ws["A2"] = f"Reporting period {s['StartDate']} to {s['EndDate']}   |   Facility: {s['FacilityCode'] or 'All'}   |   Condition: {s['ConditionCode'] or 'All'}"
    ws["A3"] = "Synthetic demonstration data. Blank cells with Is Suppressed = 1 protect counts from 1 to 10."
    for c in ("A2", "A3"):
        ws[c].font = Font(color="5B6B73")
    for j, c in enumerate(cols, 1):
        h = ws.cell(5, j, label(c)); h.font = Font(bold=True, color="FFFFFF"); h.fill = PatternFill("solid", fgColor="1F3A4D")
        h.alignment = Alignment(wrap_text=True, vertical="center")
    ws.row_dimensions[5].height = 32
    for i, r in enumerate(rows, 6):
        for j, v in enumerate(r, 1):
            cell = ws.cell(i, j, v)
            if isinstance(v, dt.date):
                cell.number_format = "yyyy-mm-dd"
            elif isinstance(v, (int, float)) and "Year" not in cols[j - 1] and "Week" not in cols[j - 1]:
                cell.number_format = "#,##0" if isinstance(v, int) and not re.search("Pct|CI|Rate|Mean", cols[j - 1]) else "#,##0.0#"
    for j, c in enumerate(cols, 1):
        width = max([len(w) for w in label(c).split()] + [len(str(r[j - 1])) for r in rows[:400] if r[j - 1] is not None] + [8])
        ws.column_dimensions[get_column_letter(j)].width = min(width + 3, 46)
    ws.freeze_panes = "A6"
    if rows:
        ws.auto_filter.ref = f"A5:{get_column_letter(len(cols))}{5 + len(rows)}"
    ws.page_setup.orientation = "landscape"; ws.page_setup.fitToWidth = 1; ws.page_setup.fitToHeight = 0
    ws.sheet_properties.pageSetUpPr.fitToPage = True; ws.print_title_rows = "5:5"
    wb.save(path)


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--frequency", choices=["Weekly", "Monthly", "Quarterly"], required=True)
    ap.add_argument("--as-of", type=dt.date.fromisoformat, default=dt.date.today())
    ap.add_argument("--out", default="report_output")
    ap.add_argument("--offline", action="store_true")
    a = ap.parse_args(argv)
    src = OfflineSource() if a.offline else SqlServerSource()
    folder = Path(a.out) / f"{a.as_of:%Y-%m-%d}_{a.frequency.lower()}"
    folder.mkdir(parents=True, exist_ok=True)
    failures = 0
    for s in src.subscriptions(a.frequency, a.as_of):
        path = folder / f"{re.sub(r'[^a-z0-9]+', '_', s['SubscriptionName'].lower())}.{s['OutputFormat']}"
        try:  # one broken report must not stop the others
            cols, rows = src.report(s)
            rows = [[tidy(v) for v in r] for r in rows]
            if s["OutputFormat"] == "xlsx":
                write_xlsx(path, s["ReportTitle"], s, cols, rows)
            else:
                with open(path, "w", newline="", encoding="utf-8-sig") as f:
                    csv.writer(f).writerows([cols, *rows])
            print(f"OK      {len(rows):>5} rows  {path}")
        except Exception as e:
            failures += 1
            print(f"FAILED  {s['SubscriptionName']}: {e}", file=sys.stderr)
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
