"""Shared solver machinery: importance order, structural repair operator and
neighborhood moves (used by greedy post-processing, HC, SA and GA mutation).
"""
from __future__ import annotations

import numpy as np

from ..plan import Plan, WeekContext
from ..scenario import EVENING, LEAVE, MORNING, NIGHT, OFF, Scenario

# filling priority from plan §8.5 (cash first, kitchen group, restaurant,
# floors, reception, grounds, security; office is filled by HR directly)
IMPORTANCE_ORDER = (
    "CASH", "KITCHEN", "DISH", "BAR", "RESTAURANT",
    "FLOOR_MID", "FLOOR_LOW", "RUNNER", "RECEPTION",
    "GROUNDS", "SECURITY", "OFFICE",
)


def eligible_matrix(scenario: Scenario) -> np.ndarray:
    m = np.zeros((scenario.n_employees, scenario.n_positions), dtype=bool)
    for i, e in enumerate(scenario.employees):
        for p in e.positions:
            m[i, scenario.pos_index[p]] = True
    return m


def working_mask(shift: np.ndarray) -> np.ndarray:
    return (shift == MORNING) | (shift == EVENING) | (shift == NIGHT)


def random_eligible_position(i: int, elig: np.ndarray, rng: np.random.Generator) -> int:
    options = np.where(elig[i])[0]
    return int(options[rng.integers(0, len(options))])


