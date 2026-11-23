"""Summarise results/experiments.csv into Markdown tables (stdout).

    python scripts/summarize_results.py [--csv results/experiments.csv]

Soft cost excludes the 1,000,000 TRY penalty per hard violation; hard
violations are reported on their own. Every figure in docs/results.md comes
from this script's output.
"""
from __future__ import annotations

import argparse
import csv
import json
from collections import Counter
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parents[1]
LABEL = {
    "today_practice": "Today's practice (Excel + WhatsApp)", "greedy": "Greedy",
    "hill_climbing": "Hill climbing", "annealing": "Simulated annealing", "ga": "GA",
    "memetic_ga": "Memetic GA", "cpsat": "CP-SAT (reference)",
    "llm_only": "LLM-only (MockLLM)", "llm_ga": "LLM+GA (MockLLM)",
}


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--csv", default=str(ROOT / "results" / "experiments.csv"))
    args = ap.parse_args()
    path = Path(args.csv)
    meta = json.loads(path.with_name(path.stem + "_meta.json").read_text(encoding="utf-8"))
    rows = list(csv.DictReader(path.open(encoding="utf-8")))
    by: dict[str, list[dict]] = {}
    for r in rows:
        by.setdefault(r["method"], []).append(r)

    def col(m: str, k: str) -> np.ndarray:
        return np.array([float(r[k]) for r in by[m] if r.get(k) not in ("", None)], dtype=float)

    def ms(a: np.ndarray, f: str = "{:,.0f}") -> str:
        return (f + " ± " + f).format(a.mean(), a.std())

    order = [m for m in LABEL if m in by]
    print(f"Run: {meta['n_weeks']} weeks, seeds {meta['seeds'][0]}-{meta['seeds'][1]}, "
          f"commit {meta['commit'][:10]} (uncommitted engine changes: {meta['uncommitted_engine_changes']}), "
          f"{meta['duration_s'] / 60:.0f} min, Python {meta['python']}, numpy {meta['numpy']}, "
          f"OR-Tools {meta['ortools']}, CP-SAT limit {meta['cpsat_time_limit_s']} s with "
          f"{meta.get('cpsat_workers', 'default')} workers, repair {meta['repair_solver']}.\n")

    print("| Method | Soft cost TRY/week | Weeks with a hard violation | Hard viol./week | Legal viol./week "
          "| Understaffed h | Longest week h | Employee-weeks > 50 h | Unrecorded extra h | Owner at till h "
          "| Owner nights on site | Real money TRY | Runtime s |")
    print("|---|---|---|---|---|---|---|---|---|---|---|---|---|")
    for m in order:
        print(f"| {LABEL[m]} | {ms(col(m, 'soft_objective_try'))} "
              f"| {(col(m, 'n_hard_violations') > 0).mean():.1%} | {col(m, 'n_hard_violations').mean():.2f} "
              f"| {col(m, 'legal_violations').mean():.2f} | {ms(col(m, 'understaffed_hours'), '{:.1f}')} "
              f"| {col(m, 'max_weekly_hours').mean():.1f} | {col(m, 'n_over_50').mean():.2f} "
              f"| {col(m, 'unrecorded_overtime_hours').mean():.1f} | {col(m, 'owner_cash_hours').mean():.1f} "
              f"| {col(m, 'owner_night_watch_nights').mean():.2f} | {col(m, 'real_cost_try').mean():,.0f} "
              f"| {col(m, 'runtime_s').mean():.1f} |")

    print("\nWeek-start plan (before disruptions), planners only:\n")
    print("| Planner | Full evaluator TRY | Gap to CP-SAT | CP-SAT objective terms TRY | Gap to CP-SAT "
          "| Plan solve s |")
    print("|---|---|---|---|---|---|")
    planners = [m for m in ("greedy", "hill_climbing", "annealing", "ga", "memetic_ga", "cpsat") if m in by]
    ref_s = col("cpsat", "plan_soft_objective_try").mean() if "cpsat" in by else None
    ref_c = col("cpsat", "plan_coverage_try").mean() if "cpsat" in by else None
    for m in planners:
        s, c = col(m, "plan_soft_objective_try"), col(m, "plan_coverage_try")
        gs = f"{100 * (s.mean() / ref_s - 1):+.1f}%" if ref_s else "-"
        gc = f"{100 * (c.mean() / ref_c - 1):+.1f}%" if ref_c else "-"
        print(f"| {LABEL[m]} | {ms(s)} | {gs} | {ms(c)} | {gc} | {col(m, 'solve_runtime_s').mean():.2f} "
              f"(max {col(m, 'solve_runtime_s').max():.2f}) |")

    if "cpsat" in by and "memetic_ga" in by:
        ms_ = col("memetic_ga", "plan_soft_objective_try")
        cs_ = col("cpsat", "plan_soft_objective_try")
        mc_ = col("memetic_ga", "plan_coverage_try")
        cc_ = col("cpsat", "plan_coverage_try")
        print(f"\nMemetic GA plan cheaper than CP-SAT's on the full evaluator in "
              f"{(ms_ < cs_).mean():.1%} of weeks; on CP-SAT's terms in {(mc_ < cc_).mean():.1%}.")
        print(f"CP-SAT status: {dict(Counter(r.get('solver_status') for r in by['cpsat']))}; "
              f"objective = bound in {np.mean([r['cpsat_objective'] == r['cpsat_bound'] for r in by['cpsat']]):.1%} of weeks")
        ga_ = col("ga", "plan_soft_objective_try")
        print(f"Memetic GA plan cheaper than the plain GA's in {(ms_ < ga_).mean():.1%} of weeks.")

    print("\nHard violations in total over all weeks (legal / business):")
    for m in order:
        print(f"  {LABEL[m]}: {int(col(m, 'n_hard_violations').sum())} "
              f"({int(col(m, 'legal_violations').sum())} / {int(col(m, 'operational_violations').sum())})")

    if "llm_ga" in by:
        print(f"\nLLM+GA (MockLLM): parse accuracy {col('llm_ga', 'parse_accuracy').mean():.1%}, "
              f"clarifications {col('llm_ga', 'clarifications').mean():.2f}/week, "
              f"explanation fallbacks {col('llm_ga', 'explain_fallbacks').sum():.0f}")
    if "llm_only" in by:
        print(f"LLM-only (MockLLM): hard violations {col('llm_only', 'n_hard_violations').mean():.1f}/week, "
              f"invalid JSON {col('llm_only', 'llm_only_invalid_json').sum():.0f} of {len(by['llm_only'])} weeks")
    t, g = "today_practice", "memetic_ga"
    if t in by and g in by:
        d = col(t, "soft_objective_try") - col(g, "soft_objective_try")
        print(f"\nToday minus memetic GA, per week: soft {d.mean():,.0f} TRY "
              f"({100 * d.mean() / col(t, 'soft_objective_try').mean():.0f}% of today's), "
              f"real money {(col(t, 'real_cost_try') - col(g, 'real_cost_try')).mean():,.0f} TRY; "
              f"memetic cheaper in {(d > 0).mean():.1%} of weeks.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
