# Progress Log

This file is the audit trail of the build. One entry per phase: what was done,
which commands were run and what they printed, deviations from the plan and why.

## Audit (2026-10-27)

Claude Code audited this build on 2026-10-27: the code was read
against the plan and the numbers were measured again. The engine was
kept and fixed; the Flutter app, the PocketBase migration and the
results made before the fixes were removed. The entries below stay as
written; those the audit found wrong carry an **[invalid]** note that
points here.

Engine fixes (each commit body has its measurement):

- `2e96004` GA row crossover: `~planned_rows` on an int index array
  blanked 24 of the 25 rows, so children came back as empty weeks.
- `b67abfc` the Excel paper plan was checked against the random
  synthetic previous week and scored 13.3 violations a week; against
  its own previous week it scores 0.13 (all H11).
- `5beb3a8` today-practice gap fills: a double came from the gap's own
  shift and covered nothing, and an off-day call made a 15 h day.
- `727482a` CP-SAT put people whose next day is a leave on the night
  team (H9).
- `b95a77e` the CP-SAT owner variable was always zero, so an empty
  register was priced at 2,000 TRY an hour instead of the owner's 500.

Readings that no longer hold:

- **D13:** the notebook and the 200-week CSV were removed: they came
  from the engine before the fixes.
- **D14:** the mean objective was dominated by the penalty of
  1,000,000 TRY per hard violation. Without it, CP-SAT beat annealing
  in 195 of the 200 weeks, and the GA rows came from the broken
  crossover.
- **D15:** still true by construction (MockLLM's parse is the regex
  baseline), so `llm_ga = ga` says nothing about an LLM; no live LLM
  has run.
- **F6 table and the KN5 "~99%":** the 99% drop came from the penalty
  weight; without it the drop was about 66%, measured before the
  fixes. Today practice has changed since (16.16 to 3.33 violations a
  week), so the table holds no valid number until a fresh run.
- **D16-D21, F9, F10, the test package and UI v2** describe the
  removed app.

Calibration, revised with Özcan on 2026-10-27: the plan's target
(§4.7, 55-60 h weeks must show) is not met with correct hours. On
seeds 1-50, one employee-week goes over 55 h (at most 56); 49 go over
50 h, in 32 of the 50 weeks. The gate now checks that someone works
over 50 h in most weeks. The KN2 report's 14 weeks over 55 h came from
the 15 h day fixed in `5beb3a8`.

