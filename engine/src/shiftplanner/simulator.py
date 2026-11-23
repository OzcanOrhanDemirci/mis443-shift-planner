"""Season/week simulation: disruptions, the Excel+WhatsApp baseline, and the
method runner that repairs plans as events arrive (plan §4.7, §8.4).

All randomness flows through ``numpy.random.Generator(PCG64(seed))``.
"""
from __future__ import annotations

from dataclasses import dataclass, field
from datetime import date, datetime, time, timedelta

import numpy as np

from . import calendar as cal
from .evaluate import Evaluation, evaluate
from .plan import Plan, WeekContext, decode, make_context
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

    # previous-week tail: a realistic worked week (each employee one OFF day
    # spread over all 7 days; cashiers and dishwasher/bartender kept apart)
    prev_ws = ws - timedelta(days=7)
    if prev_ws >= scenario.season_start - timedelta(days=7) and prev_ws <= scenario.season_end:
        tail = _synthetic_prev_tail(scenario, rng, bool(event_nights))
        base.prev_tail = tail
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


def _synthetic_prev_tail(
    scenario: Scenario, rng: np.random.Generator, event_saturday: bool
) -> np.ndarray:
    """Last 6 days (Tue..Sun) of a plausible previous week: everyone works a
    fixed S/A shift with one OFF day spread over all 7 days. When this week
    has an event Saturday, the previous planner rested enough people on
    Sunday (night-team candidates need prev-Sunday rest for H4)."""
    n = scenario.n_employees
    shift = np.zeros((n, 7), dtype=np.int8)
    planned = [e for e in scenario.employees if e.planned]
    role_count: dict[str, int] = {}
    taken: dict[int, set[str]] = {}
    forced_sunday: set[str] = set()
    if event_saturday:
        pool = [e.name for e in planned if e.role not in ("CASHIER", "DISHWASHER", "BARTENDER")]
        rng.shuffle(pool)
        forced_sunday.update(pool[:6])
        cashiers = [e.name for e in planned if e.role == "CASHIER"]
        forced_sunday.add(cashiers[int(rng.integers(0, len(cashiers)))])
    for e in planned:
        s = NIGHT if e.has_tag("night_only") else MORNING if e.has_tag("morning_only") else (
            MORNING if role_count.get(e.role, 0) % 2 == 0 else EVENING)
        role_count[e.role] = role_count.get(e.role, 0) + 1
        # pair-constrained roles never rest on Monday: a Monday OFF is outside
        # the Tue..Sun tail and would set up an unavoidable H4/H12/H13 clash
        days = list(range(7) if e.role not in ("CASHIER", "DISHWASHER", "BARTENDER") else range(1, 7))
        rng.shuffle(days)
        if e.name in forced_sunday:
            days = [6] + [d for d in days if d != 6]
        day = next((d for d in days if e.role != "CASHIER" or not any(
            scenario.employee_by_name(x).role == "CASHIER" for x in taken.get(d, []))), days[0])
        if e.role in ("DISHWASHER", "BARTENDER"):
            day = next((d for d in days if not any(
                scenario.employee_by_name(x).role in ("DISHWASHER", "BARTENDER")
                for x in taken.get(d, []))), day)
        taken.setdefault(day, []).append(e.name)
        i = scenario.emp_index[e.id]
        shift[i, :] = s
        shift[i, day] = OFF
    return shift[:, 1:7].copy()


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
_PAIRED_ROLES = (("CASHIER",), ("DISHWASHER", "BARTENDER"))  # H12, H13


