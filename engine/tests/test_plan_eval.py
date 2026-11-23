from __future__ import annotations

from datetime import date

import numpy as np
import pytest

from shiftplanner.evaluate import evaluate
from shiftplanner.rules import validate
from shiftplanner.plan import Plan, decode, make_context
from shiftplanner.scenario import EVENING, MORNING, NIGHT, OFF, load_scenario

WEEK = date(2026, 6, 8)


def _ctx(scenario, **kw):
    return make_context(scenario, WEEK, np.random.default_rng(0), **kw)


def _work_plan(scenario):
    n = scenario.n_employees
    shift = np.full((n, 7), MORNING, dtype=np.int8)
    pos = np.zeros((n, 7), dtype=np.int8)
    for i, e in enumerate(scenario.employees):
        if not e.planned:
            shift[i, :] = OFF
            pos[i, :] = -1
            continue
        pos[i, :] = scenario.pos_index[e.positions[0]]
        if e.has_tag("night_only"):
            shift[i, :] = NIGHT  # the watchman holds the watch every night
        d = i % 7
        shift[i, d] = OFF
        pos[i, d] = -1
    return Plan(shift, pos, np.zeros((n, 7), dtype=np.int8))


def test_decode_coverage_blocks(scenario):
    ctx = _ctx(scenario)
    plan = _work_plan(scenario)
    dec = decode(plan, ctx, scenario)
    am0, am1 = scenario.blocks["AM"]
    pk0, pk1 = scenario.blocks["PEAK"]
    pm0, pm1 = scenario.blocks["PM"]
    kitchen = scenario.pos_index["KITCHEN"]
    cooks_working = [e for e in scenario.planned_employees if e.primary == "KITCHEN"]
    # all four cooks MORNING, OFF days spread over the week
    for d in range(7):
        n_kitchen = sum(1 for e in cooks_working if plan.shift[scenario.emp_index[e.id], d] == MORNING)
        assert dec.coverage[d, kitchen, am0] == n_kitchen
        assert dec.coverage[d, kitchen, pk0] == n_kitchen     # morning reaches PEAK
        assert dec.coverage[d, kitchen, pm0] == 0             # ...but not PM
        assert dec.coverage[d, kitchen, pm1 - 1] == 0


def _solo_plan(scenario, shift_code, pos_name, ot_hours=0, day=2):
    """Minimal plan: only Ali works one day; everyone else fully OFF (tests
    isolate a single employee's coverage contribution)."""
    n = scenario.n_employees
    shift = np.zeros((n, 7), dtype=np.int8)  # all OFF
    pos = np.full((n, 7), -1, dtype=np.int8)
    ot = np.zeros((n, 7), dtype=np.int8)
    i = scenario.emp_index[scenario.employee_by_name("Ali").id]
    shift[i, day] = shift_code
    pos[i, day] = scenario.pos_index[pos_name]
    ot[i, day] = ot_hours
    return Plan(shift, pos, ot)


def test_decode_overtime_extends_into_next_block(scenario):
    ctx = _ctx(scenario)
    dec = decode(_solo_plan(scenario, MORNING, "FLOOR_MID", ot_hours=2), ctx, scenario)
    fm = scenario.pos_index["FLOOR_MID"]
    assert dec.coverage[2, fm, 7] == 1   # base morning reaches slot 7
    assert dec.coverage[2, fm, 8] == 1   # +1h
    assert dec.coverage[2, fm, 9] == 1   # +2h
    assert dec.coverage[2, fm, 10] == 0  # +3 would be needed


def test_decode_evening_ot_pulls_into_am(scenario):
    ctx = _ctx(scenario)
    fm = scenario.pos_index["FLOOR_MID"]
    dec0 = decode(_solo_plan(scenario, EVENING, "FLOOR_MID", ot_hours=0), ctx, scenario)
    assert dec0.coverage[2, fm, 4] == 0  # evening base starts at slot 5
    dec3 = decode(_solo_plan(scenario, EVENING, "FLOOR_MID", ot_hours=3), ctx, scenario)
    assert dec3.coverage[2, fm, 4] == 1  # starts 10:30 -> covers AM slots 2..4
    assert dec3.coverage[2, fm, 2] == 1
    assert dec3.coverage[2, fm, 1] == 0


def test_decode_owner_cash_backfill(scenario):
    ctx = _ctx(scenario)
    plan = _work_plan(scenario)
    dec = decode(plan, ctx, scenario)
    cash = scenario.pos_index["CASH"]
    # with everyone working mornings, PM cash demand (1) is uncovered -> owner fills
    assert dec.owner_cash[:, scenario.blocks["PM"][0]:].sum() > 0
    # owner is a single person: never more than 1 register at a time
    assert (dec.owner_cash <= 1).all()
    # residual understaffing stays non-negative
    assert (dec.understaffed >= 0).all()


def test_decode_night_team(scenario):
    ctx = _ctx(scenario, event_nights={5: 5})
    plan = _work_plan(scenario)
    names = ("Ali", "Can", "Ece", "Mert", "Elif")
    for name in names:
        i = scenario.emp_index[scenario.employee_by_name(name).id]
        plan.shift[i] = MORNING
        plan.shift[i, 5] = NIGHT
        plan.shift[i, 6] = OFF
        plan.pos[i, 6] = -1
    dec = decode(plan, ctx, scenario)
    team = set(dec.night_team[5])
    expected = {scenario.emp_index[scenario.employee_by_name(n).id] for n in names}
    assert team == expected


