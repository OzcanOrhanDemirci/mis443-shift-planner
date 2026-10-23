"""Season/week simulation: disruptions, the Excel+WhatsApp baseline, and the
method runner that repairs plans as events arrive (plan §4.7, §8.4).

All randomness flows through ``numpy.random.Generator(PCG64(seed))``.
"""
from __future__ import annotations

from dataclasses import dataclass, field
from datetime import date, timedelta

import numpy as np

from . import calendar as cal
from .evaluate import Evaluation, evaluate
from .plan import Plan, WeekContext, make_context
from .scenario import EVENING, LEAVE, MORNING, NIGHT, OFF, Scenario

DAY_NAMES_TR = ("pazartesi", "salı", "çarşamba", "perşembe", "cuma", "cumartesi", "pazar")

_SICK_TEMPLATES = (
    "abi {day} gelmicem hastayım {symptom}",
    "kardiye {day} izinliyim doktora gidicem",
    "{day} çıkamadım yatakdan kustum sabaha kadar",
    "hocam {day} gelemicem ateşim 39 dereca",
    "{day} rapor aldım hastaneyim",
)
_SYMPTOMS = ("ateşim var", "başım çok ağrıyor", "boğazım şişmiş", "midem bulanıyor")
_PERSONAL_TEMPLATES = (
    "yarın gelemiyorum {reason}",
    "{day} geleemicem {reason}",
    "abi {day} izin verirsen çok iyi olur {reason}",
    "{day} şehir dışındayım gelmez {reason}",
)
_PERSONAL_REASONS = (
    "annem hastanede", "işlerim var", "köye gidiyorum", "evde su basın var",
    "düğün var", "eşimin işi çıktı",
)
_SWAP_TEMPLATES = (
    "{day} {other} ile değişsek olur mu",
    "abi {other} benim {day} vardiyamı alsın ben {other_day} girerim",
    "{day} vardiyasını {other} alsın ben {other_day} onun yerine bakarım",
    "kardiye {day} {other} yapsın ben {other_day} varım",
)
_HOT_DAY_NOTE = "hava 38 derece olcak deniz dolacak ({day})"


@dataclass
class Disruption:
    kind: str            # "sickness" | "personal" | "swap" | "hot_day"
    day: int             # affected day 0..6
    arrive_day: int      # message arrives end of this day (repair happens next day boundary)
    arrive_hour: int
    employee: str | None
    counterpart: str | None
    message: str
    other_day: int | None = None  # swap: counterpart's day

    def to_dict(self) -> dict:
        return {
            "kind": self.kind, "day": self.day, "arrive_day": self.arrive_day,
            "arrive_hour": self.arrive_hour, "employee": self.employee,
            "counterpart": self.counterpart, "message": self.message,
            "other_day": self.other_day,
        }


@dataclass
class WeekState:
    ctx: WeekContext
    disruptions: list[Disruption]
    hot_days: set[int]
    seed: int


@dataclass
class MethodResult:
    method: str
    realized: Plan
    evaluation: Evaluation
    final_demand: np.ndarray
    runtime_s: float
    changes: int = 0
    unrecorded_overtime_hours: float = 0.0
    extra: dict = field(default_factory=dict)


def _sample_week_start(scenario: Scenario, rng: np.random.Generator) -> date:
    starts = cal.season_week_starts(scenario)
    return starts[int(rng.integers(0, len(starts)))]


