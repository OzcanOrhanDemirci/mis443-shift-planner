# Results

The study behind this course project (MIS443 Applied AI in Business, İzmir
Bakırçay University, Fall 2026). Everything here is measured on **simulated**
weeks of a fictional beach club; the TRY values of an empty post or of the
owner's time are assumptions (see [`problem.md`](problem.md)). It is a course
study, not evidence about a real business.

Every 200-week figure below is printed by `scripts/summarize_results.py` from
`results/experiments.csv`; every real-LLM figure is printed by
`scripts/summarize_llm.py` from the recorded replies in `data/llm_cache/`.
Neither needs a key.

## What was run

- **200 simulated weeks**, seeds 10000-10199. Each week has its own demand,
  event nights, approved leaves and disruptions (sick calls, personal
  absences, swap requests, hot days). Every method gets the same weeks and the
  same disruptions.
- **Methods:** today's practice (a fixed Excel rotation, changes agreed over
  WhatsApp), greedy construction, hill climbing, simulated annealing, a plain
  GA, the memetic GA (GA with a coverage-aimed hill climbing step, the
  project's main solver) and CP-SAT as the exact reference.
- **Two scores per method.** The *week-start plan* is the planner's own
  quality, before anything goes wrong. The *realized week* is what the week
  looks like after the disruptions. All algorithmic methods share one repair
  for the disruptions (a minimum-change memetic GA; a swap is accepted only if
  the rule checker allows it), so the comparison isolates the planner.
- **Soft cost** is the full objective without the 1,000,000 TRY penalty per
  hard violation. Hard violations are counted on their own, because one
  penalty would drown every other number in an average.
- The run took 99 minutes on one desktop PC (engine commit `a0f4e2e`, Python
  3.14, OR-Tools 9.15). Every row repeats from its seed; four weeks were run
  again on the merged code and matched the file in every column but the
  timings.

```bash
engine/.venv/Scripts/python scripts/run_experiments.py --weeks 200   # about 100 minutes
engine/.venv/Scripts/python scripts/summarize_results.py             # the tables below
engine/.venv/Scripts/python scripts/summarize_llm.py                 # the real-LLM tables
```

## 1. Planner quality: the week-start plan

| Planner | Full evaluator, TRY/week | Gap to CP-SAT | On CP-SAT's own terms, TRY/week | Gap to CP-SAT | Solve time, s |
|---|---|---|---|---|---|
| Greedy | 172,054 ± 35,407 | +456.9% | 167,666 ± 32,835 | +607.8% | 0.00 |
| Hill climbing | 63,779 ± 18,448 | +106.4% | 59,617 ± 15,997 | +151.7% | 1.66 |
| Simulated annealing | 84,068 ± 32,301 | +172.1% | 78,307 ± 30,024 | +230.6% | 1.72 |
| GA | 56,978 ± 19,453 | +84.4% | 52,682 ± 16,721 | +122.4% | 3.65 |
| **Memetic GA** | **38,677 ± 16,293** | **+25.2%** | 34,669 ± 13,616 | +46.4% | 3.78 (max 8.1) |
| CP-SAT (reference) | 30,894 ± 13,339 | 0 | 23,688 ± 10,194 | 0 | 9.41 (max 18.1) |

Mean ± standard deviation over the 200 weeks.

- **The plain GA does not come close to the exact reference**: its plans cost
  84% more. This is what the first 15-week result already showed (about 62,000
  against 34,000 TRY).
- **The memetic GA closes most of that gap but not all of it.** Its plans cost
  25% more than CP-SAT's, in under four seconds on average. It beats the plain
  GA in 91% of the weeks. It is not on par with CP-SAT.
- CP-SAT is exact only on the terms its linear model contains (understaffing,
  overstaffing, the owner's time, overtime). It proved optimality in all 200
  weeks, and on those terms no memetic GA plan was ever cheaper. On the full
  evaluator, which also prices fairness, fatigue and key-person risk, the
  memetic GA's plan is the cheaper one in 30.5% of the weeks.
- Among the simple methods hill climbing does better than simulated annealing
  here, and annealing is the method that leans on overtime the most.

**CP-SAT had to be made repeatable.** With its default parallel search CP-SAT
returned a different, equally optimal plan on every run, and the full
evaluator scored those plans very differently (the same week once at 81,796
and once at 56,715 TRY). The run therefore uses 8 workers with interleaved
search and a 60 s limit, which repeats exactly.

## 2. The realized week

| Method | Soft cost, TRY/week | Weeks ending with a hard violation | Understaffed hours | Understaffed peak hours | Owner at the till, h | Longest week in the club, h |
|---|---|---|---|---|---|---|
| Today's practice (Excel + WhatsApp) | 306,948 ± 55,134 | 70.5% (2.96 a week) | 270.1 | 72.0 | 21.1 | 48.3 (max 58) |
| Greedy | 115,237 ± 48,218 | 2.5% | 142.8 | 42.4 | 18.9 | 47.3 (max 51) |
| Hill climbing | 70,872 ± 25,825 | 2.0% | 99.7 | 36.3 | 18.2 | 47.8 (max 51) |
| Simulated annealing | 79,167 ± 31,930 | 1.0% | 99.6 | 36.9 | 17.7 | 48.7 (max 51) |
| GA | 67,220 ± 25,440 | 2.0% | 96.5 | 35.7 | 18.1 | 47.6 (max 51) |
| **Memetic GA** | **61,101 ± 26,733** | 2.5% | 87.3 | 32.8 | 17.1 | 48.1 (max 51) |
| CP-SAT (reference) | 52,678 ± 26,732 | 1.5% | 70.3 | 26.6 | 16.3 | 48.3 (max 51) |

- Against today's practice the memetic GA's week costs **245,847 TRY less
  (80%)** in the study's own TRY terms, and it is the cheaper week in 200 of
  200 weeks. Every planner, even the greedy one, beats today's practice in
  every week: most of the difference comes from planning against the demand
  and repairing with a checked algorithm instead of a phone call, not from
  which planner is used.
- After the disruptions the planners move closer together, because they share
  the repair: the memetic GA's realized week costs 16% more than CP-SAT's
  (25% at week start), the plain GA's 27.6% more.
- Today's practice ends 70.5% of its weeks with at least one hard violation
  (2.6 legal ones a week: missed days off, 13-hour double shifts).

### Where the saving is, and where it is not

| | Today's practice | Memetic GA |
|---|---|---|
| Understaffing (assumed lost sales), TRY/week | 271,875 | 38,722 |
| Overtime hours a week | 6.8, none of them recorded | 13.8, all recorded |
| Real money: overtime + event-night premium, TRY/week | 4,272 | 6,144 |

**The planner does not save cash.** The money that actually leaves the till is
about **1,872 TRY a week higher** with the planner, because it closes gaps
with recorded overtime that is paid at the legal rate, while today's extra
hours are few and off the books (they are priced here as if they were paid).
The saving is in the **assumed** costs: posts left empty, above all at peak
hours, and the owner's hours held at the till. Whoever does not accept the
assumed 1,000 TRY for an empty hour at a main post should not accept the
245,847 TRY either; the notebook's "try it yourself" cell shows how the
comparison moves with that weight.

### Peak coverage, key people and fairness

| Method | Understaffed peak h | Key-person gaps | Runner streaks | Employees over 45 h | Weekend-off spread | Overtime spread, h | Low-floor spread |
|---|---|---|---|---|---|---|---|
| Today's practice | 72.0 | 1.96 | 3.73 | 0.97 | 0.15 | 0.66 | 1.55 |
| Memetic GA | 32.8 | 0.39 | 0.06 | 3.52 | 0.23 | 1.21 | 1.11 |
| CP-SAT (reference) | 26.6 | 0.85 | 0.26 | 3.45 | 0.29 | 1.20 | 1.14 |

Per week; spread is the standard deviation across the day staff. Peak hours
are covered better and the fatigue and key-person measures improve. Fairness
is mixed: the sun-exposed low-floor shifts are shared more evenly, but
weekend days off and overtime are **not** spread more evenly than today,
partly because the planner records overtime that today's practice hides.
More people pass 45 hours with the planner (3.5 a week against 1.0), always
inside the legal overtime limits; someone passes 50 hours in 40.5% of the
memetic GA's weeks (62% today), and nobody passes 51 (58 today).

### The hard violations that remain

The checker is strict: H3 asks for exactly one day off in a full week.

- **Week-start plans:** none of the search methods published a plan with a
  hard violation in 200 weeks.
- **Realized weeks, 2 to 5 in 200 for every planner** (memetic GA: 5). All of
  them are the same case, traced week by week: a sick call arrives the evening
  before the Saturday event night, the repair moves a colleague into the
  event-night team, and the rule that gives the team the next day off leaves
  that colleague with **two** days off in the week, the earlier one already
  taken. The checker counts it under H3. Nobody loses a day off; the stand-in
  gets an extra one. In the app such a repair is not published by itself: it
  goes to the manager with the rule and the name.
- **CP-SAT, 4 week-start plans:** all in the season's last, shortened week. An
  approved leave falls on a day after the season has closed and CP-SAT writes
  it into its plan as a leave, which the checker rejects on a closed day. The
  repair overwrites it in three of the four weeks. It is a labelling slip of
  the reference model, left as measured.

## 3. The language model

### What the 200 weeks do not measure

The 200-week file has two more rows, `llm_only` and `llm_ga`. Both ran on the
deterministic **MockLLM**, which contains no language model: its message
reader is the keyword baseline and its "plan" is a naive placeholder. They
check that the pipeline runs end to end and are **not** results about a
language model.

The `llm_ga` row also equals the memetic GA row in every week, by
construction: the simulator repairs from the true event, which models the
product's rule that the manager confirms every request before it changes the
plan. A misread message therefore costs the manager a correction, not a wrong
plan, and what the hybrid adds cannot be read from that row. It is measured
on real messages instead.

### Real model, recorded once

`claude-haiku-5-5` through the Anthropic API, recorded once and replayed from
`data/llm_cache/` (128 replies). The recording cost 0.10 USD and one tuning
round 0.09 USD, 0.19 USD in total.

**Understanding a message** (120 labelled Turkish WhatsApp-style messages,
60 for tuning the prompt, 60 held out):

| Test half, 60 messages | Keyword baseline | LLM |
|---|---|---|
| Intent | 80.0% | 98.3% |
| Employee | 84.2% | 100.0% |
| Date, after the code resolves it | 95.0% | 93.3% |
| All fields right | 46.7% | **76.7%** |
| Asks the manager when it should: recall | 33.3% | 88.9% |
| Asks the manager when it should: precision | 85.7% | 100.0% |

- The prompt was tuned on the dev half only (all fields right: 43.3% → 90.0%
  there); the test half was measured once after the prompt was final (65.0%
  with the first prompt → 76.7%). On the test half the tuned prompt lost a
  little on dates (98.3% → 93.3%) and on clarification recall (100% → 88.9%)
  while its precision rose (85.7% → 100%).
- The keyword baseline is slightly better at dates than the model. Dates are
  resolved by code in both cases.
- **Disclosure.** While looking for the labelling conventions, the tuning
  step read `scripts/make_messages_dataset.py`, which holds the gold labels of
  both halves, and the dev half has no message with a filled `shift`. The
  prompt's rule "fill the shift only for a work offer on a named day" is
  therefore not derived from the dev half alone, and the test figure is not a
  perfectly clean held-out number.
- Five labels in the dataset look doubtful (m027, m028, m037, m042, m047) and
  were left unchanged.

**LLM-only planning.** The model writes the whole week as JSON, scored as
returned, beside the memetic GA on the same three weeks:

| Week | LLM hard violations | By rule | LLM soft cost, TRY | Memetic GA hard violations | Memetic GA soft cost, TRY |
|---|---|---|---|---|---|
| 2026-07-06 | 41 | H4 ×26, H3 ×13, H10 ×2 | 77,381 | 0 | 27,499 |
| 2026-07-20 | 15 | H4 ×14, H9 ×1 | 75,389 | 0 | 51,405 |
| 2026-08-03 | 35 | H4 ×33, H3 ×2 | 91,908 | 0 | 52,182 |

Three weeks are a sample, not a study: the plans took 144,000 output tokens,
most of the recording's cost. They are enough to show the point: the model
writes a plausible-looking week that breaks the rest-day rules dozens of
times, and nothing but a checker written in code would notice.

**Explanations.** Five repairs were explained by the model; all five passed
the validator. The validator only checks that every number in the text comes
from the facts, so it does not judge wording: four of the five texts add a
sentence that the overtime cost "was not calculated", which is true but not
useful to a manager.

**The agent.** The tool-using manager assistant was tried live on ten Turkish
questions: it never changed the plan by itself and declined an off-topic
question. That is an observation on ten questions, not a measurement.

## 4. Against the proposal's expectations

| Expected in the proposal | Measured |
|---|---|
| No legal violations in published plans | Held for the week-start plans of every search method (0 in 200 weeks). After disruptions 5 of 200 memetic GA weeks end with the "two days off" case above, which goes to the manager instead of being published. |
| Lower overtime cost than today | **Not held.** Recorded overtime rises from 6.8 to 13.8 hours a week and real money by about 1,872 TRY a week. Today's practice is cheap in cash because its extra hours are few and unrecorded. |
| Better peak-hour coverage than today | Held: 72.0 → 32.8 understaffed peak hours a week. |
| A GA close to the exact optimum in seconds | **Not held for the plain GA** (+84%). The memetic GA is within 25% in about four seconds: closer, not close. |
| LLM-only plans break rules, the hybrid does not | Held on the three recorded weeks: 15 to 41 hard violations against 0. |
| Fairness | Mixed: low-floor shifts are shared more evenly, weekend days off and overtime are not. |

## 5. Limits

- **Simulated data.** Weeks, disruptions and messages come from stated rates,
  not from records. Real records would change the numbers.
- **Assumed weights.** Every TRY value other than overtime and the event
  premium is an assumption, and the headline saving is made of them.
- **The baseline is a model too.** Today's practice is simulated from
  described habits, not from records. Two choices are left as they are: its
  fixed rotation does not see special days (counted against it as business
  violations), and hours worked on a day off are not counted toward its
  overtime limit (slightly in its favour).
- **A simplified scenario.** Breaks, individual wages and many real habits
  are left out; the legal frame is the one stated in `problem.md`.
- **The reference is exact only on its own terms** (section 1).
- **The language-model figures are small samples**: 60 held-out messages,
  three planned weeks, five explanations, ten agent questions, one model.
