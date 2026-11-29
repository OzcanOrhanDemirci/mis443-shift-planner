# Beach Shift Planner · MIS443 course project

> **A course assignment, not a product.** This is the term project for MIS443 Applied AI in Business at İzmir Bakırçay University (Fall 2026): a concept that applies the course's techniques to a realistic business problem. The beach club, its staff and its data are fictional, and nothing here is offered as a finished or deployed product.

A hybrid **LLM + Genetic Algorithm** shift planner for a three-floor beach club on the Aegean coast (a scenario based on real operational experience, simplified for the course). The weekly roster is legally sound on paper, but day-to-day changes happen over WhatsApp: hidden shift swaps, 55-60 hour weeks, missed days off and 13-hour double shifts. The project studies a pipeline that an LLM cannot break:

**Understand (LLM) → Solve (GA) → Validate (rule checker, code) → Explain (LLM) → Manager approves.**

> The LLM understands language but cannot guarantee rules; the algorithm guarantees rules but does not understand language. The LLM's mistakes never reach the published plan, because every plan passes a hard-rule validator written in code.

## Course topics it applies

| Course topic | Where in the project |
|---|---|
| Search and optimization | greedy construction, hill climbing, simulated annealing, CP-SAT as the exact reference |
| Genetic algorithms | the main weekly solver and the repair after disruptions |
| Large language models | reading WhatsApp-style requests and explaining the plan, always checked by code |
| Simulation as a data source | a seeded season of weeks and disruptions in place of real records |
| Fuzzy logic | a small fatigue score on the Team screen and in the notebook, a reading aid alongside the plan |

## Status

- **Engine:** the planning engine is complete and tested: scenario, rule checker (H1-H15), evaluator, simulator, six solvers and the repair after disruptions. The main solver is a memetic GA (a GA with a coverage-aimed local search). The engine was audited and fixed on 2026-10-27; the audit is at the top of [`docs/PROGRESS.md`](docs/PROGRESS.md).
- **Study:** 200 simulated weeks, every method on the same weeks and disruptions. The results and their limits are in [`docs/results.md`](docs/results.md); the notebook [`notebooks/shift_planner_study.ipynb`](notebooks/shift_planner_study.ipynb) walks through them and runs without a key in about a minute.
- **LLM:** Claude (`claude-haiku-5-5`) through the Anthropic API. Its replies for the study were recorded once into `data/llm_cache/` and are replayed, so the notebook and the tests need no key. The service calls the live model when it is given a key and runs on a keyword baseline without one.
- **App and server:** a Flutter app for Windows and Android on the design in [`design/`](design/), a PocketBase server (schema and access rules as migrations, tested against a real PocketBase) and the stateless engine service. They run together on a local development server ([`docs/deploy.md`](docs/deploy.md)); there is no public deployment.
- **Try it:** the [Releases](../../releases) page has an Android APK and a Windows zip. They run offline on the built-in sample club, with no server and no key: pick "Try as manager" or "Try as employee" on the sign-in screen. The planning engine and the language model are not in these builds, so plans and request readings come from a small built-in sample; the full system is set up as [`docs/deploy.md`](docs/deploy.md) describes.

## The app

| | | |
|---|---|---|
| <img src="app/screenshots/phone/03-weekly-plan.png" width="250" alt="Weekly plan on a phone"> | <img src="app/screenshots/phone/17-request-explanation-and-decision.png" width="250" alt="A WhatsApp request read, checked and explained"> | <img src="app/screenshots/phone/19-team-weekly-hours.png" width="250" alt="Weekly hours with fuzzy fatigue badges"> |
| The week: the GA's plan, checked against all 15 rules | A WhatsApp message read by the LLM, repaired by the GA, explained | Weekly hours with the fuzzy fatigue score |

![The weekly plan in the Windows app](app/screenshots/desktop/01-week-overview.png)

Every screen at phone size is in [`app/screenshots/phone/`](app/screenshots/phone/), the Windows manager screens in [`app/screenshots/desktop/`](app/screenshots/desktop/). The interface is English or Turkish; the staff's own WhatsApp messages stay in casual Turkish, as they would in a Turkish business.

## Results in short

Measured on simulated weeks with assumption-based TRY weights; the full tables, the method and the limits are in [`docs/results.md`](docs/results.md).

| Week-start plan, 200 weeks | Cost on the full evaluator, TRY/week | Gap to CP-SAT |
|---|---|---|
| Plain GA | 56,978 | +84% |
| **Memetic GA** | **38,677** | **+25%** |
| CP-SAT (exact reference) | 30,894 | 0 |

- The plain GA does not come close to the exact reference. The memetic GA closes most of that gap in under four seconds, but it is not on par with CP-SAT.
- Against the simulated practice of today (a fixed Excel rotation, changes over WhatsApp) the memetic GA's realized week costs about 80% less in the study's TRY terms and is the cheaper week in 200 of 200 weeks. Today's practice ends 70.5% of its weeks with a hard violation.
- **The saving is not cash.** The money that actually leaves the till is about 1,900 TRY a week *higher* with the planner, because its overtime is recorded and paid. The saving is in assumed costs: posts left empty and the owner's time at the till.
- With the real model, all fields of a WhatsApp-style message are read correctly in 76.7% of 60 held-out messages (keyword baseline 46.7%). A week written by the model alone breaks 15 to 41 hard rules; the memetic GA's breaks none.

## Design concept

![Desktop weekly plan and phone "who is where" screen](design/preview/overview.jpg)

The interface concept was made for this assignment. Its beach club is fictional and no real venue is used, so instead of photos of a place it builds its own: a 3D model of a generic three-floor club with straw, thatch and plaster textures, the staff shown on their floors. In a real deployment the venue's own photos, floor plan and data would take its place. The figures on the pages are sample content. Files, rebuild steps and licenses: [`design/README.md`](design/README.md).

## Repository layout

| Path | Contents |
|---|---|
| `engine/` | Python package `shiftplanner`: scenario, calendar, plan codec, rule checker (H1-H15), evaluator, simulator, solvers (greedy, hill climbing, simulated annealing, **GA and memetic GA**, CP-SAT), repair, LLM layer |
| `service/` | Thin stateless FastAPI wrapper around the engine |
| `server/` | PocketBase: schema and access rules as migrations, their tests, development seed |
| `app/` | Flutter app for Windows and Android |
| `scripts/` | Experiment run and its summary, notebook builder, LLM recording and its summary, message dataset, Windows start and stop scripts |
| `results/` | The 200-week result file and its run record |
| `notebooks/` | The study notebook, committed with its outputs |
| `data/` | Labeled Turkish WhatsApp-style message dataset, recorded LLM replies |
| `design/` | Interface concept: pages, 3D club model, previews |
| `docs/` | Problem definition, results, API, schema, deployment, technical decisions, progress log and audit |

## Local setup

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

The app, the PocketBase server and the Windows scripts that start them are described in [`docs/deploy.md`](docs/deploy.md).

## Notes

- The engine service is stateless and never touches the database: the app sends it the business's own staff and settings, and it checks the caller's PocketBase token.
- Calibration: the simulated WhatsApp week is checked to put someone over 50 hours in most weeks (32 of 50 seeded weeks). The plan's first target, 55-60 hour weeks, appears only once in 50 weeks with correct hours, so it was revised.
- The scenario uses synthetic data and assumption-based penalty weights; it is a course study, **not legal or HR advice**.

## Credits

Özcan Orhan Demirci · MIS443 Applied AI in Business · İzmir Bakırçay University (Fall 2026)

License: MIT