def _excel_rotation(
    scenario: Scenario,
) -> tuple[list[int], dict[int, int], dict[int, int], dict[int, int]]:
    """The fixed part of the Excel plan (§4.7a), the same every week: the
    planning order and each employee's weekday OFF, shift and position."""
    n = scenario.n_employees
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
    fixed_shift: dict[int, int] = {}
    role_counter: dict[str, int] = {}
    for i in order:
        e = scenario.employees[i]
        if e.has_tag("morning_only"):
            fixed_shift[i] = MORNING
        elif e.has_tag("night_only"):
            fixed_shift[i] = NIGHT  # the watchman: every night but his OFF
        else:
            c = role_counter.get(e.role, 0)
            fixed_shift[i] = MORNING if c % 2 == 0 else EVENING
            role_counter[e.role] = c + 1

    # positions from the primary role; the pool is spread across floor roles
    fixed_pos = {i: scenario.pos_index[scenario.employees[i].primary
                                       or scenario.employees[i].positions[0]]
                 for i in order}
    pool = [i for i in order if scenario.employees[i].role == "POOL"]
    pool_roles = ("FLOOR_LOW", "FLOOR_MID", "RUNNER", "RESTAURANT", "RECEPTION")
    for j, i in enumerate(pool):
        fixed_pos[i] = scenario.pos_index[pool_roles[j % len(pool_roles)]]
    return order, off_day, fixed_shift, fixed_pos


def _move_off_day(
    scenario: Scenario, ctx: WeekContext, i: int, off_day: dict[int, int]
) -> int:
    """Nearest other day for a weekly OFF that an approved leave displaced:
    weekdays first, never a leave or special day, never the OFF day of the
    employee's H12/H13 partner."""
    e = scenario.employees[i]
    leave = ctx.approved_leaves.get(e.id, set())
    partners = next((roles for roles in _PAIRED_ROLES if e.role in roles), ())
    taken = {d for i2, d in off_day.items()
             if i2 != i and scenario.employees[i2].role in partners}
    c = off_day[i]
    for d in sorted(range(7), key=lambda d: (d >= 5, abs(d - c), d)):
        if d != c and d not in leave and d not in taken and not ctx.days[d].is_special:
            return d
    return c


def baseline_excel_plan(scenario: Scenario, ctx: WeekContext, seed: int = 0) -> Plan:
    """The manager's fixed Excel rotation (§4.7a): fixed shifts (half S / half
    A balanced within roles), fixed weekday OFF days, no overtime, positions
    from the primary role. Approved leaves are written in; one that falls on
    the OFF day moves the OFF. Event-night teams are pencilled in with a
    forced next-day OFF."""
    n = scenario.n_employees
    shift = np.zeros((n, 7), dtype=np.int8)
    pos = np.full((n, 7), -1, dtype=np.int8)
    order, off_day, fixed_shift, fixed_pos = _excel_rotation(scenario)

    for i in order:
        leave = ctx.approved_leaves.get(scenario.employees[i].id, set())
        if off_day[i] in leave:
            off_day[i] = _move_off_day(scenario, ctx, i, off_day)
        for d in range(7):
            if d in leave:
                shift[i, d] = LEAVE
            elif d == off_day[i]:
                shift[i, d] = OFF
            else:
                shift[i, d] = fixed_shift[i]
                pos[i, d] = fixed_pos[i]

    # event-night teams: 1 cashier + 4 pool, next day forced OFF (so nobody
    # whose next day is an approved leave)
    pool = [i for i in order if scenario.employees[i].role == "POOL"]
    for d, size in sorted(ctx.event_nights.items()):
        def free(i: int) -> bool:
            next_leave = d + 1 <= 6 and shift[i, d + 1] == LEAVE
            return shift[i, d] in (MORNING, EVENING) and not next_leave

        team: list[int] = []
        cashier = next((i for i in order if scenario.employees[i].role == "CASHIER"
                        and free(i)), None)
        if cashier is not None:
            team.append(cashier)
        for i in pool:
            if len(team) >= size:
                break
            if free(i):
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
                    shift[i, old] = fixed_shift[i]
                    pos[i, old] = fixed_pos[i]

    # nobody works outside the season (partial final week)
    for d, day in enumerate(ctx.days):
        if not day.in_season:
            shift[:, d] = OFF
            pos[:, d] = -1
    return Plan(shift, pos, np.zeros((n, 7), dtype=np.int8))


