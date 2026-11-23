"""Quick solver benchmark on the weekly solve (no disruptions).

Every method plans the same seeded weeks; the plan is scored by the shared
evaluator. The soft objective excludes the hard-violation penalty so that a
single violation does not hide the rest of the score; violations are
printed on their own.

    python scripts/bench_solvers.py --seeds 10000-10004 --methods ga,memetic_ga,cpsat
"""
from __future__ import annotations

import argparse
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "engine" / "src"))

import numpy as np  # noqa: E402

from shiftplanner.evaluate import evaluate  # noqa: E402
from shiftplanner.scenario import load_scenario  # noqa: E402
from shiftplanner.simulator import generate_week, run_method  # noqa: E402
from shiftplanner.solvers import get_solver  # noqa: E402


# the terms CP-SAT's own linear objective contains
COVERAGE_TERMS = ("understaffed", "overstaffed", "owner_cash", "owner_night_watch", "overtime")


def parse_seeds(text: str) -> list[int]:
    out: list[int] = []
    for part in text.split(","):
        if "-" in part:
            a, b = part.split("-")
            out.extend(range(int(a), int(b) + 1))
        else:
            out.append(int(part))
    return out


def solve_once(method: str, state, scenario, cpsat_limit: float):
    if method == "cpsat":
        from shiftplanner.solvers import cpsat
        return cpsat.solve(state.ctx, scenario, seed=state.seed, time_limit_s=cpsat_limit)
    return get_solver(method).solve(state.ctx, scenario, seed=state.seed)


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--seeds", default="10000-10004")
    ap.add_argument("--methods", default="ga,memetic_ga,cpsat")
    ap.add_argument("--cpsat-limit", type=float, default=20.0)
    ap.add_argument("--repair", default="memetic_ga", help="repair solver: ga or memetic_ga")
    ap.add_argument("--with-repairs", action="store_true",
                    help="run the full week with disruptions (run_method) instead of the weekly solve")
    args = ap.parse_args()
    scenario = load_scenario()
    seeds = parse_seeds(args.seeds)
    methods = args.methods.split(",")
    soft: dict[str, list[float]] = {m: [] for m in methods}
    viol: dict[str, list[int]] = {m: [] for m in methods}
    rt: dict[str, list[float]] = {m: [] for m in methods}
    cover: dict[str, list[float]] = {m: [] for m in methods}
    for seed in seeds:
        state = generate_week(scenario, seed=seed)
        line = [f"seed {seed}"]
        for m in methods:
            t0 = time.perf_counter()
            if args.with_repairs:
                kw = {"time_limit_s": args.cpsat_limit} if m == "cpsat" else {}
                res = run_method(state, scenario, method=m, repair_solver=args.repair, **kw)
                ev = res.evaluation
            else:
                plan, _ = solve_once(m, state, scenario, args.cpsat_limit)
                ev = evaluate(plan, state.ctx, scenario, collect_violations=False)
            dt = time.perf_counter() - t0
            s = ev.objective_try - ev.breakdown["hard_violations"]
            soft[m].append(s)
            cover[m].append(sum(ev.breakdown[k] for k in COVERAGE_TERMS))
            viol[m].append(int(ev.metrics["n_hard_violations"]))
            rt[m].append(dt)
            line.append(f"{m}={s:,.0f} (v{viol[m][-1]}, {dt:.1f}s)")
        print("  ".join(line), flush=True)
    print("mean soft objective (TRY, excl. violation penalty), violations, runtime:")
    for m in methods:
        print(f"  {m:14s} {np.mean(soft[m]):>10,.0f}  coverage-only={np.mean(cover[m]):>9,.0f}  "
              f"viol={sum(viol[m])}  "
              f"t={np.mean(rt[m]):.2f}s (max {np.max(rt[m]):.2f}s)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
