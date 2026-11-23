"""Plan representation, week context and coverage decoding.

A plan is three int8 arrays of shape [E, 7] (E = all employees, row 0 is
the owner and is always OFF): ``shift`` (OFF/MORNING/EVENING/NIGHT/LEAVE),
``pos`` (position index or -1 when not working) and ``ot`` (overtime hours
0..3, only on MORNING/EVENING).
"""
from __future__ import annotations

from dataclasses import dataclass, field
from datetime import date, timedelta

import numpy as np

from .calendar import DayInfo
from .scenario import EVENING, LEAVE, MORNING, NIGHT, OFF, SHIFT_CODES, Scenario


@dataclass
class Plan:
    shift: np.ndarray  # [E, 7] int8
    pos: np.ndarray    # [E, 7] int8 (-1 = no position)
    ot: np.ndarray     # [E, 7] int8

    def __post_init__(self) -> None:
        for name, arr in (("shift", self.shift), ("pos", self.pos), ("ot", self.ot)):
            if arr.shape != (self.shift.shape[0], 7):
                raise ValueError(f"plan array {name} must be [E, 7]")
        self.shift = self.shift.astype(np.int8, copy=False)
        self.pos = self.pos.astype(np.int8, copy=False)
        self.ot = self.ot.astype(np.int8, copy=False)
        if not np.isin(self.shift, list(range(len(SHIFT_CODES)))).all():
            raise ValueError("invalid shift code")
        working = (self.shift == MORNING) | (self.shift == EVENING) | (self.shift == NIGHT)
        if (self.ot < 0).any() or (self.ot > 3).any():
            raise ValueError("overtime must be 0..3")
        if (self.ot[~working] != 0).any():
            raise ValueError("overtime only allowed on working shifts")
        if (self.pos[working] < 0).any():
            raise ValueError("working day needs a position")
        if (self.pos[~working] != -1).any():
            raise ValueError("non-working day must have no position")

    def copy(self) -> "Plan":
        return Plan(self.shift.copy(), self.pos.copy(), self.ot.copy())

    @property
    def n_employees(self) -> int:
        return self.shift.shape[0]

    def to_dict(self, scenario: Scenario, week_start: date) -> dict:
        assignments = []
        for e in scenario.employees:
            i = scenario.emp_index[e.id]
            for d in range(7):
                shift = SHIFT_CODES[int(self.shift[i, d])]
                assignments.append({
                    "employee_id": e.id,
                    "date": (week_start + timedelta(days=d)).isoformat(),
                    "shift": shift if shift not in ("OFF", "LEAVE") else shift,
                    "position": scenario.positions[int(self.pos[i, d])] if self.pos[i, d] >= 0 else None,
                    "overtime_h": int(self.ot[i, d]),
                })
        return {"week_start": week_start.isoformat(), "assignments": assignments}

    @classmethod
    def from_dict(cls, data: dict, scenario: Scenario) -> "Plan":
        from datetime import timedelta

        ws = data["week_start"]
        week_start = ws if isinstance(ws, date) else date.fromisoformat(str(ws))
        n = scenario.n_employees
        shift = np.full((n, 7), OFF, dtype=np.int8)
        pos = np.full((n, 7), -1, dtype=np.int8)
        ot = np.zeros((n, 7), dtype=np.int8)
        code_to_shift = {c: i for i, c in enumerate(SHIFT_CODES)}
        for a in data["assignments"]:
            i = scenario.emp_index[a["employee_id"]]
            a_date = a["date"]
            a_date = a_date if isinstance(a_date, date) else date.fromisoformat(str(a_date))
            d = (a_date - week_start).days
            if not 0 <= d <= 6:
                raise ValueError(f"assignment outside week: {a['date']}")
            shift[i, d] = code_to_shift[a["shift"]]
            pos[i, d] = scenario.pos_index[a["position"]] if a["position"] else -1
            ot[i, d] = int(a.get("overtime_h", 0))
        return cls(shift, pos, ot)


@dataclass
class WeekContext:
    week_start: date
    days: list[DayInfo]
    demand: np.ndarray                       # [7, P, 13]
    event_nights: dict[int, int] = field(default_factory=dict)   # day -> team size
    approved_leaves: dict[str, set[int]] = field(default_factory=dict)
    prev_tail: np.ndarray | None = None      # [E, 6] shift codes
    season_ot_so_far: np.ndarray | None = None  # [E] float
    frozen: np.ndarray | None = None         # [E, 7] bool
    reference_plan: Plan | None = None
    preferences: dict[str, set[int]] = field(default_factory=dict)

    @property
    def in_season(self) -> np.ndarray:
        return np.array([d.in_season for d in self.days])

    @property
    def partial(self) -> bool:
        return not bool(self.in_season.all())

    def default_tail(self, n: int) -> np.ndarray:
        if self.prev_tail is not None:
            return self.prev_tail
        return np.full((n, 6), OFF, dtype=np.int8)


