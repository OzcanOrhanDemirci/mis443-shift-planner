"""LLM-only planner (comparison method, plan §8.5-6).

The whole problem is handed to the LLM as JSON; the returned plan is parsed
and scored AS IS (no repair) — the point is measuring what an LLM alone
does. Invalid JSON gets one retry, then "no plan produced"; a refused or
cut-off reply is "no plan produced" at once.
"""
from __future__ import annotations

import json
import re
import time
from datetime import timedelta

import numpy as np

from ..llm.client import LLMClient, LLMError
from ..llm.prompts import PLAN_SCHEMA, PLAN_SYSTEM_V1
from ..plan import Plan, WeekContext
from ..scenario import EVENING, LEAVE, MORNING, NIGHT, OFF, Scenario
from ..solvers import SolveInfo

PLAN_MAX_TOKENS = 64000

SHIFT_OF_NAME = {"MORNING": MORNING, "EVENING": EVENING, "NIGHT": NIGHT,
                 "OFF": OFF, "LEAVE": LEAVE}


def _user_prompt(ctx: WeekContext, scenario: Scenario) -> str:
    lines = [f"Week starting {ctx.week_start.isoformat()} (Monday)."]
    lines.append("Employees (id, name, eligible positions, notes):")
    for e in scenario.planned_employees:
        note = ("mornings-only" if e.has_tag("morning_only")
                else "night watch: NIGHT shifts only, every night but one" if e.has_tag("night_only")
                else "")
        lines.append(f"- {e.id} {e.name}: {', '.join(e.positions)} {note}")
    lines.append("Daily demand (position: morning/evening headcount):")
    for d, day in enumerate(ctx.days):
        row = []
        for p, (s, a) in scenario.demand[day.day_type].items():
            row.append(f"{p} {s}/{a}")
        lines.append(f"- {day.date.isoformat()} ({day.day_type}): " + ", ".join(row))
    lines.append(
        "Rules: one shift/day; one OFF day/week; HR mornings only; "
        "the night watchman works NIGHT at NIGHT_WATCH (21:30-05:00) and nothing else; "
        "cashier coverage matters most; 11h rest between shifts.")
    return "\n".join(lines)


def solve(
    ctx: WeekContext, scenario: Scenario, seed: int = 0, llm: LLMClient | None = None,
    **_,
) -> tuple[Plan, SolveInfo]:
    t0 = time.perf_counter()
    status = "ok"
    plan = _empty_plan(scenario)
    if llm is None:
        return plan, SolveInfo("llm_only", time.perf_counter() - t0, 0,
                               status="no_llm", extra={"reason": "no LLM client provided"})
    messages = [
        {"role": "system", "content": PLAN_SYSTEM_V1},
        {"role": "user", "content": _user_prompt(ctx, scenario)},
    ]
    data = None
    extra: dict = {}
    for attempt in range(2):
        try:
            # high effort and a large output budget: this method is the
            # comparison baseline, so the model gets every chance to plan well
            resp = llm.chat(messages, prompt_version="plan_v1", schema=PLAN_SCHEMA,
                            effort="high", max_tokens=PLAN_MAX_TOKENS)
        except LLMError as exc:
            # refused, cut off, unreachable or not recorded: the same request
            # again would not change the answer
            status = "llm_error"
            extra = {"reason": exc.reason, "detail": str(exc)}
            break
        try:
            text = re.sub(r"^```(?:json)?|```$", "", resp.content.strip(), flags=re.MULTILINE)
            data = json.loads(text)
            if not isinstance(data, dict):
                raise ValueError("reply is not a JSON object")
            break
        except (json.JSONDecodeError, ValueError):
            data = None
            status = "invalid_json"
            messages.append({"role": "assistant", "content": resp.content})
            messages.append({"role": "user", "content":
                             "Geçersiz JSON; yalnızca tek bir JSON nesnesi döndür."})
    if data:
        plan, n_parsed = _plan_from_llm(data, ctx, scenario)
        status = "ok" if n_parsed else "empty"
    return plan, SolveInfo("llm_only", time.perf_counter() - t0, 1, status=status,
                           extra=extra)


def _empty_plan(scenario: Scenario) -> Plan:
    n = scenario.n_employees
    shift = np.zeros((n, 7), dtype=np.int8)
    shift[0, :] = OFF  # owner
    pos = np.full((n, 7), -1, dtype=np.int8)
    pos[0, :] = -1
    # everyone else marked OFF too (no plan produced)
    shift[:, :] = OFF
    return Plan(shift, pos, np.zeros((n, 7), dtype=np.int8))


def _plan_from_llm(data: dict, ctx: WeekContext, scenario: Scenario) -> tuple[Plan, int]:
    n = scenario.n_employees
    shift = np.full((n, 7), OFF, dtype=np.int8)
    pos = np.full((n, 7), -1, dtype=np.int8)
    ot = np.zeros((n, 7), dtype=np.int8)
    week_start = ctx.week_start
    parsed = 0
    for a in data.get("assignments", []):
        i = scenario.emp_index.get(a.get("employee_id"))
        if i is None:
            continue
        d_raw = a.get("date", "")
        try:
            from datetime import date as _d
            d = (_d.fromisoformat(d_raw[:10]) - week_start).days
        except ValueError:
            m = re.search(r"(\d+)$", d_raw)
            d = int(m.group(1)) if m else -1
        if not 0 <= d <= 6:
            continue
        s = SHIFT_OF_NAME.get(a.get("shift"))
        if s is None:
            continue
        shift[i, d] = s
        p = a.get("position")
        if s in (MORNING, EVENING, NIGHT):
            pos[i, d] = scenario.pos_index[p] if p in scenario.pos_index else -1
            if pos[i, d] < 0:
                # LLM omitted a valid position: fall back to primary (scored as-is)
                prim = scenario.employees[i].primary or scenario.employees[i].positions[0]
                pos[i, d] = scenario.pos_index[prim]
        else:
            pos[i, d] = -1
        parsed += 1
    return Plan(shift, pos, ot), parsed
