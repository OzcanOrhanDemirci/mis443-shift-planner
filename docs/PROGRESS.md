# Progress Log

This file is the audit trail of the build. One entry per phase: what was done,
which commands were run and what they printed, deviations from the plan and why.

## Decisions for Özcan to review

Autonomous-run decisions that deviate from (or refine) the plan, collected here
per §0.2 so they can be reviewed in one place:

| # | Phase | Decision | Rationale |
|---|---|---|---|
| D1 | F1 | CASH understaffed weight 2000 TL/h (not in plan §5.5 table; CASH is "very high" importance) | normally the owner backfills cash so the term almost never fires; needs a deterrent value above the 1000 TL/h tier |
| D2 | F1 | OFFICE demand added to the table as 1/0 (all day types), weight 100 TL/h; owner covers accounting when HR is off | §4.5 table has no OFFICE row but Selin's role needs a demand entry; §4.4 says owner covers accounting in her absence |
| D3 | F1 | Fairness weights for overtime and low-floor distribution set to 200 TRY/unit (same as weekend-off fairness) | §5.5 lists only weekend-off fairness explicitly; metrics §9.3 requires the other two |
| D4 | F1 | PEAK-block "experienced person per floor" soft gap weighted 300 TRY/occurrence | listed in §5.4 soft goals but missing from the §5.5 weight table |
| D5 | F1 | Night premium stored as 1333.33 TRY (7.5 x 177.78) | plan rounds to ~1333; exact value avoids penny drift in season sums |
| D6 | F1 | Capacity verdict logic: raw demand 149 > supply 144 is reported as deficit, then structurally adjusted (owner backfills 3, 3 knowingly open) -> margin +1 "TIGHT BUT SOLVABLE" | §4.5 designs the table with known gaps (grounds/security open, owner cash >= 2); raw aggregate would misleadingly read INFEASIBLE |

## Phase log

### F0 — Preparation (2026-10-23)

Environment check (read-only):

- `python --version` → Python 3.14.5 (only 3.14 installed; code targets 3.10+)
- `git --version` → git version 2.55.0.windows.2; identity: Özcan Orhan Demirci
- `flutter --version` → Flutter 3.41.4 stable, Dart 3.11.1 (no upgrade performed)

Done:

- `git init -b main` in `C:\dev\vardiya`
- Repo skeleton per §7 (engine, service, notebooks, data, results, scripts,
  pocketbase, app placeholder, docs, .github/workflows)
