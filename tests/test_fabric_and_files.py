"""Static checks for files that cannot be executed in this repository's test environment."""
import json
import re
from pathlib import Path

import pandas as pd
import pytest
import yaml

ROOT = Path(__file__).resolve().parents[1]
STAR = ROOT / "data/dashboard_ready/powerbi"


def test_fabric_tables_match_the_files_they_load():
    ddl = (ROOT / "fabric/01_create_warehouse_tables.sql").read_text()
    tables = dict(re.findall(r"CREATE TABLE hi\.(\w+) \((.*?)\);", ddl, flags=re.S))
    for f in STAR.glob("*.csv"):
        cols = re.findall(r"(\w+) (?:int|date|smallint|bigint|varchar\(\d+\)|decimal\(\d,\d\))(?: NOT)? NULL", tables[f.stem])
        assert cols == list(pd.read_csv(f, nrows=0).columns), f.stem
        d = pd.read_csv(f, dtype=str)
        for name, size in re.findall(r"(\w+) varchar\((\d+)\)", tables[f.stem]):
            assert d[name].str.len().max() <= int(size), (f.stem, name)
        for name in re.findall(r"(\w+) (?:int|date|smallint|varchar\(\d+\)|decimal\(\d,\d\)) NOT NULL", tables[f.stem]):
            assert d[name].notna().all(), (f.stem, name)
    assert not re.search(r"nvarchar|tinyint|IDENTITY|datetime2\((?!6)", re.sub(r"/\*.*?\*/", "", ddl, flags=re.S))


def test_fabric_expected_rows_are_current():
    t = (ROOT / "fabric/03_views_and_checks.sql").read_text()
    for name, n in re.findall(r"SELECT '(\w+)' AS TableName, (\d+) AS ExpectedRows", t):
        assert len(pd.read_csv(STAR / f"{name}.csv")) == int(n), name


def test_star_schema_joins_are_complete():
    r = lambda n: pd.read_csv(STAR / f"{n}.csv")
    dims = {"DateKey": r("DimDate"), "FacilityCode": r("DimFacility"), "AreaCode": r("DimGeography"), "ConditionCode": r("DimCondition")}
    for key, d in dims.items():
        assert d[key].is_unique
    for fact in ("FactEncounter", "FactLaboratory", "FactDiagnosis", "FactReferral", "FactPopulation"):
        f = r(fact)
        for key in set(dims) & set(f.columns):
            assert f[key].isin(dims[key][key]).all(), (fact, key)
        assert not {"PatientCode", "BirthDate"} & set(f.columns)


def test_config_files_parse():
    for f in ("docker-compose.yml", ".github/workflows/validate.yml"):
        yaml.safe_load((ROOT / f).read_text())
    json.loads((ROOT / "powerbi/hi360_theme.json").read_text())
    g = json.loads((ROOT / "data/gis/veridia_areas.geojson").read_text())
    assert len(g["features"]) == 24


def test_dax_measures_reference_real_columns():
    dax = (ROOT / "powerbi/measures.dax").read_text()
    code = re.sub(r"//[^\n]*", "", dax)
    cols = {f.stem: set(pd.read_csv(f, nrows=0).columns) for f in STAR.glob("*.csv")}
    refs = re.findall(r"\b(\w+)\[(\w[\w ]*)\]", code)
    assert len(refs) > 20
    for table, col in refs:
        assert col in cols[table], (table, col)
    measures = set(re.findall(r"^([A-Z][\w %()]+?) =", code, flags=re.M))
    for m in re.findall(r"(?<!\w)\[([^\]@]+)\]", code):
        assert m in measures, m
    assert code.count("(") == code.count(")")


@pytest.mark.parametrize("path", [p for p in ROOT.rglob("*.md") if ".git" not in p.parts], ids=lambda p: str(p.relative_to(ROOT)))
def test_documentation_links_resolve(path):
    for link in re.findall(r"\]\((?!https?://|#|mailto:)([^)#]+)", path.read_text(encoding="utf-8")):
        assert (path.parent / link).exists(), link


def test_no_long_dashes_in_text_files():
    bad = [str(p.relative_to(ROOT)) for p in ROOT.rglob("*") if p.is_file() and ".git" not in p.parts and "__pycache__" not in p.parts
           and p.suffix in {".md", ".sql", ".py", ".R", ".html", ".dax", ".yml", ".ps1", ".sh", ".txt"} and re.search("[\u2013\u2014]", p.read_text(encoding="utf-8"))]
    assert bad == []
