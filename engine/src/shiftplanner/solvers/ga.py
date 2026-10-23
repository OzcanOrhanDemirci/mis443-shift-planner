"""Genetic algorithm — the project's main method (plan §8.5-4).

Chromosome: three int8 arrays [E, 7] (shift, pos, ot). Population seeded with
the greedy solution, its perturbed variants and rule-abiding random
individuals; tournament selection (k=3) with 2 elites; row-uniform or
day-column crossover (0.8); mutation (0.3/individual) using the shared
neighborhood moves followed by the structural repair operator. Stopping on
generation count only, so runs are deterministic.
"""
from __future__ import annotations

import time

import numpy as np

from ..evaluate import evaluate
from ..plan import Plan, WeekContext
from ..scenario import EVENING, MORNING, OFF, Scenario
from ..solvers import SolveInfo
from . import greedy as greedy_mod
from .common import eligible_matrix, random_move, structural_repair

DEFAULTS = {
    "population": 40,
    "max_generations": 120,
    "patience": 25,
    "crossover_rate": 0.8,
    "mutation_rate": 0.3,
    "elite": 2,
    "tournament_k": 3,
}


def _random_individual(ctx: WeekContext, scenario: Scenario, rng: np.random.Generator,
                       elig: np.ndarray) -> Plan:
    n = scenario.n_employees
    planned = [i for i, e in enumerate(scenario.employees) if e.planned]
    shift = np.zeros((n, 7), dtype=np.int8)
    pos = np.full((n, 7), -1, dtype=np.int8)
    ot = np.zeros((n, 7), dtype=np.int8)
    for i in planned:
        for d in range(7):
            r = rng.random()
            shift[i, d] = (
                MORNING if r < 0.45 else EVENING if r < 0.9 else OFF
            )
            if shift[i, d] in (MORNING, EVENING):
                options = np.where(elig[i])[0]
                pos[i, d] = options[rng.integers(0, len(options))]
    plan = Plan(shift, pos, ot)
    return structural_repair(plan, ctx, scenario, rng)


class _Fitness:
    """Memoized fast objective."""

    def __init__(self, ctx: WeekContext, scenario: Scenario):
        self.ctx = ctx
        self.scenario = scenario
        self.cache: dict[bytes, float] = {}
        self.n_evals = 0

    def __call__(self, plan: Plan) -> float:
        key = plan.shift.tobytes() + plan.pos.tobytes() + plan.ot.tobytes()
        hit = self.cache.get(key)
        if hit is not None:
            return hit
        val = evaluate(plan, self.ctx, self.scenario, collect_violations=False).objective_try
        self.cache[key] = val
        self.n_evals += 1
        return val


def _enforce_frozen(plan: Plan, ctx: WeekContext) -> None:
    """Frozen days keep the reference plan's assignments verbatim."""
    if ctx.frozen is None or ctx.reference_plan is None:
        return
    ref = ctx.reference_plan
    m = ctx.frozen
    plan.shift[m] = ref.shift[m]
    plan.pos[m] = ref.pos[m]
    plan.ot[m] = ref.ot[m]


def solve(
    ctx: WeekContext, scenario: Scenario, seed: int = 0, seed_plan: Plan | None = None,
    **params,
) -> tuple[Plan, SolveInfo]:
    t0 = time.perf_counter()
    cfg = {**DEFAULTS, **params}
    rng = np.random.default_rng(seed)
    elig = eligible_matrix(scenario)
    fitness = _Fitness(ctx, scenario)

    # --- initial population ---
    base = seed_plan.copy() if seed_plan is not None else greedy_mod.solve(ctx, scenario, seed=seed)[0]
    base = structural_repair(base, ctx, scenario, rng)
    population: list[Plan] = [base]
    for _ in range(max(1, cfg["population"] // 3)):
        variant = base.copy()
        for _ in range(int(rng.integers(1, 4))):
            random_move(variant, ctx, scenario, rng, elig)
        v = structural_repair(variant, ctx, scenario, rng)
        _enforce_frozen(v, ctx)
        population.append(v)
    while len(population) < cfg["population"]:
        r = _random_individual(ctx, scenario, rng, elig)
        _enforce_frozen(r, ctx)
        population.append(r)
    scores = [fitness(p) for p in population]

    history: list[tuple[float, float]] = []
    best_i = int(np.argmin(scores))
    best = population[best_i].copy()
    best_score = scores[best_i]
    history.append((best_score, float(np.mean(scores))))
    no_improve = 0

    n = scenario.n_employees
    planned_rows = np.array([i for i, e in enumerate(scenario.employees) if e.planned])

    for gen in range(cfg["max_generations"]):
        order = np.argsort(scores)
        new_pop = [population[i].copy() for i in order[: cfg["elite"]]]

        while len(new_pop) < cfg["population"]:
            # tournament selection x2
            parents = []
            for _ in range(2):
                cand = rng.choice(len(population), size=cfg["tournament_k"], replace=False)
                parents.append(population[int(cand[np.argmin([scores[c] for c in cand])])])
            pa, pb = parents[0].copy(), parents[1].copy()
            if rng.random() < cfg["crossover_rate"]:
                if rng.random() < 0.5:  # row-uniform: whole weeks from one parent
                    take_from_b = rng.random(n) < 0.5
                    take_from_b[planned_rows] = rng.random(len(planned_rows)) < 0.5
                    for arr in ("shift", "pos", "ot"):
                        a, b = getattr(pa, arr), getattr(pb, arr)
                        rows = np.where(take_from_b)[0]
                        a[rows, :] = b[rows, :]
                        # keep non-planned rows canonical (owner OFF)
                        if arr == "shift":
                            a[~planned_rows, :] = 0
                        elif arr == "pos":
                            a[~planned_rows, :] = -1
                        else:
                            a[~planned_rows, :] = 0
                else:  # day-column: whole days from one parent
                    cols = rng.random(7) < 0.5
                    for arr in ("shift", "pos", "ot"):
                        a, b = getattr(pa, arr), getattr(pb, arr)
                        a[:, cols] = b[:, cols]
            if rng.random() < cfg["mutation_rate"]:
                for _ in range(int(rng.integers(1, 4))):
                    random_move(pa, ctx, scenario, rng, elig)
            child = structural_repair(pa, ctx, scenario, rng)
            _enforce_frozen(child, ctx)
            new_pop.append(child)

        population = new_pop
        scores = [fitness(p) for p in population]
        gen_best = float(np.min(scores))
        history.append((gen_best, float(np.mean(scores))))
        if gen_best < best_score - 1e-6:
            best = population[int(np.argmin(scores))].copy()
            best_score = gen_best
            no_improve = 0
        else:
            no_improve += 1
            if no_improve >= cfg["patience"]:
                break

    _enforce_frozen(best, ctx)
    info = SolveInfo(
        "ga", time.perf_counter() - t0, len(history),
        extra={"best": best_score, "evals": fitness.n_evals,
               "history": history, "params": cfg},
    )
    return best, info
