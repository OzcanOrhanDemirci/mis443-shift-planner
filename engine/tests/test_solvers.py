from __future__ import annotations

import numpy as np
import pytest

from shiftplanner.evaluate import evaluate
from shiftplanner.scenario import load_scenario
from shiftplanner.simulator import generate_week
from shiftplanner.solvers import annealing, ga, get_solver, greedy, hill_climbing
from shiftplanner.solvers.common import structural_repair


def test_registry():
    for name in ("greedy", "hill_climbing", "annealing", "ga"):
        mod = get_solver(name)
        assert hasattr(mod, "solve")


def test_greedy_zero_violations_10_weeks(scenario):
    from shiftplanner.rules import violation_counts
    for seed in range(1, 11):
        st = generate_week(scenario, seed=seed)
        plan, _ = greedy.solve(st.ctx, scenario, seed=seed)
        assert sum(violation_counts(plan, st.ctx, scenario).values()) == 0, f"seed {seed}"


def test_greedy_beats_do_nothing(scenario):
    st = generate_week(scenario, seed=3)
    plan, _ = greedy.solve(st.ctx, scenario, seed=3)
    ev = evaluate(plan, st.ctx, scenario, collect_violations=False)
    assert ev.metrics["n_hard_violations"] == 0
    assert ev.metrics["understaffed_hours"] < 250


def test_ga_determinism_small(scenario):
    st = generate_week(scenario, seed=7)
    p1, i1 = ga.solve(st.ctx, scenario, seed=7, population=10, max_generations=8, patience=5)
    p2, i2 = ga.solve(st.ctx, scenario, seed=7, population=10, max_generations=8, patience=5)
    np.testing.assert_array_equal(p1.shift, p2.shift)
    np.testing.assert_array_equal(p1.pos, p2.pos)
    np.testing.assert_array_equal(p1.ot, p2.ot)
    assert i1.extra["best"] == i2.extra["best"]


def test_ga_row_crossover_keeps_whole_weeks(scenario):
    from shiftplanner.scenario import OFF
    from shiftplanner.solvers.common import eligible_matrix
    st = generate_week(scenario, seed=3)
    rng = np.random.default_rng(0)
    pa, _ = greedy.solve(st.ctx, scenario, seed=3)
    pb = ga._random_individual(st.ctx, scenario, rng, eligible_matrix(scenario))
    planned = np.array([e.planned for e in scenario.employees])
    child = pa.copy()
    ga._row_crossover(child, pb, np.random.default_rng(5), planned)
    same = lambda x, y, i: all(  # noqa: E731
        np.array_equal(getattr(x, k)[i], getattr(y, k)[i]) for k in ("shift", "pos", "ot"))
    from_a = [same(child, pa, i) for i in np.where(planned)[0]]
    from_b = [same(child, pb, i) for i in np.where(planned)[0]]
    # every planned row is one parent's whole week, and both parents give rows
    assert all(a or b for a, b in zip(from_a, from_b))
    assert any(a and not b for a, b in zip(from_a, from_b))
    assert any(b and not a for a, b in zip(from_a, from_b))
    assert (child.shift[~planned] == OFF).all()


def test_ga_improves_over_greedy(scenario):
    st = generate_week(scenario, seed=3)
    g, _ = greedy.solve(st.ctx, scenario, seed=3)
    p, _ = ga.solve(st.ctx, scenario, seed=3, population=20, max_generations=30, patience=10)
    g_obj = evaluate(g, st.ctx, scenario, collect_violations=False).objective_try
    p_obj = evaluate(p, st.ctx, scenario, collect_violations=False).objective_try
    assert p_obj < g_obj


def test_hill_climbing_improves_over_greedy(scenario):
    st = generate_week(scenario, seed=3)
    g, _ = greedy.solve(st.ctx, scenario, seed=3)
    p, _ = hill_climbing.solve(st.ctx, scenario, seed=3, max_moves=300, stall_limit=100)
    g_obj = evaluate(g, st.ctx, scenario, collect_violations=False).objective_try
    p_obj = evaluate(p, st.ctx, scenario, collect_violations=False).objective_try
    assert p_obj <= g_obj


