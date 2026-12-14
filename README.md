<div align="center">

<img src="design/icon/app-icon-256.png" alt="Beach Shift Planner app icon: a straw parasol on navy" width="112" height="112">

# Beach Shift Planner

**A hybrid LLM + genetic algorithm shift planner for a three-floor beach club: the language model reads the staff's WhatsApp messages, a genetic algorithm builds and repairs the week, code checks every rule, and the manager decides.**

The term project of Özcan Orhan Demirci for MIS443 Applied AI in Business, İzmir Bakırçay University, Fall 2026.

[![CI](https://github.com/OzcanOrhanDemirci/mis443-shift-planner/actions/workflows/ci.yml/badge.svg)](https://github.com/OzcanOrhanDemirci/mis443-shift-planner/actions/workflows/ci.yml)
[![Latest release](https://img.shields.io/github/v/release/OzcanOrhanDemirci/mis443-shift-planner?label=release&color=success)](https://github.com/OzcanOrhanDemirci/mis443-shift-planner/releases/latest)
[![Open the study in Colab](https://colab.research.google.com/assets/colab-badge.svg)](https://colab.research.google.com/github/OzcanOrhanDemirci/mis443-shift-planner/blob/main/notebooks/shift_planner_study.ipynb)
[![Licence: MIT](https://img.shields.io/badge/licence-MIT-blue)](LICENSE)

[![Python](https://img.shields.io/badge/Python-engine-3776AB?logo=python&logoColor=white)](engine/)
[![Flutter](https://img.shields.io/badge/Flutter-Android%20%C2%B7%20Windows%20%C2%B7%20macOS-02569B?logo=flutter&logoColor=white)](app/)
[![Claude Haiku](https://img.shields.io/badge/LLM-Claude%20Haiku%205.5-D97757)](#the-language-model)
[![PocketBase](https://img.shields.io/badge/server-PocketBase-B8DBE4)](server/)
[![Course project](https://img.shields.io/badge/MIS443-course%20project-8F8578)](#a-course-project)

**[Try it on Android or Windows](#try-it)** · offline sample club, no account, no key · **[Run the study in Colab](https://colab.research.google.com/github/OzcanOrhanDemirci/mis443-shift-planner/blob/main/notebooks/shift_planner_study.ipynb)** · about two minutes, free CPU, no key

[The problem](#the-problem) · [The idea](#the-idea) · [One message, start to finish](#one-message-start-to-finish) · [The AI choices](#which-ai-for-which-part-and-why) · [Results](#results) · [The app](#the-app) · [Try it](#try-it) · [Under the hood](#under-the-hood)

</div>

<p align="center">
  <img src="app/screenshots/phone/03-weekly-plan.png" width="160" alt="The weekly plan on a phone, checked against all 15 rules">
  <img src="app/screenshots/phone/14-request-pending-absence.png" width="160" alt="Oğuz's WhatsApp message read by the language model: absence, Saturday 25 July, illness; four cells change and all 15 rules hold">
  <img src="app/screenshots/phone/08-floors.png" width="160" alt="Who is where: the three floors of the club at 14:00, with the open posts">
  <img src="app/screenshots/phone/19-team-weekly-hours.png" width="160" alt="Weekly hours per person with the fuzzy fatigue badges">
</p>

## A course project

> **A course assignment, not a product.** This is the individual term project for MIS443 Applied AI in Business at İzmir Bakırçay University (Fall 2026): a concept that applies the course's techniques to a realistic business problem. The beach club, its staff and its data are fictional, and nothing here is offered as a finished or deployed product.

The scenario is based on real operational experience: a season at a beach club like this one, simplified for the course and placed inside the legal frame (the real season's 12-hour days became two legal shifts). The names in it (Oğuz, Zeynep, Merve, Hakan and the others) are invented. Every number below comes from simulation, with assumption-based Turkish lira weights, and is told with its limits. It is a course study, **not legal or HR advice**.

The course topics it applies:

| Course topic | Where in the project |
|---|---|
| Search and optimization | greedy construction, hill climbing, simulated annealing, CP-SAT as the exact reference |
| Genetic algorithms | the main weekly solver and the repair after disruptions |
| Large language models | reading WhatsApp-style requests and explaining the plan, always checked by code and approved by the manager |
| Simulation as a data source | a seeded season of weeks and disruptions in place of real records |
| Fuzzy logic | a small fatigue score on the Team screen and in the notebook, a reading aid alongside the plan |

## The problem

A three-floor, open-air beach club on the Aegean coast, open 09:00 to 21:00 from June to September, with 26 people: the owner and manager Hakan (never on the roster; he stands at the till when the register is empty and sleeps on site when nobody holds the night watch), 24 day staff in the kitchen, bar, restaurant, reception, security and on the floors, and Bekir, the night watchman. There are two day shifts, morning 08:30-16:30 and evening 13:30-21:30, which overlap in the afternoon rush, and a night shift held by the watchman and, on Saturday event nights, by a five-person event team.

Today the weekly roster is a fixed rotation in Excel. On paper it is legal. Then the week happens on WhatsApp: someone writes "abi yarın gelemiyorum" the evening before, two people swap a shift without anyone checking, a hot Saturday fills the beach floor. The gaps are closed by phone, "who is free?", with 13-hour double shifts and calls on people's days off. **The paper plan is legal; the week that was actually worked often is not.**

In a simulation of that way of working (200 seeded weeks), today's practice ends **70.5% of its weeks with at least one hard violation** (missed days off, 13-hour doubles), someone passes 50 hours in 62% of weeks, the extra hours are recorded nowhere, and the owner spends about **21 hours a week at the till**, where he cannot run the business.

Why it is hard:

1. **A huge combinatorial puzzle.** For 25 people and 7 days, each cell is a shift, a position (13 of them, limited by what each person may do) and 0 to 3 hours of overtime.
2. **Hard rules and soft goals pull against each other.** A weekly day off, at most 11 hours a day and 11 hours of rest between shifts must never break; covering the rush, keeping overtime low, keeping the owner off the till and sharing the sunny beach shifts fairly are traded off.
3. **The week changes in the middle,** about one sick call, one and a half personal absences and three swap requests in a typical simulated week, and each change must be answered fast without rewriting everyone's week.
4. **The input is human language:** casual Turkish with typos, no Turkish letters, nicknames and relative dates ("yarın", "cumartesi").
5. **Trust.** A manager will not hand the week to a black box.

No single technique handles all five.

## The idea

> The language model understands language but cannot guarantee rules; the algorithm guarantees rules but does not understand language.

So each does the part it is good at, code checks, and a person decides:

**Understand (LLM) → Solve (GA) → Validate (rule checker, code) → Explain (LLM) → Manager approves.**

Every AI output is a proposal. The model's reading of a message is shown to the manager field by field and can be corrected; the algorithm's repair is shown cell by cell; the rule checker's verdict is shown in plain words; the explanation is a help, not the decision. Nothing changes the plan until the manager approves.

What the check covers, precisely: every plan the system proposes is checked against the 15 hard rules in code, so a proposal that breaks a rule is shown with the rule, the person and the day. What code cannot catch is a reading that is wrong but still legal, such as the wrong person or the wrong day; that is why the manager confirms the reading. A manual edit in the shift editor is checked too, but without the previous week, approved leaves and season overtime as context.

## One message, start to finish

The week of 20-26 July 2026, peak season; the plan is published. On Friday at 14:00 Oğuz, a floor staff member, writes on WhatsApp, without Turkish letters: **"Oguz: yarin gelemiyorum hastayim"** ("I can't come tomorrow, I'm sick"). The manager pastes it into the app (on Android it can be shared straight from WhatsApp).

<p align="center">
  <img src="app/screenshots/phone/14-request-pending-absence.png" width="260" alt="Read, Solve, Check, Explain: what the model understood, each field with a pencil to correct it, and the rule check">
  <img src="app/screenshots/phone/15-request-proposed-change-and-approval.png" width="260" alt="The changed cells for Ramazan, Ece and Oğuz, the model's explanation, and the Reject and Approve buttons">
</p>

1. **Read.** Claude reads an absence, Oğuz, "tomorrow", illness, with 95% confidence and no need to ask. Code, not the model, turns "yarın" into Saturday 25 July and matches "Oguz" to the staff list. Every field has a pencil for the manager.
2. **Solve.** Oğuz's Saturday evening post as lower-floor waiter is empty, and a July evening on the beach floor is not a post to leave empty. The genetic algorithm repairs the week from the current plan, with days already past frozen (and the current day too when the message comes after noon) and a penalty for every changed cell, and proposes a chain: **Ramazan** moves from the morning runner post to Oğuz's evening post, **Ece** from evening reception to Ramazan's morning post, **Merve** extends her morning reception shift by 3 hours to cover most of the evening reception, and Oğuz goes on sick leave. It is the kind of chain a good manager finds after twenty minutes and three phone calls.
3. **Check.** "4 cells change and all 15 rules hold": Merve's 3 hours stay within the daily and weekly overtime limits, nobody loses a day off, nobody works a double.
4. **Explain.** Claude writes two plain sentences for the manager. Code checks that every number in them comes from the facts, otherwise a plain template is used. It checks numbers only, so the change table above it is the real proposal.
5. **Decide.** *Reject* or *Approve and update plan*. Approving publishes a new version of the week.

A swap request (Tolga and Ece trade their Saturday shifts) is already a complete proposal: the app checks the two changed cells against the rules directly, without running the algorithm.

## Which AI for which part, and why

- **Understanding casual Turkish WhatsApp messages: a large language model** (Claude Haiku 5.5). Language is messy; the model reads it far better than keyword rules (all fields right in 76.7% of messages against 46.7%, below).
- **Turning "yarın" into a date and checking names: ordinary code.** Calendar arithmetic and list lookups are exact tasks.
- **Building the week and repairing it: a genetic algorithm with local search** (memetic GA). A huge space with an irregular cost (fairness, fatigue, key people, preferences) and a need for fast, minimum-change repairs; a new rule is one more term in the cost.
- **Guaranteeing the legal and business rules: a rule checker in code, not AI.** A rule must be guaranteed by something that cannot hallucinate.
- **Explaining a change: the language model, checked by code.** Turning a list of cell changes into two readable sentences is a language task.
- **Spotting heavy weeks: a small fuzzy-logic score.** Fatigue has no sharp border, and similar weeks should get similar scores.
- **Comparing methods without real records: simulation,** 200 seeded weeks in which every method faces exactly the same weeks and disruptions.
- **The final decision: the manager.** Responsibility, trust, and knowledge the system does not have.

**The genetic algorithm.** A week is a 25 × 7 table whose cells hold a shift, a position and overtime hours. A population of 40 candidate weeks is scored by the evaluator; parents are picked by tournament, children take whole people's weeks or whole days from each parent (so a person's week and a day's team stay coherent), mutation moves a day off or changes a position, and the two best candidates pass on unchanged. The **memetic GA**, the main solver, adds a local search aimed at the coverage gaps: every five generations the best plan is improved with targeted moves and goes back into the population. The GA explores widely, the local search fixes the details. A plan takes about 4 seconds.

**Why the GA, when CP-SAT is better on cost.** Google's exact solver CP-SAT is the project's reference, and it makes cheaper plans: the memetic GA's week-start plans are **about 25% more expensive** on average, and on CP-SAT's own linear terms never cheaper. The GA was chosen on purpose: it optimises the whole, irregular cost directly, where CP-SAT is exact only for the parts it can model (on that full cost the GA's plan was the cheaper one in 30.5% of weeks); a new rule or wish of the owner becomes one more term instead of a rebuilt model; and it repairs a week in seconds with the fewest changes. It is also the course's topic and the proposal's promise, and CP-SAT is kept beside it as the honest benchmark. Because every plan goes through the same rule checker and evaluator, the solver is replaceable.

**Why not the language model alone.** Asked to write whole weeks, the model returned plausible-looking rosters that broke **15 to 41 hard rules** each, mostly the rest-day rules; the memetic GA's plans for the same weeks broke none. Only the checker in code noticed. So the language model never writes the plan.

<a name="the-language-model"></a>**The language model.** Claude Haiku 5.5 (`claude-haiku-5-5`) through Anthropic's official Python SDK; the key lives only on the server, never in the app. It decides only the reading of a message: the request type, the person, the date as written, the reason, and whether to ask the manager. Code rate-limits it and falls back to a keyword reader or a template when it is unavailable. Recording every model reply used in the study cost 0.19 US dollars.

**The fuzzy fatigue score.** A 0-100 score per person and week, shown as a badge on the Team screen. Zeynep, a cashier, works 51 hours, 5 days in a row, with 4 late shifts in the repaired week of 20 July: her hours are fully "high", her five-day run is half "short" and half "long" at the same time, and her late shifts are 0.75 "many". Mamdani inference with readable if-then rules gives **73.5, rounded to 74: high**. Her week is legal, but heavy; the badge tells the manager whose week to look at. It does not change the plan, and its rules were set by hand, not from medical data.

**What was deliberately not used.** No neural network or deep learning: there is no historical data to learn from, and a black box cannot guarantee a rest day or explain itself. No RPA: the problem is a decision, not repetitive clicking. No large AI framework: the language-model layer is the official SDK, a prompt, a schema and a check. And the study notebook says when the product is not needed: a small fixed team or stable demand is served well by a spreadsheet.

## Results

Measured on 200 simulated weeks (seeds 10000-10199); every method got the same weeks and the same disruptions, one evaluator and one rule checker. Hard violations are counted on their own, apart from the soft cost. The full tables, the method and the limits are in [`docs/results.md`](docs/results.md), and every figure is printed by a script from the committed results without a key.

**The planner's own quality, the week-start plan:**

| Planner | TRY/week | vs CP-SAT | Time |
|---|---|---|---|
| Greedy | 172,054 | +457% | instant |
| Hill climbing | 63,779 | +106% | 1.7 s |
| Simulated annealing | 84,068 | +172% | 1.7 s |
| Plain GA | 56,978 | +84% | 3.6 s |
| **Memetic GA** | **38,677** | **+25%** | 3.8 s |
| CP-SAT | 30,894 | 0 | 9.6 s |

Costs are on the full evaluator, and CP-SAT is the exact reference. The plain GA does not come close to it; the memetic GA closes most of that gap, but it is not on par with CP-SAT. No planner published a week-start plan with a hard violation.

**The week as it was worked, after its disruptions, against today's practice** (the simulated Excel rotation with fixes over WhatsApp; the soft cost leaves out the penalty for hard violations, which are counted on their own):

| | Today | Memetic GA | CP-SAT |
|---|---|---|---|
| Soft cost, TRY/week | 306,948 | **61,101** | 52,678 |
| Weeks with a hard violation | 70.5% | 2.5% | 1.0% |
| Empty peak hours a week | 72.0 | **32.8** | 26.6 |
| Owner at the till, h/week | 21.1 | 17.1 | 16.3 |

- The memetic GA's week is the cheaper one in **200 of 200 weeks**, about 80% less in the study's TRY terms. Every planner, even greedy, beats today's practice: most of the gain comes from moving from "who is free?" to a checked process.
- **The saving is not cash.** The money that actually leaves the till is about 1,900 TRY a week *higher* (6,144 against 4,272), because the planner's overtime is recorded and paid: 13.8 hours a week, all recorded, against today's 6.8 hours, none recorded. The saving is in assumed costs, posts left empty and the owner's time, and whoever does not accept those assumptions should not accept the 80% either.
- The few violations that remain (5 weeks in 200) are one case: a sick call the evening before a Saturday event night moves a colleague into the event team, whose next day is off, and the strict "exactly one day off" rule counts the stand-in's extra day off. Nobody loses a day off.
- Fairness is mixed: the sunny lower-floor shifts are shared more evenly; weekend days off and overtime are not.

**The language model, on real replies.** On 60 held-out Turkish messages, Claude got every field right in **76.7%** of them against the keyword baseline's 46.7% (intent 98.3% against 80.0%, person 100% against 84.2%), and asked the manager when it should in 88.9% against 33.3%; keywords were slightly better on dates. About one message in four still has a wrong field, which is why the manager sees every field. The prompt was tuned only on the other 60 messages, but the tuning step once read the script that holds both halves' labels, so the 76.7% is not a perfectly clean test figure; [`docs/results.md`](docs/results.md) discloses it.

**Against the proposal's own expectations:** better peak coverage than today held; LLM-only plans breaking rules while the hybrid does not held; no violations in published plans held for every week-start plan; lower overtime cost than today did **not** hold; a GA close to the optimum did not hold for the plain GA and holds only partly for the memetic one (closer, not close); fairness came out mixed.

## The app

<p align="center">
  <img src="app/screenshots/desktop/01-week-overview.png" width="860" alt="The weekly plan in the desktop app">
</p>

Two roles, fully in English and Turkish (a new install follows the device language; the account menu switches it). The staff's own WhatsApp messages stay in casual Turkish, as they would in a Turkish business.

- **For the manager:** the week as a grid or a day list with coverage per position and hour, plan versions and a shift editor; **Floors**, who is where on a 3D model of the three floors and the night watch; **Requests**, Read → Solve → Check → Explain and the decision; **Team**, weekly hours with the fatigue badge and why it is what it is; **Reports** for the week and the season; **Settings** for the team and the business.
- **For the employee:** my week, the plan, the floors, my hours and requests, and the swaps offered to me.

**Platforms.** Android, because staff and managers live on their phones and a WhatsApp message can be shared into the app; Windows, the office desk; and macOS, so that the whole system (server, engine and app) runs on one MacBook for the class presentation, with nothing depending on another computer or a tunnel. One Flutter codebase serves all three; a native app was chosen over a web page on purpose.

Every screen at phone size is in [`app/screenshots/phone/`](app/screenshots/phone/), the desktop manager screens in [`app/screenshots/desktop/`](app/screenshots/desktop/).

## Try it

The [v1.0.0 release](https://github.com/OzcanOrhanDemirci/mis443-shift-planner/releases/latest) has two builds that run **offline on a built-in sample club**, with no server, no account and no key:

- **Android:** download `beach-shift-planner-android.apk` and allow installing from this source when Android asks (it is not from a store and is signed with a development key).
- **Windows:** download `beach-shift-planner-windows.zip`, extract it and run `shiftplanner.exe`. It is not code-signed, so SmartScreen may ask once ("More info", "Run anyway").

On the sign-in screen choose **Try as manager** or **Try as employee**. The app opens on the sample's published week, 20-26 July 2026. The planning engine and the live model are not inside these builds: plans and request readings come from a small built-in sample that the engine solved beforehand.

There is no iPhone or iPad build, and no macOS download: the macOS app is built from source on an Apple-silicon Mac ([`docs/deploy.md`](docs/deploy.md), "Presentation on a Mac"). On an iPhone, the screenshots and the notebook show the product.

**The study notebook** [`notebooks/shift_planner_study.ipynb`](notebooks/shift_planner_study.ipynb) is committed with its outputs, so it can be read here as it is, or [run in Colab](https://colab.research.google.com/github/OzcanOrhanDemirci/mis443-shift-planner/blob/main/notebooks/shift_planner_study.ipynb) with *Run all*: it clones this repository, needs no key (the model's replies are replayed from `data/llm_cache/`) and takes about two minutes on a free CPU. It walks through the problem, every method from greedy to CP-SAT, the GA's ingredients one at a time, a recorded message read end to end, Zeynep's fuzzy score, and "try it yourself" cells.

**The full system,** with the live engine, the live model and accounts in PocketBase, is set up as [`docs/deploy.md`](docs/deploy.md) describes. It runs on a local server on purpose; there is no public deployment.

## Under the hood

```
Flutter app (Android, Windows, macOS)        all product logic and the interface
   ├── PocketBase                            sign-in, data, access rules, realtime, backups
   └── engine service (Python, FastAPI)      GA, rule checker, evaluator, LLM layer, fuzzy score
          └── Claude Haiku 5.5 (Anthropic)   reading and explaining, key on the server only
```

- **PocketBase** is one open-source program with no custom server code: the schema and access rules are migrations, tested against a real PocketBase; its version is pinned, and a restore from backup was tried.
- **The engine service is stateless** and never touches the database: the app sends it the business's own staff and settings, it checks the caller's PocketBase token, answers, and stores nothing. It rate-limits planning and model calls.
- **The rule checker** covers 15 hard rules (H1-H15), legal and business: one shift a day and no 13-hour doubles, exactly one day off in a full week, a rest day in every rolling 7 days including the previous week's tail, at most 11 hours a day, 11 hours of rest, season and weekly overtime limits, allowed positions, the event-night team, leave, public holidays, cashiers and the dishwasher and bartender never off together, and role rules. They are defined in [`docs/problem.md`](docs/problem.md).
- **Tests and CI:** unit tests for the engine, tests for the service, access-rule tests against a real PocketBase; GitHub Actions runs them on every push to `main` and on pull requests.
- **Known gaps:** event nights exist in the engine, the study and the API, but the app does not send any yet; the engine also has a small tool-using assistant for the manager's questions that has no screen in the app.

| Path | Contents |
|---|---|
| `engine/` | Python package `shiftplanner`: scenario, calendar, plan codec, rule checker (H1-H15), evaluator, simulator, solvers (greedy, hill climbing, simulated annealing, **GA and memetic GA**, CP-SAT), repair, LLM layer, fuzzy score |
| `service/` | Thin stateless FastAPI wrapper around the engine |
| `server/` | PocketBase: schema and access rules as migrations, their tests, development seed |
| `app/` | Flutter app for Android, Windows and macOS |
| `scripts/` | Experiment run and its summary, notebook builder, LLM recording and its summary, message dataset, Windows and macOS start and stop scripts |
| `results/` | The 200-week result file and its run record |
| `notebooks/` | The study notebook, committed with its outputs |
| `data/` | Labeled Turkish WhatsApp-style message dataset, recorded LLM replies |
| `design/` | Interface concept: pages, 3D club model, previews |
| `docs/` | [Problem definition](docs/problem.md), [results](docs/results.md), [API](docs/api.md), [schema](docs/schema.md), [deployment](docs/deploy.md), [technical decisions](docs/decisions.md), [progress log and audit](docs/PROGRESS.md) |

### Local setup

```bash
# Engine and service (Python 3.10+)
cd engine
python -m venv .venv
.venv/Scripts/pip install -e ".[dev,ortools,service]"
.venv/Scripts/python -m pytest                    # engine tests
.venv/Scripts/python -m pytest ../service/tests   # service tests (TestClient, no server)

# The study's tables, from the committed results and recorded replies (no key)
.venv/Scripts/python ../scripts/summarize_results.py
.venv/Scripts/python ../scripts/summarize_llm.py

# Experiments again: 200 weeks, all methods, same disruptions (about 100 minutes)
.venv/Scripts/python ../scripts/run_experiments.py --weeks 200
```

The app, the PocketBase server and the scripts that start them are described in [`docs/deploy.md`](docs/deploy.md).

### Design concept

![Desktop weekly plan and phone "who is where" screen](design/preview/overview.jpg)

The interface concept was made for this assignment. Its beach club is fictional and no real venue is used, so instead of photos of a place it builds its own: a 3D model of a generic three-floor club with straw, thatch and plaster textures, the staff shown on their floors. In a real deployment the venue's own photos, floor plan and data would take its place. Files, rebuild steps and licences: [`design/README.md`](design/README.md).

### Limits of the study

- Weeks, disruptions and messages are simulated from stated rates, and today's practice is a simulation of described habits, not records.
- Every TRY value apart from overtime and the event-night premium is an assumption, and the headline saving is made of them.
- The scenario is simplified: breaks, individual wages and many real habits are left out. The simulated WhatsApp week puts someone over 50 hours in most weeks (32 of 50 seeded weeks); the real season's 55-60 hour weeks appear only once in 50 with correct hour counting.
- The language-model figures are small samples: 60 held-out messages, three model-written weeks, five explanations, one model.

## Credits

Özcan Orhan Demirci · MIS443 Applied AI in Business · İzmir Bakırçay University (Fall 2026).

Built the way he works, as his principle says: **"I decide, AI builds, I verify."** He chose the problem from his own season at a beach club, defined the business and the limits of the scenario, decided which decisions stay with the manager, chose the techniques and what not to use, and checked the results; the code was written with AI coding assistants, as the commit history shows.

Licence: [MIT](LICENSE).
