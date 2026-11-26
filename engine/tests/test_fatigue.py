from datetime import date

import numpy as np

from shiftplanner.fatigue import infer_fatigue, score_plan
from shiftplanner.plan import Plan, make_context
from shiftplanner.scenario import EVENING, LEAVE, MORNING, NIGHT, OFF


def test_light_week_scores_low(scenario):
    ctx = make_context(scenario, date(2026, 7, 20), np.random.default_rng(0))
    n = scenario.n_employees
    shift = np.full((n, 7), OFF)
    shift[1] = [MORNING, MORNING, LEAVE, MORNING, EVENING, OFF, OFF]
    plan = Plan(shift, np.where(np.isin(shift, [MORNING, EVENING]), 0, -1), np.zeros_like(shift))
    scores = score_plan(plan, ctx, scenario)

    assert [r.employee_id for r in scores] == [e.id for e in scenario.planned_employees]
    row = scores[0]
    assert (row.weekly_hours, row.consecutive_days, row.late_shifts) == (30, 2, 1)
    assert 0 <= row.score < 40
    assert row.level == "low"


def test_51_hours_with_six_consecutive_days_and_five_late_shifts_scores_high(scenario):
    ctx = make_context(scenario, date(2026, 7, 20), np.random.default_rng(0))
    shift = np.full((scenario.n_employees, 7), OFF)
    shift[1] = [MORNING, EVENING, EVENING, EVENING, EVENING, NIGHT, OFF]
    ot = np.zeros_like(shift)
    ot[1] = [2, 2, 2, 0, 0, 0, 0]
    plan = Plan(shift, np.where(shift != OFF, 0, -1), ot)
    row = score_plan(plan, ctx, scenario)[0]

    assert (row.weekly_hours, row.consecutive_days, row.late_shifts) == (51, 6, 5)
    assert 70 <= row.score <= 100
    assert row.level == "high"
    assert row.strongest_rule == "hours_and_run"


def test_fatigue_increases_monotonically_with_hours():
    for days in range(4, 7):
        for late in range(6):
            scores = [infer_fatigue(h, days, late).centroid for h in np.arange(30, 53, 0.5)]
            assert np.all(np.diff(scores) >= -1e-9)
            assert scores[-1] > scores[0]


def test_fatigue_is_deterministic_and_counts_only_streaks_reaching_this_week(scenario):
    ctx = make_context(scenario, date(2026, 7, 20), np.random.default_rng(0))
    ctx.prev_tail[1] = [OFF, OFF, OFF, MORNING, MORNING, MORNING]
    ctx.prev_tail[2] = MORNING
    shift = np.full((scenario.n_employees, 7), OFF)
    shift[1, 0] = MORNING
    plan = Plan(shift, np.where(shift != OFF, 0, -1), np.zeros_like(shift))

    scores = score_plan(plan, ctx, scenario)
    assert scores == score_plan(plan, ctx, scenario)
    assert scores[0].consecutive_days == 4
    assert scores[1].consecutive_days == 0
