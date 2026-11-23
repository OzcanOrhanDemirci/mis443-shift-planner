"""Hard rule checker H1-H15 (plan §5.3).

``validate`` returns structured ``Violation`` records; ``violation_counts``
returns per-rule counts only (fast path for the GA fitness).
"""
from __future__ import annotations

from dataclasses import dataclass
from typing import Any

import numpy as np

from .plan import Plan, WeekContext
from .scenario import EVENING, LEAVE, MORNING, NIGHT, OFF, SHIFT_CODES, Scenario

LEGAL_RULES = {"H2", "H3", "H4", "H5", "H6", "H7", "H8"}


@dataclass(frozen=True)
class Violation:
    rule: str
    category: str  # "legal" | "business"
    employee_id: str | None
    employee_name: str | None
    day: int | None
    message_tr: str
    message_en: str
    values: dict[str, Any]

    def to_dict(self) -> dict:
        return {
            "rule": self.rule,
            "category": self.category,
            "employee_id": self.employee_id,
            "employee_name": self.employee_name,
            "day": self.day,
            "message_tr": self.message_tr,
            "message_en": self.message_en,
            "values": self.values,
        }


def _elig_matrix(scenario: Scenario) -> np.ndarray:
    m = np.zeros((scenario.n_employees, scenario.n_positions), dtype=bool)
    for i, e in enumerate(scenario.employees):
        for p in e.positions:
            m[i, scenario.pos_index[p]] = True
    return m


def _checks(plan: Plan, ctx: WeekContext, scenario: Scenario) -> dict[str, Any]:
    """Boolean masks/counts per rule. Days are 0..6 (Mon..Sun)."""
    out: dict[str, Any] = {}
    shift, pos, ot = plan.shift, plan.pos, plan.ot
    n = scenario.n_employees
    working = (shift == MORNING) | (shift == EVENING) | (shift == NIGHT)
    elig = _elig_matrix(scenario)
    in_season = ctx.in_season

    # H1: eligibility and position consistency (vectorized)
    pos_ok = np.where(
        working,
        elig[np.arange(n)[:, None], np.maximum(pos, 0)] & (pos >= 0),
        pos == -1,
    )
    out["H1"] = ~pos_ok

    # H2: valid shift codes (representation allows one shift per day)
    out["H2"] = (shift < 0) | (shift >= len(SHIFT_CODES))

    # H3: exactly one OFF per full week; out-of-season days must be OFF.
    # A wrong OFF count is recorded once per employee (marked on day 0).
    off = shift == OFF
    off_in_season = off & in_season[None, :]
    n_off = off_in_season.sum(axis=1)
    planned = np.array([e.planned for e in scenario.employees])
    if ctx.partial:
        h3 = np.zeros(n, dtype=bool)
    else:
        h3 = (n_off != 1) & planned  # the unplanned owner keeps no weekly OFF
    out_of_season = ~in_season[None, :]
    h3_mask = np.zeros((n, 7), dtype=bool)
    h3_mask[:, 0] = h3
    h3_mask |= working & out_of_season
    h3_mask |= (shift == LEAVE) & out_of_season
    out["H3"] = h3_mask

    # H4: every rolling 7-day window ending on an in-season day has >= 1 rest day
    tail = ctx.default_tail(n) if ctx.prev_tail is not None else np.full((n, 6), OFF, dtype=np.int8)
    seq = np.concatenate([tail, shift], axis=1)  # [E, 13]
    rest = (seq == OFF) | (seq == LEAVE)
    h4 = np.zeros((n, 7), dtype=bool)
    for d in range(7):
        if not in_season[d]:
            continue
        end = 6 + d  # index in seq
        window = rest[:, end - 6:end + 1]
        h4[:, d] = ~window.any(axis=1)
    out["H4"] = h4

    # H5: daily work <= 11 h
    daily_hours = 7.5 * working + ot
    out["H5"] = daily_hours > 11.0

    # H6: >= 11 h rest between shifts. A night ends at 05:00, so a MORNING
    # (08:30) or EVENING (13:30) shift the next day is too soon; the next
    # night (21:30, 16.5 h later) is fine, as for the night watchman.
    h6 = np.zeros((n, 7), dtype=bool)
    night = shift == NIGHT
    day_shift = (shift == MORNING) | (shift == EVENING)
    for d in range(7):
        if d == 0:
            prev_night = (tail[:, 5] == NIGHT) if ctx.prev_tail is not None else np.zeros(n, dtype=bool)
        else:
            prev_night = night[:, d - 1]
        h6[:, d] = prev_night & day_shift[:, d]
    out["H6"] = h6
    # the night watch is not part of the event team (H9 is about the team)
    watch = night & (pos == scenario.watch_pos) if scenario.night_watch else np.zeros_like(night)
    team_night = night & ~watch

    # H7: season overtime cap
    week_ot = ot.sum(axis=1).astype(float)
    base_ot = ctx.season_ot_so_far if ctx.season_ot_so_far is not None else np.zeros(n)
    out["H7"] = (base_ot + week_ot) > float(scenario.overtime["season_cap_h"])
    out["_week_ot"] = week_ot

    # H8: no overtime on night shifts (representation guards; check anyway)
    out["H8"] = night & (ot > 0)

    # H9: event-night teams (size, cashier, only on event nights) and the
    # OFF day after an event night; the night watch is outside the team
    cashiers = [i for i, e in enumerate(scenario.employees) if e.role == "CASHIER"]
    h9_days: dict[int, str] = {}
    for d in range(7):
        team = np.where(team_night[:, d])[0]
        required = ctx.event_nights.get(d)
        if required is None:
            if len(team):
                h9_days[d] = "no_event"
            continue
        if len(team) != required:
            h9_days[d] = "size"
            continue
        if not any(i in cashiers for i in team):
            h9_days[d] = "cashier"
    next_off_bad = np.zeros((n, 7), dtype=bool)
    for d in range(7):
        if not team_night[:, d].any():
            continue
        if d + 1 <= 6 and in_season[d + 1]:
            next_off_bad[:, d + 1] = team_night[:, d] & (shift[:, d + 1] != OFF)
    out["H9"] = next_off_bad
    out["_h9_days"] = h9_days
    out["_night"] = night

    # H10: approved leave days must be LEAVE (in-season days only; outside
    # the season there is no assignment to conflict with)
    h10 = np.zeros((n, 7), dtype=bool)
    for eid, days in ctx.approved_leaves.items():
        i = scenario.emp_index.get(eid)
        if i is None:
            continue
        for d in days:
            if in_season[d]:
                h10[i, d] = shift[i, d] != LEAVE
    out["H10"] = h10

    # H11: no weekly OFF on special days (planned employees; owner is unplanned)
    special = np.array([d.is_special and d.in_season for d in ctx.days])
    out["H11"] = off & special[None, :] & planned[:, None]

    # H12: cashiers may not share an OFF day; H13: dishwasher & bartender likewise
    def pair_rule(role_a, role_b=None):
        mask = np.zeros(7, dtype=bool)
        idx_a = [i for i, e in enumerate(scenario.employees) if e.role == role_a]
        idx_b = [i for i, e in enumerate(scenario.employees) if e.role == role_b] if role_b else idx_a
        for d in range(7):
            if in_season[d] and all(off[i, d] for i in idx_a) and all(off[i, d] for i in idx_b):
                mask[d] = True
        return mask

    out["H12"] = pair_rule("CASHIER")
    out["H13"] = pair_rule("DISHWASHER", "BARTENDER")

    # H14: weekly overtime cap
    out["H14"] = week_ot > float(scenario.overtime["max_per_week_h"])

    # H15: role constraints. HR mornings only; the owner is never scheduled;
    # the night watchman works only night shifts at the watch, and the watch
    # position is only ever held on a night shift
    h15 = np.zeros((n, 7), dtype=bool)
    for i, e in enumerate(scenario.employees):
        if e.has_tag("morning_only"):
            h15[i] = working[i] & (shift[i] != MORNING)
        if e.has_tag("night_only"):
            h15[i] = working[i] & ~watch[i]
        if not e.planned:
            h15[i] = working[i]
    if scenario.night_watch:
        h15 |= working & (pos == scenario.watch_pos) & (shift != NIGHT)
    out["H15"] = h15
    out["_working"] = working
    return out