The memetic GA and a fresh 200-week run come later.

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
| D7 | F3 | Approved leaves generated at Poisson(0.7)/week as week-state input (not in plan's disruption table) | §5.1 lists approved leaves as a planning input; needed for H10 to be exercised |
| D8 | F3 | Previous-week tail synthesized from a plausible worked week (random OFF over 7 days); on event-Saturday weeks the previous planner rested 7 people (6 pool + 1 cashier) on Sunday | night-team members need prev-Sunday rest for H4 (their only OFF is the post-night Sunday); a naive tail makes event weeks structurally infeasible |
| D9 | F4 | GA defaults tuned to population 40 / 120 generations / patience 25 (plan suggested 80/400/60) | measured 3.8 s mean (3.9 s max) per weekly solve vs the <= 5 s target; quality within ~5% of the larger config |
| D10 | F4 | Repair may end with 1 violation in rare late-Saturday-night-team cases (seed 16: 1 in 20 weeks) | structurally unavoidable: H4 pressure pushes all OFFs into frozen early days, leaving no checker-clean night-team substitute; the checker reports it and the product escalates to the manager (§4.6 known pain) |
| D11 | F5 | MockLLM's parse route answers via the deterministic regex baseline; llm-only mock produces a deliberately naive plan | gives the whole LLM+GA pipeline a keyless, deterministic path for tests/notebook (plan §17 KN4 fallback); real LLM numbers arrive when Özcan runs record_llm.py |
| D12 | F5 | Simulated disruption messages are generated from template pools separate from the labeled dataset (§8.4) | avoids evaluating the LLM on messages it could have memorized from the dataset |
| D13 | F6 | **[invalid, see Audit]** Notebook committed with execution outputs from the local fast run (FULL_RUN=False reads the committed 200-week CSV) | proves "Run all" works end-to-end while showing the full-run numbers; ~51 s local runtime, no API key |
| D14 | F6 | **[invalid, see Audit]** SA/HC edge out GA on the repaired-week objective (233k vs 247k TRY); CP-SAT has the best coverage but a worse full-evaluator score (372k) | measured honestly, not tuned away: GA params were sized for the ≤5 s weekly-solve target; CP-SAT's internal objective linearizes away fairness/fatigue terms that the shared evaluator then charges it — the GA optimizes the full evaluator |
| D15 | F6 | **[see Audit]** With MockLLM, llm_ga rows equal ga rows by construction | the mock parse layer extracts ground truth from the same templates, so the pipeline converges to identical repairs; parse accuracy/clarifications are reported as separate metrics; divergence appears with a live LLM cache |
| D16 | F9 | Manual Riverpod 3 Notifier providers instead of riverpod_generator; Turkish strings inline with gen-l10n (TR+EN arb) deferred to polish | same riverpod package without a build_runner step; see docs/decisions.md |
| D17 | F9 | Android share-intent wiring deferred (platform channel / receive_sharing_intent) | needs a live build/device; the request screen's text box already receives shared text |
| D18 | test pkg | Login screen gained a "demo modunda gez" button (manager session over built-in sample data) | Özcan explicitly asked for testable artifacts (APK/exe) before the server exists; demo mode makes the UI walkable serverless and is clearly labeled |
| D19 | test pkg | A local folder held the test package **outside the repo** (exe copy, APK, demo bat, notebook HTML export, shortcuts, TEST_REHBERI.md) | An explicit user request on 2026-10-24 made this a §0.6 exception. The repository stayed in its original checkout. |
| D20 | UI v2 | Full UI/UX redesign requested by Özcan (2026-10-25, "modern, kurumsal, estetik, sınırları zorla"). Direction: dark-first "operations console" — deep navy surfaces, sea-teal→sky brand gradient, sunset-amber secondary; GlassCard surfaces, Okabe-Ito shift colors, hand-painted charts (zero new dependencies), adaptive shell (NavigationRail desktop / bottom bar + "Diğer" sheet on narrow), animated sea hero on login, live-clock header. Mock layer expanded to the full 25-person roster with a realistic deterministic week (core/mock_data.dart) so demo mode looks production-like | explicit user brief; engine/service architecture untouched; same rules (no push/server/system changes) |
| D21 | UI v2 | Ambient animations (hero waves, header clock) are disabled under the FLUTTER_TEST define; tests use bounded pumping instead of pumpAndSettle | infinite animations make pumpAndSettle non-deterministic; FLUTTER_TEST is the documented test-time define |
| D22 | Engine 2026-11-23 | Night watchman Bekir (e26, NIGHT_WATCH) holds a nightly demand of 1 on 21:30-05:00; an uncovered night costs **1,500 TRY** (owner sleeps on site) | assumption: 200 TRY/h over the 7.5 h night, a time cost, not a wage (the owner takes no salary); below the till's 500 TRY/h because he can sleep and is not held from running the business by day. Requested by Özcan via the leader |
| D23 | Engine 2026-11-23 | H9 now covers the event-night team only; H6 allows night after night (16.5 h rest) and forbids a day shift after a night; H15 (role rules) keeps the watchman on nights at the watch. No rule renumbered | the watchman works consecutive nights as a regular night worker; the event rules (next-day OFF, a cashier in the team) are for the event team |
| D24 | Engine 2026-11-23 | The event-night premium (1,333.33 TRY) is paid to event-team members only, not for the watchman's nights | his nights are his regular job, paid in his wage; counting them would add a constant to every method |
| D25 | Engine 2026-11-23 | All algorithmic methods share one repair after disruptions: the minimum-change **memetic** GA (was the plain GA) | it cut the realized soft cost by about 25-35k TRY a week for every planner on 10 weeks (commit e0ec5ef); shared, so the comparison still isolates the planners; the week-start plan is also scored on its own (plan_* columns) |
| D26 | Engine 2026-11-23 | An absence on a day the employee does not work is a no-op (kept as a day-off preference) | absences are drawn independently of the plan; turning an OFF into a LEAVE cost the weekly OFF (H3) and, after an event night, broke H9 |
| D27 | Engine 2026-11-23 | The 500 TRY/h owner weight is named "owner tied to the till": the time cost of his being held at the register, not a wage | the owner takes no salary (Özcan, via the leader) |
| D28 | Study 2026-11-23 | The CP-SAT reference runs with 8 workers and interleaved search (60 s limit) | with its default parallel search CP-SAT returned a different, equally optimal plan on every run, and the full evaluator scored them very differently (the same week 81,796 and 56,715 TRY); the fixed setting repeats exactly as long as optimality is proven inside the limit, which it was in 200 of 200 weeks |
| D29 | Study 2026-11-23 | The experiment run journals every finished week and resumes from it | the first 200-week run died at week 85 when the session that started it closed, with nothing written; weeks are independent, each built from its own seed |
| D30 | LLM 2026-11-23 | Every LLM call goes to Claude (`claude-haiku-5-5`) through the Anthropic SDK; replies for the study are recorded once and replayed | decided by Özcan; the notebook and the tests stay keyless and deterministic. Recording 0.10 USD, one prompt-tuning round 0.09 USD, the notebook's walkthrough 0.0005 USD |
| D31 | Study 2026-11-23 | The two MockLLM rows of the 200-week file are reported apart from the methods, and the real-model figures come from the recording | the mock holds no language model, and the LLM+GA row equals the memetic GA row by construction: the simulator repairs from the true event, which models the manager confirming every request |
| D32 | Engine 2026-11-23 | The explanation check also accepts numbers quoted from inside a fact; CP-SAT writes OFF for a leave on a day after the season closed | the check rejected correct texts that quoted the "+3h" of an overtime change; CP-SAT's LEAVE on a closed day broke H3 in 4 of its 200 week-start plans. Both found while the results were written up; the 200 weeks were run again after the fixes |

## Phase log

### F0 — Preparation (2026-10-23)

Environment check (read-only):

- `python --version` → Python 3.14.5 (only 3.14 installed; code targets 3.10+)
- `git --version` → git version 2.55.0.windows.2 (Git identity set to Özcan Orhan Demirci)
- `flutter --version` → Flutter 3.41.4 stable, Dart 3.11.1 (no upgrade performed)

Done:

- `git init -b main` in the project root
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
- The roster uses the fictional names in §4.4 (Hakan…Tolga).
  No venue name is used. The tests cover lookup for known and unknown names.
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

**[invalid, see Audit]** **KN2 report — baseline numbers (for Özcan):** the §4.7 calibration target
("55-60 h weeks must appear") is met with the plan's default parameters —
no tuning was needed. H4 (lost rolling rest day) dominates the baseline's
legal violations, which matches the scenario narrative. The Excel rotation
leaves ~270 understaffed slot-hours/week because it ignores the demand mix
— that gap is the algorithmic headroom.

### F4 — Solvers + repair (2026-10-24)

Done:

- `solvers/common.py` — structural repair operator (owner/out-of-season/
  leaves/HR, event-night teams with cashier + protected post-night OFF,
  exactly-one-OFF with special-day/H12/H13 resolution, OT caps, rolling-rest
  fixing) and the shared neighborhood moves; greedy
  (`solvers/greedy.py`, importance-order filling), hill climbing,
  simulated annealing (T0 calibrated to accept ~80% of early worsening
  moves), **GA** (`solvers/ga.py`: memoized fitness, greedy+variants+random
  init, tournament k=3, 2 elites, row-uniform/day-column crossover 0.8,
  mutation 0.3 + repair, generation-count stopping, convergence history,
  seedable for repair mode with hard-frozen days), CP-SAT
  (`solvers/cpsat.py`, x[e,d,k,p] model with all hard rules, linear
  objective incl. OT-extension coverage and owner backfill).
- `repair.py` — `repair_for_event` (freeze past days, absence→leave,
  hot-day demand, minimum-change GA seeded from the current plan),
  `try_swap` (checker-gated swap acceptance).
- `simulator.run_method` — solve at week start, then repair per disruption.

Bugs found while validating (all fixed): tail-index off-by-one in CP-SAT's
H4 windows; `OnlyEnforceIf` list semantics (night-next-day constraint never
fired); night-team selection vs frozen OFFs; leave-day collisions in OFF
re-selection; H10 on out-of-season days.

Commands and results:

- `pytest` → **75 passed, 1 skipped** (2 slow: GA ≤ 5 s and GA 0 violations
  over 20 weekly solves — both pass)
- 20-week quick benchmark (objective TRY incl. repairs, same weeks for all):

| Method | mean objective | total violations | changes/week | runtime |
|---|---|---|---|---|
| greedy | 203,304 ± 243,870 | 1 | 18.1 | 1.1 s |
| hill climbing | 191,114 ± 306,294 | 2 | 6.4 | 1.8 s |
| annealing | 149,760 ± 239,085 | 1 | 6.2 | 1.9 s |
| **GA** | **145,710 ± 234,710** | 1 | 6.4 | 4.7 s (solve ≤ 3.9 s) |

- CP-SAT on 5 sample weeks: **OPTIMAL in 1.3-1.8 s**, 0 violations,
  evaluator objective 28.6k-64.3k vs GA 59.9k-97.7k (GA optimality gap
  ~50-110% on weekly solves — the exact reference is markedly better on
  understaffing-heavy weeks).

**KN3 report — first comparison (for Özcan):** ordering is
greedy < HC < SA < GA < CP-SAT as expected. One structural repair
infeasibility remains (seed 16, decision D10): a Friday-night sickness
hitting the Saturday event team cannot be repaired to zero violations
because all substitutes' OFF days are frozen in the past; the checker
reports the single H3 and the product flow escalates to the manager.

### F5 — LLM layer (2026-10-24)

Done:

- `llm/client.py` — LLM client, modes live/record/replay (default
  replay), sha256 cache key including the prompt version, no key in
  code/logs/cache. (Since 2026-11-23 it calls Claude through the Anthropic
  SDK, with JSON schemas as structured outputs; the first version spoke a
  generic chat-completions protocol over urllib.)
- `llm/mock.py` — network-free MockLLM: parse answered by the regex
  baseline, explain by template, plan by a deliberately naive heuristic
  (that is the LLM-only floor).
- `llm/dates.py` — pure-code Turkish date resolver (bugün/yarın/öbür gün,
  weekday names with chat typos, haftaya X, ayın N'i, evening qualifiers).
- `llm/parse.py` — Understand: LLM extracts intent/employee/expressions;
  code resolves dates, nulls unknown names, forces clarification questions
  below the 0.7-confidence / no-date threshold. `llm/parse_baseline.py` —
  the keyword/regex comparison floor.
- `llm/explain.py` — Explain with number/name validation and template
  fallback (counted as `explain_fallbacks`).
- `llm/tools.py` + `llm/agent.py` — 7 read-only/checker-gated tools, agent
  loop max 6 steps, only `proposed_action` (never mutates the plan).
- `solvers/llm_only.py` — LLM-only planner (JSON in, scored as-is, one
  retry, then "no plan produced").
- `data/messages_labeled.jsonl` — **120 messages** (80 natural + 40 hard,
  60/60 dev/test) with exact gold labels, generated deterministically by
  `scripts/make_messages_dataset.py`.
- `llm/metrics.py` — field accuracies, date accuracy after code resolution,
  exact match, clarification precision/recall.
- `scripts/record_llm.py` — one-shot live recording (128 calls,
  ~333k tokens estimated), refuses without `--yes`. **Not run** (no key,
  §0.7a-adjacent: Özcan runs it — see KN4 below).
- `simulator.run_llm_ga` — full hybrid pipeline wired end-to-end.

Commands and results:

- `pytest` → **106 passed, 1 skipped** (all LLM tests networkless)
- Regex baseline floor on the dataset: dev intent 71.7% / exact 21.7% /
  clarification recall 52.9%; test intent 80.0% / exact 46.7% /
  clarification recall 33.3%
- LLM+GA with MockLLM (3 sample weeks): 0 violations except the known
  seed-16 repair case; mock parse accuracy 60-75%; ~5 s/week.

**KN4 report — for Özcan:** the dataset
(`data/messages_labeled.jsonl`) is ready for your realism review
(fictional names only). The recording run is **not done** (I have no key): run
`engine/.venv/Scripts/python scripts/record_llm.py --yes` with
`ANTHROPIC_API_KEY` set (`docs/deploy.md`) to fill `data/llm_cache/`; until
then all LLM paths run on MockLLM/replay and are labeled as such in
results.

### F6 — Experiments + notebook (2026-10-24)

Done:

- `scripts/run_experiments.py`: 200 weeks × 8 methods, same weeks and
  disruptions; writes `results/experiments.csv` (1,600 rows) +
  `results/experiments_meta.json` (commit, seeds, versions, machine,
  duration 3,538 s).
- `simulator.run_season`: 18-week season runs carrying the tail and
  cumulative overtime.
- `notebooks/shift_planner_study.ipynb` (29 cells, English, Okabe-Ito
  palette): story → scenario → problem → today's practice measurement →
  methods (GA source + convergence) → CP-SAT gap → LLM layer (regex vs
  mock-LLM parse, LLM-only violations, hybrid walkthrough) → 200-week
  table + charts → business reading → season run → try-it-yourself
  sensitivity (sickness λ, lost-sales weight) → when AI is the wrong tool
  → conclusion. Generated by `scripts/make_notebook.py`, committed with
  execution outputs.

Commands and results:

- Full run: `engine/.venv/Scripts/python scripts/run_experiments.py
  --weeks 200` → exit 0, 1,600 rows, 59 min.
- Notebook executed locally (nbclient) end-to-end: **51 s**, 5 figures,
  no API key.

**[invalid, see Audit]** Key 200-week means (details in the notebook table):

| method | objective TRY | legal viol. | understaffed h | unrecorded OT h | max weekly h |
|---|---|---|---|---|---|
| today_practice | 16.5 M | 15.3 | 276.0 | 6.8 | 51.3 |
| greedy | 282,575 | 0.1 | 195.4 | – | 44.8 |
| hill_climbing | 233,346 | 0.1 | 133.6 | – | 46.7 |
| annealing | 233,338 | 0.1 | 135.0 | – | 48.0 |
| ga | 246,923 | 0.1 | 142.7 | – | 45.3 |
| cpsat | 372,411 | 0.2 | **82.0** | – | 48.2 |
| llm_only (mock) | 41.2 M | 23.0 | 1,026.1 | – | 0.0* |
| llm_ga (mock) | = ga | 0.1 | = ga | – | 45.3 |

*llm_only's naive mock plan puts everyone on mornings/OFF — the score is
the point (40 hard violations), not a working plan.

**[invalid, see Audit]** **KN5 report — notebook ready for review (for Özcan):** the honest
headlines (decisions D14/D15): every algorithmic method publishes
essentially violation-free weeks; versus today's practice the TRY
objective drops ~99% (understaffing-dominated); SA/HC slightly edge the
GA on repaired weeks; CP-SAT wins pure coverage but pays for its
linearised objective on the shared evaluator; the LLM-only floor breaks
dozens of rules that the checker catches. With a live LLM cache the
llm_* rows and the parse table get real numbers.

### F9 — Flutter application (2026-10-24)

Done (`app/`, Android + Windows platforms, no web):

- Feature-based structure (`lib/features/*`), Riverpod 3 manual
  Notifier providers (D16), go_router-less shell with
  NavigationDrawer (manager/employee destination sets).
- Screens: login/register (PocketBase email auth, no OAuth2), weekly
  plan grid (S/A/G/İzin/Rapor + position, GA-generate button for
  managers), 3-floor "kim nerede" with an hour slider, 45 h + 270 h
  hours counters, requests (free text → `/parse-request`), manager
  assistant chat (proposed-action approval button), reports (§9.3
  subset), settings, employee home.
- Core: Material 3 light/dark themes, Okabe-Ito shift/floor colors,
  engine client + repository abstraction with `FakePlanRepository`,
  offline hint path, endpoints via `--dart-define` (no secrets in APK).

Commands and results:

- `flutter pub get` → ok (flutter_riverpod, go_router, pocketbase, intl, http)
- `flutter analyze` → **No issues found**
- `flutter test` → **All 7 tests passed** (login form, plan grid,
  hours counters, offline hint, manager shell destinations, model
  parsing)

Deferred (D16/D17): gen-l10n TR+EN arb files, Android share-intent
wiring, end-to-end run against a live server (installation with Özcan,
plan §17 F9).

### F10 — Deployment preparation (2026-10-24)

Done (documents and scripts only — **nothing executed**, plan §0.7a):

- `scripts/windows/install-services.ps1` — Task Scheduler autostart for
  PocketBase + engine under distinct `vardiya-*` task names (netstat port
  check, -WhatIf supported, every step annotated).
- `scripts/windows/uninstall-services.ps1`, `install-tunnel.ps1`
  (separate `~/.cloudflared-vardiya` config + `vardiya-tunnel` task;
  never touches existing cloudflared services), `backup-pocketbase.ps1`
  (zip snapshot, 7-copy retention, restore recipe).
- `docs/deploy.md` — step-by-step install/update/restore/uninstall incl.
  smoke tests, app build commands with `--dart-define`, LAN/emulator
  addressing, LLM key handling.
- `.env.example` — PB_URL/engine port/LLM env template (real .env
  gitignored).

### F12 (partial, README) — 2026-10-24

README results table filled from the committed 200-week CSV with the
honest reading (D14); Colab badge placeholder pending the public repo
(§20 #10).

### Final validation (2026-10-24)

- engine: `pytest` → **106 passed, 1 skipped** (incl. 2 slow)
- service: `pytest ../service/tests` → **13 passed**
- app: `flutter analyze` → no issues; `flutter test` → **all 7 passed**

**KN6/KN7 — for Özcan:** code review checkpoint (this repo +
PROGRESS.md) and the installation session (docs/deploy.md steps 1-7,
access-rule tests, backup restore drill, `record_llm.py --yes` with your
key) remain as planned — both are outside the agent's boundary.

### Manual test package (2026-10-24, explicit user request)

Built and placed in a local folder outside the repository (D18/D19):

- `app-windows/vardiya.exe` — `flutter build windows --release`
  (smoke-launched once and killed: process starts, no missing DLLs)
- `vardiya.apk` — `flutter build apk --release` (47.6 MB; Android SDK
  36 already on the machine, nothing new installed)
- `demo_engine.bat` → `scripts/demo_engine.py` — keyless console demo:
  week + Turkish disruption messages → today's practice vs greedy vs GA
  → LLM(mock) parse → minimum-change repair → checker verdict → Turkish
  explanation. Verified by running it (parse regex and explain-prompt
  fixes came out of this: "geleemicem"-type typos now parse as absence;
  the explain prompt now sends proper JSON)
- `vardiya-notebook.html` — nbconvert export of the executed notebook
  (viewable without any tooling; nbconvert installed into the project
  venv only)
- Shortcuts to the repo and PROGRESS.md; `TEST_REHBERI.md` documents
  what works, what deliberately doesn't (server-dependent paths), and
  step-by-step test walkthroughs.

Login screen gained a labeled "Demo modunda gez" button (manager session
on built-in sample data) so the UI is walkable without PocketBase.

Commands and results:

- `flutter analyze` → no issues; `flutter test` → all 7 passed
- `pytest` → 106 passed, 1 skipped (after the parse/explain fixes)

### UI/UX redesign v2 (2026-10-25, explicit user brief)

First-pass UI was judged too plain by Özcan; the whole presentation layer
was redesigned while keeping the provider/repository architecture, the
engine and all product rules untouched.

Done:

- `core/design.dart` — design system: token palette (deep navy, brand
  teal→sky gradient, sunset amber/rose, Okabe-Ito shift colors), light and
  dark Material 3 themes with custom card/input/button/rail/navbar themes,
  `GlassCard` (gradient glass surfaces with glow), `InitialAvatar`
  (deterministic tint), `StatusPill`, `SectionLabel`, `VardiyaMark`
  (custom wave logotype), `Sparkline` + `AnimatedNumber` (custom painters,
  zero chart dependencies).
- `core/mock_data.dart` — full 25-person roster with a realistic
  deterministic weekly plan (role patterns, Saturday night team with
  post-night OFF, overtime badges), KPI histories mirroring the measured
  engine run, alert feed, request inbox, season-overtime map.
- Adaptive shell: NavigationRail + live status header (0 İHLAL /
  YAYIMLANDI / ticking clock) on desktop; bottom NavigationBar on phones
  with a "Diğer" bottom sheet beyond five destinations; animated screen
  transitions.
- New **Genel Bakış** dashboard: four KPI hero cards with sparklines and
  delta chips, week strip with day-type highlights, live alerts, quick
  actions.
- Redesigned Plan grid (avatar rows, gradient shift cells with OT badges,
  per-person hour totals and micro bars, weekend/event highlighting,
  legend), Floor view (three glass floor cards with position chips,
  missing-position alerts, PEAK highlight, morning-register nuance,
  hour slider), Hours (summary stats, 45 h bars, 270 h season rings),
  Requests (sample chips, parsed-fields grid, 5-step pipeline visual,
  inbox with status pills), Assistant (chat bubbles, typing indicator,
  tool cards, gradient proposal bar), Reports (hand-painted log-scale
  method bars, season OT line, real-vs-assumed money), Settings (grouped
  cards), Employee home (my-week strip, stat tiles), and a split-screen
  login with an animated sea/sunset hero (CustomPainter waves + stars).
- Demo-mode session enters the full manager console.

Commands and results:

- `flutter analyze` → **No issues found**
- `flutter test` → **all 8 passed** (login/demo tour, wide rail shell +
  dashboard KPIs, plan grid roster, hours screen, offline hint, narrow
  "Diğer" folding, model parsing ×2)
- `flutter build windows --release` + `flutter build apk --release` → OK
  (exe smoke-launched). The local test folder and TEST_REHBERI were updated
  for the new walkthrough.

Notes: ambient animations are disabled under FLUTTER_TEST (D21); tests
pump bounded frames instead of pumpAndSettle. No new package
dependencies (all charts/logos hand-painted with CustomPainter).

### Study and results (2026-11-23)

Done:

- 200 simulated weeks, seeds 10000-10199, nine rows a week (today's
  practice, greedy, hill climbing, annealing, GA, memetic GA, CP-SAT and
  the two MockLLM pipeline rows): `results/experiments.csv` and its run
  record. `scripts/summarize_results.py` prints every table of
  `docs/results.md`.
- The committed file is the second full run, on engine commit `90ec159`
  (100 minutes), made after the two fixes of D32. Against the first run
  (commit `a0f4e2e`) it differs, timings aside, only where the fixes
  reach: CP-SAT's week-start plans have 0 hard violations (4 before),
  its realized weeks 2 (3 before, 1.0% of weeks instead of 1.5%), and
  the MockLLM pipeline row falls back to the explanation template 7
  times (106 before). Every other cell is identical.
- Real model: 130 recorded replies in `data/llm_cache/` (120 message
  parses with the tuned prompt, 5 explanations, 3 LLM-only weeks, 2 for
  the notebook's walkthrough). `scripts/summarize_llm.py` prints the
  real-LLM tables without a key.
- `notebooks/shift_planner_study.ipynb`, built and executed by
  `scripts/make_notebook.py --execute` in about one minute, no key: its
  language-model section replays the recording.
- `docs/results.md`: the results, what holds and what does not hold of
  the proposal's expectations, and the limits.

Findings written up there, in short: the plain GA stays 84% above the
exact reference and the memetic GA 25%; every planner beats the simulated
practice of today in every week; the saving is in assumed costs, and real
money is about 1,900 TRY a week higher with the planner; the remaining
hard violations after disruptions are one case (a stand-in on the event
night ends the week with two days off).

### App finish and portfolio release (2026-11-26 to 2026-11-29)

Done:

- Known small faults fixed: request rows show the affected dates,
  approved requests read as a record, rule ids off the screen, a
  deactivate confirmation, each position's floor shown once, equal My
  Week cards, Paste and Send kept together.
- Fuzzy fatigue score (`engine/src/shiftplanner/fatigue.py`,
  `POST /fatigue`): a badge per person on the Team screen and one
  notebook section. It is a reading aid; the GA and the result tables
  do not use it.
- Walked on the Android emulator and in the real Windows window, and
  fixed what the walks found: first-team guidance for a new manager,
  Android shares landing in the request composer, a clarification
  question answered before the check runs, engine failures said in
  plain words in the interface language, staff added after a week was
  published, the desktop week summary in narrower windows.
- The offline sample mode (no server) reads in English as well as
  Turkish and opens on the published sample week; the release builds
  use it. A fresh install follows the device language.
- Screenshots of the app itself in `app/screenshots/phone/` and
  `app/screenshots/desktop/`, shown in the README.