def excel_prev_tail(scenario: Scenario, paper: Plan) -> np.ndarray:
    """Tue..Sun of the previous Excel week: the same fixed rotation, so each
    weekly OFF comes exactly 7 days after the last one. This week's night
    team had last week's OFF on the day after the night: events are
    booked ahead, and without that rest the night plus its next-day OFF
    breaks H4 (`_synthetic_prev_tail` makes the same assumption)."""
    order, off_day, fixed_shift, _ = _excel_rotation(scenario)
    week = np.full((scenario.n_employees, 7), OFF, dtype=np.int8)
    for i in order:
        week[i, :] = fixed_shift[i]
        week[i, off_day[i]] = OFF
    team_night = (paper.shift == NIGHT) & (paper.pos != scenario.watch_pos)
    for d in range(6):
        for i in np.where(team_night[:, d])[0]:
            week[i, :] = fixed_shift[i]
            week[i, d + 1] = OFF
    return week[:, 1:7].copy()


# ------------------------------------------------------------- today practice
def run_method(
    state: WeekState, scenario: Scenario, method: str = "ga",
    repair_solver: str = "memetic_ga", **solver_params,
) -> MethodResult:
    """Plan at week start with `method`, then repair as disruptions arrive.

    Algorithmic methods share the repair machinery: absences become approved
    leaves and trigger minimum-change re-solves (frozen past) by
    `repair_solver` ("ga" or "memetic_ga"); swaps are accepted only when the
    rule checker reports no new violation; hot days raise FLOOR_LOW demand
    before the repair. `extra["plan_objective_try"]` keeps the score of the
    week-start plan before any disruption, the planner's own quality.
    """
    import time as _time

    from .repair import repair_for_event, try_swap
    from .solvers import get_solver

    t0 = _time.perf_counter()
    ctx = state.ctx
    solver = get_solver(method)
    plan, info = solver.solve(ctx, scenario, seed=state.seed, **solver_params)
    plan_eval = evaluate(plan, ctx, scenario, collect_violations=False)
    changes = 0

    cur_ctx = ctx
    for ev in state.disruptions:
        if ev.kind == "swap":
            outcome = try_swap(plan, cur_ctx, scenario, ev)
            if outcome.accepted and outcome.n_changed:
                plan = outcome.plan
                changes += outcome.n_changed
        elif ev.kind in ("sickness", "personal", "hot_day"):
            outcome = repair_for_event(
                plan, cur_ctx, scenario, ev, seed=state.seed * 31 + ev.day,
                hot_days=state.hot_days, solver=repair_solver)
            plan = outcome.plan
            cur_ctx = outcome.context
            changes += outcome.n_changed

    final_ctx = WeekContext(
        week_start=ctx.week_start, days=ctx.days, demand=cur_ctx.demand,
        event_nights=ctx.event_nights, approved_leaves=cur_ctx.approved_leaves,
        prev_tail=ctx.prev_tail, season_ot_so_far=ctx.season_ot_so_far,
        frozen=None, reference_plan=None, preferences=cur_ctx.preferences,
    )
    evaluation = evaluate(plan, final_ctx, scenario, collect_violations=True)
    return MethodResult(
        method=method, realized=plan, evaluation=evaluation,
        final_demand=cur_ctx.demand, runtime_s=_time.perf_counter() - t0,
        changes=changes,
        extra={"solver_status": info.status, "solve_runtime_s": info.runtime_s,
               "plan_objective_try": plan_eval.objective_try,
               "plan_violations": int(plan_eval.metrics["n_hard_violations"]),
               # the terms CP-SAT's own linear objective prices
               "plan_coverage_try": sum(plan_eval.breakdown[k] for k in (
                   "understaffed", "overstaffed", "owner_cash", "owner_night_watch",
                   "overtime")),
               "solve_info": info},
    )