def structural_repair(
    plan: Plan, ctx: WeekContext, scenario: Scenario, rng: np.random.Generator
) -> Plan:
    """Constructively enforce the structural hard rules (plan §8.5):

    owner never scheduled, out-of-season OFF, approved leaves LEAVE, HR
    mornings only, night rules (event days, team size, cashier, next-day
    OFF), exactly-one OFF with special-day/H12/H13 resolution, overtime
    bounds. Coverage-shaped rules are left to the fitness.
    """
    shift, pos, ot = plan.shift.copy(), plan.pos.copy(), plan.ot.copy()
    n = scenario.n_employees
    elig = eligible_matrix(scenario)
    planned = np.array([e.planned for e in scenario.employees])
    in_season = ctx.in_season
    special = np.array([d.is_special and d.in_season for d in ctx.days])

    night_worker = np.array([scenario.is_night_worker(i) for i in range(n)])
    watch_pos = scenario.watch_pos

    def work_shift(i: int) -> int:
        """The shift a converted work day gets: the watchman's is a night."""
        return NIGHT if night_worker[i] else (MORNING if rng.random() < 0.5 else EVENING)

    def works_day(i: int, d: int) -> bool:
        """A regular working day (an event-team night is not one)."""
        if night_worker[i]:
            return shift[i, d] == NIGHT
        return shift[i, d] in (MORNING, EVENING)

    def give_position(i: int, d: int, s: int) -> None:
        """Set shift s on day d with an eligible position."""
        e = scenario.employees[i]
        if s in (MORNING, EVENING, NIGHT):
            primary = scenario.pos_index[e.primary] if e.primary and elig[i, scenario.pos_index[e.primary]] else None
            if primary is None:
                primary = random_eligible_position(i, elig, rng)
            shift[i, d] = s
            pos[i, d] = primary if s != NIGHT else _night_position(i, scenario, elig, rng)
        else:
            shift[i, d] = s
            pos[i, d] = -1
        if s not in (MORNING, EVENING):
            ot[i, d] = 0

    def _night_position(i: int, scenario: Scenario, elig: np.ndarray, rng: np.random.Generator) -> int:
        if night_worker[i]:
            return watch_pos
        return random_eligible_position(i, elig, rng)

    # owner + out-of-season + approved leaves + HR morning-only
    for i in range(n):
        if not scenario.employees[i].planned:
            for d in range(7):
                give_position(i, d, OFF)
            continue
        for d in range(7):
            if not in_season[d]:
                give_position(i, d, OFF)
            elif scenario.employees[i].id in ctx.approved_leaves and d in ctx.approved_leaves[scenario.employees[i].id]:
                give_position(i, d, LEAVE)
            elif scenario.employees[i].has_tag("morning_only") and shift[i, d] not in (OFF, LEAVE, MORNING):
                give_position(i, d, MORNING)
            elif night_worker[i] and shift[i, d] not in (OFF, LEAVE) and                     not (shift[i, d] == NIGHT and pos[i, d] == watch_pos):
                give_position(i, d, NIGHT)  # the watchman: a night at the watch

    # overtime bounds
    ot = np.clip(ot, 0, 3)
    ot[~working_mask(shift) | (shift == NIGHT)] = 0
    week_ot = ot.sum(axis=1)
    for i in range(n):
        d = 6
        while week_ot[i] > scenario.overtime["max_per_week_h"] and d >= 0:
            if ot[i, d] > 0:
                take = min(ot[i, d], week_ot[i] - scenario.overtime["max_per_week_h"])
                ot[i, d] -= take
                week_ot[i] -= take
            d -= 1

    # night rules: only on event nights
    for d in range(7):
        if d in ctx.event_nights:
            continue
        for i in range(n):
            if shift[i, d] == NIGHT and not night_worker[i]:
                give_position(i, d, work_shift(i))

    # event-night team size and cashier requirement; the day after a night is
    # a protected OFF. Employees with approved leave the next day are not
    # eligible for the team at all.
    def leave_next_day(i: int, d: int) -> bool:
        eid = scenario.employees[i].id
        return d + 1 <= 6 and d + 1 in ctx.approved_leaves.get(eid, set())

    protected_off: dict[int, int] = {}
    tail_all = ctx.default_tail(n)
    # a post-night-OFF employee's early windows need rest on the previous
    # Sunday (the last tail day); prefer candidates who have it
    def rested_prev_sunday(i: int) -> bool:
        return tail_all[i, 5] in (OFF, LEAVE)

    def joinable(i: int, d: int) -> bool:
        """A frozen assignment must not force a second OFF or block the
        protected post-night OFF (repair mode only)."""
        if ctx.frozen is None or ctx.reference_plan is None:
            return True
        ref = ctx.reference_plan
        if ctx.frozen[i, min(d + 1, 6)] and ref.shift[i, min(d + 1, 6)] != OFF:
            return False
        for x in range(7):
            if ctx.frozen[i, x] and ref.shift[i, x] == OFF and x != min(d + 1, 6):
                return False
        return True

    for d, required in sorted(ctx.event_nights.items()):
        if not in_season[d]:
            for i in np.where(shift[:, d] == NIGHT)[0]:
                give_position(int(i), d, OFF)
            continue
        # the event team: night shifts of everyone but the watchman
        team = [int(i) for i in np.where(shift[:, d] == NIGHT)[0]
                if planned[i] and not night_worker[i]]
        team = [i for i in team if not leave_next_day(i, d) and joinable(i, d)]
        for i in [x for x in np.where(shift[:, d] == NIGHT)[0]
                  if planned[x] and not night_worker[x]
                  and (leave_next_day(x, d) or not joinable(x, d))]:
            give_position(int(i), d, work_shift(int(i)))
        team.sort(key=lambda i: not rested_prev_sunday(i))
        cashiers = [i for i in range(n) if scenario.employees[i].role == "CASHIER" and planned[i]]
        if not any(i in cashiers for i in team):
            cand = [i for i in cashiers
                    if shift[i, d] in (MORNING, EVENING, OFF) and not leave_next_day(i, d) and joinable(i, d)]
            cand.sort(key=lambda i: not rested_prev_sunday(i))
            if cand:
                rested = [i for i in cand if rested_prev_sunday(i)]
                pool_pick = rested or cand
                pick = pool_pick[int(rng.integers(0, len(pool_pick)))]
                team.append(pick)
                give_position(pick, d, NIGHT)
        while len(team) > required:
            i = team.pop()
            give_position(i, d, work_shift(i))
        if len(team) < required:
            base_cands = [i for i in range(n)
                          if planned[i] and shift[i, d] in (MORNING, EVENING, OFF) and i not in team
                          and not scenario.employees[i].has_tag("morning_only")
                          and not night_worker[i]
                          and not leave_next_day(i, d)]
            # ordered relaxation: rested non-cashiers first, then any
            # joinable, then anyone (a late Saturday repair may be forced to
            # accept a second OFF day, which the checker reports honestly)
            def rank(i: int) -> tuple[int, int, int]:
                return (
                    scenario.employees[i].role == "CASHIER",
                    not joinable(i, d),
                    not rested_prev_sunday(i),
                )
            pool_fill = sorted(base_cands, key=rank)
            for i in pool_fill[: required - len(team)]:
                team.append(i)
                give_position(i, d, NIGHT)
        for i in team:
            if d + 1 <= 6 and in_season[d + 1]:
                give_position(i, d + 1, OFF)
                protected_off[i] = d + 1

    # exactly one OFF per full week (partial weeks: OFF allowed, not required);
    # the post-night OFF is protected and never converted back to work
    cashiers_all = [i for i in range(n) if scenario.employees[i].role == "CASHIER"]
    dish_bar = [i for i in range(n) if scenario.employees[i].role in ("DISHWASHER", "BARTENDER")]

    def conflicts(i: int, d: int) -> bool:
        group = cashiers_all if i in cashiers_all else dish_bar if i in dish_bar else []
        return any(shift[j, d] == OFF for j in group if j != i)

    for i in range(n):
        if not planned[i]:
            continue
        protected = protected_off.get(i)
        off_days = [d for d in range(7) if in_season[d] and shift[i, d] == OFF]
        if protected is not None:
            for d in off_days:
                if d != protected:
                    give_position(i, d, work_shift(i))
            continue  # exactly one OFF: the protected day
        if ctx.partial:
            continue
        if len(off_days) == 1:
            pass
        else:
            for d in off_days:
                give_position(i, d, work_shift(i))
            leave_days_i = ctx.approved_leaves.get(scenario.employees[i].id, set())
            candidates = [d for d in range(7)
                          if in_season[d] and not special[d] and d not in leave_days_i
                          and not conflicts(i, d) and d not in protected_off.values()]
            if not candidates:
                candidates = [d for d in range(7) if in_season[d] and not special[d]]
            if not candidates:
                candidates = [d for d in range(7) if in_season[d]]
            if candidates:
                give_position(i, candidates[int(rng.integers(0, len(candidates)))], OFF)

    # special-day OFF -> move to another day (protected days stay)
    for i in range(n):
        if not planned[i] or protected_off.get(i) is not None:
            continue
        for d in [d for d in range(7) if in_season[d] and shift[i, d] == OFF and special[d]]:
            candidates = [x for x in range(7)
                          if in_season[x] and not special[x]
                          and works_day(i, x) and not conflicts(i, x)]
            if candidates:
                new_d = candidates[int(rng.integers(0, len(candidates)))]
                give_position(i, new_d, OFF)
                give_position(i, d, work_shift(i))

    # H12/H13 same-day OFF conflicts; never move a protected post-night OFF
    for group in (cashiers_all, dish_bar):
        if len(group) < 2:
            continue
        for d in range(7):
            if not in_season[d]:
                continue
            offs = [i for i in group if shift[i, d] == OFF]
            if len(offs) <= 1:
                continue
            unprot = [i for i in offs if protected_off.get(i) != d]
            movers = unprot if len(unprot) < len(offs) else unprot[1:]
            for i in movers:
                cands = [x for x in range(7)
                         if in_season[x] and not special[x]
                         and works_day(i, x) and not conflicts(i, x)
                         and protected_off.get(i) != x]
                if cands:
                    new_d = cands[int(rng.integers(0, len(cands)))]
                    give_position(i, new_d, OFF)
                    give_position(i, d, work_shift(i))

    # rolling-rest (H4): windows without rest -> move OFF earlier if possible
    # (employees with a protected post-night OFF keep it; their early windows
    # must find rest in the previous week's tail)
    tail = ctx.default_tail(n)
    seq = np.concatenate([tail, shift], axis=1)
    rest = (seq == OFF) | (seq == LEAVE)
    for i in range(n):
        if not planned[i] or i in protected_off:
            continue
        leave_days_i = ctx.approved_leaves.get(scenario.employees[i].id, set())
        for end in range(6, 13):
            d = end - 6
            if d >= 7 or not in_season[d]:
                continue
            if rest[i, end - 6:end + 1].any():
                continue
            # window ending day d has no rest: move/create this week's OFF into it
            off_d = [x for x in range(7) if in_season[x] and shift[i, x] == OFF]
            target = [x for x in range(0, d + 1)
                      if in_season[x] and not special[x] and x not in leave_days_i
                      and not conflicts(i, x)]
            if not target:
                continue
            if off_d:
                new_d = target[-1] if off_d[0] > d else target[0]
                if new_d == off_d[0]:
                    continue
                give_position(i, new_d, OFF)
                for x in off_d:
                    if x != new_d:
                        give_position(i, x, work_shift(i))
            else:
                # no OFF at all (partial week): rest inside the window
                work_days = [x for x in range(0, d + 1)
                             if works_day(i, x) and x not in leave_days_i]
                if not work_days:
                    continue
                give_position(i, work_days[-1], OFF)
            seq = np.concatenate([tail, shift], axis=1)
            rest = (seq == OFF) | (seq == LEAVE)

    return Plan(shift, pos, ot.astype(np.int8))