def violation_counts(plan: Plan, ctx: WeekContext, scenario: Scenario) -> dict[str, int]:
    checks = _checks(plan, ctx, scenario)
    counts: dict[str, int] = {}
    for rule in ("H1", "H2", "H3", "H4", "H5", "H6", "H8", "H10", "H11", "H15"):
        counts[rule] = int(checks[rule].sum())
    counts["H7"] = int(checks["H7"].sum())
    counts["H14"] = int(checks["H14"].sum())
    counts["H9"] = len(checks["_h9_days"]) + int(checks["H9"].sum())
    counts["H12"] = int(checks["H12"].sum())
    counts["H13"] = int(checks["H13"].sum())
    return counts


def validate(plan: Plan, ctx: WeekContext, scenario: Scenario) -> list[Violation]:
    """Detailed violation list for reports and tests."""
    checks = _checks(plan, ctx, scenario)
    emps = scenario.employees
    v: list[Violation] = []

    def add(rule, i, d, tr, en, values):
        cat = "legal" if rule in LEGAL_RULES else "business"
        e = emps[i] if i is not None else None
        v.append(Violation(rule, cat, e.id if e else None, e.name if e else None,
                           d if d is not None else None, tr, en, values))

    def day_date(d):
        return ctx.days[d].date.isoformat() if d is not None else None

    for rule, mask in (("H1", checks["H1"]), ("H2", checks["H2"]), ("H3", checks["H3"]),
                       ("H4", checks["H4"]), ("H5", checks["H5"]), ("H6", checks["H6"]),
                       ("H8", checks["H8"]), ("H10", checks["H10"]), ("H11", checks["H11"]),
                       ("H15", checks["H15"])):
        for i, d in zip(*np.where(mask)):
            i, d = int(i), int(d)
            p = scenario.positions[int(plan.pos[i, d])] if plan.pos[i, d] >= 0 else None
            sh_code = int(plan.shift[i, d])
            sh = SHIFT_CODES[sh_code] if 0 <= sh_code < len(SHIFT_CODES) else f"INVALID({sh_code})"
            tr_map = {
                "H1": (f"{emps[i].name}, gün {d + 1}: pozisyon '{p}' kişinin uygun pozisyonlarında değil.",
                       f"{emps[i].name}, day {d + 1}: position '{p}' is not eligible for this employee.",
                       {"position": p}),
                "H2": (f"{emps[i].name}, gün {d + 1}: geçersiz vardiya kodu.",
                       f"{emps[i].name}, day {d + 1}: invalid shift code.", {"shift": sh}),
                "H3": (f"{emps[i].name}: haftalık izin günü sayısı hatalı.",
                       f"{emps[i].name}: wrong number of weekly OFF days.", {}),
                "H4": (f"{emps[i].name}, {day_date(d)}: kayan 7 günlük pencerede dinlenme günü yok.",
                       f"{emps[i].name}, {day_date(d)}: no rest day in the rolling 7-day window.", {}),
                "H5": (f"{emps[i].name}, gün {d + 1}: günlük çalışma 11 saati aşıyor.",
                       f"{emps[i].name}, day {d + 1}: daily work exceeds 11 h.", {}),
                "H6": (f"{emps[i].name}, gün {d + 1}: gece vardiyası sonrası yeterli dinlenme yok.",
                       f"{emps[i].name}, day {d + 1}: insufficient rest after a night shift.", {}),
                "H8": (f"{emps[i].name}, gün {d + 1}: gece vardiyasına fazla mesai eklenemez.",
                       f"{emps[i].name}, day {d + 1}: overtime cannot be added to a night shift.", {}),
                "H10": (f"{emps[i].name}, gün {d + 1}: onaylı izin gününde planlama yapılamaz.",
                        f"{emps[i].name}, day {d + 1}: assignment on an approved leave day.", {}),
                "H11": (f"{emps[i].name}, {day_date(d)}: özel günlerde haftalık izin verilmez.",
                        f"{emps[i].name}, {day_date(d)}: no weekly OFF on special days.", {}),
                "H15": (f"{emps[i].name}, gün {d + 1}: rol kısıtı ihlali (İK sabah / gece bekçisi yalnız gece / patron planlanmaz).",
                        f"{emps[i].name}, day {d + 1}: role constraint (HR mornings only / night watch nights only / owner unplanned).", {}),
            }
            tr, en, values = tr_map[rule]
            add(rule, i, d, tr, en, values)

    for i in np.where(checks["H7"])[0]:
        i = int(i)
        total = float(checks["_week_ot"][i])
        add("H7", i, None,
            f"{emps[i].name}: sezonluk fazla mesai {total:.0f} saati aşıyor (sınır 270).",
            f"{emps[i].name}: season overtime exceeds the 270 h cap.",
            {"week_ot": total, "cap": 270})

    for i in np.where(checks["H14"])[0]:
        i = int(i)
        total = float(checks["_week_ot"][i])
        add("H14", i, None,
            f"{emps[i].name}: haftalık fazla mesai {total:.0f} sa > 6 sa sınırı.",
            f"{emps[i].name}: weekly overtime {total:.0f} h > 6 h cap.",
            {"week_ot": total, "cap": 6})

    tr_h9 = {
        "no_event": ("etkinlik gecesi olmayan güne etkinlik ekibi konmuş",
                     "event-team night shift on a non-event day"),
        "size": ("etkinlik gecesi ekibi kişi sayısı talebe eşit değil",
                 "event-night team size does not match the requirement"),
        "cashier": ("etkinlik gecesi ekibinde en az bir kasiyer olmalı",
                    "event-night team must contain at least one cashier"),
    }
    for d, why in checks["_h9_days"].items():
        tr, en = tr_h9[why]
        add("H9", None, d, f"Gün {d + 1}: {tr}.", f"Day {d + 1}: {en}.",
            {"required": ctx.event_nights.get(d), "why": why})
    for i, d in zip(*np.where(checks["H9"])):
        add("H9", int(i), int(d),
            f"{emps[int(i)].name}: etkinlik gecesinden sonraki gün izin olmalı.",
            f"{emps[int(i)].name}: the day after an event night must be OFF.", {})

    for d in np.where(checks["H12"])[0]:
        add("H12", None, int(d),
            f"Gün {int(d) + 1}: iki kasiyer aynı gün izinli olamaz.",
            f"Day {int(d) + 1}: the two cashiers may not share an OFF day.", {})
    for d in np.where(checks["H13"])[0]:
        add("H13", None, int(d),
            f"Gün {int(d) + 1}: bulaşıkçı ve barmen aynı gün izinli olamaz.",
            f"Day {int(d) + 1}: dishwasher and bartender may not share an OFF day.", {})

    v.sort(key=lambda x: (x.rule, x.employee_id or "", x.day if x.day is not None else -1))
    return v
