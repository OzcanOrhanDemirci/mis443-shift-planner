"""Greedy baseline solver ("simple rules", plan §8.5-1).

OFF days round-robin over weekdays, then each day/shift/position is filled
in importance order with eligible, available employees (primary position
first, then experience, then fewer assigned hours). Finished with the
structural repair operator.
"""
from __future__ import annotations

import time

import numpy as np

from ..evaluate import evaluate
from ..plan import Plan, WeekContext
from ..scenario import EVENING, MORNING, NIGHT, OFF, LEAVE, Scenario
from ..solvers import SolveInfo
from .common import IMPORTANCE_ORDER, structural_repair


def solve(ctx: WeekContext, scenario: Scenario, seed: int = 0, **_) -> tuple[Plan, SolveInfo]:
    t0 = time.perf_counter()
    rng = np.random.default_rng(seed)
    n = scenario.n_employees
    shift = np.zeros((n, 7), dtype=np.int8)
    pos = np.full((n, 7), -1, dtype=np.int8)
    ot = np.zeros((n, 7), dtype=np.int8)
    in_season = ctx.in_season

    planned = [e for e in scenario.employees if e.planned]
    # weekday OFF days round-robin, cashiers and dishwasher/bartender split
    off_day: dict[str, int] = {}
    used_by_day: dict[int, list] = {}
    ordered = sorted(planned, key=lambda e: (e.role != "CASHIER",
                                             e.role not in ("DISHWASHER", "BARTENDER"), e.id))
    k = 0
    for e in ordered:
        placed = None
        if e.role == "CASHIER":
            for d in range(5):
                if not any(x.role == "CASHIER" for x in used_by_day.get(d, [])):
                    placed = d
                    break
        elif e.role in ("DISHWASHER", "BARTENDER"):
            for d in range(5):
                if not any(x.role in ("DISHWASHER", "BARTENDER") for x in used_by_day.get(d, [])):
                    placed = d
                    break
        if placed is None:
            placed = k % 5
            k += 1
        off_day[e.id] = placed
        used_by_day.setdefault(placed, []).append(e)

    # base shifts: balance S/A within roles
    role_count: dict[str, int] = {}
    for e in planned:
        night_worker = scenario.is_night_worker(scenario.emp_index[e.id])
        s = NIGHT if night_worker else MORNING if e.has_tag("morning_only") else (
            MORNING if role_count.get(e.role, 0) % 2 == 0 else EVENING)
        role_count[e.role] = role_count.get(e.role, 0) + 1
        for d in range(7):
            if not in_season[d]:
                shift[scenario.emp_index[e.id], d] = OFF
            elif e.id in ctx.approved_leaves and d in ctx.approved_leaves[e.id]:
                shift[scenario.emp_index[e.id], d] = LEAVE
            elif d == off_day[e.id]:
                shift[scenario.emp_index[e.id], d] = OFF
            else:
                shift[scenario.emp_index[e.id], d] = s
                if night_worker:  # the watchman holds the night watch
                    pos[scenario.emp_index[e.id], d] = scenario.watch_pos

    # fill positions by importance for each (day, shift)
    am0 = scenario.blocks["AM"][0]
    pm0 = scenario.blocks["PM"][0]
    for d in range(7):
        if not in_season[d]:
            continue
        for shift_code in (MORNING, EVENING):
            slot = am0 if shift_code == MORNING else pm0
            hours = np.zeros(n)
            for p_name in IMPORTANCE_ORDER:
                pi = scenario.pos_index[p_name]
                need = int(ctx.demand[d, pi, slot])
                have = sum(
                    1 for i in range(n)
                    if shift[i, d] == shift_code and pos[i, d] == pi
                )
                for _ in range(need - have):
                    cands = [
                        i for i in range(n)
                        if shift[i, d] == shift_code and pos[i, d] == -1
                        and p_name in scenario.employees[i].positions
                    ]
                    if not cands:
                        break
                    cands.sort(key=lambda i: (
                        scenario.employees[i].primary != p_name,      # primary first
                        -scenario.employees[i].experience,            # experienced first
                        hours[i],                                     # load balance
                        i,
                    ))
                    i = cands[0]
                    pos[i, d] = pi
                    hours[i] += 1

    # employees without a position on a working day -> eligible filler
    for i in range(n):
        for d in range(7):
            if shift[i, d] in (MORNING, EVENING) and pos[i, d] == -1:
                e = scenario.employees[i]
                # prefer a position with residual demand, else primary
                best, best_gap = None, -1
                for p_name in e.positions:
                    pi = scenario.pos_index[p_name]
                    slot = am0 if shift[i, d] == MORNING else pm0
                    gap = int(ctx.demand[d, pi, slot]) - sum(
                        1 for j in range(n) if shift[j, d] == shift[i, d] and pos[j, d] == pi)
                    if gap > best_gap:
                        best, best_gap = pi, gap
                pos[i, d] = best if best is not None else scenario.pos_index[e.primary or e.positions[0]]

    plan = Plan(shift, pos, ot)
    plan = structural_repair(plan, ctx, scenario, rng)
    info = SolveInfo("greedy", time.perf_counter() - t0, 1,
                     extra={"objective": evaluate(plan, ctx, scenario, collect_violations=False).objective_try})
    return plan, info
