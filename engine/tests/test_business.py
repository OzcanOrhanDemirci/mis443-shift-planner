"""Scenario from a business's own data (the app's shape)."""
from __future__ import annotations

import pytest

from shiftplanner.business import sample_data, scenario_from_data
from shiftplanner.scenario import ScenarioError, load_scenario


def _with_record_ids(employees):
    return [{**e, "id": f"rec{i:02d}"} for i, e in enumerate(employees)]


def test_sample_round_trip_matches_bundled_scenario():
    data = sample_data()
    assert "employees" not in data["settings"]
    built = scenario_from_data(data["settings"], _with_record_ids(data["employees"]))
    bundled = load_scenario()
    assert [e.name for e in built.employees] == [e.name for e in bundled.employees]
    assert [e.positions for e in built.employees] == [e.positions for e in bundled.employees]
    assert built.demand == bundled.demand and built.weights == bundled.weights
    assert built.employees[0].id == "rec00"


def test_no_data_falls_back_to_sample():
    assert scenario_from_data(None, None).n_employees == load_scenario().n_employees


def test_inactive_staff_left_out():
    data = sample_data()
    staff = _with_record_ids(data["employees"])
    staff[5]["active"] = False
    assert scenario_from_data(data["settings"], staff).n_employees == len(staff) - 1


def test_partial_settings_keep_defaults():
    data = sample_data()
    s = scenario_from_data({"overtime": {**data["settings"]["overtime"], "season_cap_h": 200}},
                           _with_record_ids(data["employees"]))
    assert s.overtime["season_cap_h"] == 200
    assert s.positions == load_scenario().positions


def test_inconsistent_data_raises():
    data = sample_data()
    staff = _with_record_ids(data["employees"])
    staff[3]["positions"] = ["SPACESHIP"]
    with pytest.raises(ScenarioError):
        scenario_from_data(data["settings"], staff)
