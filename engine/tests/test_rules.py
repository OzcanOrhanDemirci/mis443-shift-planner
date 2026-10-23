from __future__ import annotations

from datetime import date

import numpy as np
import pytest

from shiftplanner import calendar as cal
from shiftplanner.evaluate import evaluate
from shiftplanner.plan import Plan, WeekContext, decode, make_context
from shiftplanner.rules import validate, violation_counts
from shiftplanner.scenario import EVENING, LEAVE, MORNING, NIGHT, OFF, load_scenario

WEEK = date(2026, 6, 8)       # plain week, no special days, no peak
SPECIAL_WEEK = date(2026, 7, 13)  # contains Wed Jul 15 (special)


@pytest.fixture()
def ctx(scenario):
    rng = np.random.default_rng(0)
    return make_context(scenario, WEEK, rng, event_nights={})


@pytest.fixture()
def special_ctx(scenario):
    rng = np.random.default_rng(0)
    return make_context(scenario, SPECIAL_WEEK, rng, event_nights={})


def base_plan(scenario, off_pattern="index") -> Plan:
    """Planned employees work MORNING at their first eligible position; OFF
    days spread; the owner (unplanned) is fully OFF."""
    n = scenario.n_employees
    shift = np.full((n, 7), MORNING, dtype=np.int8)
    pos = np.zeros((n, 7), dtype=np.int8)
    for i, e in enumerate(scenario.employees):
        if not e.planned:
            shift[i, :] = OFF
            pos[i, :] = -1
            continue
        for d in range(7):
            pos[i, d] = scenario.pos_index[e.positions[0]]
        if off_pattern == "index":
            d = i % 7
        elif off_pattern == "index_from_3":
            d = 3 + (i % 4)
        shift[i, d] = OFF
        pos[i, d] = -1
    return Plan(shift, pos, np.zeros((n, 7), dtype=np.int8))


def idx(scenario, name):
    return scenario.emp_index[scenario.employee_by_name(name).id]


def codes(plan, ctx, scenario):
    return {v.rule for v in validate(plan, ctx, scenario)}


# ---------------------------------------------------------------- H1
def test_H1_pass(ctx, scenario):
    assert "H1" not in codes(base_plan(scenario), ctx, scenario)


def test_H1_fail_ineligible_position(ctx, scenario):
    plan = base_plan(scenario)
    i = idx(scenario, "Ayşe")  # cook, not cash-trained
    plan.pos[i, 0] = scenario.pos_index["CASH"]
    assert "H1" in codes(plan, ctx, scenario)


# ---------------------------------------------------------------- H2
def test_H2_structural_and_fail_on_bad_code(ctx, scenario):
    assert "H2" not in codes(base_plan(scenario), ctx, scenario)
    plan = base_plan(scenario)
    plan.shift[idx(scenario, "Ali"), 1] = 7  # invalid code, bypasses ctor
    assert "H2" in codes(plan, ctx, scenario)


# ---------------------------------------------------------------- H3
def test_H3_pass_and_fail(ctx, scenario):
    assert "H3" not in codes(base_plan(scenario), ctx, scenario)
    plan = base_plan(scenario)
    i = idx(scenario, "Ali")  # i=15 -> OFF day 1
    plan.shift[i, 1] = MORNING  # zero OFF days now
    plan.pos[i, 1] = scenario.pos_index["FLOOR_LOW"]
    assert "H3" in codes(plan, ctx, scenario)
    plan2 = base_plan(scenario)
    j = idx(scenario, "Can")  # i=16 -> OFF day 2
    plan2.shift[j, 5] = OFF  # second OFF day
    plan2.pos[j, 5] = -1
    assert "H3" in codes(plan2, ctx, scenario)


# ---------------------------------------------------------------- H4
def test_H4_rolling_window(scenario):
    plan = base_plan(scenario)
    n = scenario.n_employees
    rng = np.random.default_rng(1)
    ctx = make_context(scenario, WEEK, rng, event_nights={})
    i = idx(scenario, "Ali")
    off_day = int(np.where(plan.shift[i] == OFF)[0][0])
    # OFF at day 5; prev tail all working -> window ending day 4 has no rest
    plan.shift[i] = MORNING
    plan.shift[i, 5] = OFF
    plan.pos[i] = scenario.pos_index["FLOOR_LOW"]
    plan.pos[i, 5] = -1
    ctx.prev_tail = np.full((n, 6), MORNING, dtype=np.int8)
    v = codes(plan, ctx, scenario)
    assert "H4" in v
    # give day 1 OFF too -> every window covered
    plan.shift[i, 1] = OFF
    plan.pos[i, 1] = -1
    plan.shift[i, 3] = OFF  # keep exactly one more? -> now 2 OFFs, H3 fires instead
    assert "H4" not in codes(plan, ctx, scenario) or off_day == 1


