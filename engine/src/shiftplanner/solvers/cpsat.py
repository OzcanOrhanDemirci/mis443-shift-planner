"""CP-SAT exact reference (plan §8.5-5), optional ortools dependency.

Same decision variables x[e,d,k,p] and hard rules as the rest of the engine;
the internal objective is linear (weighted understaffing with PEAK
multiplier, overtime, the owner's till/office hours and nights on site;
fairness simplified out). Experiments
always compare via the Python evaluator on the returned plan — CP-SAT's own
objective value and bound are reported alongside.
"""
from __future__ import annotations

import time

import numpy as np

from ..plan import Plan, WeekContext
from ..scenario import EVENING, LEAVE, MORNING, NIGHT, OFF, Scenario
from ..solvers import SolveInfo

try:
    from ortools.sat.python import cp_model
except ImportError as exc:  # pragma: no cover - optional extra
    raise ImportError(
        "ortools is not installed; install with `pip install '.[ortools]'`"
    ) from exc

DEFAULTS = {"time_limit_s": 20.0}


def solve(ctx: WeekContext, scenario: Scenario, seed: int = 0, **params) -> tuple[Plan, SolveInfo]:
    t0 = time.perf_counter()
    cfg = {**DEFAULTS, **params}
    m = cp_model.CpModel()
    n = scenario.n_employees
    planned = [i for i, e in enumerate(scenario.employees) if e.planned]
    w = scenario.weights
    T = scenario.slot_count
    am0 = scenario.blocks["AM"][0]
    pm0 = scenario.blocks["PM"][0]
    pk0, pk1 = scenario.blocks["PEAK"]
    in_season = [bool(x) for x in ctx.in_season]
    special = [bool(d0.is_special and d0.in_season) for d0 in ctx.days]
    night_days = {d: size for d, size in ctx.event_nights.items() if in_season[d]}
    w_pos = [int(w["understaffed_per_hour_try"][p]) for p in scenario.positions]
    peak_mult = np.ones(T)
    peak_mult[pk0:pk1] = float(w["peak_block_multiplier"])

    elig = {i: [scenario.pos_index[p] for p in scenario.employees[i].positions] for i in planned}
    # the night watchman works nights at the watch, every in-season night
    # but his one OFF; he is not part of the event-night team
    night_workers = {i for i in planned if scenario.is_night_worker(i)}
    team_pool = [i for i in planned if i not in night_workers]
    # a leave that falls after the season has closed is a closed day like any
    # other: the checker accepts only OFF there
    leave_days = {
        i: {d for d in ctx.approved_leaves.get(scenario.employees[i].id, set())
            if d < 7 and in_season[d]}
        for i in planned
    }

    # x[i, d, k, p] booleans; ot[i, d] int 0..3
    x: dict[tuple[int, int, int, int], object] = {}
    ot: dict[tuple[int, int], object] = {}
    for i in planned:
        for d in range(7):
            ot[i, d] = m.NewIntVar(0, 3, f"o{i}_{d}")
            for k in (MORNING, EVENING, NIGHT):
                for p in elig[i]:
                    x[i, d, k, p] = m.NewBoolVar(f"x{i}_{d}_{k}_{p}")

    def work(i: int, d: int):
        return sum(x[i, d, k, p] for k in (MORNING, EVENING, NIGHT) for p in elig[i])

    for i in planned:
        for d in range(7):
            if not in_season[d] or d in leave_days[i]:
                for k in (MORNING, EVENING, NIGHT):
                    for p in elig[i]:
                        m.Add(x[i, d, k, p] == 0)
                m.Add(ot[i, d] == 0)
                continue
            m.Add(work(i, d) <= 1)  # H2 one shift per day
            if i in night_workers:  # H15: nights only
                for k in (MORNING, EVENING):
                    for p in elig[i]:
                        m.Add(x[i, d, k, p] == 0)
            elif d not in night_days:
                for p in elig[i]:
                    m.Add(x[i, d, NIGHT, p] == 0)
            m.Add(ot[i, d] <= 3 * work(i, d))
            if scenario.employees[i].has_tag("morning_only"):
                for k in (EVENING, NIGHT):
                    for p in elig[i]:
                        m.Add(x[i, d, k, p] == 0)
        if not ctx.partial:  # H3 exactly one OFF
            m.Add(sum(work(i, d) for d in range(7)) == 7 - 1 - len(leave_days[i]))
        m.Add(sum(ot[i, d] for d in range(7)) <= int(scenario.overtime["max_per_week_h"]))  # H14
        base = float(ctx.season_ot_so_far[i]) if ctx.season_ot_so_far is not None else 0.0
        m.Add(sum(ot[i, d] for d in range(7)) <= int(scenario.overtime["season_cap_h"] - base))  # H7

    # H11 special days: no weekly OFF (unless on approved leave)
    for i in planned:
        for d in range(7):
            if special[d] and d not in leave_days[i]:
                m.Add(work(i, d) == 1)

    # H9 night teams: exact size, >= 1 cashier, next day OFF
    cashiers = [i for i in planned if scenario.employees[i].role == "CASHIER"]
    night_bool: dict[tuple[int, int], object] = {}
    for i in planned:
        for d in range(7):
            nb = m.NewBoolVar(f"n{i}_{d}")
            night_terms = [x[i, d, NIGHT, p] for p in elig[i]]
            if night_terms:
                m.Add(nb == sum(night_terms))
            else:
                m.Add(nb == 0)
            night_bool[i, d] = nb
    for d, required in sorted(night_days.items()):
        m.Add(sum(night_bool[i, d] for i in team_pool) == required)
        m.Add(sum(night_bool[i, d] for i in cashiers) >= 1)
        for i in team_pool:
            if d + 1 <= 6 and in_season[d + 1]:
                if (d + 1) in leave_days[i]:
                    # the checker wants an OFF after the night, a LEAVE is not one
                    m.Add(night_bool[i, d] == 0)
                else:
                    m.Add(work(i, d + 1) == 0).OnlyEnforceIf(night_bool[i, d])
            # night only on event days
            if d not in night_days:
                m.Add(night_bool[i, d] == 0)

    # H12/H13: on any in-season day at least one member of the pair works
    def pair(group):
        if len(group) < 2 or ctx.partial:
            return
        for d in range(7):
            if not in_season[d]:
                continue
            members = [i for i in group if d not in leave_days[i]]
            if len(members) < 2:
                continue
            m.Add(sum(work(i, d) for i in members) >= 1)

    pair(cashiers)
    pair([i for i in planned if scenario.employees[i].role in ("DISHWASHER", "BARTENDER")])

    # H4 rolling rest windows (tail contributes constants)
    tail = ctx.default_tail(n)
    for i in planned:
        for d in range(7):
            if not in_season[d]:
                continue
            rests = []
            for k in range(7):
                dd = d - 6 + k
                if dd < 0:
                    rests.append(1 if tail[i, 6 + dd] in (OFF, LEAVE) else 0)
                elif dd in leave_days[i] or not in_season[dd]:
                    rests.append(1)
                else:
                    rests.append(1 - work(i, dd))
            m.Add(sum(rests) >= 1)

    # coverage per (day, position, slot) with overtime extensions
    under: dict[tuple[int, int, int], object] = {}
    over: dict[tuple[int, int, int], object] = {}
    cash_i = scenario.pos_index["CASH"]
    for d in range(7):
        if not in_season[d]:
            continue
        for pi in range(scenario.n_positions):
            staff = [i for i in planned if pi in elig[i]]
            for t in range(T):
                if not staff:
                    cov = m.NewConstant(0)
                else:
                    cov = m.NewIntVar(0, len(staff), f"cov{d}_{pi}_{t}")
                    terms = []
                    for i in staff:
                        if t <= 7:
                            terms.append(x[i, d, MORNING, pi])
                        if t >= 5:
                            terms.append(x[i, d, EVENING, pi])
                        if 8 <= t <= 10:
                            terms.append((x[i, d, MORNING, pi], ot[i, d], t - 7))
                        if 2 <= t <= 4:
                            terms.append((x[i, d, EVENING, pi], ot[i, d], 5 - t))
                    linear = []
                    for term in terms:
                        if not isinstance(term, tuple):
                            linear.append(term)
                            continue
                        xv, o, need = term
                        y = m.NewBoolVar("")
                        z = m.NewBoolVar("")
                        m.Add(o >= need).OnlyEnforceIf(z)
                        m.Add(o <= need - 1).OnlyEnforceIf(z.Not())
                        m.AddBoolAnd([xv, z]).OnlyEnforceIf(y)
                        m.AddBoolOr([xv.Not(), z.Not(), y])
                        linear.append(y)
                    m.Add(cov == sum(linear))
                dpt = int(ctx.demand[d, pi, t])
                u = m.NewIntVar(0, max(dpt, 1), f"u{d}_{pi}_{t}")
                o = m.NewIntVar(0, len(staff) if staff else 1, f"ov{d}_{pi}_{t}")
                m.Add(u - o == dpt - cov)
                under[d, pi, t] = u
                over[d, pi, t] = o

    # the owner backfills as decode() does: one empty register, else the
    # office; those hours cost the owner rate instead of understaffing
    office_i = scenario.pos_index["OFFICE"]
    owner_w = int(w["owner_cash_per_hour_try"])
    obj_terms = []
    for d in range(7):
        if not in_season[d]:
            continue
        for t in range(T):
            at_cash = m.NewBoolVar(f"own_c{d}_{t}")
            m.Add(under[d, cash_i, t] >= 1).OnlyEnforceIf(at_cash)
            m.Add(under[d, cash_i, t] == 0).OnlyEnforceIf(at_cash.Not())
            office_gap = m.NewBoolVar(f"gap_o{d}_{t}")
            m.Add(under[d, office_i, t] >= 1).OnlyEnforceIf(office_gap)
            m.Add(under[d, office_i, t] == 0).OnlyEnforceIf(office_gap.Not())
            at_office = m.NewBoolVar(f"own_o{d}_{t}")
            m.AddBoolAnd([office_gap, at_cash.Not()]).OnlyEnforceIf(at_office)
            m.AddBoolOr([office_gap.Not(), at_cash, at_office])
            for pi, owner in ((cash_i, at_cash), (office_i, at_office)):
                coeff = int(w_pos[pi] * peak_mult[t])
                obj_terms.append((owner_w - coeff) * owner)
    for (d, pi, t), u in under.items():
        coeff = int(w_pos[pi] * peak_mult[t])
        if coeff:
            obj_terms.append(coeff * u)
    for (d, pi, t), o in over.items():
        obj_terms.append(int(w["overstaffed_per_hour_try"]) * o)
    # a night nobody holds the watch: the owner sleeps on site
    if scenario.night_watch:
        night_w = int(w["owner_night_watch_per_night_try"])
        wp = scenario.watch_pos
        for d in range(7):
            if not in_season[d]:
                continue
            held = sum(x[i, d, NIGHT, wp] for i in night_workers if wp in elig[i])
            obj_terms.append(night_w * (1 - held) if night_workers else night_w)
    for i in planned:
        for d in range(7):
            obj_terms.append(int(w["overtime_per_hour_try"]) * ot[i, d])
    m.Minimize(sum(obj_terms))

    solver = cp_model.CpSolver()
    solver.parameters.max_time_in_seconds = float(cfg["time_limit_s"])
    solver.parameters.random_seed = seed
    if cfg.get("workers"):
        solver.parameters.num_workers = int(cfg["workers"])
        solver.parameters.interleave_search = True
    status = solver.Solve(m)

    shift = np.zeros((n, 7), dtype=np.int8)
    pos_arr = np.full((n, 7), -1, dtype=np.int8)
    ot_arr = np.zeros((n, 7), dtype=np.int8)
    if status in (cp_model.OPTIMAL, cp_model.FEASIBLE):
        for i in planned:
            for d in range(7):
                if d in leave_days[i]:
                    shift[i, d] = LEAVE
                    continue
                if not in_season[d]:
                    shift[i, d] = OFF
                    continue
                found = None
                for k in (MORNING, EVENING, NIGHT):
                    for p in elig[i]:
                        if solver.Value(x[i, d, k, p]):
                            found = (k, p)
                            break
                    if found:
                        break
                if found is None:
                    shift[i, d] = OFF
                else:
                    k, p = found
                    shift[i, d] = k
                    pos_arr[i, d] = p
                    if k != NIGHT:
                        ot_arr[i, d] = solver.Value(ot[i, d])
    plan = Plan(shift, pos_arr, ot_arr)
    ok = status in (cp_model.OPTIMAL, cp_model.FEASIBLE)
    info = SolveInfo(
        "cpsat", time.perf_counter() - t0, 0,
        status=solver.StatusName(status).lower(),
        extra={
            "objective": solver.ObjectiveValue() if ok else None,
            "bound": solver.BestObjectiveBound() if ok else None,
        },
    )
    return plan, info
