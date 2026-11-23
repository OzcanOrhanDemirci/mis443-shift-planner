"""Single evaluator: objective (TRY-equivalent) + metrics (plan §5.4/§5.5).

Every method in the project is scored by this function and the same rule
checker. Real costs (overtime, night premium) and assumption-based penalty
equivalents are reported separately.
"""
from __future__ import annotations

from dataclasses import dataclass, field
from typing import Any

import numpy as np

from .plan import Decoded, Plan, WeekContext, decode
from .rules import Violation, validate, violation_counts
from .scenario import EVENING, MORNING, NIGHT, OFF, Scenario


@dataclass
class Evaluation:
    objective_try: float
    breakdown: dict[str, float]
    metrics: dict[str, float]
    violations: list[Violation] | None = None

    @property
    def n_violations(self) -> int:
        return int(self.metrics["n_hard_violations"])

    @property
    def feasible(self) -> bool:
        return self.n_violations == 0


def _peak_mask(scenario: Scenario) -> np.ndarray:
    pk0, pk1 = scenario.blocks["PEAK"]
    m = np.ones(scenario.slot_count, dtype=float)
    m[pk0:pk1] = float(scenario.weights["peak_block_multiplier"])
    return m


def evaluate(
    plan: Plan,
    ctx: WeekContext,
    scenario: Scenario,
    *,
    collect_violations: bool = True,
    decoded: Decoded | None = None,
) -> Evaluation:
    dec = decoded if decoded is not None else decode(plan, ctx, scenario)
    w = scenario.weights
    br: dict[str, float] = {}
    met: dict[str, float] = {}

    # --- hard violations ---
    counts = violation_counts(plan, ctx, scenario)
    n_hard = sum(counts.values())
    br["hard_violations"] = float(w["hard_violation_try"]) * n_hard
    met["n_hard_violations"] = n_hard
    for rule, c in counts.items():
        met[f"viol_{rule}"] = c
    viol_list = validate(plan, ctx, scenario) if collect_violations else None
    if viol_list is not None:
        met["legal_violations"] = sum(1 for x in viol_list if x.category == "legal")
        met["operational_violations"] = sum(1 for x in viol_list if x.category == "business")

    # --- understaffing / overstaffing ---
    peak_m = _peak_mask(scenario)[None, None, :]
    uw = np.array([w["understaffed_per_hour_try"][p] for p in scenario.positions])[None, :, None]
    under = dec.understaffed.astype(float)
    over = dec.overstaffed.astype(float)
    br["understaffed"] = float((under * uw * peak_m).sum())
    br["overstaffed"] = float(over.sum() * w["overstaffed_per_hour_try"])
    met["understaffed_hours"] = float(under.sum())
    met["understaffed_peak_hours"] = float(under[:, :, scenario.blocks["PEAK"][0]:scenario.blocks["PEAK"][1]].sum())
    met["understaffed_try"] = br["understaffed"]
    met["overstaffed_hours"] = float(over.sum())
    met["owner_cash_hours"] = float(dec.owner_cash.sum())
    met["owner_office_hours"] = float(dec.owner_office.sum())
    # the owner takes no salary: these hours price his time tied to the till
    # (or the office) while he cannot run the business, not a wage
    br["owner_cash"] = float((dec.owner_cash.sum() + dec.owner_office.sum()) * w["owner_cash_per_hour_try"])
    # nights nobody holds the watch: the owner sleeps on site (time cost)
    n_owner_nights = int(dec.owner_night.sum()) if dec.owner_night is not None else 0
    met["owner_night_watch_nights"] = n_owner_nights
    br["owner_night_watch"] = float(n_owner_nights * w.get("owner_night_watch_per_night_try", 0.0))

    # --- real money: overtime and night premiums ---
    ot_h = plan.ot.astype(float)
    br["overtime"] = float(ot_h.sum() * w["overtime_per_hour_try"])
    met["overtime_hours"] = float(ot_h.sum())
    met["overtime_try"] = br["overtime"]
    # the premium is the event-night premium; the watchman's nights are his
    # regular job, paid in his wage
    n_night = int(sum(len(team) for team in dec.night_team))
    br["night_premium"] = float(n_night * w["night_premium_try"])
    met["night_premium_try"] = br["night_premium"]

    # --- weekly hours distribution ---
    weekly_hours = 7.5 * dec.working.sum(axis=1) + ot_h.sum(axis=1)
    met["max_weekly_hours"] = float(weekly_hours.max())
    for thr in (45, 50, 55):
        met[f"n_over_{thr}"] = int((weekly_hours > thr + 1e-9).sum())

    # --- fatigue / key-person soft terms ---

    # runner streaks (> 2 consecutive days) — vectorized run-length
    runner = dec.working & (plan.pos == scenario.pos_index["RUNNER"])
    run = np.zeros_like(runner, dtype=np.int16)
    for d in range(7):
        if d > 0:
            run[:, d] = run[:, d - 1] + 1
        else:
            run[:, d] = 1
        run[:, d] = np.where(runner[:, d], run[:, d], 0)
    streak_days = int((run > 2).sum())
    br["runner_streak"] = float(streak_days * w["runner_streak_try"])
    met["runner_streak_violations"] = streak_days

    # evening -> morning turnarounds (legal but tiring, exactly 11 h rest)
    e2m = 0
    tail = ctx.prev_tail
    if tail is not None and tail.shape[0] == scenario.n_employees:
        e2m += int(((tail[:, 5] == EVENING) & (plan.shift[:, 0] == MORNING)).sum())
    e2m += int(((plan.shift[:, :6] == EVENING) & (plan.shift[:, 1:] == MORNING)).sum())
    br["evening_to_morning"] = float(e2m * w["evening_to_morning_try"])
    met["evening_to_morning"] = e2m

    # key-person gap: weekend/special evening restaurant without exp-3 waiter
    key_gaps = 0
    rest_i = scenario.pos_index["RESTAURANT"]
    exp3 = np.array([e.experience >= 3 for e in scenario.employees])
    for d, day in enumerate(ctx.days):
        if not (day.is_weekend or day.is_special) or not day.in_season:
            continue
        staff = np.where((plan.shift[:, d] == EVENING) & (plan.pos[:, d] == rest_i))[0]
        if not any(exp3[i] for i in staff):
            key_gaps += 1
    br["key_person_gap"] = float(key_gaps * w["key_person_gap_try"])
    met["key_person_gaps"] = key_gaps

    # each floor should have at least one experienced (>= 2) employee at the
    # PEAK block (plan §5.4): one gap per in-season day and floor without one.
    # Everyone on a MORNING or EVENING shift is present at PEAK (13:30-16:30);
    # a runner serves MID and LOW, the morning register is on LOW and the
    # evening register on MID (scenario note), every other position sits on
    # its own floor.
    floors = ("UP", "MID", "LOW")
    on_floor = np.zeros((2, scenario.n_positions, 3), dtype=bool)  # [M/E, P, floor]
    for p in scenario.positions:
        pi = scenario.pos_index[p]
        for k in range(2):
            if p == "RUNNER":
                fl = ("MID", "LOW")
            elif p == "CASH":
                fl = ("LOW",) if k == 0 else ("MID",)
            else:
                fl = (scenario.position_floor[p],)
            for f in fl:
                on_floor[k, pi, floors.index(f)] = True
    exp2 = np.array([e.experience >= 2 for e in scenario.employees])
    inexperience_gaps = 0
    for d, day in enumerate(ctx.days):
        if not day.in_season:
            continue
        covered = np.zeros(3, dtype=bool)
        for k, s_code in enumerate((MORNING, EVENING)):
            rows = np.where((plan.shift[:, d] == s_code) & exp2 & (plan.pos[:, d] >= 0))[0]
            if len(rows):
                covered |= on_floor[k, plan.pos[rows, d]].any(axis=0)
        inexperience_gaps += int((~covered).sum())
    br["peak_inexperience"] = float(inexperience_gaps * w["peak_inexperience_gap_try"])
    met["peak_inexperience_gaps"] = inexperience_gaps

    # helper pulls (Ramazan away from SECURITY) — vectorized
    primary_idx = np.full(scenario.n_employees, -1, dtype=np.int8)
    help_tag = np.zeros(scenario.n_employees, dtype=bool)
    for i, e in enumerate(scenario.employees):
        if e.primary:
            primary_idx[i] = scenario.pos_index[e.primary]
        help_tag[i] = e.has_tag("help_penalty")
    helps = int((help_tag[:, None] & dec.working & (plan.pos != primary_idx[:, None])).sum())
    br["help_pulled"] = float(helps * w["help_pulled_try"])
    met["help_pulled"] = helps

    # --- fairness (weekly cross-section; season view lives in the simulator) ---
    weekend = np.array([d.is_weekend and d.in_season for d in ctx.days])
    lowfloor_pos = {scenario.pos_index[p] for p in ("FLOOR_LOW",)}
    weekend_off = (plan.shift == OFF) & weekend[None, :]
    lowfloor = dec.working & np.isin(plan.pos, list(lowfloor_pos))
    # fairness compares the day staff; the night worker has another job
    planned_idx = [i for i, e in enumerate(scenario.employees)
                   if e.planned and not scenario.is_night_worker(i)]
    f_weekend = float(weekend_off[planned_idx].sum(axis=1).std())
    f_ot = float(ot_h[planned_idx].sum(axis=1).std())
    f_low = float(lowfloor[planned_idx].sum(axis=1).std())
    br["fairness"] = (w["weekend_off_fairness_try"] * f_weekend
                      + w["overtime_fairness_try"] * f_ot
                      + w["lowfloor_fairness_try"] * f_low)
    met["fairness_weekend_off_std"] = f_weekend
    met["fairness_overtime_std"] = f_ot
    met["fairness_lowfloor_std"] = f_low

    # --- preferences ---
    unmet = 0
    for eid, days in ctx.preferences.items():
        i = scenario.emp_index.get(eid)
        if i is None:
            continue
        for d in days:
            if plan.shift[i, d] != OFF:
                unmet += 1
    br["preferences"] = float(unmet * w["preference_unmet_try"])
    met["preference_unmet"] = unmet

    # --- change penalty vs reference plan (repair mode) ---
    if ctx.reference_plan is not None:
        ref = ctx.reference_plan
        changed = int(((plan.shift != ref.shift) | (plan.pos != ref.pos) | (plan.ot != ref.ot)).sum())
        not_frozen = ~ctx.frozen if ctx.frozen is not None else np.ones_like(plan.shift, bool)
        changed_unfrozen = int((((plan.shift != ref.shift) | (plan.pos != ref.pos) | (plan.ot != ref.ot)) & not_frozen).sum())
        br["change"] = float(changed_unfrozen * w["change_try"])
        met["changes_after_disruptions"] = changed_unfrozen

    objective = float(sum(br.values()))
    met["objective_try"] = objective
    # keep real vs assumed costs separable
    met["real_cost_try"] = met["overtime_try"] + met["night_premium_try"]
    met["assumed_cost_try"] = objective - met["real_cost_try"]
    return Evaluation(objective, br, met, viol_list)