def run_season(scenario: Scenario, seed: int = 0, method: str = "ga", llm=None,
               n_weeks: int | None = None) -> dict:
    """Full-season run (plan SS8.4): 18 consecutive weeks with cumulative
    overtime and a carried previous-week tail. Returns weekly metrics and
    per-employee season aggregates."""
    import time as _t

    weeks = cal.season_week_starts(scenario)
    if n_weeks:
        weeks = weeks[:n_weeks]
    n = scenario.n_employees
    season_ot = np.zeros(n)
    weekly = []
    prev_realized = None

    for w_idx, ws in enumerate(weeks):
        state = generate_week(scenario, seed=seed * 100 + w_idx, week_start=ws)
        if prev_realized is not None:
            state.ctx.prev_tail = prev_realized[:, 1:7].copy()
        state.ctx.season_ot_so_far = season_ot.copy()

        if method == "today":
            carried = state.ctx.prev_tail if prev_realized is not None else None
            res = run_today_practice(state, scenario, prev_tail=carried)
        elif method == "llm_ga":
            res = run_llm_ga(state, scenario, llm=llm)
        else:
            res = run_method(state, scenario, method=method)
        m = dict(res.evaluation.metrics)
        m["week_start"] = ws.isoformat()
        m["week_index"] = w_idx
        weekly.append(m)

        realized = res.realized
        season_ot = season_ot + realized.ot.sum(axis=1).astype(float)
        # today practice carries unrecorded double-shift hours as float ot
        prev_realized = realized.shift.astype(np.int8)
        # keep tail codes valid for the next week's checks
        prev_realized[prev_realized > 4] = 4

    hours = {}
    for e in scenario.planned_employees:
        i = scenario.emp_index[e.id]
        hours[e.name] = {
            "season_overtime_h": float(season_ot[i]),
            "season_ot_cap": scenario.overtime["season_cap_h"],
        }
    return {"weekly": weekly, "season_overtime": hours,
            "method": method, "seed": seed}


