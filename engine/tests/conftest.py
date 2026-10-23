from __future__ import annotations

import json
from pathlib import Path

import pytest

from shiftplanner.scenario import Scenario, load_scenario


@pytest.fixture(scope="session")
def scenario() -> Scenario:
    return load_scenario()


@pytest.fixture()
def scenario_file(tmp_path, scenario_dict):
    def write(data: dict) -> Path:
        p = tmp_path / "scenario.json"
        p.write_text(json.dumps(data, ensure_ascii=False), encoding="utf-8")
        return p

    return write


@pytest.fixture(scope="session")
def scenario_dict() -> dict:
    path = Path(__file__).resolve().parents[1] / "src" / "shiftplanner" / "data" / "beach_club.json"
    with path.open(encoding="utf-8") as f:
        return json.load(f)
