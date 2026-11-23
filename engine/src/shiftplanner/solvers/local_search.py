"""Coverage-directed local search, the "memetic" half of the memetic GA.

The plain GA explores with random moves; its children rarely land on the
small, targeted change that closes one understaffed hour. This module
adds that change: a steepest-descent hill climber whose neighbourhood is
built from the coverage gaps of the current plan.

Neighbourhood of a plan (frozen cells are never touched):

* **reassign** — a working day (i, d) gets another shift (MORNING/EVENING),
  another eligible position and/or another overtime level (0-3, within the
  weekly and season caps);
* **chain** — i moves to a gap as above and a colleague working that day
  (eligible for i's old position) steps into i's old slot, leaving a row
  where the loss is smallest;
* **move day off** — employee i's OFF day a and a work day b swap: i now
  works on a in the best (shift, position) for day a, and rests on b.

Screening is exact for the coverage terms of the objective (understaffing
with the PEAK multiplier and the owner's backfill at the register and the
office, overstaffing, overtime cost): only the rows of one day change, so
each candidate is priced from precomputed per-row costs. The few best
screened candidates are then scored by the full evaluator (the fitness),
which also prices the hard rules, fairness, fatigue and the change penalty
in repair mode. A candidate is accepted only if the full objective drops,
so the search never makes the plan worse under the shared evaluator.
"""
from __future__ import annotations

import numpy as np

from ..plan import Plan, WeekContext, decode
from ..scenario import EVENING, MORNING, NIGHT, OFF, Scenario

_SHIFTS = (MORNING, EVENING)


class _Pricing:
    """Per-week constants and the row cost of the coverage terms."""

    def __init__(self, ctx: WeekContext, scenario: Scenario):
        w = scenario.weights
        T = scenario.slot_count
        self.T = T
        self.P = scenario.n_positions
        self.dem = ctx.demand.astype(np.int32)  # [7, P, T]
        self.w_pos = np.array(
            [float(w["understaffed_per_hour_try"][p]) for p in scenario.positions])
        mu = np.ones(T)
        pk0, pk1 = scenario.blocks["PEAK"]
        mu[pk0:pk1] = float(w["peak_block_multiplier"])
        self.mu = mu
        self.over_w = float(w["overstaffed_per_hour_try"])
        self.owner_w = float(w["owner_cash_per_hour_try"])
        self.ot_w = float(w["overtime_per_hour_try"])
        self.cash = scenario.pos_index["CASH"]
        self.office = scenario.pos_index["OFFICE"]
        # coverage masks: index m = shift_idx * 4 + ot, shift_idx 0=MORNING 1=EVENING
        slots = np.arange(T)
        masks = np.zeros((8, T), dtype=np.int32)
        for si, s in enumerate(_SHIFTS):
            for o in range(4):
                masks[si * 4 + o] = (slots <= 7 + o) if s == MORNING else (slots >= 5 - o)
        self.masks = masks

    def row_cost(self, cov: np.ndarray, d: int) -> np.ndarray:
        """Cost of every position row of day d; cov is [..., P, T].

        Cash and office are coupled through the owner (one person, register
        first), so their two rows are priced together and the joint cost is
        stored on the cash row (office row cost = 0)."""
        dem = self.dem[d]
        gap = np.maximum(0, dem - cov)
        over = np.maximum(0, cov - dem)
        under_cost = gap * self.w_pos[:, None] * self.mu
        cost = under_cost.sum(axis=-1) + over.sum(axis=-1) * self.over_w
        c, o = self.cash, self.office
        oc = np.minimum(1, gap[..., c, :])
        oo = np.minimum(1, gap[..., o, :]) * (1 - oc)
        joint = (((gap[..., c, :] - oc) * self.w_pos[c] + (gap[..., o, :] - oo) * self.w_pos[o]) * self.mu
                 + (oc + oo) * self.owner_w).sum(axis=-1)
        joint = joint + (over[..., c, :].sum(axis=-1) + over[..., o, :].sum(axis=-1)) * self.over_w
        cost[..., c] = joint
        cost[..., o] = 0.0
        return cost


