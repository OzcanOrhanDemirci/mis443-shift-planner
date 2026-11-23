"""Memetic GA: the plain GA plus coverage-directed local search.

Same chromosome, operators and evaluator as ``ga.py``; the only difference
is the memetic step (see ``local_search.py``): every few generations the
best individuals are hill-climbed on a neighbourhood built from the plan's
coverage gaps, and the improved plans go back into the population. The GA
explores, the local search finishes what the GA found.
"""
from __future__ import annotations

from ..plan import Plan, WeekContext
from ..scenario import Scenario
from . import ga

DEFAULTS = {
    **ga.DEFAULTS,
    "ls_every": 5,
    "ls_count": 1,
    "ls_budget": 40,
    "ls_final_budget": 300,
}


def solve(ctx: WeekContext, scenario: Scenario, seed: int = 0, seed_plan: Plan | None = None,
          **params):
    return ga.solve(ctx, scenario, seed=seed, seed_plan=seed_plan, **{**DEFAULTS, **params})
