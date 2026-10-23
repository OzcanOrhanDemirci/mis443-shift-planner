"""Disruption repair (plan §8.6): freeze days before the event, re-solve the
remaining days with a change penalty against the current plan, gate the
result through the rule checker.
"""
from __future__ import annotations

from dataclasses import dataclass, field

import numpy as np

from .evaluate import Evaluation, evaluate
from .plan import Plan, WeekContext
from .rules import Violation, validate
from .scenario import LEAVE, Scenario
from .simulator import Disruption
from .solvers import ga


@dataclass
class RepairOutcome:
    plan: Plan
    accepted: bool
    diff: list[dict] = field(default_factory=list)
    violations: list[Violation] = field(default_factory=list)
    n_changed: int = 0


def apply_disruption_to_context(
    ctx: WeekContext, scenario: Scenario, ev: Disruption, hot_days: set[int]
) -> WeekContext:
    """A context copy updated for a disruption: absence days become approved
    leaves; hot days raise FLOOR_LOW demand."""
    from .simulator import apply_hot_day

    approved = {k: set(v) for k, v in ctx.approved_leaves.items()}
    if ev.kind in ("sickness", "personal"):
        emp = scenario.employee_by_name(ev.employee) if ev.employee else None
        if emp is not None and ev.day not in approved.get(emp.id, set()):
            approved.setdefault(emp.id, set()).add(ev.day)
    demand = ctx.demand
    if ev.kind == "hot_day" or hot_days:
        demand = apply_hot_day(ctx.demand, scenario, hot_days)
    return WeekContext(
        week_start=ctx.week_start, days=ctx.days, demand=demand,
        event_nights=dict(ctx.event_nights), approved_leaves=approved,
        prev_tail=ctx.prev_tail, season_ot_so_far=ctx.season_ot_so_far,
        frozen=np.zeros((scenario.n_employees, 7), dtype=bool),
        reference_plan=None, preferences=ctx.preferences,
    )


def repair_for_event(
    plan: Plan,
    ctx: WeekContext,
    scenario: Scenario,
    ev: Disruption,
    seed: int = 0,
    hot_days: set[int] | None = None,
    solver: str = "ga",
    **solver_params,
) -> RepairOutcome:
    """Re-plan after one disruption with minimum change.

    Days at or before the arrival moment are frozen; the solver re-optimizes
    the rest with the current plan as reference (change penalty 400/assignment).
    """
    # evening arrivals freeze everything up to and including the arrival day;
    # morning arrivals (before the 08:30 shift start) still allow that day
    frozen_days = ev.arrive_day + 1 if ev.arrive_hour >= 12 else ev.arrive_day
    hot = hot_days or set()
    new_ctx = apply_disruption_to_context(ctx, scenario, ev, hot)
    n = scenario.n_employees
    frozen = np.zeros((n, 7), dtype=bool)
    frozen[:, : max(0, min(7, frozen_days))] = True
    new_ctx.frozen = frozen
    new_ctx.reference_plan = plan

    if solver == "ga":
        params = {"population": 24, "max_generations": 50, "patience": 12,
                  "elite": 2, **solver_params}
        candidate, info = ga.solve(new_ctx, scenario, seed=seed, seed_plan=plan, **params)
    else:
        from .solvers import get_solver
        mod = get_solver(solver)
        candidate, info = mod.solve(new_ctx, scenario, seed=seed, **solver_params)

    diff = []
    changed = 0
    for i, e in enumerate(scenario.employees):
        for d in range(7):
            if frozen[i, d]:
                continue
            old = (int(plan.shift[i, d]), int(plan.pos[i, d]), int(plan.ot[i, d]))
            new = (int(candidate.shift[i, d]), int(candidate.pos[i, d]), int(candidate.ot[i, d]))
            if old != new:
                changed += 1
                diff.append({
                    "employee": e.name, "day": d,
                    "from": _fmt(old, scenario), "to": _fmt(new, scenario),
                })
    violations = validate(candidate, new_ctx, scenario)
    accepted = not violations
    return RepairOutcome(candidate, accepted, diff, violations, changed)


def _fmt(assignment: tuple[int, int, int], scenario: Scenario) -> str:
    from .scenario import SHIFT_CODES
    s, p, o = assignment
    if s in (0, 4):
        return SHIFT_CODES[s]
    name = scenario.positions[p] if p >= 0 else "?"
    return f"{SHIFT_CODES[s]}/{name}" + (f"+{o}h" if o else "")


def try_swap(
    plan: Plan, ctx: WeekContext, scenario: Scenario, ev: Disruption
) -> RepairOutcome:
    """A swap is accepted only if the checker reports no new hard violations
    (plan §4.7: 'takas yalnız denetçi onaylarsa kabul edilir')."""
    a = scenario.employee_by_name(ev.employee) if ev.employee else None
    b = scenario.employee_by_name(ev.counterpart) if ev.counterpart else None
    if a is None or b is None or ev.other_day is None:
        return RepairOutcome(plan, True, [], [], 0)
    i, j = scenario.emp_index[a.id], scenario.emp_index[b.id]
    d1, d2 = ev.day, ev.other_day
    cand = plan.copy()
    cand.shift[i, d1], cand.shift[j, d2] = plan.shift[j, d2], plan.shift[i, d1]
    cand.pos[i, d1], cand.pos[j, d2] = plan.pos[j, d2], plan.pos[i, d1]
    cand.ot[i, d1], cand.ot[j, d2] = plan.ot[j, d2], plan.ot[i, d1]
    before = validate(plan, ctx, scenario)
    after = validate(cand, ctx, scenario)
    if len(after) > len(before):
        return RepairOutcome(plan, False, [], after, 0)
    diff = [{"employee": a.name, "day": d1, "from": _fmt((int(plan.shift[i, d1]), int(plan.pos[i, d1]), int(plan.ot[i, d1])), scenario),
             "to": _fmt((int(cand.shift[i, d1]), int(cand.pos[i, d1]), int(cand.ot[i, d1])), scenario)},
            {"employee": b.name, "day": d2, "from": _fmt((int(plan.shift[j, d2]), int(plan.pos[j, d2]), int(plan.ot[j, d2])), scenario),
             "to": _fmt((int(cand.shift[j, d2]), int(cand.pos[j, d2]), int(cand.ot[j, d2])), scenario)}]
    return RepairOutcome(cand, True, diff, after, 2)