def make_context(
    scenario: Scenario,
    week_start: date,
    rng: np.random.Generator,
    demand: np.ndarray | None = None,
    event_nights: dict[int, int] | None = None,
) -> WeekContext:
    """Build a fresh WeekContext for a week (used by solvers and simulator)."""
    from . import calendar as cal

    days = cal.day_infos_for_week(week_start, scenario)
    if demand is None:
        demand = cal.demand_matrix(days, scenario)
    nights = event_nights
    if nights is None:
        dates = cal.generate_event_nights(week_start, scenario, rng)
        size = int(scenario.night_event["team_size"])
        nights = {(d - week_start).days: size for d in dates}
    n = scenario.n_employees
    return WeekContext(
        week_start=week_start,
        days=days,
        demand=demand.astype(np.int16),
        event_nights=nights,
        prev_tail=np.full((n, 6), OFF, dtype=np.int8),
        season_ot_so_far=np.zeros(n),
        frozen=np.zeros((n, 7), dtype=bool),
    )


@dataclass
class Decoded:
    coverage: np.ndarray       # [7, P, 13] int16 (employees only)
    owner_cash: np.ndarray     # [7, 13] int16 (0/1)
    owner_office: np.ndarray   # [7, 13] int16 (0/1)
    understaffed: np.ndarray   # [7, P, 13] int16 (demand - coverage - owner fills)
    overstaffed: np.ndarray    # [7, P, 13] int16
    working: np.ndarray        # [E, 7] bool
    night_team: list[list[int]]  # day -> event-night team (employee indices)
    # night watch: who holds it each night and the nights the owner sleeps
    # on site because nobody does (in-season nights; zeros without a watch)
    night_watch: np.ndarray | None = None   # [7] int16
    owner_night: np.ndarray | None = None   # [7] int16 (0/1)


def decode(
    plan: Plan,
    ctx: WeekContext,
    scenario: Scenario,
    extra_coverage: np.ndarray | None = None,
) -> Decoded:
    """Derive coverage, owner backfill and night teams from a plan (§4.2/§5.4).

    `extra_coverage` [7, P, 13] adds staff the plan arrays cannot express
    (the today practice's double shifts) before the owner backfill.
    """
    n_e, n_p, n_t = scenario.n_employees, scenario.n_positions, scenario.slot_count
    slots = np.arange(n_t)
    hi = 7 + plan.ot            # MORNING covers slots <= 7 + ot
    lo = 5 - plan.ot            # EVENING covers slots >= 5 - ot
    is_m = plan.shift == MORNING
    is_e = plan.shift == EVENING
    cov_person = np.zeros((n_e, 7, n_t), dtype=bool)
    cov_person |= is_m[..., None] & (slots <= hi[..., None])
    cov_person |= is_e[..., None] & (slots >= lo[..., None])

    coverage = np.zeros((7, n_p, n_t), dtype=np.int16)
    for d in range(7):
        onehot = np.zeros((n_e, n_p), dtype=np.int16)
        rows = np.arange(n_e)
        valid = plan.pos[:, d] >= 0
        onehot[rows[valid], plan.pos[rows[valid], d]] = 1
        coverage[d] = onehot.T @ cov_person[:, d, :].astype(np.int16)
    if extra_coverage is not None:
        coverage += extra_coverage.astype(np.int16)

    cash_i = scenario.pos_index["CASH"]
    office_i = scenario.pos_index["OFFICE"]
    gap = np.maximum(0, ctx.demand.astype(np.int16) - coverage)
    owner_cash = np.minimum(1, gap[:, cash_i, :])
    owner_office = np.minimum(1, gap[:, office_i, :]) * (1 - owner_cash)
    understaffed = gap.copy()
    understaffed[:, cash_i, :] -= owner_cash
    understaffed[:, office_i, :] -= owner_office
    overstaffed = np.maximum(0, coverage - ctx.demand.astype(np.int16))

    working = is_m | is_e | (plan.shift == NIGHT)
    watch = (plan.shift == NIGHT) & (plan.pos == scenario.watch_pos) if scenario.night_watch         else np.zeros_like(working)
    night_team = [
        sorted(np.where((plan.shift[:, d] == NIGHT) & ~watch[:, d])[0].tolist()) for d in range(7)
    ]
    night_watch = watch.sum(axis=0).astype(np.int16)
    owner_night = np.zeros(7, dtype=np.int16)
    if scenario.night_watch:
        in_season = np.array([day.in_season for day in ctx.days])
        owner_night = (in_season & (night_watch == 0)).astype(np.int16)
    return Decoded(coverage, owner_cash, owner_office, understaffed, overstaffed, working,
                   night_team, night_watch, owner_night)
