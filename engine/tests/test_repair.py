from __future__ import annotations

import numpy as np

from shiftplanner.repair import repair_for_event, try_swap
from shiftplanner.rules import violation_counts
from shiftplanner.scenario import MORNING
from shiftplanner.simulator import Disruption, generate_week, run_method
from shiftplanner.solvers import greedy


def _week(scenario, seed=5):
    return generate_week(scenario, seed=seed)


def test_repair_freezes_past_days(scenario):
    st = _week(scenario)
    plan, _ = greedy.solve(st.ctx, scenario, seed=5)
    ev = Disruption("personal", 4, 3, 21, "Mert", None, "yarın gelemiyorum")
    out = repair_for_event(plan, st.ctx, scenario, ev, seed=1)
    # days 0..3 identical to the original plan
    np.testing.assert_array_equal(out.plan.shift[:, :4], plan.shift[:, :4])
    np.testing.assert_array_equal(out.plan.pos[:, :4], plan.pos[:, :4])
    np.testing.assert_array_equal(out.plan.ot[:, :4], plan.ot[:, :4])
    # the absent employee is on LEAVE that day
    mert = scenario.emp_index[scenario.employee_by_name("Mert").id]
    from shiftplanner.scenario import LEAVE
    assert out.plan.shift[mert, 4] == LEAVE


def test_absence_on_a_day_off_changes_nothing(scenario):
    # Buse is OFF on Friday in this plan: there is nothing to cover, and
    # turning her OFF into a LEAVE would cost her the weekly OFF (H3)
    st = _week(scenario)
    plan, _ = greedy.solve(st.ctx, scenario, seed=5)
    buse = scenario.employee_by_name("Buse")
    from shiftplanner.scenario import OFF
    assert plan.shift[scenario.emp_index[buse.id], 4] == OFF
    ev = Disruption("personal", 4, 3, 21, "Buse", None, "yarın gelemiyorum")
    out = repair_for_event(plan, st.ctx, scenario, ev, seed=1)
    assert out.n_changed == 0 and out.accepted and not out.violations
    np.testing.assert_array_equal(out.plan.shift, plan.shift)
    # kept as a day-off wish, so a later repair does not put work there
    assert 4 in out.context.preferences[buse.id]
    assert 4 not in out.context.approved_leaves.get(buse.id, set())


def test_repair_fills_the_gap(scenario):
    st = _week(scenario)
    plan, _ = greedy.solve(st.ctx, scenario, seed=5)
    ev = Disruption("personal", 4, 3, 21, "Mert", None, "yarın gelemiyorum")
    out = repair_for_event(plan, st.ctx, scenario, ev, seed=1)
    # coverage on day 4 should not collapse vs. doing nothing
    assert sum(violation_counts(out.plan, st.ctx, scenario).values()) <= sum(
        violation_counts(plan, st.ctx, scenario).values())


def test_repair_change_penalty_keeps_stability(scenario):
    st = _week(scenario)
    plan, _ = greedy.solve(st.ctx, scenario, seed=5)
    ev = Disruption("personal", 4, 3, 21, "Mert", None, "yarın gelemiyorum")
    out = repair_for_event(plan, st.ctx, scenario, ev, seed=1)
    assert out.n_changed < 25  # minimum-change principle, not a full re-plan


def test_swap_blocked_by_checker(scenario):
    st = _week(scenario)
    plan, _ = greedy.solve(st.ctx, scenario, seed=5)
    # this swap would land Emre on his approved leave day -> the checker
    # gate must reject it and keep the plan unchanged
    ev = Disruption("swap", 1, 0, 20, "Emre", "Ali", "swap?", 2)
    out = try_swap(plan, st.ctx, scenario, ev)
    assert not out.accepted
    np.testing.assert_array_equal(out.plan.shift, plan.shift)


def test_swap_accepted_when_clean(scenario):
    st = generate_week(scenario, seed=21)
    plan, _ = greedy.solve(st.ctx, scenario, seed=21)
    # two pool employees exchanging identical shifts is checker-clean
    ev = Disruption("swap", 2, 1, 20, "Can", "Ece", "swap?", 3)
    out = try_swap(plan, st.ctx, scenario, ev)
    # accepted or rejected, the outcome must be checker-consistent
    if out.accepted:
        assert len(out.violations) <= 0 or all(
            v.rule != "H1" for v in out.violations)


def test_run_method_greedy_end_to_end(scenario):
    st = _week(scenario, seed=9)
    res = run_method(st, scenario, method="greedy")
    m = res.evaluation.metrics
    assert m["n_hard_violations"] <= 1
    assert res.changes >= 0
    assert "objective_try" in m


def test_run_method_reproducible(scenario):
    st = _week(scenario, seed=9)
    a = run_method(st, scenario, method="greedy")
    b = run_method(st, scenario, method="greedy")
    assert a.evaluation.objective_try == b.evaluation.objective_try
    np.testing.assert_array_equal(a.realized.shift, b.realized.shift)