def test_evaluator_invariants(scenario):
    ctx = _ctx(scenario)
    plan = _work_plan(scenario)
    ev = evaluate(plan, ctx, scenario)
    counts_hard = ev.metrics["n_hard_violations"]
    assert ev.breakdown["hard_violations"] == 1_000_000 * counts_hard
    assert ev.objective_try == pytest.approx(sum(ev.breakdown.values()))
    assert ev.metrics["understaffed_hours"] > 0
    assert ev.metrics["real_cost_try"] == pytest.approx(
        ev.metrics["overtime_try"] + ev.metrics["night_premium_try"]
    )


def test_evaluator_clean_plan_has_no_hard_term(scenario):
    ctx = _ctx(scenario)
    plan = _work_plan(scenario)
    ev = evaluate(plan, ctx, scenario)
    assert ev.breakdown["hard_violations"] == 0.0


def test_evaluator_night_premium(scenario):
    ctx = _ctx(scenario, event_nights={5: 5})
    plan = _work_plan(scenario)
    for name in ("Ali", "Can", "Ece", "Mert", "Elif"):
        i = scenario.emp_index[scenario.employee_by_name(name).id]
        plan.shift[i] = MORNING
        plan.shift[i, 5] = NIGHT
        plan.shift[i, 6] = OFF
        plan.pos[i, 6] = -1
    ev = evaluate(plan, ctx, scenario)
    assert ev.metrics["night_premium_try"] == pytest.approx(5 * 1333.33)


def test_evaluator_change_penalty_only_in_repair(scenario):
    ctx = _ctx(scenario)
    plan = _work_plan(scenario)
    ref = plan.copy()
    ev = evaluate(plan, ctx, scenario)
    assert "change" not in ev.breakdown
    i = scenario.emp_index[scenario.employee_by_name("Ali").id]
    plan.shift[i, 2] = EVENING
    ctx.reference_plan = ref
    ctx.frozen = np.zeros_like(plan.shift, dtype=bool)
    ctx.frozen[:, :2] = True  # days 0-1 frozen
    ev2 = evaluate(plan, ctx, scenario)
    # changes: Ali day2 shift (unfrozen) + Ali day5 OFF->? not changed... count from arrays
    changed = int(((plan.shift != ref.shift) | (plan.pos != ref.pos) | (plan.ot != ref.ot)).sum())
    frozen_changed = int((((plan.shift != ref.shift) | (plan.pos != ref.pos) | (plan.ot != ref.ot))[:, 2:]).sum())
    assert ev2.breakdown["change"] == 400 * frozen_changed
    assert frozen_changed <= changed


def test_plan_json_roundtrip(scenario):
    ctx = _ctx(scenario)
    plan = _work_plan(scenario)
    data = plan.to_dict(scenario, WEEK)
    plan2 = Plan.from_dict(data, scenario)
    np.testing.assert_array_equal(plan.shift, plan2.shift)
    np.testing.assert_array_equal(plan.pos, plan2.pos)
    np.testing.assert_array_equal(plan.ot, plan2.ot)


def test_plan_ctor_rejects_bad_input(scenario):
    n = scenario.n_employees
    shift = np.full((n, 7), OFF, dtype=np.int8)
    pos = np.full((n, 7), -1, dtype=np.int8)
    ot = np.zeros((n, 7), dtype=np.int8)
    with pytest.raises(ValueError, match="overtime"):
        bad = np.zeros((n, 7), dtype=np.int8)
        bad[0, 0] = 5
        Plan(shift, pos, bad)
    with pytest.raises(ValueError, match="position"):
        bad_pos = np.full((n, 7), -1, dtype=np.int8)
        bad_pos[0, 0] = 0
        Plan(shift, bad_pos, ot)  # OFF day with a position


# ------------------------------------------------- hand-built example plans
def test_hand_built_examples_expected_violations(scenario):
    """Three hand-built plans with explicitly expected violation sets."""
    # 1) Zeynep (cashier) absent-mindedly scheduled on her approved leave
    rng = np.random.default_rng(0)
    ctx = make_context(scenario, WEEK, rng, event_nights={})
    plan = _work_plan(scenario)
    z = scenario.emp_index[scenario.employee_by_name("Zeynep").id]
    ctx.approved_leaves = {scenario.employees[z].id: {3}}
    v = {x.rule for x in validate(plan, ctx, scenario)}
    assert "H10" in v

    # 2) night team with no cashier on an event Saturday
    rng = np.random.default_rng(0)
    ctx2 = make_context(scenario, WEEK, rng, event_nights={5: 5})
    plan2 = _work_plan(scenario)
    for name in ("Ali", "Can", "Ece", "Mert", "Buse"):  # Buse is not a cashier
        i = scenario.emp_index[scenario.employee_by_name(name).id]
        plan2.shift[i] = MORNING
        plan2.shift[i, 5] = NIGHT
        plan2.shift[i, 6] = OFF
        plan2.pos[i, 6] = -1
    v2 = [x.rule for x in validate(plan2, ctx2, scenario)]
    assert "H9" in v2 and "H12" not in v2

    # 3) both cashiers take the same day off (Saturday)
    rng = np.random.default_rng(0)
    ctx3 = make_context(scenario, WEEK, rng, event_nights={})
    plan3 = _work_plan(scenario)
    for name in ("Elif", "Zeynep"):
        i = scenario.emp_index[scenario.employee_by_name(name).id]
        d = int(np.where(plan3.shift[i] == OFF)[0][0])
        plan3.shift[i, d] = MORNING
        plan3.pos[i, d] = scenario.pos_index["CASH"]
        plan3.shift[i, 5] = OFF
        plan3.pos[i, 5] = -1
    v3 = {x.rule for x in validate(plan3, ctx3, scenario)}
    assert "H12" in v3
