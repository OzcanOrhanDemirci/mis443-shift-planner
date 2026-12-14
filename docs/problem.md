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
| $E$ | planned employees (25: 24 day staff and the night watchman; the owner is modelled separately as the backup at the till, the office and the night watch) |
| $D = \{0,\dots,6\}$ | days of the plan week (Monday–Sunday) |
| $K$ | shifts: `MORNING` (S, 08:30–16:30), `EVENING` (A, 13:30–21:30), `NIGHT` (G, 21:30–05:00: the night watch every night, the event team on event nights) |
| $P$ | positions (13): KITCHEN, DISH, BAR, CASH, RECEPTION, RESTAURANT, SECURITY, GROUNDS, FLOOR_MID, FLOOR_LOW, RUNNER, OFFICE, NIGHT_WATCH |
| $W \subset E$ | dedicated night workers: the night watchman (Bekir), $\mathrm{elig} = \{\mathrm{NIGHT\_WATCH}\}$ |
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

**Night watch.** Every in-season night (21:30–05:00, 7.5 h, the legal night
limit) one person waters the lawns and walks the grounds so the club is never
left unattended. The night watchman holds it on six nights; his one weekly
OFF night is chosen by the solver like anyone's OFF day. On a night nobody
holds the watch the owner sleeps on site. The watch is not part of the
event-night team (5 people on event Saturdays, H9) and the watchman is not in
the day pool.

State inputs per week: the last 6 days of the previous week (rolling-rest
checks), cumulative season overtime per employee, approved leaves, event
nights, frozen days (during repair), and the current plan (change penalty).

## 2. Decision variables