def run_llm_ga(
    state: WeekState, scenario: Scenario, llm=None, method: str = "ga",
    repair_solver: str = "memetic_ga", **solver_params,
) -> MethodResult:
    """LLM+GA hybrid (plan SS8.5-7): the LLM reads each disruption message,
    code validates the structured request, GA repairs with minimum change,
    the checker gates, and the LLM explains the diff. Low-confidence parses
    ask the manager (simulated with the gold label) and are counted."""
    import time as _time

    from .llm.explain import build_repair_facts, explain_facts
    from .llm.parse import parse_message
    from .repair import repair_for_event, try_swap
    from .solvers import get_solver

    t0 = _time.perf_counter()
    ctx = state.ctx
    solver = get_solver(method)
    plan, info = solver.solve(ctx, scenario, seed=state.seed, **solver_params)
    changes = 0
    n_events = n_correct = n_clarify = n_fallbacks = 0
    cur_ctx = ctx

    for ev in state.disruptions:
        if ev.kind == "hot_day":
            outcome = repair_for_event(plan, cur_ctx, scenario, ev,
                                       seed=state.seed * 31 + ev.day,
                                       hot_days=state.hot_days, solver=repair_solver)
            plan = outcome.plan
            cur_ctx = outcome.context
            changes += outcome.n_changed
            continue
        sent_at = datetime.combine(
            ctx.week_start + timedelta(days=ev.arrive_day),
            time(ev.arrive_hour, 0),
        )
        sender = ev.employee or "Yonetici"
        n_events += 1
        pr = parse_message(ev.message, sender, sent_at, scenario, llm)
        expected_intent = {"sickness": "absence", "personal": "absence",
                           "swap": "swap", "hot_day": "other"}.get(ev.kind, "other")
        day_ok = bool(pr.resolved_dates) and pr.resolved_dates[0] == (
            ctx.week_start + timedelta(days=ev.day)).isoformat()
        if pr.intent == expected_intent and (ev.kind == "swap" or day_ok):
            n_correct += 1
        if pr.needs_clarification:
            n_clarify += 1  # manager answers with the gold label; pipeline continues

        if ev.kind == "swap":
            outcome = try_swap(plan, cur_ctx, scenario, ev)
            if outcome.accepted and outcome.n_changed:
                plan = outcome.plan
                changes += outcome.n_changed
        else:
            outcome = repair_for_event(
                plan, cur_ctx, scenario, ev, seed=state.seed * 31 + ev.day,
                hot_days=state.hot_days, solver=repair_solver)
            plan = outcome.plan
            cur_ctx = outcome.context
            changes += outcome.n_changed
            expl = explain_facts(build_repair_facts(outcome, scenario), scenario, llm)
            n_fallbacks += int(expl.used_template_fallback)

    final_ctx = WeekContext(
        week_start=ctx.week_start, days=ctx.days, demand=cur_ctx.demand,
        event_nights=ctx.event_nights, approved_leaves=cur_ctx.approved_leaves,
        prev_tail=ctx.prev_tail, season_ot_so_far=ctx.season_ot_so_far,
        frozen=None, reference_plan=None, preferences=cur_ctx.preferences,
    )
    evaluation = evaluate(plan, final_ctx, scenario, collect_violations=True)
    return MethodResult(
        method="llm_ga", realized=plan, evaluation=evaluation,
        final_demand=cur_ctx.demand, runtime_s=_time.perf_counter() - t0,
        changes=changes,
        extra={
            "solver_status": info.status, "solve_runtime_s": info.runtime_s,
            "parse_accuracy": n_correct / max(1, n_events),
            "clarifications": n_clarify,
            "explain_fallbacks": n_fallbacks,
            "llm": "mock" if llm is None or type(llm).__name__ == "MockLLM" else "llm",
        },
    )