def generate_week(
    scenario: Scenario, seed: int, week_start: date | None = None
) -> WeekState:
    """One simulated week: context (calendar, events, leaves, tail, season OT)
    plus disruptions with WhatsApp-style Turkish messages."""
    rng = np.random.default_rng(seed)
    if week_start is None:
        week_start = _sample_week_start(scenario, rng)
    ws = week_start
    rng = np.random.default_rng(seed * 1_000_003 + ws.toordinal())

    nights = cal.generate_event_nights(ws, scenario, rng)
    size = int(scenario.night_event["team_size"])
    event_nights = {(d - ws).days: size for d in nights}

    base = make_context(scenario, ws, rng, event_nights=event_nights)
    n = scenario.n_employees

    # approved leaves: Poisson small; day sampled within week, special days excluded
    n_leaves = rng.poisson(0.7)
    planned_ids = [e.id for e in scenario.planned_employees]
    leaves: dict[str, set[int]] = {}
    for _ in range(n_leaves):
        eid = planned_ids[int(rng.integers(0, len(planned_ids)))]
        d = int(rng.integers(0, 7))
        if base.days[d].is_special:
            continue
        leaves.setdefault(eid, set()).add(d)
    base.approved_leaves = leaves

    # previous-week tail: everyone's fixed rotation last week (rest days present)
    prev_ws = ws - timedelta(days=7)
    if prev_ws >= scenario.season_start - timedelta(days=7) and prev_ws <= scenario.season_end:
        prev = baseline_excel_plan(scenario, make_context(scenario, prev_ws, rng, event_nights={}), seed=seed)
        base.prev_tail = prev.shift[:, 1:7].copy()  # Tue..Sun of previous week
    else:
        base.prev_tail = np.full((n, 6), OFF, dtype=np.int8)

    # cumulative season overtime roughly proportional to season position
    all_starts = cal.season_week_starts(scenario)
    w_idx = min(all_starts.index(ws) if ws in all_starts else 0, len(all_starts) - 1)
    progress = w_idx / max(1, len(all_starts) - 1)
    base.season_ot_so_far = np.minimum(
        rng.poisson(2.0 * max(1, w_idx), size=n).astype(float), 200.0 * progress + 30.0
    )

    disruptions, hot_days = generate_disruptions(scenario, base, rng)
    return WeekState(ctx=base, disruptions=disruptions, hot_days=hot_days, seed=seed)


def generate_disruptions(
    scenario: Scenario, ctx: WeekContext, rng: np.random.Generator
) -> tuple[list[Disruption], set[int]]:
    cfg = scenario.disruptions
    planned = [e for e in scenario.planned_employees]
    events: list[Disruption] = []
    special_or_night = {
        d for d in range(7) if ctx.days[d].is_special or d in ctx.event_nights
    }

    def free_day(e_id: str, d: int) -> bool:
        # not on approved leave and not frozen-solid constraints; leaves rare
        return d not in ctx.approved_leaves.get(e_id, set())

    n_sick = rng.poisson(cfg["sickness_lambda_week"])
    for _ in range(n_sick):
        e = planned[int(rng.integers(0, len(planned)))]
        d = int(rng.integers(0, 7))
        if not free_day(e.id, d):
            continue
        arrive = max(0, d - 1)
        day_txt = "yarın" if d == arrive + 1 else DAY_NAMES_TR[d]
        msg = _SICK_TEMPLATES[int(rng.integers(0, len(_SICK_TEMPLATES)))].format(
            day=day_txt, symptom=_SYMPTOMS[int(rng.integers(0, len(_SYMPTOMS)))])
        events.append(Disruption("sickness", d, arrive, 22 if arrive else 7,
                                  e.name, None, msg))

    n_personal = rng.poisson(cfg["personal_lambda_week"])
    for _ in range(n_personal):
        e = planned[int(rng.integers(0, len(planned)))]
        d = int(rng.integers(0, 7))
        if not free_day(e.id, d) or d in special_or_night:
            continue
        arrive = max(0, d - 1)
        day_txt = "yarın" if d == arrive + 1 else DAY_NAMES_TR[d]
        msg = _PERSONAL_TEMPLATES[int(rng.integers(0, len(_PERSONAL_TEMPLATES)))].format(
            day=day_txt, reason=_PERSONAL_REASONS[int(rng.integers(0, len(_PERSONAL_REASONS)))])
        events.append(Disruption("personal", d, arrive, 21 if arrive else 8,
                                  e.name, None, msg))

    def same_group(a, b) -> bool:
        return a.role == b.role or (
            set(a.positions) & set(b.positions)
            and len(set(a.positions) & set(b.positions)) >= 2
        )

    n_swap = rng.poisson(cfg["swap_lambda_week"])
    for _ in range(n_swap):
        a = planned[int(rng.integers(0, len(planned)))]
        cands = [x for x in planned if same_group(a, x) and x.id != a.id]
        if not cands:
            continue
        b = cands[int(rng.integers(0, len(cands)))]
        d = int(rng.integers(0, 6))
        od = d + 1
        if {d, od} & special_or_night:
            continue
        if not (free_day(a.id, d) and free_day(b.id, od)):
            continue
        msg = _SWAP_TEMPLATES[int(rng.integers(0, len(_SWAP_TEMPLATES)))].format(
            day=DAY_NAMES_TR[d], other=b.name, other_day=DAY_NAMES_TR[od])
        events.append(Disruption("swap", d, max(0, d - 1), 20, a.name, b.name, msg, od))

    hot_days: set[int] = set()
    for d in range(7):
        day = ctx.days[d]
        if day.is_weekend and day.in_season and rng.random() < cfg["hot_day_prob_weekend_day"]:
            hot_days.add(d)
            events.append(Disruption(
                "hot_day", d, d, 8, None, None,
                _HOT_DAY_NOTE.format(day=DAY_NAMES_TR[d])))

    events.sort(key=lambda e: (e.arrive_day, e.arrive_hour))
    return events, hot_days


