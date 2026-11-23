from __future__ import annotations

import dataclasses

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
        # event-night teams: next day OFF; the watchman is not in the team
        watch = (plan.shift == NIGHT) & (plan.pos == scenario.watch_pos)
        bekir = scenario.emp_index[scenario.employee_by_name("Bekir").id]
        assert watch[bekir].sum() == int((plan.shift[bekir] == NIGHT).sum())
        for d in st.ctx.event_nights:
            team = np.where((plan.shift[:, d] == NIGHT) & ~watch[:, d])[0]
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


def test_today_practice_reproducible(scenario):
    a = run_today_practice(generate_week(scenario, seed=21), scenario)
    b = run_today_practice(generate_week(scenario, seed=21), scenario)
    assert a.evaluation.objective_try == b.evaluation.objective_try
    m = a.evaluation.metrics
    for key in ("legal_violations", "unrecorded_overtime_hours", "understaffed_hours",
                "owner_cash_hours", "max_weekly_hours", "objective_try"):
        assert key in m


def test_today_practice_calibrated(scenario):
    # 50-week calibration (plan §4.7, target revised with Özcan 2026-10-27):
    # someone works over 50 h in most weeks. The plan's 55-60 h weeks need a
    # 13 h double and a 7.5 h off-day call on the same person, which the
    # default odds give about once in 50 weeks.
    weeks_over_50 = 0
    for seed in range(1, 51):
        res = run_today_practice(generate_week(scenario, seed=seed), scenario)
        weeks_over_50 += res.evaluation.metrics["n_over_50"] > 0
    assert weeks_over_50 > 25, f"calibration target missed: only {weeks_over_50}/50 weeks over 50 h"


def test_today_practice_basics(scenario):
    st = generate_week(scenario, seed=2)
    res = run_today_practice(st, scenario)
    # unrecorded overtime is costed at the overtime rate on top
    assert res.evaluation.metrics["overtime_hours"] == pytest.approx(
        res.evaluation.metrics["unrecorded_overtime_hours"]
    )


def _gap_closing(scenario, **probs):
    """The scenario with the WhatsApp gap-closing odds pinned (default: every
    gap stays uncovered)."""
    tp = {**scenario.today_practice, "double_shift_prob": 0.0,
          "work_on_off_day_prob": 0.0, **probs}
    return dataclasses.replace(scenario, today_practice=tp)


def _one_sick_morning(scenario, day=2):
    """A plain week (seed 9: no event, leave or special day) whose only
    disruption is a pool member's sick call for a morning shift."""
    st = generate_week(scenario, seed=9)
    assert not st.ctx.event_nights and not st.ctx.approved_leaves
    paper = baseline_excel_plan(scenario, st.ctx)
    sick = next(i for i, e in enumerate(scenario.employees)
                if e.role == "POOL" and paper.shift[i, day] == MORNING)
    st.disruptions = [Disruption("sickness", day, day - 1, 22,
                                 scenario.employees[sick].name, None, "hastayım")]
    st.hot_days = set()
    return st, paper, sick, day


def test_today_practice_double_shift_covers_the_gap(scenario):
    st, paper, sick, day = _one_sick_morning(scenario)
    gap_pos = paper.pos[sick, day]
    open_ = run_today_practice(st, _gap_closing(scenario))
    res = run_today_practice(st, _gap_closing(scenario, double_shift_prob=1.0))
    filler = np.where(res.realized.ot[:, day] > 0)[0]
    assert len(filler) == 1
    # an evening worker comes in early: 13 h day, H5 flags it
    assert res.realized.shift[filler[0], day] == EVENING
    assert scenario.positions[gap_pos] in scenario.employees[filler[0]].positions
    assert res.evaluation.metrics["viol_H5"] == 1
    # the gap position is staffed until the filler's own shift starts
    am0, am1 = scenario.blocks["AM"]
    gained = (open_.evaluation.metrics["understaffed_hours"]
              - res.evaluation.metrics["understaffed_hours"])
    assert 0 < gained <= am1 - am0


def test_today_practice_off_day_call_is_a_normal_length_day(scenario):
    st, paper, sick, day = _one_sick_morning(scenario)
    res = run_today_practice(st, _gap_closing(scenario, work_on_off_day_prob=1.0))
    called = np.where((paper.shift[:, day] == OFF)
                      & (res.realized.shift[:, day] == MORNING))[0]
    assert len(called) == 1
    m = res.evaluation.metrics
    # a 7.5 h day on top of six: no daily-limit breach, 52.5 h week, the
    # lost rest day is H3; the extra day is still costed as overtime
    assert res.realized.ot[called[0], day] == 0
    assert m["viol_H5"] == 0 and m["viol_H3"] == 1
    assert m["max_weekly_hours"] == 52.5
    assert m["overtime_hours"] == m["unrecorded_overtime_hours"] == 7.5
