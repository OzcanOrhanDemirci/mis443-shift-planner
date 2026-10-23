"""Simulated annealing: same neighborhood as hill climbing, geometric
cooling; the initial temperature is calibrated from the average worsening of
random moves so that ~80% of early worsening moves are accepted (plan §8.5-3).
"""
from __future__ import annotations

import math
import time

import numpy as np

from ..evaluate import evaluate
from ..plan import Plan, WeekContext
from ..scenario import Scenario
from ..solvers import SolveInfo
from . import greedy as greedy_mod
from .common import eligible_matrix, random_move, structural_repair

DEFAULTS = {"max_moves": 1500, "alpha": 0.995, "calibration_moves": 40}


def solve(ctx: WeekContext, scenario: Scenario, seed: int = 0, **params) -> tuple[Plan, SolveInfo]:
    t0 = time.perf_counter()
    cfg = {**DEFAULTS, **params}
    rng = np.random.default_rng(seed)
    elig = eligible_matrix(scenario)

    current, _ = greedy_mod.solve(ctx, scenario, seed=seed)
    current_score = evaluate(current, ctx, scenario, collect_violations=False).objective_try
    best, best_score = current.copy(), current_score

    # calibrate T0: average worsening over random moves -> accept 80% initially
    deltas = []
    for _ in range(cfg["calibration_moves"]):
        cand = current.copy()
        random_move(cand, ctx, scenario, rng, elig)
        cand = structural_repair(cand, ctx, scenario, rng)
        s = evaluate(cand, ctx, scenario, collect_violations=False).objective_try
        if s > current_score:
            deltas.append(s - current_score)
    avg_up = float(np.mean(deltas)) if deltas else 1000.0
    temp = max(avg_up / math.log(1 / 0.8), 1.0) if avg_up > 0 else 1.0

    for step in range(cfg["max_moves"]):
        cand = current.copy()
        random_move(cand, ctx, scenario, rng, elig)
        cand = structural_repair(cand, ctx, scenario, rng)
        score = evaluate(cand, ctx, scenario, collect_violations=False).objective_try
        delta = score - current_score
        if delta < 0 or rng.random() < math.exp(-delta / temp):
            current, current_score = cand, score
            if score < best_score - 1e-6:
                best, best_score = cand.copy(), score
        temp *= cfg["alpha"]

    info = SolveInfo("annealing", time.perf_counter() - t0, cfg["max_moves"],
                     extra={"best": best_score, "t0": temp, "params": cfg})
    return best, info
