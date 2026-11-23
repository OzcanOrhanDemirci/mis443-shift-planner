"""Scenario data model: employees, positions, demand, costs, weights.

The scenario is loaded from a JSON file (default: the bundled beach club
scenario) and validated eagerly so that typos fail at load time, not in
the middle of a solve.
"""
from __future__ import annotations

import json
from dataclasses import dataclass, field
from datetime import date
from pathlib import Path
from typing import Any

# Canonical shift encoding used across the engine (int8 codes in Plan arrays).
OFF = 0
MORNING = 1
EVENING = 2
NIGHT = 3
LEAVE = 4

SHIFT_CODES = ("OFF", "MORNING", "EVENING", "NIGHT", "LEAVE")
PLANNED_SHIFTS = (MORNING, EVENING, NIGHT)

DAY_TYPES = ("weekday", "weekend", "special")
BLOCKS = ("AM", "PEAK", "PM")


class ScenarioError(ValueError):
    """Raised when the scenario file is inconsistent."""


_TR_TRANSLIT = str.maketrans({
    "ç": "c", "Ç": "c", "ğ": "g", "Ğ": "g", "ı": "i", "I": "i",
    "İ": "i", "ö": "o", "Ö": "o", "ş": "s", "Ş": "s", "ü": "u", "Ü": "u",
})


def normalize_name(name: str) -> str:
    """Case-insensitive, accent-insensitive Turkish name normalization."""
    return name.strip().translate(_TR_TRANSLIT).casefold()


@dataclass(frozen=True)
class Employee:
    id: str
    name: str
    role: str
    positions: tuple[str, ...]
    primary: str | None
    experience: int  # 1..3
    is_key: bool
    planned: bool
    tags: tuple[str, ...]

    def has_tag(self, tag: str) -> bool:
        return tag in self.tags


@dataclass(frozen=True)
class ShiftSpec:
    code: str
    code_tr: str
    start: str
    end: str
    net_hours: float
    event_only: bool = False


@dataclass(frozen=True)
class Scenario:
    name: str
    currency: str
    season_start: date
    season_end: date
    special_days: dict[date, str]
    peak_months: tuple[int, ...]
    shifts: dict[str, ShiftSpec]
    slot_count: int
    blocks: dict[str, tuple[int, int]]  # name -> [start, end) slot range
    overtime: dict[str, Any]
    wages: dict[str, float]
    positions: tuple[str, ...]
    position_floor: dict[str, str]
    demand: dict[str, dict[str, tuple[int, int]]]
    peak_add: tuple[dict[str, Any], ...]
    night_event: dict[str, Any]
    employees: tuple[Employee, ...]
    weights: dict[str, Any]
    hard_rules: dict[str, Any]
    disruptions: dict[str, Any]
    today_practice: dict[str, Any]
    # the nightly watch (21:30-05:00, every in-season night): position code
    # and headcount, or None when the scenario has no night watch
    night_watch: dict[str, Any] | None = None

    # --- derived lookups (built in __post_init__ via object.__setattr__) ---
    pos_index: dict[str, int] = field(default_factory=dict)
    emp_index: dict[str, int] = field(default_factory=dict)
    name_index: dict[str, int] = field(default_factory=dict)

    def __post_init__(self) -> None:
        object.__setattr__(self, "pos_index", {p: i for i, p in enumerate(self.positions)})
        object.__setattr__(self, "emp_index", {e.id: i for i, e in enumerate(self.employees)})
        object.__setattr__(self, "name_index", {normalize_name(e.name): i for i, e in enumerate(self.employees)})

    # --- convenience accessors ---
    @property
    def n_positions(self) -> int:
        return len(self.positions)

    @property
    def n_employees(self) -> int:
        return len(self.employees)

    @property
    def planned_employees(self) -> tuple[Employee, ...]:
        return tuple(e for e in self.employees if e.planned)

    def employee_by_name(self, name: str) -> Employee | None:
        i = self.name_index.get(normalize_name(name))
        return None if i is None else self.employees[i]

    def employee_by_id(self, eid: str) -> Employee | None:
        i = self.emp_index.get(eid)
        return None if i is None else self.employees[i]

    @property
    def watch_pos(self) -> int:
        """Index of the night-watch position, -1 without a night watch."""
        if not self.night_watch:
            return -1
        return self.pos_index[self.night_watch["position"]]

    def is_night_worker(self, i: int) -> bool:
        """A dedicated night worker (the watchman): works only NIGHT shifts
        at the night-watch position, never in the event team or the pool."""
        return self.employees[i].has_tag("night_only")

    def understaffed_weight(self, position: str) -> float:
        return float(self.weights["understaffed_per_hour_try"][position])