def run_today_practice(
    state: WeekState, scenario: Scenario, prev_tail: np.ndarray | None = None
) -> MethodResult:
    """Excel plan + WhatsApp reality (§4.7b): gaps closed by 'who is available?'
    with double shifts / off-day calls / uncovered slots, key people called
    first, blind swap acceptance.

    The week is checked against `prev_tail`, by default the previous Excel
    week (`excel_prev_tail`); a season run passes its own realized tail.
    """
    import time as _time

    t0 = _time.perf_counter()
    rng = np.random.default_rng(state.seed * 7 + 13)
    tp = scenario.today_practice
    ctx = state.ctx
    base = baseline_excel_plan(scenario, ctx, seed=state.seed)
    if prev_tail is None:
        prev_tail = excel_prev_tail(scenario, base)
    shift, pos = base.shift.copy(), base.pos.copy()
    extra_hours = np.zeros((scenario.n_employees, 7), dtype=float)  # unrecorded OT
    double_hours = np.zeros((scenario.n_employees, 7), dtype=float)  # beyond 7.5 h
    double_cover = np.zeros(ctx.demand.shape, dtype=np.int16)  # [7, P, T]
    dem = apply_hot_day(ctx.demand, scenario, state.hot_days)

    elig = {
        (i, p): True
        for i in range(scenario.n_employees)
        for p in [scenario.pos_index[x] for x in scenario.employees[i].positions]
    }
    key_ids = [scenario.employee_by_name(nm).id for nm in tp["key_call_employees"]]

    def filler_candidates(day: int, position: int, gap_shift: int, mode: str) -> list[int]:
        other = EVENING if gap_shift == MORNING else MORNING
        out = []
        for i in range(1, scenario.n_employees):
            e = scenario.employees[i]
            if not e.planned:
                continue
            if not elig.get((i, position)):
                continue
            if scenario.employees[i].id in ctx.approved_leaves and day in ctx.approved_leaves[scenario.employees[i].id]:
                continue
            if gap_shift == EVENING and e.has_tag("morning_only"):
                continue
            if mode == "double" and shift[i, day] == other and double_hours[i, day] == 0:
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
        roll = rng.random()
        if roll < tp["double_shift_prob"]:
            i = pick(filler_candidates(day, position, gap_shift, "double"))
            if i is not None:
                # works both shifts: a 13 h day, own shift + 5.5 h. Before (or
                # after) the own shift the filler holds the gap position; in
                # the overlap they stay at their own position.
                double_hours[i, day] = 5.5
                extra_hours[i, day] += 5.5
                b0, b1 = scenario.blocks["AM" if gap_shift == MORNING else "PM"]
                double_cover[day, position, b0:b1] += 1
                return "double"
        elif roll >= tp["double_shift_prob"] + tp["work_on_off_day_prob"]:
            return "uncovered"
        # an off-day call: a normal 7.5 h day, paid as overtime on top of 45 h
        i = pick(filler_candidates(day, position, gap_shift, "offday"))
        if i is None:
            return "uncovered"
        shift[i, day] = gap_shift
        pos[i, day] = position
        extra_hours[i, day] += 7.5
        return "offday"

    owner_cash_gap: list[tuple[int, int]] = []

    # process disruptions in arrival order; the paper plan stays frozen, only
    # the gap-filling reality runs on top of it. An empty register is always
    # covered by the owner tied to the till (decode() derives those hours).
    for ev in state.disruptions:
        if ev.kind in ("sickness", "personal"):
            if not ev.employee:
                continue
            emp = scenario.employee_by_name(ev.employee)
            if emp is None:
                continue
            i = scenario.emp_index[emp.id]
            if scenario.is_night_worker(i) and shift[i, ev.day] == NIGHT:
                # nobody else can take the watch: the owner sleeps on site
                shift[i, ev.day] = LEAVE
                pos[i, ev.day] = -1
                continue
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

    # realized pseudo-plan: double-shift hours live as float daily overtime,
    # so H5 and the weekly hours see the 13 h day. Coverage is decoded from
    # the shifts alone plus each double's hours at its gap position.
    realized = Plan.__new__(Plan)
    realized.shift, realized.pos, realized.ot = shift, pos, double_hours
    on_shift = Plan.__new__(Plan)
    on_shift.shift, on_shift.pos, on_shift.ot = shift, pos, np.zeros_like(double_hours)
    final_ctx = WeekContext(
        week_start=ctx.week_start, days=ctx.days, demand=dem,
        event_nights=ctx.event_nights, approved_leaves=ctx.approved_leaves,
        prev_tail=prev_tail, season_ot_so_far=ctx.season_ot_so_far,
        frozen=None, reference_plan=None, preferences=ctx.preferences,
    )
    dec = decode(on_shift, final_ctx, scenario, extra_coverage=double_cover)
    ev_ = evaluate(realized, final_ctx, scenario, collect_violations=True, decoded=dec)
    # every extra hour, double or off-day call, is costed as overtime
    ev_.metrics["unrecorded_overtime_hours"] = float(extra_hours.sum())
    ev_.metrics["overtime_hours"] = float(extra_hours.sum())
    ev_.metrics["overtime_try"] = float(
        extra_hours.sum() * scenario.weights["overtime_per_hour_try"])
    ev_.breakdown["overtime"] = ev_.metrics["overtime_try"]
    ev_.objective_try = float(sum(ev_.breakdown.values()))
    ev_.metrics["objective_try"] = ev_.objective_try
    ev_.metrics["real_cost_try"] = ev_.metrics["overtime_try"] + ev_.metrics["night_premium_try"]
    return MethodResult(
        method="today_practice", realized=realized, evaluation=ev_, final_demand=dem,
        runtime_s=_time.perf_counter() - t0,
        unrecorded_overtime_hours=float(extra_hours.sum()),
    )