def test_annealing_runs(scenario):
    st = generate_week(scenario, seed=5)
    p, info = annealing.solve(st.ctx, scenario, seed=5, max_moves=300)
    assert evaluate(p, st.ctx, scenario, collect_violations=False).objective_try < 10**7


@pytest.mark.slow
def test_ga_under_5_seconds(scenario):
    worst = 0.0
    for seed in (3, 12, 17):
        st = generate_week(scenario, seed=seed)
        _, info = ga.solve(st.ctx, scenario, seed=seed)
        worst = max(worst, info.runtime_s)
    assert worst <= 5.0, f"GA weekly solve took {worst:.2f}s"


@pytest.mark.slow
def test_ga_zero_violations_20_weeks(scenario):
    from shiftplanner.rules import violation_counts
    total = 0
    for seed in range(1, 21):
        st = generate_week(scenario, seed=seed)
        plan, _ = ga.solve(st.ctx, scenario, seed=seed)
        total += sum(violation_counts(plan, st.ctx, scenario).values())
    # weekly solves (no disruptions yet) must be violation-free
    assert total == 0


def test_cpsat_reference(scenario):
    ortools = pytest.importorskip("ortools")
    from shiftplanner.rules import violation_counts
    from shiftplanner.solvers import cpsat
    st = generate_week(scenario, seed=3)
    plan, info = cpsat.solve(st.ctx, scenario, seed=3, time_limit_s=10)
    if info.status == "infeasible":
        pytest.skip("cpsat model infeasible on this week")
    assert info.status in ("optimal", "feasible")
    assert sum(violation_counts(plan, st.ctx, scenario).values()) == 0
    ev = evaluate(plan, st.ctx, scenario, collect_violations=False)
    ga_plan, _ = ga.solve(st.ctx, scenario, seed=3, population=20, max_generations=30)
    ga_obj = evaluate(ga_plan, st.ctx, scenario, collect_violations=False).objective_try
    assert ev.objective_try <= ga_obj  # exact reference at least as good as small GA


def test_cpsat_objective_matches_the_evaluator_core(scenario):
    # CP-SAT's linear objective is the evaluator's staffing, owner backfill
    # and overtime terms; only the overtime rate is rounded to whole TRY
    pytest.importorskip("ortools")
    from shiftplanner.solvers import cpsat
    st = generate_week(scenario, seed=3)
    plan, info = cpsat.solve(st.ctx, scenario, seed=3, time_limit_s=5)
    assert info.status in ("optimal", "feasible")
    br = evaluate(plan, st.ctx, scenario, collect_violations=False).breakdown
    assert br["owner_cash"] > 0  # the week exercises the owner backfill
    core = br["understaffed"] + br["overstaffed"] + br["owner_cash"] + br["overtime"]
    assert info.extra["objective"] == pytest.approx(core, abs=1.0 * plan.ot.sum() + 1e-6)


def test_cpsat_night_team_skips_next_day_leave(scenario):
    # five pool members are on leave the Sunday after an event Saturday: a
    # night shift costs them no Sunday cover, but H9 needs an OFF, not a
    # LEAVE, after the night, so none of them may join the team
    pytest.importorskip("ortools")
    from shiftplanner.rules import violation_counts
    from shiftplanner.solvers import cpsat
    st = generate_week(scenario, seed=0)
    assert st.ctx.event_nights == {5: 5}
    pool = [e.id for e in scenario.employees if e.role == "POOL"][:5]
    st.ctx.approved_leaves = {eid: {6} for eid in pool}
    plan, info = cpsat.solve(st.ctx, scenario, seed=0, time_limit_s=5)
    assert info.status in ("optimal", "feasible")
    assert violation_counts(plan, st.ctx, scenario)["H9"] == 0