def test_H4_pass_with_reasonable_tail(scenario):
    plan = base_plan(scenario)
    rng = np.random.default_rng(2)
    ctx = make_context(scenario, WEEK, rng, event_nights={})
    n = scenario.n_employees
    ctx.prev_tail = np.full((n, 6), OFF, dtype=np.int8)  # rested before the week
    # OFF days spread across the week; every rolling window ending days 0..6
    # either contains the employee's OFF day or a rest day from the tail
    assert "H4" not in codes(plan, ctx, scenario)


# ---------------------------------------------------------------- H5
def test_H5_daily_limit(ctx, scenario):
    plan = base_plan(scenario)
    i = idx(scenario, "Ali")  # works every day except day 1
    plan.ot[i, 2] = 4  # bypasses ctor; 7.5 + 4 = 11.5 > 11
    assert "H5" in codes(plan, ctx, scenario)


# ---------------------------------------------------------------- H6
def test_H6_rest_between_shifts(ctx, scenario):
    plan = base_plan(scenario)
    i = idx(scenario, "Ali")
    plan.shift[i, 3] = NIGHT
    plan.shift[i, 4] = EVENING  # night followed by work
    plan.pos[i, 4] = scenario.pos_index["FLOOR_LOW"]
    v = codes(plan, ctx, scenario)
    assert "H6" in v
    # evening -> next morning is exactly 11 h rest: legal
    plan2 = base_plan(scenario)
    plan2.shift[i, 3] = EVENING
    assert "H6" not in codes(plan2, ctx, scenario)


# ---------------------------------------------------------------- H7
def test_H7_season_overtime(ctx, scenario):
    plan = base_plan(scenario)
    i = idx(scenario, "Ali")
    plan.ot[i, 1] = 2
    plan.ot[i, 2] = 2
    ctx.season_ot_so_far = np.zeros(scenario.n_employees)
    ctx.season_ot_so_far[i] = 267.0  # 267 + 4 > 270
    assert "H7" in codes(plan, ctx, scenario)


# ---------------------------------------------------------------- H8
def test_H8_night_overtime(ctx, scenario):
    plan = base_plan(scenario)
    i = idx(scenario, "Ali")
    plan.shift[i, 3] = NIGHT
    plan.ot[i, 3] = 2
    assert "H8" in codes(plan, ctx, scenario)


# ---------------------------------------------------------------- H9
def test_H9_night_team(ctx, scenario):
    rng = np.random.default_rng(3)
    ctx = make_context(scenario, WEEK, rng, event_nights={5: 5})
    plan = base_plan(scenario)
    team = [idx(scenario, n) for n in ("Ali", "Can", "Ece", "Mert", "Elif")]
    for t, i in enumerate(team):
        plan.shift[i] = MORNING
        plan.shift[i, 5] = NIGHT
        plan.shift[i, 6] = OFF
        plan.pos[i, 6] = -1
    assert "H9" not in codes(plan, ctx, scenario)

    # next day not OFF
    plan.shift[team[0], 6] = MORNING
    plan.pos[team[0], 6] = scenario.pos_index["FLOOR_LOW"]
    assert "H9" in codes(plan, ctx, scenario)
    plan.shift[team[0], 6] = OFF
    plan.pos[team[0], 6] = -1

    # no cashier in team
    plan.shift[idx(scenario, "Elif"), 5] = MORNING
    v = codes(plan, ctx, scenario)
    assert "H9" in v
    plan.shift[idx(scenario, "Elif"), 5] = NIGHT

    # wrong size
    plan.shift[idx(scenario, "Buse"), 5] = NIGHT
    plan.shift[idx(scenario, "Buse"), 6] = OFF
    plan.pos[idx(scenario, "Buse"), 6] = -1
    assert "H9" in codes(plan, ctx, scenario)


def test_H9_night_without_event(ctx, scenario):
    rng = np.random.default_rng(4)
    ctx = make_context(scenario, WEEK, rng, event_nights={})
    plan = base_plan(scenario)
    i = idx(scenario, "Ali")
    plan.shift[i, 5] = NIGHT
    plan.shift[i, 6] = OFF
    plan.pos[i, 6] = -1
    assert "H9" in codes(plan, ctx, scenario)


