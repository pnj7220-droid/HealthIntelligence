"""Runs the logic of the project's T-SQL files on DuckDB, an open source engine.

Why it exists: it lets anyone check the ETL rules, views, reports and queries
without SQL Server. The .sql files are the single source: this module reads them,
translates each statement with sqlglot, and executes it. No logic is retyped here.

What it does NOT prove: SQL Server behavior itself. Transactions, TRY/CATCH, BULK
INSERT, permissions, row level security, dynamic SQL and the approval procedure
are not executed. sql/10_validation_tests.sql covers those on a real server.
"""
from __future__ import annotations

import re
from pathlib import Path

import duckdb
import sqlglot
from sqlglot import exp

ROOT = Path(__file__).resolve().parents[1]
STAGING = ["Geography", "Facility", "Provider", "Condition", "Population", "Patient",
           "Encounter", "Laboratory", "Diagnosis", "Referral", "Treatment"]
TYPE_FIXES = [(r"\bIDENTITY\s*\(1,\s*1\)", "/*IDENTITY*/"), (r"\bsysname\b", "varchar(128)"),
              (r"\bnvarchar\s*\(max\)", "varchar"), (r"\bnvarchar\b", "varchar")]


def strip_comments(sql: str) -> str:
    return re.sub(r"--[^\n]*", "", re.sub(r"/\*.*?\*/", "", sql, flags=re.S))


def batches(path: Path) -> list[str]:
    return [b.strip() for b in re.split(r"(?im)^\s*GO\s*$", strip_comments(path.read_text())) if b.strip()]


def split_statements(sql: str) -> list[str]:
    parts, cur, quoted = [], "", False
    for ch in sql:
        if ch == "'":
            quoted = not quoted
        if ch == ";" and not quoted:
            parts.append(cur.strip()); cur = ""
        else:
            cur += ch
    parts.append(cur.strip())
    return [p for p in parts if p]


def translate(sql: str) -> str:
    """One T-SQL statement to DuckDB SQL."""
    sql = re.sub(r"\bSYSUTCDATETIME\(\)|\bSYSDATETIME\(\)", "CURRENT_TIMESTAMP", sql, flags=re.I)
    sql = re.sub(r"'((?:19|20|99)\d\d)([01]\d)([0-3]\d)'", r"'\1-\2-\3'", sql)  # '20260131' style literals
    sql = re.sub(r"\bAS bit\b", "AS int", sql, flags=re.I)  # DuckDB BIT is a bit string, not 0 or 1
    tree = sqlglot.parse_one(sql, read="tsql")
    if isinstance(tree, exp.Update) and tree.args.get("from_") is not None:
        return _translate_update(tree)
    return tree.sql(dialect="duckdb")


def _translate_update(tree: exp.Update) -> str:
    # UPDATE t SET ... FROM real AS t INNER JOIN src AS s ON cond WHERE ...  (T-SQL form)
    # UPDATE real AS t SET ... FROM src AS s WHERE cond AND ...              (DuckDB form)
    target = tree.args["from_"].this
    joins = target.args.pop("joins", None) or tree.args["from_"].args.pop("joins", None) or []
    if len(joins) != 1:
        raise ValueError("Expected exactly one join in UPDATE ... FROM")
    sets = ", ".join(f"{e.this.name} = {e.expression.sql(dialect='duckdb')}" for e in tree.expressions)
    cond = joins[0].args["on"].sql(dialect="duckdb")
    where = tree.args.get("where")
    if where:
        cond = f"({cond}) AND ({where.this.sql(dialect='duckdb')})"
    return f"UPDATE {target.sql(dialect='duckdb')} SET {sets} FROM {joins[0].this.sql(dialect='duckdb')} WHERE {cond}"


