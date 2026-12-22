"""The replies the app is tested against. `make contract` rewrites them after an intended change."""

import json
import os
from pathlib import Path

import pytest

from lynx_studio.preview import Request, preview

CONTRACT = Path(__file__).parents[2] / "contract"

BODIES = {
    "table_open": ("sales.csv", ""),
    "table_filter": ("sales.csv", "data: where data 'price' > 100"),
    "table_empty": ("sales.csv", "data: where data 'price' > 9999"),
    "array_open": ("regions.csv", ""),
    "graph_edit": ("team.csv", "data 'Sam' -> 'Leo': 'mentors'\ndata 'Leo': -> 'Mia'\ndata 'Mia': 'Design'"),
    "map_edit": ("report.yaml", "data 'retries': 5\ndata 'limits' 'max': 500"),
    "simple_value": ("sales.csv", "data: 5"),
    "script_error": ("sales.csv", "data: where data 'price' >"),
}


@pytest.mark.parametrize("case", BODIES)
def test_contract(case, monkeypatch):
    monkeypatch.chdir(CONTRACT / "samples")
    file, body = BODIES[case]
    reply = preview(Request(file=file, name="data", source=f"data: read '{file}'\n{body}"))
    saved = CONTRACT / "cases" / f"{case}.json"
    if os.environ.get("UPDATE_CONTRACT"):
        saved.write_text(json.dumps(reply, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    assert json.loads(saved.read_text(encoding="utf-8")) == reply
