# Problem Definition

Notation for the weekly shift planning problem of a three-floor beach club,
the fictional scenario of the MIS443 course project (see
`engine/src/shiftplanner/data/beach_club.json` for the numeric instance).
This document mirrors the implementation in
`engine/src/shiftplanner` — the rule checker (`rules.py`) and the evaluator
(`evaluate.py`) are the executable form of what is written here.

## 1. Sets and parameters

| Symbol | Meaning |
|---|---|
| $E$ | planned employees (24; the owner is modelled separately as a cash backup) |
| $D = \{0,\dots,6\}$ | days of the plan week (Monday–Sunday) |
| $K$ | shifts: `MORNING` (S, 08:30–16:30), `EVENING` (A, 13:30–21:30), `NIGHT` (G, 21:30–05:00, event nights only) |
| $P$ | positions (12): KITCHEN, DISH, BAR, CASH, RECEPTION, RESTAURANT, SECURITY, GROUNDS, FLOOR_MID, FLOOR_LOW, RUNNER, OFFICE |
| $T = \{0,\dots,12\}$ | hourly coverage slots; slot $t$ covers $[08{:}30+t,\,09{:}30+t)$ |
| $\mathrm{elig}(e) \subseteq P$ | positions employee $e$ may work |
| $\mathrm{dem}[d,p,t] \in \mathbb{Z}_{\ge 0}$ | required headcount |
| $w_p$ | position importance (understaffing penalty, TRY/h) |
| $\mathrm{floor}(p) \in \{\mathrm{UP}, \mathrm{MID}, \mathrm{LOW}\}$ | floor of the position |

Day types: `weekday`, `weekend`, `special` (public holidays 2026-07-15 and
2026-08-30). Peak season = July–August. The day splits into three blocks:
AM = slots 0–4 (only morning shifts), **PEAK = slots 5–7** (morning and
evening overlap, 13:30–16:30), PM = slots 8–12 (only evening shifts).
Demand satisfies $\mathrm{dem}[d,p,t] = S_{p,d}$ on AM, $= S_{p,d}+A_{p,d}$
on PEAK and $= A_{p,d}$ on PM, where $S/A$ are the per-shift demands of the
scenario table (+ peak-season and hot-day surcharges). Breaks are ignored in
coverage (staggered breaks assumed).

State inputs per week: the last 6 days of the previous week (rolling-rest
checks), cumulative season overtime per employee, approved leaves, event
nights, frozen days (during repair), and the current plan (change penalty).

## 2. Decision variables