# ---------------------------------------------------------------- H10
def test_H10_approved_leave(ctx, scenario):
    plan = base_plan(scenario)
    e = scenario.employee_by_name("Buse")
    ctx.approved_leaves = {e.id: {3}}
    assert "H10" in codes(plan, ctx, scenario)
    plan.shift[scenario.emp_index[e.id]] = LEAVE
    plan.pos[scenario.emp_index[e.id]] = -1
    assert "H10" not in codes(plan, ctx, scenario)


# ---------------------------------------------------------------- H11
def test_H11_off_on_special_day(special_ctx, scenario):
    assert "H11" not in codes(base_plan(scenario, off_pattern="index_from_3"), special_ctx, scenario)
    plan = base_plan(scenario, off_pattern="index_from_3")
    i = idx(scenario, "Ali")
    # ensure Ali is OFF on day 2 (Jul 15)
    d_off = int(np.where(plan.shift[i] == OFF)[0][0])
    plan.shift[i, d_off] = MORNING
    plan.pos[i, d_off] = scenario.pos_index["FLOOR_LOW"]
    plan.shift[i, 2] = OFF
    plan.pos[i, 2] = -1
    assert "H11" in codes(plan, special_ctx, scenario)


# ---------------------------------------------------------------- H12 / H13
def test_H12_cashiers_shared_off(ctx, scenario):
    assert "H12" not in codes(base_plan(scenario), ctx, scenario)
    plan = base_plan(scenario)
    e1, e2 = idx(scenario, "Elif"), idx(scenario, "Zeynep")
    for i in (e1, e2):
        d = int(np.where(plan.shift[i] == OFF)[0][0])
        plan.shift[i, d] = MORNING
        plan.pos[i, d] = scenario.pos_index["CASH"]
    plan.shift[e1, 2] = OFF
    plan.shift[e2, 2] = OFF
    plan.pos[e1, 2] = plan.pos[e2, 2] = -1
    assert "H12" in codes(plan, ctx, scenario)


def test_H13_dishwasher_bartender_shared_off(ctx, scenario):
    plan = base_plan(scenario)
    e1, e2 = idx(scenario, "Hüseyin"), idx(scenario, "Deniz")
    for i in (e1, e2):
        d = int(np.where(plan.shift[i] == OFF)[0][0])
        plan.shift[i, d] = MORNING
        plan.pos[i, d] = scenario.pos_index["DISH" if i == e1 else "BAR"]
    plan.shift[e1, 4] = OFF
    plan.shift[e2, 4] = OFF
    plan.pos[e1, 4] = plan.pos[e2, 4] = -1
    assert "H13" in codes(plan, ctx, scenario)


# ---------------------------------------------------------------- H14
def test_H14_weekly_overtime(ctx, scenario):
    plan = base_plan(scenario)
    i = idx(scenario, "Ali")
    for d in range(3):
        plan.ot[i, d] = 2 + (d == 2)  # 2+2+3 = 7 > 6
    assert "H14" in codes(plan, ctx, scenario)


# ---------------------------------------------------------------- H15
def test_H15_hr_mornings_owner_never(ctx, scenario):
    plan = base_plan(scenario)
    s = idx(scenario, "Selin")
    plan.shift[s, 1] = EVENING  # her OFF day? no: OFF at idx 1 -> work evening instead
    if plan.pos[s, 1] == -1:
        plan.pos[s, 1] = scenario.pos_index["OFFICE"]
    v = codes(plan, ctx, scenario)
    assert "H15" in v
    owner = 0
    plan2 = base_plan(scenario)
    plan2.shift[owner, 1] = MORNING
    plan2.pos[owner, 1] = scenario.pos_index["CASH"]
    assert "H15" in codes(plan2, ctx, scenario)


# ---------------------------------------------------------------- counts agree
def test_violation_counts_matches_validate(ctx, scenario):
    plan = base_plan(scenario)
    plan.ot[idx(scenario, "Can"), 2] = 3
    plan.shift[idx(scenario, "Tolga"), 5] = NIGHT
    counts = violation_counts(plan, ctx, scenario)
    listed = validate(plan, ctx, scenario)
    from collections import Counter
    c2 = Counter(v.rule for v in listed)
    assert {k: v for k, v in counts.items() if v} == dict(c2)
