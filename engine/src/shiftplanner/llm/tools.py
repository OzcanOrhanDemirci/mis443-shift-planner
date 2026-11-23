"""Agent tools (plan §8.7): read-only views of the plan plus checker-gated
proposals. The agent never mutates the plan; it returns `proposed_action`
for the manager to approve in the app."""
from __future__ import annotations

from dataclasses import dataclass
from datetime import date

import numpy as np

from ..evaluate import evaluate
from ..plan import Plan, WeekContext
from ..repair import repair_for_event
from ..rules import validate
from ..scenario import EVENING, MORNING, NIGHT, OFF, SHIFT_CODES, Scenario
from ..simulator import Disruption
from .dates import resolve_date


@dataclass
class AgentContext:
    scenario: Scenario
    ctx: WeekContext
    plan: Plan


def get_week_plan(ac: AgentContext) -> dict:
    """Compact per-day summary of the current plan."""
    out = []
    for d, day in enumerate(ac.ctx.days):
        entries = []
        for i, e in enumerate(ac.scenario.employees):
            s = ac.plan.shift[i, d]
            if s in (MORNING, EVENING, NIGHT):
                entries.append({
                    "employee": e.name,
                    "shift": SHIFT_CODES[int(s)],
                    "position": ac.scenario.positions[int(ac.plan.pos[i, d])],
                })
        out.append({"date": day.date.isoformat(), "staff": entries})
    return {"week_start": ac.ctx.week_start.isoformat(), "days": out}


def who_is_working(ac: AgentContext, date_expr: str, shift: str | None = None) -> dict:
    d = _day_index(ac, date_expr)
    if d is None:
        return {"error": "date not resolved"}
    names = []
    for i, e in enumerate(ac.scenario.employees):
        s = int(ac.plan.shift[i, d])
        code = SHIFT_CODES[s] if s < len(SHIFT_CODES) else "?"
        if shift is None or code == shift or (shift == "ALL" and code in ("MORNING", "EVENING", "NIGHT")):
            if code in ("MORNING", "EVENING", "NIGHT"):
                names.append(f"{e.name} ({code}/{ac.scenario.positions[int(ac.plan.pos[i, d])]})")
    return {"date": ac.ctx.days[d].date.isoformat(), "working": names}


def employee_hours(ac: AgentContext, name: str) -> dict:
    emp = ac.scenario.employee_by_name(name)
    if emp is None:
        return {"error": f"unknown employee {name}"}
    i = ac.scenario.emp_index[emp.id]
    working = int(sum(
        1 for d in range(7) if ac.plan.shift[i, d] in (MORNING, EVENING, NIGHT)))
    ot = float(ac.plan.ot[i].sum())
    return {
        "employee": emp.name,
        "shifts": working,
        "weekly_hours": 7.5 * working + ot,
        "overtime_hours": ot,
        "season_overtime_so_far": float(ac.ctx.season_ot_so_far[i])
        if ac.ctx.season_ot_so_far is not None else 0.0,
    }


def check_change(ac: AgentContext, employee: str, date_expr: str,
                 shift: str, position: str | None = None) -> dict:
    """Would this single assignment break any hard rule?"""
    emp = ac.scenario.employee_by_name(employee)
    d = _day_index(ac, date_expr)
    if emp is None or d is None:
        return {"error": "unknown employee or date"}
    i = ac.scenario.emp_index[emp.id]
    cand = ac.plan.copy()
    code = {"MORNING": MORNING, "EVENING": EVENING, "NIGHT": NIGHT, "OFF": OFF}.get(shift)
    if code is None:
        return {"error": f"unknown shift {shift}"}
    if position and position not in ac.scenario.pos_index:
        return {"error": f"unknown position {position}"}
    cand.shift[i, d] = code
    cand.pos[i, d] = ac.scenario.pos_index[position] if position else -1
    cand.ot[i, d] = 0
    vs = [v.to_dict() for v in validate(cand, ac.ctx, ac.scenario)]
    return {"valid": not vs, "new_violations": vs}


