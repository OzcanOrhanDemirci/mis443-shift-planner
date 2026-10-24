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

200 simulated weeks of the same season, same disruptions for every method
(`results/experiments.csv`, exact commit/versions/seeds in
`results/experiments_meta.json`; full tables and charts in the notebook).
The LLM rows run on the deterministic mock layer until a live LLM cache is
recorded — labeled as such everywhere.

| Method | objective (TRY/wk) | legal viol./wk | understaffed h/wk | overtime h/wk | worst weekly h |
|---|---|---|---|---|---|
| Excel + WhatsApp (today) | 16,476,128 | 15.3 | 276.0 | 6.8 | 51.3 |
| Greedy | 282,575 | 0.1 | 195.4 | 1.3 | 44.8 |
| Hill climbing | 233,346 | 0.1 | 133.6 | 7.1 | 46.7 |
| Simulated annealing | 233,338 | 0.1 | 135.0 | 26.2 | 48.0 |
| **GA (main)** | 246,923 | 0.1 | 142.7 | 3.2 | 45.3 |
| CP-SAT (exact ref.) | 372,411 | 0.2 | **82.0** | 9.4 | 48.2 |
| LLM-only (mock) | 41,223,617 | 23.0 | 1,026.1 | 0.0 | 0.0 |
| LLM+GA (mock) | 246,923 | 0.1 | 142.7 | 3.2 | 45.3 |

Reading it honestly: every algorithmic method publishes essentially
violation-free weeks while today's practice racks up ~15 legal violations
and ~6.8 unrecorded overtime hours per week. Annealing/hill climbing edge
out the GA on repaired weeks (233k vs 247k TRY — the GA is sized for its
≤5 s weekly solve budget); CP-SAT achieves the best raw coverage but pays
on the shared evaluator because its linearised objective drops the
fairness/fatigue terms; the LLM-only floor breaks dozens of hard rules —
which is precisely what the rule checker exists to catch.

[![Open In Colab](https://colab.research.google.com/assets/colab-badge.svg)](<colab-url-after-repo-is-public>)

> The notebook (`notebooks/shift_planner_study.ipynb`) runs end-to-end
> keylessly in ~1 minute (committed outputs included); `FULL_RUN=True`
> re-runs experiments inline.

## Local setup

```bash
# Engine (Python 3.10+)
cd engine
python -m venv .venv
.venv/Scripts/pip install -e ".[dev,ortools,service]"
pytest                             # engine tests
pytest ../service/tests            # service tests (TestClient, no server)

# Experiments (200 weeks, ~1 h)
python ../scripts/run_experiments.py --weeks 200

# Flutter app
cd ../app
flutter pub get
flutter analyze && flutter test
```

## Notes

- The production deployment intentionally runs on a self-hosted local server (PocketBase + Python engine) — this is a course project, not a hosted SaaS.
- PocketBase v0.40.x is pre-1.0 software; schema migrations pin the exact version.
- This project is a simplified scenario with synthetic data and assumption-based penalty weights; it is **not legal advice**.

## Credits

Özcan Orhan Demirci · MIS443 Applied AI in Business · İzmir Bakırçay Üniversitesi (Fall 2026)

License: MIT