class Warehouse:
    def __init__(self):
        self.con = duckdb.connect()
        self.con.execute("SET integer_division = true")  # match SQL Server: 7 / 2 = 3
        self.con.execute("SET threads = 2")
        self.executed = 0
        self.procs: dict[str, str] = {}
        self.audit: list[tuple] = []

    # ---- deployment ------------------------------------------------------
    def deploy(self):
        for s in ("stg", "ref", "dw", "audit", "gov", "rpt", "ops", "etl"):
            self.con.execute(f"CREATE SCHEMA {s}")
        self._tables(ROOT / "sql/02_schemas_and_tables.sql")
        self._reference(ROOT / "sql/03_reference_data.sql")
        self._views(ROOT / "sql/04_staging_load.sql")
        self._procs(ROOT / "sql/05_etl_procedures.sql")
        self._views(ROOT / "sql/06_reporting_views.sql")
        self._tables(ROOT / "sql/07_ssrs_replacement.sql")
        self._reference(ROOT / "sql/07_ssrs_replacement.sql")
        self._procs(ROOT / "sql/07_ssrs_replacement.sql")
        self._tables(ROOT / "sql/08_supervision_workflow.sql")
        self._reference(ROOT / "sql/08_supervision_workflow.sql")
        self._views(ROOT / "sql/08_supervision_workflow.sql")

    def _tables(self, path):
        for b in batches(path):
            m = re.search(r"CREATE TABLE.*", b, flags=re.S)
            if not m:
                continue
            ddl = m.group(0).rstrip(";")
            name = re.search(r"CREATE TABLE\s+(\S+)", ddl).group(1)
            for pat, rep in TYPE_FIXES:
                ddl = re.sub(pat, rep, ddl, flags=re.I)
            ident = re.search(r"(\w+)\s+(int|bigint)\s*/\*IDENTITY\*/", ddl)
            # Keep column names, types, NOT NULL, keys and checks. Foreign keys are tested separately.
            ddl = re.sub(r"\s*CONSTRAINT\s+\w+\s+REFERENCES\s+\S+\s*\(\w+\)", "", ddl)
            ddl = re.sub(r"CONSTRAINT\s+\w+\s+DEFAULT\s*\((ORIGINAL_LOGIN\(\))\)", "DEFAULT 'tester'", ddl)
            ddl = re.sub(r"CONSTRAINT\s+\w+\s+DEFAULT\s*\(SYSUTCDATETIME\(\)\)", "DEFAULT (now()::timestamp)", ddl)
            ddl = re.sub(r"CONSTRAINT\s+\w+\s+(DEFAULT|PRIMARY KEY|UNIQUE|CHECK)", r"\1", ddl)
            ddl = re.sub(r"\bDEFAULT\s*\((\d+|'[^']*')\)", r"DEFAULT \1", ddl)
            ddl = re.sub(r"datetime2\(\d\)", "timestamp", ddl)
            ddl = re.sub(r"\bbit\b", "integer", ddl)
            if ident:
                seq = "seq_" + name.replace(".", "_")
                self.con.execute(f"CREATE SEQUENCE {seq}")
                ddl = ddl.replace("/*IDENTITY*/", f"DEFAULT nextval('{seq}')")
            self.con.execute(ddl)
            self.executed += 1

    def _reference(self, path):
        for b in batches(path):
            if re.search(r"CREATE OR ALTER|CREATE TABLE", b):
                continue
            for s in split_statements(b):
                m = re.search(r"((?:WITH\s+\w+\s+AS|INSERT INTO)\b.*)", s, flags=re.S)
                if m and "INSERT INTO" in s:
                    body = m.group(1)
                    lead = re.match(r"(WITH\b.*?\)\s*)(INSERT INTO [^()]+\([^)]*\)\s*)(SELECT.*)", body, flags=re.S)
                    if lead:  # T-SQL puts the CTE before INSERT, DuckDB after it
                        body = lead.group(2) + lead.group(1) + lead.group(3)
                    self.run(body)

    def _views(self, path):
        for b in batches(path):
            m = re.match(r"CREATE OR ALTER VIEW\s+(\S+)\s+AS\s+(.*)", b, flags=re.S)
            if m:
                self.run(f"SELECT * FROM ({m.group(2).rstrip(';')}) AS q", prefix=f"CREATE OR REPLACE VIEW {m.group(1)} AS ")

    def _procs(self, path):
        for b in batches(path):
            m = re.match(r"CREATE OR ALTER PROCEDURE\s+(\S+)(.*)", b, flags=re.S)
            if m:
                self.procs[m.group(1)] = m.group(2)

    def run(self, sql, variables=None, prefix=""):
        for k, v in (variables or {}).items():
            lit = "NULL" if v is None else (str(v) if isinstance(v, (int, float)) else f"CAST('{v}' AS date)" if re.fullmatch(r"\d{4}-\d\d-\d\d", str(v)) else f"'{v}'")
            sql = re.sub(rf"@{k}\b", lit, sql)
        out = prefix + translate(sql).replace("INNER JOIN LATERAL", "CROSS JOIN LATERAL")  # CROSS APPLY
        out = re.sub(r"\bAS (FLOAT|REAL)\)", "AS DOUBLE)", out)  # T-SQL float is 8 bytes
        try:
            res = self.con.execute(out)
        except Exception as e:
            raise RuntimeError(f"{e}\n--- T-SQL ---\n{sql[:1500]}\n--- DuckDB ---\n{out[:2500]}") from None
        self.executed += 1
        return res

    # ---- sexual health and wellness module -------------------------------
    def deploy_clinic(self):
        self.con.execute("CREATE SCHEMA clinic")
        self._tables(ROOT / "sql/11_clinic_tables.sql")
        self._reference(ROOT / "sql/11_clinic_tables.sql")
        self._views(ROOT / "sql/12_clinic_load.sql")
        self._procs(ROOT / "sql/12_clinic_load.sql")
        for b in batches(ROOT / "sql/13_clinic_reports.sql"):  # scalar functions become macros with the same body
            m = re.match(r"CREATE OR ALTER FUNCTION (rpt\.\w+) \((.*?)\)\s*RETURNS \w+.*?RETURN (.*?);", b, flags=re.S)
            if m:
                names = re.findall(r"@(\w+)", m.group(2))
                self.con.execute(f"CREATE MACRO {m.group(1)}({', '.join('p_' + n for n in names)}) AS ({re.sub(r'@(' + chr(92) + 'w+)', r'p_' + chr(92) + '1', m.group(3)).replace('float', 'double')})")
        self._views(ROOT / "sql/13_clinic_reports.sql")
        self._reference(ROOT / "sql/13_clinic_reports.sql")
        self._procs(ROOT / "sql/13_clinic_reports.sql")

    def load_clinic(self, folder: Path, batch_id=101):
        for t in re.findall(r"\(\d+, N'(\w+)'\)", self.procs["etl.usp_LoadClinicStaging"]):
            self.con.execute(f"DELETE FROM stg.Clinic{t}")
            self.con.execute(f"INSERT INTO stg.Clinic{t} SELECT * FROM read_csv('{folder / (t.lower() + '.csv')}', header=true, all_varchar=true, nullstr='')")
        return self.run_batch(batch_id, "etl.usp_RunClinicBatch")

    # ---- execution -------------------------------------------------------
    def load_staging(self, folder: Path):
        for t in STAGING:
            self.con.execute(f"DELETE FROM stg.{t}")
            self.con.execute(f"INSERT INTO stg.{t} SELECT * FROM read_csv('{folder / (t.lower() + '.csv')}', header=true, all_varchar=true, nullstr='')")

    def run_batch(self, batch_id: int, runner="etl.usp_RunBatch"):
        order = re.findall(r"EXEC etl\.(usp_\w+) @BatchId", self.procs[runner])
        for proc in order:
            body = self.procs["etl." + proc]
            work = re.search(r"BEGIN TRANSACTION;(.*?)COMMIT TRANSACTION;", body, flags=re.S).group(1)
            ins = upd = 0
            for s in split_statements(work):
                if re.match(r"SET @|SELECT @", s):
                    continue
                n = self.run(s, {"BatchId": batch_id}).fetchone()
                n = n[0] if n else 0
                if s.startswith("INSERT"): ins += n
                if s.startswith("UPDATE"): upd += n
            self.audit.append((batch_id, proc, ins, upd))
            self.con.execute("INSERT INTO audit.AuditETL (BatchId, StepName, StepStatus, EndedAt, RowsInserted, RowsUpdated) VALUES (?, ?, 'Succeeded', now()::timestamp, ?, ?)", [batch_id, proc, ins, upd])
        return self.audit[-len(order):]

    def report(self, proc, start, end, facility=None, condition=None, cell=11):
        sql = re.search(r"SET NOCOUNT ON;(.*)END;?\s*$", self.procs["rpt." + proc], flags=re.S).group(1).strip().rstrip(";")
        return self.run(sql, {"StartDate": start, "EndDate": end, "FacilityCode": facility, "ConditionCode": condition, "MinimumCell": cell}).df()

    def query_file(self, path):
        sql = [b for b in batches(path) if not b.startswith("USE")][0].rstrip(";")
        return self.run(sql).df()


def build(data=ROOT / "data", clinic=False) -> Warehouse:
    w = Warehouse()
    w.deploy()
    for b in (1, 2):
        w.load_staging(data / "raw" / f"batch_{b:03d}")
        w.run_batch(b)
    if clinic:
        w.deploy_clinic()
        w.load_clinic(data / "raw" / "clinic_101")
    return w