# ------------------------------------------------------------------ moves
def random_move(
    plan: Plan, ctx: WeekContext, scenario: Scenario, rng: np.random.Generator,
    elig: np.ndarray,
) -> None:
    """One random neighborhood move, in place (plan §8.5 mutation types)."""
    shift, pos, ot = plan.shift, plan.pos, plan.ot
    planned_idx = [i for i, e in enumerate(scenario.employees) if e.planned]
    i = planned_idx[int(rng.integers(0, len(planned_idx)))]
    kind = rng.integers(0, 5)
    working = working_mask(shift)
    in_season = ctx.in_season

    work_codes = (NIGHT,) if scenario.is_night_worker(i) else (MORNING, EVENING)
    if kind == 0:  # move the OFF day
        day_off = [d for d in range(7) if in_season[d] and shift[i, d] == OFF]
        day_work = [d for d in range(7) if in_season[d] and shift[i, d] in work_codes]
        if day_off and day_work:
            a, b = day_off[int(rng.integers(0, len(day_off)))], day_work[int(rng.integers(0, len(day_work)))]
            shift[i, a], shift[i, b] = shift[i, b], shift[i, a]
            pos[i, a], pos[i, b] = pos[i, b], pos[i, a]
    elif kind == 1:  # S <-> A
        days = [d for d in range(7) if shift[i, d] in (MORNING, EVENING)]
        if days:
            d = days[int(rng.integers(0, len(days)))]
            shift[i, d] = EVENING if shift[i, d] == MORNING else MORNING
    elif kind == 2:  # position change within elig
        days = [d for d in range(7) if shift[i, d] in (MORNING, EVENING)]
        if days:
            d = days[int(rng.integers(0, len(days)))]
            pos[i, d] = random_eligible_position(i, elig, rng)
    elif kind == 3:  # overtime +-1
        days = [d for d in range(7) if shift[i, d] in (MORNING, EVENING)]
        if days:
            d = days[int(rng.integers(0, len(days)))]
            ot[i, d] = np.clip(ot[i, d] + (1 if rng.random() < 0.5 else -1), 0, 3)
    else:  # swap two same-role-group employees' day assignments
        e = scenario.employees[i]
        group = [j for j in planned_idx
                 if j != i and scenario.employees[j].role == e.role]
        if group:
            j = group[int(rng.integers(0, len(group)))]
            days = [d for d in range(7) if in_season[d]]
            d = days[int(rng.integers(0, len(days)))]
            if shift[i, d] in (MORNING, EVENING) and shift[j, d] in (MORNING, EVENING) \
                    and elig[j, pos[i, d]] and elig[i, pos[j, d]]:
                shift[i, d], shift[j, d] = shift[j, d], shift[i, d]
                pos[i, d], pos[j, d] = pos[j, d], pos[i, d]
