from __future__ import annotations

import copy
from datetime import date

import pytest

from shiftplanner.scenario import ScenarioError, load_scenario


def test_default_scenario_loads(scenario):
    assert scenario.name == "beach_club"
    assert scenario.season_start == date(2026, 6, 1)
    assert scenario.season_end == date(2026, 9, 30)
    assert scenario.n_employees == 26  # 24 day staff, the night watchman, the owner
    assert len(scenario.planned_employees) == 25
    owner = scenario.employees[0]
    assert not owner.planned and owner.role == "OWNER"


def test_special_days(scenario):
    assert date(2026, 7, 15) in scenario.special_days
    assert date(2026, 8, 30) in scenario.special_days


def test_slot_blocks_tile_day(scenario):
    covered = []
    for a, b in scenario.blocks.values():
        covered.extend(range(a, b))
    assert sorted(covered) == list(range(scenario.slot_count))


def test_turkish_name_lookup(scenario):
    for name in ("İrem", "irem", "Oğuz", "oguz", "AYŞE", "ayse", "Hüseyin"):
        assert scenario.employee_by_name(name) is not None, name
    assert scenario.employee_by_name("Kerem") is None  # reserved name, not used
    assert scenario.employee_by_name("no-such-person") is None


def test_key_employees(scenario):
    keys = {e.name for e in scenario.employees if e.is_key}
    assert keys == {"Emre", "Ali"}


def test_invalid_unknown_position(scenario_dict, scenario_file):
    data = copy.deepcopy(scenario_dict)
    data["employees"][3]["positions"].append("SPACER")
    with pytest.raises(ScenarioError, match="unknown position"):
        load_scenario(scenario_file(data))


def test_invalid_missing_weight(scenario_dict, scenario_file):
    data = copy.deepcopy(scenario_dict)
    del data["weights"]["owner_cash_per_hour_try"]
    with pytest.raises(ScenarioError, match="missing weights"):
        load_scenario(scenario_file(data))


def test_invalid_duplicate_name(scenario_dict, scenario_file):
    data = copy.deepcopy(scenario_dict)
    data["employees"][4]["name"] = "Mehmet"
    with pytest.raises(ScenarioError, match="duplicate employee name"):
        load_scenario(scenario_file(data))


def test_invalid_demand_position(scenario_dict, scenario_file):
    data = copy.deepcopy(scenario_dict)
    del data["demand"]["weekday"]["KITCHEN"]
    with pytest.raises(ScenarioError, match="missing positions"):
        load_scenario(scenario_file(data))


def test_invalid_special_day_outside_season(scenario_dict, scenario_file):
    data = copy.deepcopy(scenario_dict)
    data["special_days"].append({"date": "2026-05-01", "name": "x"})
    with pytest.raises(ScenarioError, match="outside season"):
        load_scenario(scenario_file(data))


def test_cashiers_and_kitchen_roles(scenario):
    cashiers = [e for e in scenario.planned_employees if e.role == "CASHIER"]
    assert {e.name for e in cashiers} == {"Elif", "Zeynep"}
    cooks = [e for e in scenario.planned_employees if e.role == "COOK"]
    assert len(cooks) == 4
    dishwasher = scenario.employee_by_name("Hüseyin")
    bartender = scenario.employee_by_name("Deniz")
    assert dishwasher.positions == ("DISH",)
    assert bartender.positions == ("BAR",)