$$x[e,d,k,p] \in \{0,1\} \quad \text{— employee } e \text{ works shift } k \text{ in position } p \text{ on day } d$$
$$o[e,d] \in \{0,1,2,3\} \quad \text{— overtime hours appended to the day's shift}$$

Derived quantities: $\mathrm{off}[e,d]$ (weekly rest day), coverage
$\mathrm{cov}[d,p,t]$, owner-cash hours, night teams, weekly hours
$h[e] = 7.5\,(\text{shifts}) + \sum_d o[e,d]$.

Overtime extends a shift *into the adjacent block*: MORNING $+h$ extends the
end into the first $h$ PM slots; EVENING $+h$ pulls the start into the last
$h$ AM slots. NIGHT shifts get no overtime. Max $7.5 + 3 = 10.5 \le 11$ h/day.

**GA encoding:** three integer arrays of shape $|E| \times 7$ —
`shift` ∈ {OFF, MORNING, EVENING, NIGHT, LEAVE}, `pos` (position index),
`ot` ∈ {0..3}. Owner cash is **derived, not decided**: wherever cash coverage
falls short of demand and the owner has no other such slot, the owner is
placed at the register (at most one slot at a time).

## 3. Hard rules (a plan violating any of these is not publishable)

| Code | Rule | Category |
|---|---|---|
| H1 | $\mathrm{pos}[e,d] \in \mathrm{elig}(e)$ | business |
| H2 | at most one shift per day (no S+A doubles) | legal |
| H3 | exactly one OFF day per full week; other days are work or LEAVE | legal |
| H4 | every rolling 7-day window (incl. previous week's tail) contains ≥ 1 full rest day | legal |
| H5 | daily work ≤ 11 h ($7.5 + o \le 10.5$) | legal |
| H6 | ≥ 11 h uninterrupted rest between two shifts | legal |
| H7 | season overtime ≤ 270 h per employee (cumulative) | legal |
| H8 | night work ≤ 7.5 h; no overtime on nights | legal |
| H9 | night team size = required size and contains ≥ 1 cashier; the day after a night is OFF | business |
| H10 | no assignment on approved leave/sick days | business |
| H11 | no weekly OFF on special days | business |
| H12 | the two cashiers may not share an OFF day | business |
| H13 | the dishwasher and the bartender may not share an OFF day | business |
| H14 | weekly overtime ≤ 6 h | business |
| H15 | HR works mornings only; the owner is never scheduled; the owner is in one place at a time | business |

Note: EVENING ends 21:30 and the next MORNING starts 08:30 — exactly 11 h
rest, which is legal (H6) but fatiguing, so it draws a soft penalty (§4).

Every violation is reported as a structured record (rule code, category,
employee, day, bilingual message, involved values). Legal and business
violations are counted separately in all reports.

## 4. Coverage and soft objectives

Coverage for slot $t$ by employee $e$ on day $d$:

$$\mathrm{cov}[e,d,t] = \mathbb{1}[\text{MORNING},\, t \le 7 + o[e,d]] + \mathbb{1}[\text{EVENING},\, t \ge 5 - o[e,d]]$$

Owner cash: $\mathrm{owner\_cash}[d,t] = \min\big(1, \max(0, \mathrm{dem}[d,\mathrm{CASH},t] - \mathrm{cov}[d,\mathrm{CASH},t])\big)$
(one person, one register); any remaining gap stays understaffed.

Soft terms (all in TRY-equivalents):

- **Understaffing:** $\sum_{d,p,t} \max(0, \mathrm{dem} - \mathrm{cov} - \mathrm{owner\_cash}) \cdot w_p \cdot \mu_t$,
  where $\mu_t = 1.5$ on PEAK slots and 1 otherwise.
- **Overstaffing:** $\sum_{d,p,t} \max(0, \mathrm{cov} - \mathrm{dem}) \cdot 50$.
- **Overtime cost (real money):** $266.67$ TRY/h; **night premium (real):** $1{,}333.33$ TRY per person-night.
- **Owner cash hours:** $500$ TRY/h (management-time assumption).
- **Fairness** (across the season): std-dev of weekend-OFF counts, of
  overtime hours, and of low-floor (sun-exposed) shifts per employee.
- **Fatigue / key-person risk:** > 2 consecutive RUNNER days (300/day);
  EVENING→MORNING turnarounds (150 each); weekend EVENING restaurant without
  an experience-3 waiter (800 each — the Emre dependency); PEAK block on a
  floor with no experience ≥ 2 employee present (300 each).
- **Preferences:** unmet preferred day-off requests (300 each).
- **Helper pulls:** Ramazan working any non-SECURITY position (100/shift).
- **Change penalty (repair only):** each assignment changed vs. the current
  plan costs 400.

## 5. Objective

Minimise weekly TRY-equivalent cost:

$$\min\; F = 10^6 \cdot \sum_r \mathbb{1}[\text{hard violation } r] \; + \sum_{\text{soft terms}} w_i \cdot c_i$$

Defaults (all in `beach_club.json`, TRY): understaffed 1000/h for KITCHEN,
DISH, BAR, RESTAURANT, FLOOR_MID, FLOOR_LOW, RUNNER; 500 RECEPTION; 150
GROUNDS; 100 SECURITY and OFFICE; 2000 CASH (assumption — normally the owner
backfills, see owner-cash hours). Real costs (overtime, night premium) and
assumption-based equivalents are reported **separately** in every evaluation.

**Single-evaluator protocol:** every method compared in this project (Excel
baseline, greedy, hill climbing, simulated annealing, GA, CP-SAT, LLM-only,
LLM+GA) is scored by the *same* `evaluate()` and the same rule checker. CP-SAT
uses a linearised internal objective; its own bound is reported alongside.

## 6. Repair problem (when disruptions arrive)

Given the current plan and an event (absence, swap request, …) at time
$\tau$: all days before $\tau$ and already-started shifts are **frozen**;
the remaining days are re-solved with an added change penalty
$400 \cdot |\{\text{changed assignments}\}|$ (minimum-change principle);
the rule checker gates publication. Output: new plan, diff list, checker
report, explanation facts.

## 7. Today-practice baseline (for comparison)

The "Excel + WhatsApp" baseline is simulated: a fixed rotation that ignores
demand, plus disruptions closed by "who is available?" — 45% double shifts
(S+A, 13 h), 30% coming in on their day off, 25% left uncovered; key people
(Ali, Emre, Mehmet) are called first with weight ×3; 85% of hidden-group
swaps are accepted without rule checks. Extra hours are costed at the
overtime rate and additionally counted as *unrecorded overtime risk*.
