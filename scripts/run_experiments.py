"""Full experiment run (plan §9.1): 200 simulated weeks x all methods.

Every method gets the SAME weeks and the SAME disruptions. The algorithmic
methods (greedy, hill climbing, annealing, GA, memetic GA, CP-SAT) plan the
week, then share one repair machinery for the disruptions (minimum-change
memetic GA repair, checker-gated swaps). Output:

* results/experiments.csv: one row per method-week. ``objective_try`` is the
  realized week's full objective including the 1,000,000 TRY penalty per hard
  violation; ``soft_objective_try`` is the same without that penalty, and
  ``n_hard_violations`` counts the violations on their own. ``plan_*``
  columns score the week-start plan before any disruption.
* results/experiments_meta.json: commit, seeds, versions, machine, duration.

LLM rows (llm_only, llm_ga) run on the deterministic MockLLM, whose parse is
the regex baseline: they test the pipeline, not a language model.

--fast runs 20 weeks with a 5 s CP-SAT limit for a quick check.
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
    MethodResult, generate_week, run_llm_ga, run_method, run_today_practice,
)
from shiftplanner.solvers import llm_only  # noqa: E402

FIRST_SEED = 10_000
SOLVER_METHODS = ("greedy", "hill_climbing", "annealing", "ga", "memetic_ga", "cpsat")
REPAIR_SOLVER = "memetic_ga"
# CP-SAT with its default parallel search returns a different one of its
# equally good plans on every run, and the full evaluator scores those
# plans differently. A fixed worker count with interleaved search makes it
# repeat exactly, as long as it proves optimality inside the time limit.
CPSAT_WORKERS = 8

METRIC_KEYS = [
    "objective_try", "n_hard_violations", "legal_violations",
    "operational_violations", "max_weekly_hours", "n_over_45", "n_over_50",
    "n_over_55", "overtime_hours", "unrecorded_overtime_hours",
    "night_premium_try", "understaffed_hours", "understaffed_peak_hours",
    "overstaffed_hours", "owner_cash_hours", "owner_night_watch_nights", "key_person_gaps",
    "peak_inexperience_gaps", "runner_streak_violations",
    "fairness_weekend_off_std", "fairness_overtime_std", "fairness_lowfloor_std",
    "real_cost_try", "assumed_cost_try", "understaffed_try",
]


def git_commit() -> str:
    try:
        return subprocess.check_output(
            ["git", "rev-parse", "HEAD"], cwd=ROOT, text=True).strip()
    except Exception:  # noqa: BLE001
        return "unknown"


def git_dirty() -> bool:
    try:
        out = subprocess.check_output(
            ["git", "status", "--porcelain", "--untracked-files=no", "--",
             "engine/src", "scripts/run_experiments.py"],
            cwd=ROOT, text=True)
        return bool(out.strip())
    except Exception:  # noqa: BLE001
        return True


def row_for(method: str, seed: int, week_iso: str, res: MethodResult) -> dict:
    ev = res.evaluation
    m = ev.metrics
    row = {"method": method, "seed": seed, "week_start": week_iso}
    for k in METRIC_KEYS:
        row[k] = m.get(k, None)
    row["soft_objective_try"] = ev.objective_try - ev.breakdown.get("hard_violations", 0.0)
    row["changes"] = res.changes
    row["runtime_s"] = round(res.runtime_s, 3)
    ex = res.extra or {}
    for k in ("plan_objective_try", "plan_violations", "plan_coverage_try"):
        row[k] = ex.get(k)
    row["solve_runtime_s"] = round(ex["solve_runtime_s"], 3) if "solve_runtime_s" in ex else None
    info = ex.get("solve_info")
    if info is not None:
        row["solver_status"] = info.status
        if method == "cpsat" and info.extra:
            row["cpsat_objective"] = info.extra.get("objective")
            row["cpsat_bound"] = info.extra.get("bound")
    return row


def run(weeks: int, cpsat_limit: float, out_csv: Path, meta_path: Path) -> None:
    import numpy as np

    scenario = load_scenario()
    penalty = float(scenario.weights["hard_violation_try"])
    mock = MockLLM()
    mock.bind_scenario(scenario)
    rows: list[dict] = []
    t_start = time.time()

    try:
        import ortools  # noqa: F401
        methods = SOLVER_METHODS
    except ImportError:
        methods = tuple(m for m in SOLVER_METHODS if m != "cpsat")
        print("ortools missing: CP-SAT skipped", flush=True)

    # Every finished week is appended to a journal next to the CSV, so a run
    # that dies (a closed terminal, a reboot) continues from its last finished
    # week instead of starting over. Weeks are independent: each one is built
    # from its own seed. The journal only continues a run of the same code.
    journal = out_csv.with_name(out_csv.stem + ".partial.jsonl")
    stamp = {"commit": git_commit(), "dirty": git_dirty(),
             "cpsat_limit": cpsat_limit, "cpsat_workers": CPSAT_WORKERS,
             "first_seed": FIRST_SEED,
             "methods": list(methods)}
    done_weeks: dict[int, dict] = {}
    if journal.exists():
        lines = journal.read_text(encoding="utf-8").splitlines()
        if lines and json.loads(lines[0]) == stamp and not stamp["dirty"]:
            for line in lines[1:]:
                try:
                    rec = json.loads(line)
                except json.JSONDecodeError:
                    break  # a line cut off mid-write: that week runs again
                done_weeks[rec["week"]] = rec
            print(f"resuming: {len(done_weeks)} finished weeks in {journal.name}",
                  flush=True)
        else:
            print(f"{journal.name} is from other code or settings: starting over",
                  flush=True)
    out_csv.parent.mkdir(parents=True, exist_ok=True)
    with journal.open("w", encoding="utf-8") as f:
        f.write(json.dumps(stamp) + "\n")
        for w in sorted(done_weeks):
            f.write(json.dumps(done_weeks[w]) + "\n")
    earlier_s = sum(rec["elapsed_s"] for rec in done_weeks.values())
    resumed = bool(done_weeks)

    for i in range(weeks):
        if i in done_weeks:
            rows.extend(done_weeks[i]["rows"])
            continue
        t_week = time.time()
        seed = FIRST_SEED + i
        state = generate_week(scenario, seed=seed)
        week_iso = state.ctx.week_start.isoformat()
        results: list[tuple[str, MethodResult]] = [
            ("today_practice", run_today_practice(state, scenario))]

        for method in methods:
            kw = ({"time_limit_s": cpsat_limit, "workers": CPSAT_WORKERS}
                  if method == "cpsat" else {})
            results.append((method, run_method(
                state, scenario, method=method, repair_solver=REPAIR_SOLVER, **kw)))

        # LLM-only (MockLLM): the plan is scored as returned, never repaired
        t0 = time.perf_counter()
        plan, info = llm_only.solve(state.ctx, scenario, seed=seed, llm=mock)
        ev = evaluate(plan, state.ctx, scenario, collect_violations=True)
        results.append(("llm_only", MethodResult(
            "llm_only", plan, ev, state.ctx.demand, time.perf_counter() - t0, 0,
            extra={"llm_status": info.status})))

        # LLM+GA (MockLLM parse = regex baseline): memetic GA plans, the
        # "LLM" reads each message, the shared repair answers it
        llm_res = run_llm_ga(state, scenario, llm=mock, method="memetic_ga",
                             repair_solver=REPAIR_SOLVER)
        results.append(("llm_ga", llm_res))

        week_rows: list[dict] = []
        for method, res in results:
            row = row_for(method, seed, week_iso, res)
            if row.get("plan_objective_try") is not None:
                row["plan_soft_objective_try"] = (
                    row["plan_objective_try"] - penalty * row["plan_violations"])
            if method == "llm_only":
                row["llm_only_invalid_json"] = int(res.extra["llm_status"] == "invalid_json")
            if method == "llm_ga":
                row["parse_accuracy"] = res.extra.get("parse_accuracy")
                row["clarifications"] = res.extra.get("clarifications")
                row["explain_fallbacks"] = res.extra.get("explain_fallbacks")
            week_rows.append(row)

        # through JSON and back, so a row reads the same in the CSV whether it
        # came from this process or from the journal of an earlier one
        rec_line = json.dumps(
            {"week": i, "elapsed_s": round(time.time() - t_week, 3), "rows": week_rows},
            default=lambda o: o.item())
        with journal.open("a", encoding="utf-8") as f:
            f.write(rec_line + "\n")
        rows.extend(json.loads(rec_line)["rows"])

        done = i + 1
        if done % 5 == 0 or done == weeks:
            elapsed = time.time() - t_start
            print(f"week {done}/{weeks} ({elapsed:.0f}s elapsed)", flush=True)

    all_keys: list[str] = []
    for r in rows:
        for k in r:
            if k not in all_keys:
                all_keys.append(k)
    with out_csv.open("w", newline="", encoding="utf-8") as f:
        writer = csv.DictWriter(f, fieldnames=all_keys, restval="")
        writer.writeheader()
        writer.writerows(rows)

    meta = {
        "commit": stamp["commit"],
        "uncommitted_engine_changes": stamp["dirty"],
        "command": " ".join(["python"] + [Path(sys.argv[0]).as_posix().split("/")[-1]] + sys.argv[1:]),
        "n_weeks": weeks,
        "seeds": [FIRST_SEED, FIRST_SEED + weeks - 1],
        "methods": ["today_practice", *methods, "llm_only", "llm_ga"],
        "repair_solver": REPAIR_SOLVER,
        "cpsat_time_limit_s": cpsat_limit,
        "cpsat_workers": CPSAT_WORKERS,
        "cpsat_search": "interleaved (repeatable when optimal within the limit)",
        "hard_violation_penalty_try": penalty,
        "llm": "MockLLM (deterministic; parse = regex baseline, no language model, no key)",
        "python": sys.version.split()[0],
        "platform": platform.platform(),
        "processor": platform.processor(),
        "numpy": np.__version__,
        "duration_s": round(earlier_s + time.time() - t_start, 1),
        "resumed_from_journal": resumed,
        "generated_at": time.strftime("%Y-%m-%dT%H:%M:%S"),
    }
    try:
        import ortools
        meta["ortools"] = ortools.__version__
    except ImportError:
        meta["ortools"] = None
    meta_path.write_text(json.dumps(meta, indent=2), encoding="utf-8")
    journal.unlink()
    print(f"wrote {len(rows)} rows -> {out_csv}")
    print(f"meta -> {meta_path}")


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--weeks", type=int, default=200)
    ap.add_argument("--fast", action="store_true", help="20 weeks, 5s CP-SAT")
    ap.add_argument("--out", default=None)
    args = ap.parse_args()
    weeks = 20 if args.fast else args.weeks
    cpsat_limit = 5.0 if args.fast else 60.0
    suffix = "_fast" if args.fast else ""
    out_csv = Path(args.out) if args.out else ROOT / "results" / f"experiments{suffix}.csv"
    meta_path = out_csv.with_name(out_csv.stem + "_meta.json")
    run(weeks, cpsat_limit, out_csv, meta_path)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