def _day_tables(pr: _Pricing, cov_d: np.ndarray, d: int):
    """add[p, m] / rem[p, m]: cost change of adding / removing coverage mask m
    on row p of day d. For cash/office the joint pair is re-priced."""
    base = pr.row_cost(cov_d, d)            # [P]
    base_total = base.sum()
    P, M = pr.P, 8
    add = np.zeros((P, M))
    rem = np.zeros((P, M))
    for p in range(P):
        stack = np.repeat(cov_d[None, :, :], M, axis=0)  # [M, P, T]
        stack[:, p, :] += pr.masks
        add[p] = pr.row_cost(stack, d).sum(axis=-1) - base_total
        stack[:, p, :] -= 2 * pr.masks
        rem[p] = pr.row_cost(stack, d).sum(axis=-1) - base_total
    return add, rem, base_total


def _replace_delta(pr: _Pricing, cov_d: np.ndarray, d: int, p: int, m_old: int,
                   base_total: float) -> np.ndarray:
    """Cost change of swapping mask m_old for each mask m on the same row p."""
    stack = np.repeat(cov_d[None, :, :], 8, axis=0)
    stack[:, p, :] += pr.masks - pr.masks[m_old]
    return pr.row_cost(stack, d).sum(axis=-1) - base_total


def local_search(
    plan: Plan, ctx: WeekContext, scenario: Scenario, fitness, budget: int = 120,
    top_k: int = 6, elig: np.ndarray | None = None,
) -> tuple[Plan, float, int]:
    """Steepest-descent on the coverage-directed neighbourhood.

    `fitness` is the GA's memoized full objective. Stops when `budget` full
    evaluations are spent or no screened move improves the plan. Returns
    (plan, score, evaluations used).
    """
    from .common import eligible_matrix

    pr = _Pricing(ctx, scenario)
    elig = eligible_matrix(scenario) if elig is None else elig
    n = scenario.n_employees
    planned = [i for i, e in enumerate(scenario.employees) if e.planned]
    morning_only = {i for i in planned if scenario.employees[i].has_tag("morning_only")}
    elig_list = {i: np.where(elig[i])[0] for i in planned}
    in_season = ctx.in_season
    special = np.array([d.is_special and d.in_season for d in ctx.days])
    frozen = ctx.frozen if ctx.frozen is not None else np.zeros((n, 7), dtype=bool)
    leaves = {scenario.emp_index[k]: v for k, v in ctx.approved_leaves.items()
              if k in scenario.emp_index}
    week_cap = int(scenario.overtime["max_per_week_h"])
    season_cap = float(scenario.overtime["season_cap_h"])
    season_so_far = (ctx.season_ot_so_far if ctx.season_ot_so_far is not None
                     else np.zeros(n))

    cur = plan.copy()
    cur_score = fitness(cur)
    used = 0
    tried: set[bytes] = set()

    while used < budget:
        cov = decode(cur, ctx, scenario).coverage.astype(np.int32)
        tables = {}
        for d in range(7):
            if in_season[d]:
                tables[d] = _day_tables(pr, cov[d], d)
        ot_week = cur.ot.sum(axis=1).astype(int)
        ot_room = {i: int(min(week_cap, season_cap - season_so_far[i])) - int(ot_week[i])
                   for i in planned}
        # fillers[d]: who could step into a vacated slot on day d, cheapest
        # first; cost = coverage loss where they leave minus their overtime
        fillers: dict[int, list[tuple[float, int, int, int]]] = {}
        for d, (add, rem, _) in tables.items():
            lst = []
            for j in planned:
                sj = int(cur.shift[j, d])
                if sj not in _SHIFTS or frozen[j, d]:
                    continue
                qj, oj = int(cur.pos[j, d]), int(cur.ot[j, d])
                lst.append((float(rem[qj, _SHIFTS.index(sj) * 4 + oj]) - oj * pr.ot_w, j, qj, oj))
            lst.sort()
            fillers[d] = lst
        cands: list[tuple[float, tuple]] = []

        for i in planned:
            if scenario.is_night_worker(i):
                continue  # the watchman works nights only; day moves do not apply
            shifts_ok = (MORNING,) if i in morning_only else _SHIFTS
            for d in range(7):
                if d not in tables or frozen[i, d]:
                    continue
                s, p, o = int(cur.shift[i, d]), int(cur.pos[i, d]), int(cur.ot[i, d])
                add, rem, base_total = tables[d]
                if s in _SHIFTS:
                    m_old = _SHIFTS.index(s) * 4 + o
                    same_row = _replace_delta(pr, cov[d], d, p, m_old, base_total)
                    for s2 in shifts_ok:
                        for o2 in range(4):
                            if o2 - o > ot_room[i]:
                                continue
                            m_new = _SHIFTS.index(s2) * 4 + o2
                            ot_d = (o2 - o) * pr.ot_w
                            for p2 in elig_list[i]:
                                if p2 == p and m_new == m_old:
                                    continue
                                if p2 == p:
                                    delta = same_row[m_new] + ot_d
                                    if delta < -1e-6:
                                        cands.append((delta, ("set", i, d, s2, int(p2), o2, -1)))
                                    continue
                                delta = rem[p, m_old] + add[p2, m_new] + ot_d
                                if delta < -1e-6:
                                    cands.append((delta, ("set", i, d, s2, int(p2), o2, -1)))
                                # chain: i moves to p2, a filler j takes i's
                                # exact slot (s, p, o) and leaves its own row
                                if add[p2, m_new] + ot_d >= -1e-6:
                                    continue
                                for cost_j, j, qj, oj in fillers[d]:
                                    if cost_j + add[p2, m_new] + ot_d + o * pr.ot_w >= delta:
                                        break  # sorted: no cheaper filler follows
                                    if (j == i or qj == p or qj == p2 or not elig[j, p]
                                            or (s == EVENING and j in morning_only)
                                            or o - oj > ot_room[j]):
                                        continue
                                    cdelta = cost_j + o * pr.ot_w + add[p2, m_new] + ot_d
                                    if cdelta < -1e-6:
                                        cands.append((cdelta, ("set", i, d, s2, int(p2), o2, j)))
                                    break
                elif s == OFF and not special[d] and not (d > 0 and cur.shift[i, d - 1] == NIGHT):
                    # move the OFF day: work on d (best option), rest on b
                    opts = [(add[p2, _SHIFTS.index(s2) * 4], s2, int(p2))
                            for s2 in shifts_ok for p2 in elig_list[i]]
                    gain, s2, p2 = min(opts)
                    for b in range(7):
                        if b == d or b not in tables or frozen[i, b]:
                            continue
                        sb = int(cur.shift[i, b])
                        if sb not in _SHIFTS or b in leaves.get(i, ()):
                            continue
                        rem_b = tables[b][1][int(cur.pos[i, b]), _SHIFTS.index(sb) * 4 + int(cur.ot[i, b])]
                        delta = gain + rem_b - int(cur.ot[i, b]) * pr.ot_w
                        if delta < -1e-6:
                            cands.append((delta, ("off", i, d, s2, p2, b, -1)))

        if not cands:
            break
        cands.sort(key=lambda c: c[0])
        improved = False
        tried_this_round = 0
        for _, move in cands:
            if tried_this_round >= top_k or used >= budget:
                break
            cand = cur.copy()
            kind, i, d, s2, p2, x, j = move
            if kind == "set":
                if j >= 0:  # chain: j takes i's old slot first
                    cand.shift[j, d], cand.pos[j, d], cand.ot[j, d] =                         cur.shift[i, d], cur.pos[i, d], cur.ot[i, d]
                cand.shift[i, d], cand.pos[i, d], cand.ot[i, d] = s2, p2, x
            else:
                b = x
                cand.shift[i, d], cand.pos[i, d], cand.ot[i, d] = s2, p2, 0
                cand.shift[i, b], cand.pos[i, b], cand.ot[i, b] = OFF, -1, 0
            key = cand.shift.tobytes() + cand.pos.tobytes() + cand.ot.tobytes()
            if key in tried:
                continue
            tried.add(key)
            score = fitness(cand)
            used += 1
            tried_this_round += 1
            if score < cur_score - 1e-6:
                cur, cur_score = cand, score
                improved = True
                break
        if not improved:
            break
    return cur, cur_score, used