- `.gitignore` (venv, .env*, pb_data, pocketbase.exe, build outputs, results/raw)
- `LICENSE` (MIT — default per §20 #4)
- `README.md` draft (English; results table is a placeholder until Phase 6)
- `docs/PROGRESS.md` (this file)
- `engine/pyproject.toml` (python >=3.10; deps: numpy; extras: ortools, service, dev)
- venv at `engine/.venv` with numpy + pytest installed
- CI skeleton `.github/workflows/ci.yml` (engine tests on 3.12, flutter analyze+test; no secrets)

Commands and results:

- `.venv/Scripts/python -m pytest` → 1 passed (smoke test) — see commit

### F1 — Scenario, calendar, problem definition (2026-10-23)

Done:

- `engine/src/shiftplanner/data/beach_club.json` — full §4 scenario: 25 named
  (fictional) employees, 12 positions, demand table (weekday/weekend/special +
  peak adds), wage/overtime costs, §5.5 weights, disruption and
  today-practice parameters, 2026 season calendar with special days.
- `scenario.py` — `Employee`/`Scenario` dataclasses, eager validation
  (unknown positions, duplicate names, missing weights, special days outside
  season, slot blocks tiling), Turkish-insensitive name lookup.
- `calendar.py` — day types, 18 season week starts (17 full + 1 partial
  Mon-Wed), peak months, Saturday event-night generation (never before a
  special day), demand matrices with AM/PEAK/PM block semantics
  (PEAK = S+A), weekly demand/supply totals.
- `docs/problem.md` — English problem definition with formulas (sets,
  variables, H1-H15, soft objectives, objective function, repair problem).
- `scripts/capacity_check.py` — per-day-type table, weekly balances for
  representative weeks, staffing-group lower bounds.

Commands and results:

- `engine/.venv/Scripts/python -m pytest` → **20 passed**
- `engine/.venv/Scripts/python scripts/capacity_check.py` → exit 0.
  Key output: CASH cashier supply 12 < demand 14 → **owner covers ≥ 2
  shifts/week**; GROUNDS ≥ 2 and SECURITY ≥ 1 unavoidably open; kitchen
  group 24 supply vs 23 load (slack 1); pool 60 vs 60 in the tightest week
  ("all 10 must work weekends"); effective margin +1 → TIGHT BUT SOLVABLE.

**KN1 report — demand table, weights, names (for Özcan's review):**

- Demand table committed as §4.5 specifies (S/A): no changes were needed;
  the capacity check confirmed solvability, so no demand values were tuned.
- Fictional names exactly the §4.4 list (Hakan…Tolga). "Kerem" unused;
  venue name absent everywhere; test asserts `employee_by_name("Kerem") is None`.
- Assumption-based weights I had to add beyond §5.5 (see decisions D1-D5):
  CASH understaffed 2000 TL/h, OFFICE 100 TL/h, overtime/low-floor fairness
  200 TL/unit, peak-inexperience gap 300 TL/occurrence.
- OR-Tools 9.15 installs cleanly on Python 3.14 → CP-SAT will run locally
  (plan §8.1 allowed skipping it; not needed).

### F3 — Simulator + today practice (2026-10-24)

Done:

- `simulator.py`: `generate_week` (calendar, event nights, approved leaves
  Poisson(0.7), previous-week tail from the baseline rotation, season-OT
  initial state proportional to season position), `generate_disruptions`
  (sickness λ=1.0, personal λ=1.5, swaps λ=3.0 within role groups, hot-day
  shocks 20% per weekend day) — every disruption carries a Turkish
  WhatsApp-style message from template pools; `baseline_excel_plan` (fixed
  S/A rotation balanced within roles, fixed weekday OFF days with
  cashier/dishwasher-bartender separation, event-night teams with forced
  next-day OFF, seasons boundary respected); `run_today_practice` (gap
  closing 45% double shift / 30% off-day call / 25% uncovered, key-person
  ×3 call weight, 85% blind swap acceptance; realized week encoded as a
  pseudo-plan whose extra hours are float overtime, scored by the same
  evaluator).

Bug found and fixed during testing: the fixed rotation originally assigned
work to out-of-season days of the partial final week → bogus H3 floods;
out-of-season days are now forced OFF.

Commands and results:

- `pytest` → **59 passed** (determinism, message generation, paper-plan
  properties, calibration gate `n_over_55 >= 5` over 50 seeded weeks)
- 50-week today-practice calibration run (`generate_week(seed=1..50)`):

| Metric | Mean per week |
|---|---|
| legal violations | 9.7 (H4 8.4, H5 ~1.0, H3 0.3) |
| overtime hours (= unrecorded) | 6.06 h ≈ 1,617 TRY |
| understaffed hours | 270.5 (of which PEAK 71.2) |
| owner cash hours | 21.5 |
| employee-weeks > 45 h | 44 of 1,200 |
| employee-weeks > 55 h | 14 (max weekly hours: mean 50.0, p90 60.0, max 65.5) |

**KN2 report — baseline numbers (for Özcan):** the §4.7 calibration target
("55-60 h weeks must appear") is met with the plan's default parameters —
no tuning was needed. H4 (lost rolling rest day) dominates the baseline's
legal violations, which matches the scenario narrative. The Excel rotation
leaves ~270 understaffed slot-hours/week because it ignores the demand mix
— that gap is the algorithmic headroom.