def _require(cond: bool, msg: str) -> None:
    if not cond:
        raise ScenarioError(msg)


def load_scenario(path: str | Path | None = None) -> Scenario:
    """Load and validate a scenario JSON file."""
    if path is None:
        path = Path(__file__).parent / "data" / "beach_club.json"
    path = Path(path)
    with path.open(encoding="utf-8") as f:
        raw = json.load(f)
    return scenario_from_dict(raw)


def scenario_from_dict(raw: dict[str, Any]) -> Scenario:
    """Build and validate a scenario from its parsed JSON form."""
    try:
        meta = raw["meta"]
        season = raw["season"]
        positions_raw = raw["positions"]
        demand_raw = raw["demand"]
        employees_raw = raw["employees"]
        weights = raw["weights"]
    except KeyError as exc:
        raise ScenarioError(f"missing top-level key: {exc}") from exc

    special: dict[date, str] = {}
    for sd in raw.get("special_days", []):
        d = date.fromisoformat(sd["date"])
        _require(d not in special, f"duplicate special day {d}")
        special[d] = sd["name"]

    season_start = date.fromisoformat(season["start"])
    season_end = date.fromisoformat(season["end"])
    _require(season_start.weekday() == 0, "season start must be a Monday")
    _require(season_end >= season_start, "season end before start")
    for d in special:
        _require(season_start <= d <= season_end, f"special day {d} outside season")

    shifts: dict[str, ShiftSpec] = {}
    for code, spec in raw["shifts"].items():
        shifts[code] = ShiftSpec(
            code=code,
            code_tr=spec["code_tr"],
            start=spec["start"],
            end=spec["end"],
            net_hours=float(spec["net_hours"]),
            event_only=bool(spec.get("event_only", False)),
        )
    for req in ("MORNING", "EVENING", "NIGHT"):
        _require(req in shifts, f"missing shift {req}")

    slots = raw["slots"]
    slot_count = int(slots["count"])
    blocks = {k: (int(v[0]), int(v[1])) for k, v in slots["blocks"].items()}
    for b in BLOCKS:
        _require(b in blocks, f"missing slot block {b}")
    covered = sorted(s for a, b in blocks.values() for s in range(a, b))
    _require(covered == list(range(slot_count)), "slot blocks must tile the day exactly")

    positions = tuple(positions_raw.keys())
    _require(len(positions) == len(set(positions)), "duplicate positions")
    position_floor = {p: spec["floor"] for p, spec in positions_raw.items()}
    _require(all(f in ("UP", "MID", "LOW") for f in position_floor.values()), "unknown floor code")

    demand: dict[str, dict[str, tuple[int, int]]] = {}
    for dt in DAY_TYPES:
        _require(dt in demand_raw, f"missing demand for day type {dt}")
        table = demand_raw[dt]
        missing = set(positions) - set(table)
        _require(not missing, f"demand/{dt} missing positions: {sorted(missing)}")
        extra = set(table) - set(positions)
        _require(not extra, f"demand/{dt} unknown positions: {sorted(extra)}")
        demand[dt] = {p: (int(v[0]), int(v[1])) for p, v in table.items()}

    peak_add = tuple(demand_raw.get("peak_add", []))
    for rule in peak_add:
        _require(rule["position"] in positions, f"peak_add unknown position {rule['position']}")
        _require(rule["shift"] in ("MORNING", "EVENING"), "peak_add shift must be MORNING or EVENING")
        _require(all(dt in DAY_TYPES for dt in rule["day_types"]), "peak_add unknown day type")

    employees: list[Employee] = []
    seen_ids: set[str] = set()
    seen_names: set[str] = set()
    for e in employees_raw:
        _require(e["id"] not in seen_ids, f"duplicate employee id {e['id']}")
        _require(normalize_name(e["name"]) not in seen_names, f"duplicate employee name {e['name']}")
        seen_ids.add(e["id"])
        seen_names.add(normalize_name(e["name"]))
        for p in e["positions"]:
            _require(p in positions, f"employee {e['name']}: unknown position {p}")
        primary = e.get("primary")
        if primary is not None:
            _require(primary in e["positions"], f"employee {e['name']}: primary {primary} not in positions")
        _require(1 <= int(e["experience"]) <= 3, f"employee {e['name']}: experience must be 1..3")
        employees.append(
            Employee(
                id=e["id"],
                name=e["name"],
                role=e["role"],
                positions=tuple(e["positions"]),
                primary=primary,
                experience=int(e["experience"]),
                is_key=bool(e.get("is_key", False)),
                planned=bool(e.get("planned", True)),
                tags=tuple(e.get("tags", [])),
            )
        )
    # night watch: a scenario may have none; when it has one, only
    # dedicated night workers ("night_only") may hold the watch position
    night_watch = raw.get("night_watch")
    if night_watch is not None and night_watch.get("position") not in positions:
        night_watch = None  # e.g. a business whose positions predate the watch
    watch_code = night_watch["position"] if night_watch else None
    if night_watch is not None:
        _require(int(night_watch.get("headcount", 1)) == 1, "night watch headcount must be 1")
    for e in employees:
        if e.has_tag("night_only"):
            _require(watch_code is not None and e.positions == (watch_code,),
                     f"employee {e.name}: night_only needs exactly the night-watch position")
            _require(e.planned, f"employee {e.name}: a night worker must be planned")
        elif watch_code is not None:
            _require(watch_code not in e.positions,
                     f"employee {e.name}: only night_only staff may hold {watch_code}")
    _require(len(employees) >= 2, "scenario needs at least 2 employees")
    _require(sum(1 for e in employees if not e.planned) == 1, "exactly one unplanned employee (the owner) expected")

    needed_weights = {
        "hard_violation_try", "understaffed_per_hour_try", "peak_block_multiplier",
        "owner_cash_per_hour_try", "overtime_per_hour_try", "night_premium_try",
        "overstaffed_per_hour_try", "weekend_off_fairness_try", "overtime_fairness_try",
        "lowfloor_fairness_try", "runner_streak_try", "evening_to_morning_try",
        "key_person_gap_try", "peak_inexperience_gap_try", "preference_unmet_try",
        "help_pulled_try", "change_try",
    }
    if night_watch is not None:
        needed_weights.add("owner_night_watch_per_night_try")
    missing_w = needed_weights - set(weights)
    _require(not missing_w, f"missing weights: {sorted(missing_w)}")
    uw = weights["understaffed_per_hour_try"]
    missing_uw = set(positions) - set(uw)
    _require(not missing_uw, f"understaffed weights missing positions: {sorted(missing_uw)}")

    return Scenario(
        name=str(meta["name"]),
        currency=str(meta.get("currency", "TRY")),
        season_start=season_start,
        season_end=season_end,
        special_days=special,
        peak_months=tuple(raw.get("peak_months", [])),
        shifts=shifts,
        slot_count=slot_count,
        blocks=blocks,
        overtime=raw["overtime"],
        wages=raw["wages"],
        positions=positions,
        position_floor=position_floor,
        demand=demand,
        peak_add=peak_add,
        night_event=raw["night_event"],
        employees=tuple(employees),
        weights=weights,
        hard_rules=raw.get("hard_rules", {}),
        disruptions=raw.get("disruptions", {}),
        today_practice=raw.get("today_practice", {}),
        night_watch=dict(night_watch) if night_watch else None,
    )
