"""Weekly fatigue reading for the Team screen, using Mamdani inference."""
from __future__ import annotations

from dataclasses import dataclass

import numpy as np

from .plan import Plan, WeekContext
from .scenario import EVENING, MORNING, NIGHT, SHIFT_CODES, Scenario

# (value, membership) vertices. Constant endpoints extend the shoulder sets.
# 30 h is four 7.5 h shifts, 45 h is six, and 51 h uses all 6 h of weekly OT.
MEMBERSHIP_POINTS = {
    "weekly_hours": {
        "light": ((30, 1), (42, 0)),
        "normal_or_less": ((45, 1), (51, 0)),
        "high": ((45, 0), (51, 1)),
    },
    "consecutive_days": {
        "short": ((4, 1), (6, 0)),
        "long": ((4, 0), (6, 1)),
    },
    "late_shifts": {
        "few": ((1, 1), (5, 0)),
        "many": ((1, 0), (5, 1)),
    },
    "fatigue": {
        "low": ((0, 1), (18, 1), (42, 0)),
        "medium": ((40, 0), (55, 1), (70, 0)),
        "high": ((66, 0), (79, 1), (100, 1)),
    },
}

# (rule id, AND conditions, output set). Order breaks ties in the explanation.
RULES = [
    ("hours_and_run", (("weekly_hours", "high"), ("consecutive_days", "long")), "high"),
    ("hours_and_late", (("weekly_hours", "high"), ("late_shifts", "many")), "high"),
    ("light_hours", (("weekly_hours", "light"),), "low"),
    ("normal_and_few", (("weekly_hours", "normal_or_less"), ("late_shifts", "few")), "low"),
    ("normal_and_short", (("weekly_hours", "normal_or_less"), ("consecutive_days", "short")), "low"),
    ("long_run", (("consecutive_days", "long"),), "medium"),
    ("many_late", (("late_shifts", "many"),), "medium"),
    ("high_hours", (("weekly_hours", "high"), ("consecutive_days", "short"),
                    ("late_shifts", "few")), "medium"),
]

SCORE_AXIS = np.linspace(0, 100, 1001)


def membership(variable: str, term: str, values: float | np.ndarray) -> float | np.ndarray:
    """Evaluate a triangular or trapezoidal membership function."""
    vertices, degrees = zip(*MEMBERSHIP_POINTS[variable][term])
    return np.interp(values, vertices, degrees)


_OUTPUT_CURVES = {term: membership("fatigue", term, SCORE_AXIS)
                  for term in MEMBERSHIP_POINTS["fatigue"]}


@dataclass(frozen=True)
class FatigueInference:
    memberships: dict[str, dict[str, float]]
    rule_strengths: dict[str, float]
    aggregate: np.ndarray
    centroid: float


def infer_fatigue(weekly_hours: float, consecutive_days: int, late_shifts: int) -> FatigueInference:
    inputs = {"weekly_hours": weekly_hours, "consecutive_days": consecutive_days,
              "late_shifts": late_shifts}
    memberships = {
        var: {term: float(membership(var, term, value)) for term in MEMBERSHIP_POINTS[var]}
        for var, value in inputs.items()
    }
    strengths = {}
    aggregate = np.zeros_like(SCORE_AXIS)
    for rule_id, conditions, output in RULES:
        strength = min(memberships[var][term] for var, term in conditions)
        strengths[rule_id] = strength
        clipped = np.minimum(strength, _OUTPUT_CURVES[output])
        np.maximum(aggregate, clipped, out=aggregate)

    # Centre of the area under the aggregated output. The rule base covers
    # every input combination, including values above the legal limits.
    centroid = float(np.dot(SCORE_AXIS, aggregate) / aggregate.sum())
    return FatigueInference(memberships, strengths, aggregate, centroid)


@dataclass(frozen=True)
class EmployeeFatigue:
    employee_id: str
    score: int
    level: str
    weekly_hours: float
    consecutive_days: int
    late_shifts: int
    strongest_rule: str


def score_plan(plan: Plan, ctx: WeekContext, scenario: Scenario) -> list[EmployeeFatigue]:
    """Score each planned employee using the week and its available tail."""
    work_codes = (MORNING, EVENING, NIGHT)
    shift_hours = np.zeros(len(SHIFT_CODES))
    for code in work_codes:
        shift_hours[code] = scenario.shifts[SHIFT_CODES[code]].net_hours
    hours = (shift_hours[plan.shift] + plan.ot).sum(axis=1)

    # As in H4, include the previous Tuesday–Sunday when available. Only
    # streaks that reach a day in this week can count toward its maximum.
    sequence = np.concatenate([ctx.default_tail(scenario.n_employees), plan.shift], axis=1)
    streak = np.zeros(scenario.n_employees, dtype=int)
    longest = np.zeros_like(streak)
    for day, working in enumerate(np.isin(sequence, work_codes).T, start=-6):
        streak = np.where(working, streak + 1, 0)
        if day >= 0:
            np.maximum(longest, streak, out=longest)

    # Late work includes event and watch nights. H6 blocks quick returns
    # after a NIGHT; EVENING-to-MORNING is legal at exactly 11 h here. Count
    # exposure to late work itself, even on weeks without any turnaround.
    late = np.isin(plan.shift, (EVENING, NIGHT)).sum(axis=1)

    scores = []
    for employee in scenario.planned_employees:
        i = scenario.emp_index[employee.id]
        inputs = (float(hours[i]), int(longest[i]), int(late[i]))
        result = infer_fatigue(*inputs)
        score = round(result.centroid)
        level = "low" if score < 40 else "medium" if score < 70 else "high"
        strongest = max(result.rule_strengths, key=result.rule_strengths.__getitem__)
        scores.append(EmployeeFatigue(employee.id, score, level, *inputs, strongest))
    return scores
