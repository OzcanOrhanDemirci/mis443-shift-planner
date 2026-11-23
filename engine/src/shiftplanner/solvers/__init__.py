"""Solvers: greedy, hill climbing, simulated annealing, GA, memetic GA, CP-SAT.

All solvers share the signature ``solve(ctx, scenario, seed, **params) ->
(Plan, SolveInfo)`` and are scored by the same evaluator.
"""
from __future__ import annotations

from dataclasses import dataclass


@dataclass
class SolveInfo:
    solver: str
    runtime_s: float
    iterations: int
    status: str = "ok"
    extra: dict | None = None


def get_solver(name: str):
    from . import annealing, ga, greedy, hill_climbing, memetic_ga
    table = {
        "greedy": greedy,
        "hill_climbing": hill_climbing,
        "annealing": annealing,
        "ga": ga,
        "memetic_ga": memetic_ga,
    }
    if name == "cpsat":  # optional dependency, imported only when asked for
        from . import cpsat
        return cpsat
    if name not in table:
        raise ValueError(f"unknown solver {name!r}; options: {sorted(table)}")
    return table[name]