$$x[e,d,k,p] \in \{0,1\} \quad \text{— employee } e \text{ works shift } k \text{ in position } p \text{ on day } d$$
$$o[e,d] \in \{0,1,2,3\} \quad \text{— overtime hours appended to the day's shift}$$

Derived quantities: $\mathrm{off}[e,d]$ (weekly rest day), coverage
$\mathrm{cov}[d,p,t]$, owner-at-the-till hours, event-night teams, the night
watch $\mathrm{watch}[d] = \sum_{e \in W} x[e,d,\mathrm{NIGHT},\mathrm{NIGHT\_WATCH}]$,
owner nights on site $\mathrm{owner\_night}[d] = 1 - \mathrm{watch}[d]$, weekly hours
$h[e] = 7.5\,(\text{shifts}) + \sum_d o[e,d]$.

Overtime extends a shift *into the adjacent block*: MORNING $+h$ extends the
end into the first $h$ PM slots; EVENING $+h$ pulls the start into the last
$h$ AM slots. NIGHT shifts get no overtime. Max $7.5 + 3 = 10.5 \le 11$ h/day.

**GA encoding:** three integer arrays of shape $|E| \times 7$ —
`shift` ∈ {OFF, MORNING, EVENING, NIGHT, LEAVE}, `pos` (position index),
`ot` ∈ {0..3}. The owner is **derived, not decided**: wherever cash coverage
falls short of demand the owner is placed at the register (at most one slot
at a time), and on a night nobody holds the watch he sleeps on site.

## 3. Hard rules (a plan violating any of these is not publishable)

| Code | Rule | Category |
|---|---|---|
| H1 | $\mathrm{pos}[e,d] \in \mathrm{elig}(e)$ | business |
| H2 | at most one shift per day (no S+A doubles) | legal |
| H3 | exactly one OFF day per full week; other days are work or LEAVE | legal |
| H4 | every rolling 7-day window (incl. previous week's tail) contains ≥ 1 full rest day | legal |
| H5 | daily work ≤ 11 h ($7.5 + o \le 10.5$) | legal |
| H6 | ≥ 11 h uninterrupted rest between two shifts (a night ends 05:00: no MORNING or EVENING the next day; the next night, 16.5 h later, is fine) | legal |
| H7 | season overtime ≤ 270 h per employee (cumulative) | legal |
| H8 | night work ≤ 7.5 h; no overtime on nights | legal |
| H9 | event-night team: only on event nights, size = required size, ≥ 1 cashier; the day after an event night is OFF for its members. The night watch is not part of the team | business |
| H10 | no assignment on approved leave/sick days | business |
| H11 | no weekly OFF on special days | business |
| H12 | the two cashiers may not share an OFF day | business |
| H13 | the dishwasher and the bartender may not share an OFF day | business |
| H14 | weekly overtime ≤ 6 h | business |
| H15 | role constraints: HR works mornings only; the night watchman works only NIGHT shifts at NIGHT_WATCH, and NIGHT_WATCH is held only on a NIGHT shift; the owner is never scheduled and is in one place at a time | business |

Note: EVENING ends 21:30 and the next MORNING starts 08:30 — exactly 11 h
rest, which is legal (H6) but fatiguing, so it draws a soft penalty (§4).

Every violation is reported as a structured record (rule code, category,
employee, day, bilingual message, involved values). Legal and business
violations are counted separately in all reports.

## 4. Coverage and soft objectives

Coverage for slot $t$ by employee $e$ on day $d$:

$$\mathrm{cov}[e,d,t] = \mathbb{1}[\text{MORNING},\, t \le 7 + o[e,d]] + \mathbb{1}[\text{EVENING},\, t \ge 5 - o[e,d]]$$

Owner at the till: $\mathrm{owner\_cash}[d,t] = \min\big(1, \max(0, \mathrm{dem}[d,\mathrm{CASH},t] - \mathrm{cov}[d,\mathrm{CASH},t])\big)$
(one person, one register); any remaining gap stays understaffed.

Soft terms (all in TRY-equivalents):

- **Understaffing:** $\sum_{d,p,t} \max(0, \mathrm{dem} - \mathrm{cov} - \mathrm{owner\_cash}) \cdot w_p \cdot \mu_t$,
  where $\mu_t = 1.5$ on PEAK slots and 1 otherwise.
- **Overstaffing:** $\sum_{d,p,t} \max(0, \mathrm{cov} - \mathrm{dem}) \cdot 50$.
- **Overtime cost (real money):** $266.67$ TRY/h; **event-night premium (real):** $1{,}333.33$ TRY per event-team member and night (the watchman's nights are his regular job, paid in his wage).
- **Owner tied to the till** (or the office): $500$ TRY/h. The owner takes no
  salary; this prices his time held at the register while he cannot run the
  business. An assumption, not a wage.
- **Owner sleeping on site:** $1{,}500$ TRY per night nobody holds the night
  watch ($\sum_d \mathrm{owner\_night}[d]$). Also a time cost, not a wage:
  assumed at 200 TRY/h over the 7.5 h night, lower than the till's 500 TRY/h
  because he can sleep and is not held from running the business by day.
- **Fairness** (across the season): std-dev of weekend-OFF counts, of
  overtime hours, and of low-floor (sun-exposed) shifts per employee.
- **Fatigue / key-person risk:** > 2 consecutive RUNNER days (300/day);
  EVENING→MORNING turnarounds (150 each); weekend EVENING restaurant without
  an experience-3 waiter (800 each — the Emre dependency); PEAK block on a
  floor with no experience ≥ 2 employee present (300 per day and floor;
  everyone on a MORNING or EVENING shift is present at PEAK, a runner serves
  MID and LOW, the morning register is on LOW and the evening one on MID).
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
backfills, see owner tied to the till); 1,500 per owner night on site. Real costs (overtime, night premium) and
assumption-based equivalents are reported **separately** in every evaluation.

**Single-evaluator protocol:** every method compared in this project (Excel
baseline, greedy, hill climbing, simulated annealing, GA, memetic GA, CP-SAT,
LLM-only, LLM+GA) is scored by the *same* `evaluate()` and the same rule
checker. CP-SAT uses a linearised internal objective (understaffing, the
owner at the till and on site, overstaffing, overtime); its own bound is
reported alongside.

## 6. Repair problem (when disruptions arrive)

Given the current plan and an event (absence, swap request, …) at time
$\tau$: whole days are **frozen**, all days before $\tau$ and the day of
$\tau$ itself when it falls at 12:00 or later (`repair.py`); the remaining
days are re-solved with an added change penalty
$400 \cdot |\{\text{changed assignments}\}|$ (minimum-change principle);
the rule checker's report goes with the proposal to the manager. Output:
new plan, diff list, checker report, explanation facts. An absence on a day the employee does not work
(for example the protected OFF after an event night) needs no repair: the
plan stands and the day is kept as a day-off preference.

## 7. Today-practice baseline (for comparison)

The "Excel + WhatsApp" baseline is simulated: a fixed rotation that ignores
demand, plus disruptions closed by "who is available?" — 45% double shifts
(S+A, 13 h), 30% coming in on their day off, 25% left uncovered; key people
(Ali, Emre, Mehmet) are called first with weight ×3; 85% of hidden-group
swaps are accepted without rule checks. Extra hours are costed at the
overtime rate and additionally counted as *unrecorded overtime risk*. The
same night watchman keeps a fixed OFF night; on that night, and on any
night he is off sick, nobody is planned and the owner sleeps on site.
