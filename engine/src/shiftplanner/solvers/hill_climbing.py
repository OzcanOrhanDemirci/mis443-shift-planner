"""Hill climbing: start from the greedy solution, accept only improving
moves from the shared neighborhood (plan §8.5-2). Deterministic budget by
move count.
"""
from __future__ import annotations

import time

import numpy as np

from ..evaluate import evaluate
from ..plan import Plan, WeekContext
from ..scenario import Scenario
from ..solvers import SolveInfo
from . import greedy as greedy_mod
from .common import eligible_matrix, random_move, structural_repair

DEFAULTS = {"max_moves": 1500, "stall_limit": 400}


def solve(ctx: WeekContext, scenario: Scenario, seed: int = 0, **params) -> tuple[Plan, SolveInfo]:
    t0 = time.perf_counter()
    cfg = {**DEFAULTS, **params}
    rng = np.random.default_rng(seed)
    elig = eligible_matrix(scenario)

    current, _ = greedy_mod.solve(ctx, scenario, seed=seed)
    best = current.copy()
    best_score = evaluate(current, ctx, scenario, collect_violations=False).objective_try
    stall = 0
    for step in range(cfg["max_moves"]):
        cand = best.copy()
        random_move(cand, ctx, scenario, rng, elig)
        cand = structural_repair(cand, ctx, scenario, rng)
        score = evaluate(cand, ctx, scenario, collect_violations=False).objective_try
        if score < best_score - 1e-6:
            best, best_score = cand, score
            stall = 0
        else:
            stall += 1
            if stall >= cfg["stall_limit"]:
                break
    info = SolveInfo("hill_climbing", time.perf_counter() - t0, step + 1,
                     extra={"best": best_score, "params": cfg})
    return best, info
