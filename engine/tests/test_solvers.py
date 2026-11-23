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


def test_memetic_ga_registered_and_deterministic(scenario):
    from shiftplanner.solvers import memetic_ga
    assert get_solver("memetic_ga") is memetic_ga
    st = generate_week(scenario, seed=7)
    kw = dict(population=10, max_generations=8, patience=5, ls_budget=10, ls_final_budget=20)
    p1, i1 = memetic_ga.solve(st.ctx, scenario, seed=7, **kw)
    p2, i2 = memetic_ga.solve(st.ctx, scenario, seed=7, **kw)
    np.testing.assert_array_equal(p1.shift, p2.shift)
    np.testing.assert_array_equal(p1.pos, p2.pos)
    assert i1.extra["best"] == i2.extra["best"] and i1.solver == "memetic_ga"
    assert i1.extra["ls_evals"] > 0


def test_ga_history_records_diversity(scenario):
    st = generate_week(scenario, seed=7)
    _, info = ga.solve(st.ctx, scenario, seed=7, population=10, max_generations=5, patience=5)
    hist = info.extra["history"]
    assert all(len(h) == 3 for h in hist)
    assert all(0.0 <= h[2] <= 1.0 for h in hist)
    assert hist[0][2] > 0  # random individuals make the first population diverse


def test_local_search_improves_greedy_and_keeps_rules(scenario):
    from shiftplanner.rules import violation_counts
    from shiftplanner.solvers.local_search import local_search
    st = generate_week(scenario, seed=3)
    g, _ = greedy.solve(st.ctx, scenario, seed=3)
    fit = ga._Fitness(st.ctx, scenario)
    p, score, used = local_search(g, st.ctx, scenario, fit, budget=60)
    assert used <= 60
    assert score < fit(g)  # greedy leaves coverage gaps the search can close
    assert score == fit(p)
    assert sum(violation_counts(p, st.ctx, scenario).values()) == 0


def test_memetic_ga_beats_plain_ga_same_settings(scenario):
    from shiftplanner.solvers import memetic_ga
    st = generate_week(scenario, seed=3)
    kw = dict(population=16, max_generations=20, patience=10)
    pg, _ = ga.solve(st.ctx, scenario, seed=3, **kw)
    pm, _ = memetic_ga.solve(st.ctx, scenario, seed=3, **kw)
    og = evaluate(pg, st.ctx, scenario, collect_violations=False).objective_try
    om = evaluate(pm, st.ctx, scenario, collect_violations=False).objective_try
    assert om < og


@pytest.mark.slow
def test_memetic_ga_under_5_seconds(scenario):
    from shiftplanner.solvers import memetic_ga
    worst = 0.0
    for seed in (3, 12, 17):
        st = generate_week(scenario, seed=seed)
        _, info = memetic_ga.solve(st.ctx, scenario, seed=seed)
        worst = max(worst, info.runtime_s)
    assert worst <= 5.0, f"memetic GA weekly solve took {worst:.2f}s"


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
    # (till, office, nights on site) and overtime terms; only the overtime rate is rounded to whole TRY
    pytest.importorskip("ortools")
    from shiftplanner.solvers import cpsat
    st = generate_week(scenario, seed=3)
    plan, info = cpsat.solve(st.ctx, scenario, seed=3, time_limit_s=5)
    assert info.status in ("optimal", "feasible")
    br = evaluate(plan, st.ctx, scenario, collect_violations=False).breakdown
    assert br["owner_cash"] > 0  # the week exercises the owner backfill
    core = (br["understaffed"] + br["overstaffed"] + br["owner_cash"] + br["overtime"]
            + br["owner_night_watch"])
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


def test_cpsat_leave_after_the_season_closed_is_a_closed_day(scenario):
    # seed 10057 draws the season's last, shortened week with an approved
    # leave on a day the club is already closed; written into the plan as a
    # LEAVE it broke H3, the checker accepts only OFF on a closed day
    pytest.importorskip("ortools")
    from shiftplanner.rules import validate
    from shiftplanner.solvers import cpsat
    st = generate_week(scenario, seed=10057)
    closed = [d for d in range(7) if not st.ctx.in_season[d]]
    assert any(set(days) & set(closed) for days in st.ctx.approved_leaves.values())
    plan, info = cpsat.solve(st.ctx, scenario, seed=10057, time_limit_s=30, workers=8)
    assert info.status in ("optimal", "feasible")
    assert validate(plan, st.ctx, scenario) == []
