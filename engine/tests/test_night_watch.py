"""The night watchman: a dedicated night worker outside the event team."""
from __future__ import annotations

import copy
import json

import numpy as np
import pytest

from shiftplanner.evaluate import evaluate
from shiftplanner.plan import decode
from shiftplanner.rules import violation_counts
from shiftplanner.scenario import (
    EVENING, LEAVE, MORNING, NIGHT, OFF, ScenarioError, scenario_from_dict,
)
from shiftplanner.simulator import Disruption, generate_week, run_today_practice
from shiftplanner.solvers import greedy, memetic_ga


def _raw():
    from shiftplanner.business import SAMPLE_PATH
    return json.loads(SAMPLE_PATH.read_text(encoding="utf-8"))


def _bekir(scenario) -> int:
    return scenario.emp_index[scenario.employee_by_name("Bekir").id]


def _full_week(scenario):
    for seed in range(1, 50):
        st = generate_week(scenario, seed=seed)
        if not st.ctx.partial and st.ctx.event_nights and not any(
                d.is_special for d in st.ctx.days):
            return st
    raise AssertionError("no full event week found")


def test_scenario_has_the_watchman(scenario):
    e = scenario.employee_by_name("Bekir")
    assert e.id == "e26" and e.role == "NIGHT_WATCH" and e.planned
    assert e.positions == ("NIGHT_WATCH",) and e.has_tag("night_only")
    assert scenario.night_watch["position"] == "NIGHT_WATCH"
    assert scenario.is_night_worker(_bekir(scenario))
    assert scenario.weights["owner_night_watch_per_night_try"] > 0


def test_scenario_from_dict_rules_for_the_watch():
    raw = _raw()
    scenario_from_dict(copy.deepcopy(raw))  # the bundled data is valid
    bad = copy.deepcopy(raw)
    ali = next(e for e in bad["employees"] if e["name"] == "Ali")
    ali["positions"].append("NIGHT_WATCH")
    with pytest.raises(ScenarioError):
        scenario_from_dict(bad)
    bad = copy.deepcopy(raw)
    bekir = next(e for e in bad["employees"] if e["name"] == "Bekir")
    bekir["positions"] = ["NIGHT_WATCH", "GROUNDS"]
    with pytest.raises(ScenarioError):
        scenario_from_dict(bad)


def test_scenario_without_a_watch_still_loads():
    raw = _raw()
    raw.pop("night_watch")
    raw["employees"] = [e for e in raw["employees"] if e["name"] != "Bekir"]
    sc = scenario_from_dict(raw)
    assert sc.night_watch is None and sc.watch_pos == -1


def test_consecutive_watch_nights_are_legal_event_rules_do_not_apply(scenario):
    st = _full_week(scenario)
    plan, _ = greedy.solve(st.ctx, scenario, seed=st.seed)
    b = _bekir(scenario)
    assert (plan.shift[b] == NIGHT).sum() == 6 and (plan.shift[b] == OFF).sum() == 1
    counts = violation_counts(plan, st.ctx, scenario)
    assert sum(counts.values()) == 0
    # he is not counted in the event team
    for d in st.ctx.event_nights:
        assert b not in decode(plan, st.ctx, scenario).night_team[d]


def test_watchman_on_a_day_shift_breaks_h15(scenario):
    st = _full_week(scenario)
    plan, _ = greedy.solve(st.ctx, scenario, seed=st.seed)
    b = _bekir(scenario)
    d = int(np.where(plan.shift[b] == NIGHT)[0][1])
    plan.shift[b, d] = MORNING
    assert violation_counts(plan, st.ctx, scenario)["H15"] >= 1


def test_day_shift_after_a_night_breaks_h6(scenario):
    st = _full_week(scenario)
    plan, _ = greedy.solve(st.ctx, scenario, seed=st.seed)
    b = _bekir(scenario)
    nights = np.where(plan.shift[b] == NIGHT)[0]
    d = int(nights[nights < 6][0])
    if plan.shift[b, d + 1] == NIGHT:
        plan.shift[b, d + 1] = EVENING  # 05:00 -> 13:30 is only 8.5 h rest
        assert violation_counts(plan, st.ctx, scenario)["H6"] >= 1


def test_owner_sleeps_on_site_on_the_off_night(scenario):
    st = _full_week(scenario)
    plan, _ = greedy.solve(st.ctx, scenario, seed=st.seed)
    ev = evaluate(plan, st.ctx, scenario, collect_violations=False)
    w = scenario.weights["owner_night_watch_per_night_try"]
    assert ev.metrics["owner_night_watch_nights"] == 1
    assert ev.breakdown["owner_night_watch"] == pytest.approx(w)
    # the event premium is paid to the event team only
    team = sum(len(t) for t in decode(plan, st.ctx, scenario).night_team)
    assert ev.metrics["night_premium_try"] == pytest.approx(team * scenario.weights["night_premium_try"])


def test_solvers_keep_the_watch(scenario):
    st = _full_week(scenario)
    p, _ = memetic_ga.solve(st.ctx, scenario, seed=st.seed, population=12,
                            max_generations=10, patience=5, ls_final_budget=40)
    b = _bekir(scenario)
    assert (p.shift[b] == NIGHT).sum() == 6
    assert (p.pos[b][p.shift[b] == NIGHT] == scenario.watch_pos).all()
    assert sum(violation_counts(p, st.ctx, scenario).values()) == 0


def test_cpsat_keeps_the_watch(scenario):
    pytest.importorskip("ortools")
    from shiftplanner.solvers import cpsat
    st = _full_week(scenario)
    p, info = cpsat.solve(st.ctx, scenario, seed=st.seed, time_limit_s=10)
    assert info.status in ("optimal", "feasible")
    b = _bekir(scenario)
    assert (p.shift[b] == NIGHT).sum() == 6
    assert sum(violation_counts(p, st.ctx, scenario).values()) == 0


def test_today_practice_sick_watchman_leaves_the_owner_on_site(scenario):
    st = _full_week(scenario)
    base = run_today_practice(st, scenario)
    assert base.evaluation.metrics["owner_night_watch_nights"] == 1  # his OFF night
    b = _bekir(scenario)
    d = int(np.where(base.realized.shift[b] == NIGHT)[0][0])
    st.disruptions = [Disruption("sickness", d, max(0, d - 1), 22, "Bekir", None, "hastayım")]
    res = run_today_practice(st, scenario)
    assert res.realized.shift[b, d] == LEAVE
    assert res.evaluation.metrics["owner_night_watch_nights"] == 2
