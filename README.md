# Beach Shift Planner · MIS443 course project

> **A course assignment, not a product.** This is the term project for MIS443 Applied AI in Business at İzmir Bakırçay University (Fall 2026): a concept that applies the course's techniques to a realistic business problem. The beach club, its staff and its data are fictional, and nothing here is deployed or finished.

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

## Status

The base of the assignment is in place: the planning engine and a design concept for the interface.

- **Engine:** audited and fixed on 2026-10-27 (GA crossover, the today-practice baseline and two CP-SAT model errors). The audit and what it voided are at the top of [`docs/PROGRESS.md`](docs/PROGRESS.md).
- **Interface:** the first Flutter app and its PocketBase setup were removed; the app is rebuilt from scratch on the concept in [`design/`](design/).
- **Results:** none published yet. The earlier 200-week numbers were made before the engine fixes and were removed; they come back from a fresh run.
- **LLM:** every LLM path runs on the deterministic MockLLM or on recorded replies; no live LLM has been recorded yet (`scripts/record_llm.py`). The live model is Claude (`claude-haiku-5-5`) through the Anthropic API.

## Design concept

![Desktop weekly plan and phone "who is where" screen](design/preview/overview.jpg)

The interface concept was made for this assignment. Its beach club is fictional and no real venue is used, so instead of photos of a place it builds its own: a 3D model of a generic three-floor club with straw, thatch and plaster textures, the staff shown on their floors. In a real deployment the venue's own photos, floor plan and data would take its place. The figures on the pages are sample content. Files, rebuild steps and licenses: [`design/README.md`](design/README.md).

## Repository layout

| Path | Contents |
|---|---|
| `engine/` | Python package `shiftplanner`: scenario, calendar, plan codec, rule checker (H1-H15), evaluator, simulator, solvers (greedy, hill climbing, simulated annealing, **GA**, CP-SAT), repair, LLM layer |
| `service/` | Thin stateless FastAPI wrapper around the engine |
| `scripts/` | Experiment run, capacity check, console demo, message dataset and LLM recording |
| `data/` | Labeled Turkish WhatsApp-style message dataset, recorded LLM replies |
| `design/` | Interface concept: pages, 3D club model, previews |
| `docs/` | Problem definition, API, technical decisions, progress log and audit |

## Local setup

```bash
# Engine (Python 3.10+)
cd engine
python -m venv .venv
.venv/Scripts/pip install -e ".[dev,ortools,service]"
.venv/Scripts/python -m pytest                    # engine tests
.venv/Scripts/python -m pytest ../service/tests   # service tests (TestClient, no server)

# Experiments: 200 weeks, all methods, same disruptions (~1 h)
.venv/Scripts/python ../scripts/run_experiments.py --weeks 200
```

## Notes

- The service checks PocketBase tokens; PocketBase comes back with the new app, so today the service runs only under its tests.
- Calibration: the simulated WhatsApp week is checked to put someone over 50 hours in most weeks (32 of 50 seeded weeks). The plan's first target, 55-60 hour weeks, appears only once in 50 weeks with correct hours, so it was revised.
- The scenario uses synthetic data and assumption-based penalty weights; it is a course study, **not legal or HR advice**.

## Credits

Özcan Orhan Demirci · MIS443 Applied AI in Business · İzmir Bakırçay University (Fall 2026)

License: MIT
