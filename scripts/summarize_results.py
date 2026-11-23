"""Summarise results/experiments.csv into Markdown tables (stdout).

    python scripts/summarize_results.py [--csv results/experiments.csv]

Soft cost excludes the 1,000,000 TRY penalty per hard violation; hard
violations are reported on their own. Every 200-week figure in
docs/results.md comes from this script's output; the real-LLM figures there
come from scripts/summarize_llm.py.

The two MockLLM rows are printed apart from the methods: they check the
pipeline and are not language-model results. The LLM+GA row repeats the
memetic GA row by construction, because the simulator repairs from the true
event (the manager confirms every request before it changes the plan).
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

    def mean(m: str, k: str, f: str = "{:.1f}") -> str:
        a = col(m, k)  # a column a method never fills is shown as a dash
        return f.format(a.mean()) if a.size else "-"

    MOCK = ("llm_only", "llm_ga")
    order = [m for m in LABEL if m in by and m not in MOCK]
    mock_rows = [m for m in MOCK if m in by]
    print(f"Run: {meta['n_weeks']} weeks, seeds {meta['seeds'][0]}-{meta['seeds'][1]}, "
          f"commit {meta['commit'][:10]} (uncommitted engine changes: {meta['uncommitted_engine_changes']}), "
          f"{meta['duration_s'] / 60:.0f} min, Python {meta['python']}, numpy {meta['numpy']}, "
          f"OR-Tools {meta['ortools']}, CP-SAT limit {meta['cpsat_time_limit_s']} s with "
          f"{meta.get('cpsat_workers', 'default')} workers, repair {meta['repair_solver']}.\n")

    print("| Method | Soft cost TRY/week | Weeks with a hard violation | Hard viol./week | Legal viol./week "
          "| Understaffed h | Longest week h | Employee-weeks > 50 h | Unrecorded extra h | Owner at till h "
          "| Owner nights on site | Real money TRY | Runtime s |")
    print("|---|---|---|---|---|---|---|---|---|---|---|---|---|")
    def realized_row(m: str) -> str:
        return (f"| {LABEL[m]} | {ms(col(m, 'soft_objective_try'))} "
                f"| {(col(m, 'n_hard_violations') > 0).mean():.1%} | {col(m, 'n_hard_violations').mean():.2f} "
                f"| {col(m, 'legal_violations').mean():.2f} | {ms(col(m, 'understaffed_hours'), '{:.1f}')} "
                f"| {col(m, 'max_weekly_hours').mean():.1f} | {col(m, 'n_over_50').mean():.2f} "
                f"| {mean(m, 'unrecorded_overtime_hours')} | {col(m, 'owner_cash_hours').mean():.1f} "
                f"| {col(m, 'owner_night_watch_nights').mean():.2f} | {col(m, 'real_cost_try').mean():,.0f} "
                f"| {col(m, 'runtime_s').mean():.1f} |")

    for m in order:
        print(realized_row(m))

    ref_r = col("cpsat", "soft_objective_try") if "cpsat" in by else None
    if ref_r is not None:
        print("\nRealized week against CP-SAT's (same weeks, same repair):")
        for m in order:
            if m in ("today_practice", "cpsat"):
                continue
            s_ = col(m, "soft_objective_try")
            print(f"  {LABEL[m]}: {100 * (s_.mean() / ref_r.mean() - 1):+.1f}%, "
                  f"cheaper than CP-SAT's week in {(s_ < ref_r).mean():.1%} of weeks")

    print("\nHours and money behind the realized week:\n")
    print("| Method | Overtime h | Real money TRY (overtime + event premium) | Understaffing TRY "
          "| Weeks with someone > 50 h | Longest single week h | Plan changes after disruptions |")
    print("|---|---|---|---|---|---|---|")
    for m in order:
        print(f"| {LABEL[m]} | {col(m, 'overtime_hours').mean():.1f} | {col(m, 'real_cost_try').mean():,.0f} "
              f"| {col(m, 'understaffed_try').mean():,.0f} | {(col(m, 'n_over_50') > 0).mean():.1%} "
              f"| {col(m, 'max_weekly_hours').max():.0f} | {col(m, 'changes').mean():.1f} |")

    print("\nPeak coverage, key people and fairness in the realized week "
          "(spread = standard deviation across the day staff):\n")
    print("| Method | Understaffed peak h | Key-person gaps | Runner streaks | Employees > 45 h "
          "| Weekend-off spread | Overtime spread h | Low-floor spread |")
    print("|---|---|---|---|---|---|---|---|")
    for m in order:
        print(f"| {LABEL[m]} | {col(m, 'understaffed_peak_hours').mean():.1f} "
              f"| {col(m, 'key_person_gaps').mean():.2f} | {col(m, 'runner_streak_violations').mean():.2f} "
              f"| {col(m, 'n_over_45').mean():.2f} | {col(m, 'fairness_weekend_off_std').mean():.2f} "
              f"| {col(m, 'fairness_overtime_std').mean():.2f} | {col(m, 'fairness_lowfloor_std').mean():.2f} |")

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
    for m in order + mock_rows:
        print(f"  {LABEL[m]}: {int(col(m, 'n_hard_violations').sum())} "
              f"({int(col(m, 'legal_violations').sum())} / {int(col(m, 'operational_violations').sum())})"
              + (f"; week-start plans: {int(col(m, 'plan_violations').sum())}"
                 if col(m, 'plan_violations').size else ""))

    if mock_rows:
        print("\nPipeline check on MockLLM (no language model; not a result about one):\n")
        print("| Row | Soft cost TRY/week | Weeks with a hard violation | Hard viol./week | Legal viol./week "
              "| Understaffed h | Longest week h | Employee-weeks > 50 h | Unrecorded extra h | Owner at till h "
              "| Owner nights on site | Real money TRY | Runtime s |")
        print("|---|---|---|---|---|---|---|---|---|---|---|---|---|")
        for m in mock_rows:
            print(realized_row(m))
    if "llm_ga" in by:
        same = "memetic_ga" in by and np.array_equal(
            col("llm_ga", "soft_objective_try"), col("memetic_ga", "soft_objective_try"))
        print(f"\nLLM+GA (MockLLM): realized weeks identical to the memetic GA's: {same}; "
              f"keyword-baseline reading of the simulated messages right in "
              f"{col('llm_ga', 'parse_accuracy').mean():.1%}, "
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
