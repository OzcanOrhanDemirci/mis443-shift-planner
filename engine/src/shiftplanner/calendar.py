"""Calendar helpers: day types, season weeks, event nights, demand matrices.

All randomness flows through a ``numpy.random.Generator`` supplied by the
caller (determinism rule, plan §8.1).
"""
from __future__ import annotations

from dataclasses import dataclass
from datetime import date, timedelta

import numpy as np

from .scenario import DAY_TYPES, Employee, Scenario

DAY_NAMES_TR = (
    "pazartesi", "salı", "çarşamba", "perşembe", "cuma", "cumartesi", "pazar",
)


@dataclass(frozen=True)
class DayInfo:
    date: date
    day_type: str  # "weekday" | "weekend" | "special"
    peak: bool
    special_name: str | None
    in_season: bool

    @property
    def is_special(self) -> bool:
        return self.day_type == "special"

    @property
    def is_weekend(self) -> bool:
        return self.date.weekday() >= 5


def day_type_of(d: date, scenario: Scenario) -> str:
    if d in scenario.special_days:
        return "special"
    if d.weekday() >= 5:
        return "weekend"
    return "weekday"


def make_day_info(d: date, scenario: Scenario) -> DayInfo:
    dt = day_type_of(d, scenario)
    in_season = scenario.season_start <= d <= scenario.season_end
    return DayInfo(
        date=d,
        day_type=dt,
        peak=d.month in scenario.peak_months,
        special_name=scenario.special_days.get(d),
        in_season=in_season,
    )


def week_days(week_start: date) -> list[date]:
    """The 7 days (Mon..Sun) of a plan week."""
    return [week_start + timedelta(days=i) for i in range(7)]


def season_week_starts(scenario: Scenario) -> list[date]:
    """All Monday week starts overlapping the season (last one may be partial)."""
    starts: list[date] = []
    d = scenario.season_start
    while d <= scenario.season_end:
        starts.append(d)
        d += timedelta(days=7)
    return starts


def day_infos_for_week(week_start: date, scenario: Scenario) -> list[DayInfo]:
    return [make_day_info(d, scenario) for d in week_days(week_start)]


def generate_event_nights(
    week_start: date, scenario: Scenario, rng: np.random.Generator
) -> list[date]:
    """Saturday event nights for one week.

    Probability is 0.6 on peak Saturdays (Jul/Aug), 0.25 otherwise.
    A night whose *next* day is a special day (no-OFF rule) is never
    generated (plan §4.6).
    """
    nights: list[date] = []
    cfg = scenario.night_event["saturday_prob"]
    for d in week_days(week_start):
        if d.weekday() != 5 or not (scenario.season_start <= d <= scenario.season_end):
            continue
        prob = float(cfg["peak"] if d.month in scenario.peak_months else cfg["other"])
        if rng.random() < prob:
            next_day = d + timedelta(days=1)
            if next_day in scenario.special_days:
                continue
            nights.append(d)
    return nights


def demand_for_day(day: DayInfo, scenario: Scenario) -> np.ndarray:
    """Demand matrix [P, T] for one day (base table + peak adds, no shocks).

    AM slots carry the morning-shift demand, PEAK slots the sum of morning
    and evening demand, PM slots the evening demand (plan §4.2/§4.5).
    """
    n_pos = scenario.n_positions
    n_slots = scenario.slot_count
    dem = np.zeros((n_pos, n_slots), dtype=np.int16)
    table = scenario.demand[day.day_type]
    am0, am1 = scenario.blocks["AM"]
    pk0, pk1 = scenario.blocks["PEAK"]
    pm0, pm1 = scenario.blocks["PM"]
    for p, (s, a) in table.items():
        pi = scenario.pos_index[p]
        dem[pi, am0:am1] = s
        dem[pi, pk0:pk1] = s + a
        dem[pi, pm0:pm1] = a
    if day.peak:
        for rule in scenario.peak_add:
            if day.day_type not in rule["day_types"]:
                continue
            pi = scenario.pos_index[rule["position"]]
            add = int(rule["add"])
            if rule["shift"] == "MORNING":
                dem[pi, am0:am1] += add
                dem[pi, pk0:pk1] += add
            else:
                dem[pi, pk0:pk1] += add
                dem[pi, pm0:pm1] += add
    if not day.in_season:
        dem[:, :] = 0
    return dem


def demand_matrix(days: list[DayInfo], scenario: Scenario) -> np.ndarray:
    """Demand [7, P, T] for a week."""
    return np.stack([demand_for_day(d, scenario) for d in days])


def weekly_demand_totals(days: list[DayInfo], scenario: Scenario) -> dict[str, int]:
    """Person-shift demand per position for the week (morning + evening)."""
    totals = {p: 0 for p in scenario.positions}
    for day in days:
        if not day.in_season:
            continue
        for p, (s, a) in scenario.demand[day.day_type].items():
            extra_s = extra_a = 0
            if day.peak:
                for rule in scenario.peak_add:
                    if rule["position"] == p and day.day_type in rule["day_types"]:
                        if rule["shift"] == "MORNING":
                            extra_s += int(rule["add"])
                        else:
                            extra_a += int(rule["add"])
            totals[p] += s + a + extra_s + extra_a
    return totals


def weekly_supply_by_position(scenario: Scenario, employees: tuple[Employee, ...] | None = None) -> dict[str, int]:
    """Max person-shifts per position: eligible employees x 6 working days."""
    if employees is None:
        employees = scenario.planned_employees
    supply = {p: 0 for p in scenario.positions}
    for e in employees:
        for p in e.positions:
            supply[p] += 6
    return supply


# Weeks where every day type mix occurs; useful for tests and the capacity check.
def representative_weeks(scenario: Scenario, n: int = 3, seed: int = 0) -> list[date]:
    starts = season_week_starts(scenario)
    if n >= len(starts):
        return starts
    rng = np.random.default_rng(seed)
    idx = np.sort(rng.choice(len(starts), size=n, replace=False))
    return [starts[i] for i in idx]
