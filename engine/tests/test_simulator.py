from __future__ import annotations

import numpy as np
import pytest

from shiftplanner import calendar as cal
from shiftplanner.plan import make_context
from shiftplanner.scenario import EVENING, LEAVE, MORNING, NIGHT, OFF, load_scenario
from shiftplanner.simulator import (
    Disruption,
    WeekState,
    apply_hot_day,
    baseline_excel_plan,
    generate_disruptions,
    generate_week,
    run_today_practice,
)


def test_generate_week_deterministic(scenario):
    a = generate_week(scenario, seed=11)
    b = generate_week(scenario, seed=11)
    np.testing.assert_array_equal(a.ctx.demand, b.ctx.demand)
    np.testing.assert_array_equal(a.ctx.prev_tail, b.ctx.prev_tail)
    assert [d.to_dict() for d in a.disruptions] == [d.to_dict() for d in b.disruptions]


def test_disruptions_carry_turkish_messages(scenario):
    st = generate_week(scenario, seed=3)
    kinds = set()
    for d in st.disruptions:
        assert isinstance(d.message, str) and len(d.message) > 3
        assert d.kind in ("sickness", "personal", "swap", "hot_day")
        kinds.add(d.kind)
    assert isinstance(st, WeekState)


def test_hot_days_only_weekend(scenario):
    for seed in range(1, 30):
        st = generate_week(scenario, seed=seed)
        for d in st.hot_days:
            assert st.ctx.days[d].is_weekend


def test_apply_hot_day(scenario):
    st = generate_week(scenario, seed=5)
    if not st.hot_days:
        pytest.skip("seed produced no hot day")
    dem = apply_hot_day(st.ctx.demand, scenario, st.hot_days)
    fl = scenario.pos_index["FLOOR_LOW"]
    d = next(iter(st.hot_days))
    am0, am1 = scenario.blocks["AM"]
    assert dem[d, fl, am0] == st.ctx.demand[d, fl, am0] + 1


def test_baseline_paper_properties(scenario):
    for seed in (1, 7, 13):
        st = generate_week(scenario, seed=seed)
        plan = baseline_excel_plan(scenario, st.ctx, seed=seed)
        in_season = st.ctx.in_season
        # nobody works out of season; no overtime; HR mornings only
        assert not plan.shift[:, ~in_season].tolist() or all(
            s in (OFF,) for row in plan.shift[:, ~in_season] for s in row
        )
        assert plan.ot.sum() == 0
        selin = scenario.emp_index[scenario.employee_by_name("Selin").id]
        assert all(s in (MORNING, OFF, LEAVE) for s in plan.shift[selin])
        # exactly one OFF per planned employee on full weeks (paper legality)
        if not st.ctx.partial:
            for i, e in enumerate(scenario.employees):
                if e.planned:
                    assert int((plan.shift[i] == OFF).sum()) == 1
        # approved leaves respected
        for eid, days in st.ctx.approved_leaves.items():
            i = scenario.emp_index[eid]
            for d in days:
                assert plan.shift[i, d] == LEAVE
        # night teams: next day OFF
        for d in st.ctx.event_nights:
            team = np.where(plan.shift[:, d] == NIGHT)[0]
            assert len(team) == st.ctx.event_nights[d]
            if d + 1 <= 6:
                assert all(plan.shift[team, d + 1] == OFF)


def test_baseline_special_day_off_is_honest(scenario):
    # a fixed rotation sometimes puts an OFF on a special day -> reported
    from datetime import date
    rng = np.random.default_rng(0)
    ctx = make_context(scenario, date(2026, 7, 13), rng, event_nights={})
    plan = baseline_excel_plan(scenario, ctx, seed=0)
    special_off = ((plan.shift == OFF) & np.array([d.is_special for d in ctx.days])[None, :])
    assert special_off.any()  # at least one employee's fixed OFF lands on Jul 15


def test_today_practice_paper_plan_holds_without_disruptions(scenario):
    # with no WhatsApp traffic the realized week is the Excel plan itself; on
    # paper it keeps every hard rule except H11 (the fixed rotation ignores
    # the calendar, see test_baseline_special_day_off_is_honest)
    for seed in range(60):
        st = generate_week(scenario, seed=seed)
        st.disruptions, st.hot_days = [], set()
        m = run_today_practice(st, scenario).evaluation.metrics
        bad = {k: v for k, v in m.items()
               if k.startswith("viol_") and k != "viol_H11" and v}
        assert not bad, f"seed {seed}: {bad}"


def test_today_practice_reproducible_and_calibrated(scenario):
    a = run_today_practice(generate_week(scenario, seed=21), scenario)
    b = run_today_practice(generate_week(scenario, seed=21), scenario)
    assert a.evaluation.objective_try == b.evaluation.objective_try
    m = a.evaluation.metrics
    for key in ("legal_violations", "unrecorded_overtime_hours", "understaffed_hours",
                "owner_cash_hours", "max_weekly_hours", "objective_try"):
        assert key in m

    # 50-week calibration: 55-60 h weeks must be visible (plan §4.7)
    over_55 = 0
    for seed in range(1, 51):
        res = run_today_practice(generate_week(scenario, seed=seed), scenario)
        over_55 += res.evaluation.metrics["n_over_55"]
    assert over_55 >= 5, f"calibration target missed: only {over_55} employee-weeks over 55 h"


def test_today_practice_basics(scenario):
    st = generate_week(scenario, seed=2)
    res = run_today_practice(st, scenario)
    # unrecorded overtime is costed at the overtime rate on top
    assert res.evaluation.metrics["overtime_hours"] == pytest.approx(
        res.evaluation.metrics["unrecorded_overtime_hours"]
    )
