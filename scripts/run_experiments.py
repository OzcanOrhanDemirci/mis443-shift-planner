"""Full experiment run (plan §9.1): 200 simulated weeks x all methods.

Every method gets the SAME weeks and the SAME disruptions. Output:
results/experiments.csv (one row per method-week) and results/meta.json
(commit, seeds, versions, machine, duration). --fast runs 20 weeks with a
5 s CP-SAT limit (the notebook's FULL_RUN path).
"""
from __future__ import annotations

import argparse
import csv
import json
import platform
import subprocess
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "engine" / "src"))

from shiftplanner.evaluate import evaluate  # noqa: E402
from shiftplanner.llm.mock import MockLLM  # noqa: E402
from shiftplanner.scenario import load_scenario  # noqa: E402
from shiftplanner.simulator import (  # noqa: E402
    generate_week, run_llm_ga, run_method, run_today_practice,
)
from shiftplanner.solvers import llm_only  # noqa: E402

METRIC_KEYS = [
    "objective_try", "n_hard_violations", "legal_violations",
    "operational_violations", "max_weekly_hours", "n_over_45", "n_over_50",
    "n_over_55", "overtime_hours", "unrecorded_overtime_hours",
    "night_premium_try", "understaffed_hours", "understaffed_peak_hours",
    "overstaffed_hours", "owner_cash_hours", "key_person_gaps",
    "runner_streak_violations", "fairness_weekend_off_std",
    "fairness_overtime_std", "fairness_lowfloor_std", "changes_after_disruptions",
    "runtime_s", "real_cost_try", "assumed_cost_try", "understaffed_try",
]


def git_commit() -> str:
    try:
        return subprocess.check_output(
            ["git", "rev-parse", "HEAD"], cwd=ROOT, text=True).strip()
    except Exception:  # noqa: BLE001
        return "unknown"


def run(weeks: int, cpsat_limit: float, out_csv: Path, meta_path: Path) -> None:
    import numpy as np

    scenario = load_scenario()
    mock = MockLLM()
    mock.bind_scenario(scenario)
    rows: list[dict] = []
    t_start = time.time()

    try:
        from shiftplanner.solvers import cpsat as cpsat_mod
    except ImportError:
        cpsat_mod = None

    for i in range(weeks):
        seed = 10_000 + i
        state = generate_week(scenario, seed=seed)
        week_iso = state.ctx.week_start.isoformat()
        results = []

        res = run_today_practice(state, scenario)
        results.append(("today_practice", res))

        for method in ("greedy", "hill_climbing", "annealing", "ga"):
            results.append((method, run_method(state, scenario, method=method)))

        if cpsat_mod is not None:
            # same disruption flow as run_method, CP-SAT as the solver
            from shiftplanner.repair import repair_for_event, try_swap
            from shiftplanner.plan import WeekContext
            from shiftplanner.simulator import MethodResult, _accumulate
            import time as _t
            t0 = _t.perf_counter()
            plan, info = cpsat_mod.solve(state.ctx, scenario, seed=seed,
                                         time_limit_s=cpsat_limit)
            changes = 0
            cur_ctx = state.ctx
            for ev in state.disruptions:
                if ev.kind == "swap":
                    out = try_swap(plan, cur_ctx, scenario, ev)
                    if out.accepted and out.n_changed:
                        plan = out.plan
                        changes += out.n_changed
                else:
                    out = repair_for_event(plan, cur_ctx, scenario, ev,
                                           seed=seed * 31 + ev.day,
                                           hot_days=state.hot_days)
                    plan = out.plan
                    cur_ctx = _accumulate(cur_ctx, scenario, ev, state.hot_days)
                    changes += out.n_changed
            final_ctx = WeekContext(
                week_start=state.ctx.week_start, days=state.ctx.days,
                demand=cur_ctx.demand, event_nights=state.ctx.event_nights,
                approved_leaves=cur_ctx.approved_leaves,
                prev_tail=state.ctx.prev_tail,
                season_ot_so_far=state.ctx.season_ot_so_far,
                frozen=None, reference_plan=None,
                preferences=state.ctx.preferences)
            results.append(("cpsat", MethodResult(
                "cpsat", plan, evaluate(plan, final_ctx, scenario),
                cur_ctx.demand, _t.perf_counter() - t0, changes,
                {"solver_status": info.status})))

        plan, info = llm_only.solve(state.ctx, scenario, seed=seed, llm=mock)
        ev = evaluate(plan, state.ctx, scenario, collect_violations=True)
        from shiftplanner.simulator import MethodResult
        results.append(("llm_only", MethodResult(
            "llm_only", plan, ev, state.ctx.demand, info.runtime_s, 0,
            {"solver_status": info.status})))

        results.append(("llm_ga", run_llm_ga(state, scenario, llm=mock)))

        for method, res in results:
            m = res.evaluation.metrics
            row = {
                "method": method, "seed": seed, "week_start": week_iso,
                "changes": res.changes,
            }
            for k in METRIC_KEYS:
                row[k] = m.get(k, None)
            if method == "llm_only":
                row["llm_only_invalid_json"] = int(info.status == "invalid_json")
            if method == "llm_ga":
                row["parse_accuracy"] = res.extra.get("parse_accuracy")
                row["clarifications"] = res.extra.get("clarifications")
                row["explain_fallbacks"] = res.extra.get("explain_fallbacks")
            row["runtime_s"] = res.runtime_s
            rows.append(row)

        done = i + 1
        if done % 5 == 0 or done == weeks:
            elapsed = time.time() - t_start
            print(f"week {done}/{weeks} ({elapsed:.0f}s elapsed)", flush=True)

    out_csv.parent.mkdir(parents=True, exist_ok=True)
    all_keys: list[str] = []
    for r in rows:
        for k in r:
            if k not in all_keys:
                all_keys.append(k)
    with out_csv.open("w", newline="", encoding="utf-8") as f:
        writer = csv.DictWriter(f, fieldnames=all_keys, restval=None)
        writer.writeheader()
        writer.writerows(rows)

    meta = {
        "commit": git_commit(),
        "n_weeks": weeks,
        "first_seed": 10_000,
        "cpsat_time_limit_s": cpsat_limit,
        "llm": "MockLLM (regex baseline under the hood; no live key used)",
        "python": sys.version.split()[0],
        "platform": platform.platform(),
        "numpy": np.__version__,
        "duration_s": round(time.time() - t_start, 1),
        "generated_at": time.strftime("%Y-%m-%dT%H:%M:%S"),
    }
    try:
        import ortools
        meta["ortools"] = ortools.__version__
    except ImportError:
        meta["ortools"] = None
    meta_path.write_text(json.dumps(meta, indent=2), encoding="utf-8")
    print(f"wrote {len(rows)} rows -> {out_csv}")
    print(f"meta -> {meta_path}")


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--weeks", type=int, default=200)
    ap.add_argument("--fast", action="store_true", help="20 weeks, 5s CP-SAT")
    ap.add_argument("--out", default=None)
    args = ap.parse_args()
    weeks = 20 if args.fast else args.weeks
    cpsat_limit = 5.0 if args.fast else 20.0
    suffix = "_fast" if args.fast else ""
    out_csv = Path(args.out) if args.out else ROOT / "results" / f"experiments{suffix}.csv"
    meta_path = out_csv.with_name(out_csv.stem + "_meta.json")
    run(weeks, cpsat_limit, out_csv, meta_path)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