def propose_repair(ac: AgentContext, employee: str, date_expr: str,
                   reason: str = "personal") -> dict:
    """GA minimum-change repair for an absence; returns the diff, never applies."""
    emp = ac.scenario.employee_by_name(employee)
    if emp is None:
        return {"error": f"unknown employee {employee}"}
    d = _day_index(ac, date_expr)
    if d is None:
        return {"error": "date not resolved"}
    kind = reason if reason in ("sickness", "personal") else "personal"
    ev = Disruption(kind, d, max(0, d - 1), 21, emp.name, None, "tool request")
    out = repair_for_event(ac.plan, ac.ctx, ac.scenario, ev, seed=7)
    return {
        "applied": False,
        # an empty diff means something different for someone who is off
        "currently_assigned": _assignment(ac, ac.scenario.emp_index[emp.id], d),
        "n_changed": out.n_changed,
        "diff": out.diff[:10],
        "violations": [v.to_dict() for v in out.violations],
    }


def explain_violation(ac: AgentContext, rule: str | None = None) -> dict:
    """The plan's hard-rule violations: of one rule, or of all when none is named."""
    found = validate(ac.plan, ac.ctx, ac.scenario)
    if not rule:
        by_rule: dict[str, int] = {}
        for v in found:
            by_rule[v.rule] = by_rule.get(v.rule, 0) + 1
        return {"rule": "ALL", "count": len(found), "by_rule": by_rule,
                "violations": [v.to_dict() for v in found[:8]]}
    vs = [v.to_dict() for v in found if v.rule == rule.upper()]
    return {"rule": rule.upper(), "count": len(vs), "violations": vs[:5]}


def _assignment(ac: AgentContext, i: int, d: int) -> str:
    s = int(ac.plan.shift[i, d])
    code = SHIFT_CODES[s] if s < len(SHIFT_CODES) else "?"
    if s in (MORNING, EVENING, NIGHT):
        return f"{code}/{ac.scenario.positions[int(ac.plan.pos[i, d])]}"
    return code


def _soft_cost(ev) -> float:
    return ev.objective_try - ev.breakdown.get("hard_violations", 0.0)


def what_if(ac: AgentContext, employee: str, date_expr: str) -> dict:
    """Coverage/cost delta if someone cannot come on a day."""
    emp = ac.scenario.employee_by_name(employee)
    d = _day_index(ac, date_expr)
    if emp is None or d is None:
        return {"error": "unknown employee or date"}
    i = ac.scenario.emp_index[emp.id]
    before = evaluate(ac.plan, ac.ctx, ac.scenario, collect_violations=False)
    cand = ac.plan.copy()
    if cand.shift[i, d] in (MORNING, EVENING, NIGHT):
        cand.shift[i, d] = OFF
        cand.pos[i, d] = -1
        cand.ot[i, d] = 0
    after = evaluate(cand, ac.ctx, ac.scenario, collect_violations=False)
    # the objective adds a large penalty per broken hard rule; a manager
    # asking about cost wants the money and the broken rules apart
    return {
        "currently_assigned": _assignment(ac, i, d),
        "cost_delta_try": round(_soft_cost(after) - _soft_cost(before), 2),
        "new_hard_violations": int(after.metrics["n_hard_violations"]
                                   - before.metrics["n_hard_violations"]),
        "understaffed_hours_delta": after.metrics["understaffed_hours"]
        - before.metrics["understaffed_hours"],
    }


def _day_index(ac: AgentContext, date_expr: str) -> int | None:
    from datetime import datetime
    d = resolve_date(date_expr, datetime.combine(ac.ctx.week_start, datetime.min.time()))
    if d is None:
        iso = date.fromisoformat(date_expr) if re_iso(date_expr) else None
        d = iso
    if d is None:
        return None
    delta = (d - ac.ctx.week_start).days
    return delta if 0 <= delta <= 6 else None


def re_iso(s: str) -> bool:
    try:
        date.fromisoformat(s)
        return True
    except ValueError:
        return False


TOOLS = {
    "get_week_plan": get_week_plan,
    "who_is_working": who_is_working,
    "employee_hours": employee_hours,
    "check_change": check_change,
    "propose_repair": propose_repair,
    "explain_violation": explain_violation,
    "what_if": what_if,
}