def apply_hot_day(demand: np.ndarray, scenario: Scenario, hot_days: set[int]) -> np.ndarray:
    """FLOOR_LOW +1 morning and evening demand on hot weekend days (§4.7)."""
    dem = demand.copy()
    fl = scenario.pos_index["FLOOR_LOW"]
    am0, am1 = scenario.blocks["AM"]
    pk0, pk1 = scenario.blocks["PEAK"]
    pm0, pm1 = scenario.blocks["PM"]
    for d in hot_days:
        dem[d, fl, am0:am1] += 1
        dem[d, fl, pk0:pk1] += 1
        dem[d, fl, pm0:pm1] += 1
    return dem


# ------------------------------------------------------------------ baseline
def baseline_excel_plan(scenario: Scenario, ctx: WeekContext, seed: int = 0) -> Plan:
    """The manager's fixed Excel rotation (§4.7a): fixed shifts (half S / half
    A balanced within roles), fixed weekday OFF days, no overtime, positions
    from the primary role. Event-night teams are pencilled in with a forced
    next-day OFF."""
    n = scenario.n_employees
    shift = np.zeros((n, 7), dtype=np.int8)
    pos = np.full((n, 7), -1, dtype=np.int8)
    off_day: dict[int, int] = {}

    # fixed OFF days on weekdays: constrained pairs first, then round-robin
    order = sorted(
        range(1, n),
        key=lambda i: (scenario.employees[i].role != "CASHIER",
                       scenario.employees[i].role not in ("DISHWASHER", "BARTENDER"),
                       i),
    )
    used: dict[int, set[int]] = {}
    weekday_cycle = [0, 1, 2, 3, 4]
    k = 0

    def take_off_day(i: int, pred) -> int | None:
        for d in weekday_cycle:
            if not any(pred(scenario.employees[i2]) for i2 in used.get(d, set())):
                used.setdefault(d, set()).add(i)
                return d
        return None

    for i in order:
        e = scenario.employees[i]
        d = None
        if e.role == "CASHIER":
            d = take_off_day(i, lambda x: x.role == "CASHIER")
        elif e.role in ("DISHWASHER", "BARTENDER"):
            d = take_off_day(i, lambda x: x.role in ("DISHWASHER", "BARTENDER"))
        if d is None:
            d = weekday_cycle[k % 5]
            k += 1
            used.setdefault(d, set()).add(i)
        off_day[i] = d

    # fixed shifts: half S / half A within each role; HR always morning
    role_counter: dict[str, int] = {}
    for i in order:
        e = scenario.employees[i]
        if e.has_tag("morning_only"):
            s = MORNING
        else:
            c = role_counter.get(e.role, 0)
            s = MORNING if c % 2 == 0 else EVENING
            role_counter[e.role] = c + 1
        for d in range(7):
            if d == off_day[i]:
                shift[i, d] = OFF
            elif e.id in ctx.approved_leaves and d in ctx.approved_leaves[e.id]:
                shift[i, d] = LEAVE
            else:
                shift[i, d] = s
                pos[i, d] = scenario.pos_index[e.primary or e.positions[0]]

    # pool employees: spread fixed positions across the floor roles
    pool = [i for i in order if scenario.employees[i].role == "POOL"]
    pool_roles = ("FLOOR_LOW", "FLOOR_MID", "RUNNER", "RESTAURANT", "RECEPTION")
    for j, i in enumerate(pool):
        for d in range(7):
            if pos[i, d] >= 0:
                pos[i, d] = scenario.pos_index[pool_roles[j % len(pool_roles)]]

    # event-night teams: 1 cashier + 4 pool, next day forced OFF
    for d, size in sorted(ctx.event_nights.items()):
        team: list[int] = []
        cashier = next((i for i in order if scenario.employees[i].role == "CASHIER"
                        and shift[i, d] in (MORNING, EVENING)), None)
        if cashier is not None:
            team.append(cashier)
        for i in pool:
            if len(team) >= size:
                break
            if shift[i, d] in (MORNING, EVENING):
                team.append(i)
        for i in team:
            shift[i, d] = NIGHT
            pos[i, d] = scenario.pos_index[scenario.employees[i].primary or "FLOOR_LOW"]
            if d + 1 <= 6:
                shift[i, d + 1] = OFF
                pos[i, d + 1] = -1
                # keep exactly one OFF: reopen the old OFF day
                old = off_day.get(i)
                if old is not None and old != d + 1 and shift[i, old] == OFF:
                    shift[i, old] = MORNING
                    pos[i, old] = scenario.pos_index[
                        scenario.employees[i].primary or "FLOOR_LOW"]

    # nobody works outside the season (partial final week)
    for d, day in enumerate(ctx.days):
        if not day.in_season:
            shift[:, d] = OFF
            pos[:, d] = -1
    return Plan(shift, pos, np.zeros((n, 7), dtype=np.int8))


