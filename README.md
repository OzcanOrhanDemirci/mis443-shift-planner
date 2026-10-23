# Beach Shift Planner

A hybrid **LLM + Genetic Algorithm** shift planner for a three-floor beach club on the Aegean coast (a scenario based on real operational experience, simplified for a course project). The weekly roster is legally sound on paper, but day-to-day changes happen over WhatsApp: hidden shift swaps, 55-60 hour weeks, missed days off and 13-hour double shifts. This project replaces that with a pipeline that an LLM cannot break:

**Understand (LLM) → Solve (GA) → Validate (rule checker, code) → Explain (LLM) → Manager approves.**

> The LLM understands language but cannot guarantee rules; the algorithm guarantees rules but does not understand language. The LLM's mistakes never reach the published plan, because every plan passes a hard-rule validator written in code.

## Repository layout

| Path | Contents |
|---|---|
| `engine/` | Python package `shiftplanner`: scenario, calendar, plan codec, rule checker (H1-H15), evaluator, simulator, solvers (greedy, hill climbing, simulated annealing, **GA**, CP-SAT), repair, LLM layer |
| `service/` | Thin stateless FastAPI wrapper around the engine |
| `pocketbase/` | PocketBase schema migrations (JS), seed data, download script |
| `app/` | Flutter application (Android + Windows) |
| `notebooks/` | Colab-ready study notebook (Run all, no API key, deterministic) |
| `data/` | Labeled Turkish WhatsApp-style message dataset, recorded LLM responses |
| `results/` | Experiment outputs (CSV + metadata) |
| `docs/` | Problem definition, architecture, API, deployment, progress log |

## Results

Numbers below come from the committed experiment run (see `results/meta.json` for the exact commit, seeds and versions). *(Placeholder — filled in Phase 6.)*

## Local setup

```bash
# Engine (Python 3.10+)
cd engine
python -m venv .venv
.venv/Scripts/pip install -e ".[dev]"
pytest

# Flutter app
cd app
flutter pub get
flutter analyze
```

## Notes

- The production deployment intentionally runs on a self-hosted local server (PocketBase + Python engine) — this is a course project, not a hosted SaaS.
- PocketBase v0.40.x is pre-1.0 software; schema migrations pin the exact version.
- This project is a simplified scenario with synthetic data and assumption-based penalty weights; it is **not legal advice**.

## Credits

Özcan Orhan Demirci · MIS443 Applied AI in Business · İzmir Bakırçay Üniversitesi (Fall 2026)

License: MIT