# ------------------------------------------------------------- today practice
def run_today_practice(state: WeekState, scenario: Scenario) -> MethodResult:
    """Excel plan + WhatsApp reality (§4.7b): gaps closed by 'who is available?'
    with double shifts / off-day calls / uncovered slots, key people called
    first, blind swap acceptance."""
    import time as _time

    t0 = _time.perf_counter()
    rng = np.random.default_rng(state.seed * 7 + 13)
    tp = scenario.today_practice
    ctx = state.ctx
    base = baseline_excel_plan(scenario, ctx, seed=state.seed)
    shift, pos = base.shift.copy(), base.pos.copy()
    extra_hours = np.zeros((scenario.n_employees, 7), dtype=float)  # unrecorded OT
    dem = apply_hot_day(ctx.demand, scenario, state.hot_days)

    elig = {
        (i, p): True
        for i in range(scenario.n_employees)
        for p in [scenario.pos_index[x] for x in scenario.employees[i].positions]
    }
    key_ids = [scenario.employee_by_name(nm).id for nm in tp["key_call_employees"]]

    def filler_candidates(day: int, position: int, mode: str) -> list[int]:
        want_shift = (
            {MORNING} if shift_of_gap == MORNING else
            {EVENING} if shift_of_gap == EVENING else {MORNING, EVENING}
        )
        out = []
        for i in range(1, scenario.n_employees):
            e = scenario.employees[i]
            if not e.planned:
                continue
            if not elig.get((i, position)):
                continue
            if scenario.employees[i].id in ctx.approved_leaves and day in ctx.approved_leaves[scenario.employees[i].id]:
                continue
            if mode == "double" and shift[i, day] in want_shift and shift[i, day] in (MORNING, EVENING):
                out.append(i)  # works the other shift already
            elif mode == "offday" and shift[i, day] == OFF:
                out.append(i)
        return out

    def pick(cands: list[int]) -> int | None:
        if not cands:
            return None
        weights = np.array([
            tp["key_call_weight"] if scenario.employees[i].id in key_ids else 1.0
            for i in cands
        ])
        return int(rng.choice(cands, p=weights / weights.sum()))

    def close_gap(day: int, position: int, gap_shift: int) -> str:
        nonlocal shift_of_gap
        shift_of_gap = gap_shift
        roll = rng.random()
        if roll < tp["double_shift_prob"]:
            i = pick(filler_candidates(day, position, "double"))
            if i is not None:
                # works both shifts: 13 h day encoded as own shift + 5.5 h extra
                extra_hours[i, day] += 5.5
                if pos[i, day] == -1:
                    pos[i, day] = position
                return "double"
            mode = "offday"
        elif roll < tp["double_shift_prob"] + tp["work_on_off_day_prob"]:
            mode = "offday"
        else:
            return "uncovered"
        i = pick(filler_candidates(day, position, mode))
        if i is None:
            return "uncovered"
        if mode == "offday":
            shift[i, day] = shift_of_gap if shift_of_gap in (MORNING, EVENING) else MORNING
            pos[i, day] = position
            extra_hours[i, day] += 7.5
            return "offday"
        return "uncovered"

    shift_of_gap = MORNING
    owner_cash_gap: list[tuple[int, int]] = []

    # process disruptions in arrival order; the paper plan stays frozen, only
    # the gap-filling reality runs on top of it. An empty register is always
    # covered by the owner (decode() derives those owner-cash hours).
    for ev in state.disruptions:
        if ev.kind in ("sickness", "personal"):
            if not ev.employee:
                continue
            emp = scenario.employee_by_name(ev.employee)
            if emp is None:
                continue
            i = scenario.emp_index[emp.id]
            if shift[i, ev.day] not in (MORNING, EVENING):
                continue
            gap_pos = int(pos[i, ev.day])
            gap_shift = int(shift[i, ev.day])
            shift[i, ev.day] = LEAVE  # absent; keep a paper trace
            pos[i, ev.day] = -1
            if gap_pos >= 0:
                how = close_gap(ev.day, gap_pos, gap_shift)
                if how == "uncovered" and scenario.positions[gap_pos] == "CASH":
                    owner_cash_gap.append((ev.day, gap_shift))

        elif ev.kind == "swap":
            a = scenario.emp_index.get(scenario.employee_by_name(ev.employee).id) if ev.employee else None
            b = scenario.emp_index.get(scenario.employee_by_name(ev.counterpart).id) if ev.counterpart else None
            if a is None or b is None or ev.other_day is None:
                continue
            if rng.random() < tp["swap_blind_accept_prob"]:
                # blind swap: exchange the two day-assignments without checks
                i1, d1, i2, d2 = a, ev.day, b, ev.other_day
                if shift[i1, d1] in (MORNING, EVENING) and shift[i2, d2] in (MORNING, EVENING):
                    shift[i1, d1], shift[i2, d2] = shift[i2, d2], shift[i1, d1]
                    pos[i1, d1], pos[i2, d2] = pos[i2, d2], pos[i1, d1]

    # realized pseudo-plan: extra (double-shift) hours live as float overtime
    ot = extra_hours.astype(np.float64)
    realized = Plan.__new__(Plan)
    realized.shift, realized.pos, realized.ot = shift, pos, ot
    final_ctx = WeekContext(
        week_start=ctx.week_start, days=ctx.days, demand=dem,
        event_nights=ctx.event_nights, approved_leaves=ctx.approved_leaves,
        prev_tail=ctx.prev_tail, season_ot_so_far=ctx.season_ot_so_far,
        frozen=None, reference_plan=None, preferences=ctx.preferences,
    )
    ev_ = evaluate(realized, final_ctx, scenario, collect_violations=True)
    ev_.metrics["unrecorded_overtime_hours"] = float(extra_hours.sum())
    ev_.metrics["overtime_hours"] = float(ot.sum())
    ev_.metrics["overtime_try"] = float(ot.sum() * scenario.weights["overtime_per_hour_try"])
    ev_.breakdown["overtime"] = ev_.metrics["overtime_try"]
    ev_.objective_try = float(sum(ev_.breakdown.values()))
    ev_.metrics["objective_try"] = ev_.objective_try
    ev_.metrics["real_cost_try"] = ev_.metrics["overtime_try"] + ev_.metrics["night_premium_try"]
    return MethodResult(
        method="today_practice", realized=realized, evaluation=ev_, final_demand=dem,
        runtime_s=_time.perf_counter() - t0,
        unrecorded_overtime_hours=float(extra_hours.sum()),
    )
