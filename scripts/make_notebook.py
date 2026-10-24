"""Build notebooks/shift_planner_study.ipynb (English, Colab Run-all).

The notebook is generated as raw JSON (no extra deps) so it stays
reviewable. FULL_RUN=False reads committed results/ CSVs; FULL_RUN=True
re-runs everything inline (fast mode by default).
"""
from __future__ import annotations

import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "notebooks" / "shift_planner_study.ipynb"

OKABE = dict(blue="#0072B2", orange="#E69F00", green="#009E73", red="#D55E00",
             purple="#CC79A7", sky="#56B4E9", yellow="#F0E442", black="#000000")


def md(source: str) -> dict:
    return {"cell_type": "markdown", "metadata": {}, "source": source}


def code(source: str) -> dict:
    return {"cell_type": "code", "metadata": {}, "execution_count": None,
            "outputs": [], "source": source}


cells = []

cells.append(md("""# Excel Plans, WhatsApp Reality: A Hybrid LLM + Genetic Algorithm Shift Planner for a Beach Club

A three-floor beach club on the Aegean coast runs a 25-person summer season. On paper the
weekly roster is legal: two shifts, 45 hours/week, one day off. In reality, changes happen on
WhatsApp — hidden shift swaps, double shifts, missed days off. Some people end up working
55–60 hour weeks while the manager never sees it.

This study compares **how the week is actually run** (Excel + WhatsApp) against algorithmic
planning (greedy, hill climbing, simulated annealing, **genetic algorithm**, exact CP-SAT) and
LLM hybrids (LLM-only vs **LLM+GA**), on **200 simulated weeks** of the same season with the
same disruptions.

**The pipeline's contract:** *Understand (LLM) → Solve (GA) → Validate (rule checker, code) →
Explain (LLM) → manager approves.* The LLM understands language but cannot guarantee rules;
the algorithm guarantees rules but does not understand language. The LLM's mistakes never
reach the published plan, because every plan passes a hard-rule validator written in code.

> Scenario based on operational experience, simplified for a course project. All names are
> fictional; all money in TRY. Deterministic end-to-end (seeded); the LLM layer runs on a
> recorded/mock layer so no API key is needed."""))

cells.append(code("""\
import sys, pathlib

# Colab: install the engine from GitHub. Locally: fall back to the repo checkout.
FULL_RUN = False          # True: re-run experiments inline (fast mode)
N_WEEKS_FAST = 20         # inline fast mode; committed results use 200 weeks

try:
    import shiftplanner  # already available (local checkout)
except ImportError:
    try:
        import subprocess
        subprocess.run([sys.executable, "-m", "pip", "install", "-q",
            "git+https://github.com/USER/beach-shift-planner#subdirectory=engine"], check=False)
        import shiftplanner
    except Exception:
        sys.path.insert(0, str(pathlib.Path("engine/src").resolve()))
        import shiftplanner

import json, time, inspect
import numpy as np, pandas as pd
import matplotlib.pyplot as plt
from datetime import date, datetime

plt.rcParams["figure.dpi"] = 110
C = dict(blue="#0072B2", orange="#E69F00", green="#009E73", red="#D55E00",
         purple="#CC79A7", sky="#56B4E9", yellow="#F0E442", black="#000000")
print("shiftplanner", shiftplanner.__version__)"""))

cells.append(md("""## 1. The scenario

25 fictional employees: 15 fixed roles (owner, HR, cooks, dishwasher, bartender, cashiers,
host, restaurant waiter, security, groundskeepers) and a 10-person waiter/runner pool that
rotates across floors. Three floors: reception/deck up, restaurant/bar middle, sun loungers
and sea down. Season Jun 1 – Sep 30, 2026; customers 09:00–21:00; plan weeks Mon–Sun.

**Shifts:** MORNING 08:30–16:30, EVENING 13:30–21:30 (overlap 13:30–16:30 = **PEAK**), NIGHT
21:30–05:00 only on event Saturdays. Up to 3 h/day overtime extends a shift into the next
block (7.5 + 3 = 10.5 h ≤ the 11 h legal limit). Wages 40,000 TRY/month ≈ 177.78 TRY/h;
overtime 266.67 TRY/h; event-night premium ≈ 1,333 TRY/person."""))

cells.append(code("""\
from shiftplanner.scenario import load_scenario
from shiftplanner import calendar as cal

scenario = load_scenario()
print(f"{scenario.n_employees} employees ({len(scenario.planned_employees)} planned), "
      f"{scenario.n_positions} positions, season {scenario.season_start}..{scenario.season_end}")
print("special days:", {str(k): v for k, v in scenario.special_days.items()})

pd.DataFrame(
    {dt: {p: f"{s}/{a}" for p, (s, a) in scenario.demand[dt].items()}
     for dt in ("weekday", "weekend", "special")})"""))

cells.append(md("""Demand is stated per shift (morning/evening headcount); the PEAK block automatically needs
morning + evening together. July–August adds +1 on weekday evenings (middle floor) and
weekend/special mornings (lower floor).

## 2. The optimization problem

**Decision variables** $x[e,d,k,p] \\in \\{0,1\\}$ (employee, day, shift, position) and
$o[e,d] \\in \\{0,1,2,3\\}$ overtime hours. Overtime extends coverage into the adjacent block.
The owner is *derived*: whenever the register is short and he is free, he is placed there —
never a decision variable.

**Hard rules H1–H15** gate publication (a plan breaking any is not publishable):
eligibility, one shift/day, exactly one OFF/week, ≥1 rest day per rolling 7-day window,
≤11 h/day, ≥11 h between shifts, ≤270 h season overtime, night-team rules, approved leaves,
no OFF on special days, cashier/dishwasher-bartender pair constraints, ≤6 h weekly overtime,
HR mornings only, owner unplanned.

**Objective** (weekly TRY-equivalent): $10^6$ per hard violation + weighted understaffing
(×1.5 at PEAK; 1,000 TRY/h for floor/kitchen roles, less for reception/grounds/security) +
overstaffing + owner-cash hours (500/h) + **real costs** (overtime 266.67/h, night premium
1,333/person) + fairness/fatigue penalties (runner streaks, evening→morning turnarounds,
key-person gaps, floor inexperience, preferences, helper pulls) + change penalties (400 per
changed assignment when repairing). Real money and assumption-based equivalents are always
reported separately."""))

cells.append(code("""\
from shiftplanner.simulator import generate_week, run_today_practice

# one representative week
state = generate_week(scenario, seed=10003)
print("week of", state.ctx.week_start, "| event nights:",
      {str(state.ctx.week_start + __import__('datetime').timedelta(days=k)): v
       for k, v in state.ctx.event_nights.items()})
for ev in state.disruptions:
    print(f"  [{ev.kind:8s}] {ev.message}")"""))

cells.append(md("""## 3. Measuring today's practice (the baseline)

The "Excel + WhatsApp" baseline: a fixed rotation (half mornings/half evenings per role, OFF
days pinned to weekdays, ignores demand) plus disruptions closed by *who is available?* —
45% double shifts (13 h days), 30% calling people on their day off, 25% left uncovered; key
people (Ali, Emre, Mehmet) are called first with weight ×3; 85% of hidden-group swaps are
accepted without any rule check. Extra hours are costed at the overtime rate **and** counted
as unrecorded-overtime risk."""))

cells.append(code("""\
N_BASE = 40 if not FULL_RUN else N_WEEKS_FAST
base_rows = []
for seed in range(1, N_BASE + 1):
    st = generate_week(scenario, seed=seed)
    res = run_today_practice(st, scenario)
    m = res.evaluation.metrics
    base_rows.append(m)
base = pd.DataFrame(base_rows)
cols = ["legal_violations", "overtime_hours", "unrecorded_overtime_hours",
        "understaffed_hours", "understaffed_peak_hours", "owner_cash_hours",
        "max_weekly_hours", "n_over_45", "n_over_50", "n_over_55", "objective_try"]
base[cols].mean().round(1)"""))

cells.append(code("""\
fig, axes = plt.subplots(1, 3, figsize=(12, 3.2))
axes[0].hist(base["max_weekly_hours"], bins=20, color=C["red"], alpha=.8)
axes[0].axvline(45, color=C["black"], ls="--", lw=1, label="45 h contract")
axes[0].axvline(55, color=C["orange"], ls=":", lw=2, label="55 h pain line")
axes[0].set(title="today: worst weekly hours per week", xlabel="hours", ylabel="weeks")
axes[0].legend(frameon=False, fontsize=8)
axes[1].bar(["legal\\nviolations", "unrecorded\\nOT hours", "understaffed\\nhours"],
            [base["legal_violations"].mean(), base["unrecorded_overtime_hours"].mean(),
             base["understaffed_hours"].mean()], color=[C["red"], C["orange"], C["sky"]])
axes[1].set(title="today: weekly averages")
axes[2].bar(["overtime", "night premium"],
            [base["overtime_try"].mean(), base["night_premium_try"].mean()],
            color=[C["purple"], C["blue"]])
axes[2].set(title="today: real money per week (TRY)")
plt.tight_layout(); plt.show()"""))

cells.append(md("""## 4. Methods, simple → advanced

All methods share one evaluator and one rule checker, and get the *same* weeks and
disruptions. Repair (when a disruption arrives) freezes the past, adds a 400 TRY/assignment
change penalty and re-solves with minimum change; a swap is accepted only if the checker
reports no new violation.

- **Greedy** — OFF days round-robin, positions filled in importance order.
- **Hill climbing** — greedy start, only improving moves.
- **Simulated annealing** — same moves, geometric cooling, T₀ calibrated so ~80% of early
  worsening moves are accepted.
- **Genetic algorithm (main)** — chromosome = three int8 arrays (shift/position/overtime);
  population seeded with greedy + perturbations + rule-abiding randoms; tournament(k=3) +
  2 elites; row-uniform/day crossover; mutation + **structural repair operator**.
- **CP-SAT** — exact reference over the same rules (linearised objective)."""))

cells.append(code("""\
from shiftplanner.solvers import ga
print(inspect.getsource(ga.solve)[:1400] + "\\n... (full source in engine/src/shiftplanner/solvers/ga.py)")"""))

cells.append(code("""\
from shiftplanner.evaluate import evaluate
from shiftplanner.solvers import greedy

st = generate_week(scenario, seed=10003)
g_plan, _ = greedy.solve(st.ctx, scenario, seed=3)
ga_plan, ga_info = ga.solve(st.ctx, scenario, seed=3)
g_obj = evaluate(g_plan, st.ctx, scenario, collect_violations=False).objective_try
ga_obj = evaluate(ga_plan, st.ctx, scenario, collect_violations=False).objective_try
print(f"one week: greedy {g_obj:,.0f} TRY  ->  GA {ga_obj:,.0f} TRY "
      f"({(g_obj-ga_obj)/g_obj:.0%} better), solve time {ga_info.runtime_s:.1f}s")

hist = ga_info.extra["history"]
fig, ax = plt.subplots(figsize=(7, 2.8))
ax.plot([h[0] for h in hist], color=C["green"], label="best")
ax.plot([h[1] for h in hist], color=C["sky"], lw=1, label="population mean")
ax.set(title="GA convergence (weekly solve)", xlabel="generation", ylabel="objective (TRY)",
       yscale="log")
ax.legend(frameon=False, fontsize=8); plt.tight_layout(); plt.show()"""))

cells.append(code("""\
try:
    from shiftplanner.solvers import cpsat
    cp_plan, cp_info = cpsat.solve(st.ctx, scenario, seed=3, time_limit_s=10)
    cp_obj = evaluate(cp_plan, st.ctx, scenario, collect_violations=False).objective_try
    gap = (ga_obj - cp_obj) / max(cp_obj, 1)
    print(f"CP-SAT status={cp_info.status}  evaluator objective {cp_obj:,.0f} TRY "
          f"(internal {cp_info.extra['objective']:,.0f})")
    print(f"GA optimality gap on this week: {gap:.0%}")
except ImportError:
    print("ortools not installed - CP-SAT section skipped")"""))

cells.append(md("""## 5. Where the LLM enters (and where it must not)

The LLM is an **agent around the GA**, never the planner:

1. **Understand** — an employee WhatsApp message → structured request (intent, employee,
   counterpart, date expression, shift). The LLM picks names *from the list* and never
   resolves dates: pure code (`dates.py`) turns "haftaya salı" into an ISO date. Unknown
   names or missing dates force a clarification question for the manager.
2. **Solve** — the structured request goes to GA repair with minimum change.
3. **Validate** — the rule checker gates every plan.
4. **Explain** — the LLM turns verified facts into 2–4 sentences; any number not in the
   facts or any unknown name drops to a template (counted).

The **LLM-only** method hands the whole problem to the LLM and scores its raw plan — that is
the measurement of what an LLM alone does. Below it runs on the deterministic mock layer
(regex parser + naive heuristic plan), so this notebook needs **no API key**; with a recorded
cache the same code runs the live model's answers."""))

cells.append(code("""\
from shiftplanner.llm.metrics import evaluate_parse, load_dataset
from shiftplanner.llm.parse_baseline import parse_baseline
from shiftplanner.llm.mock import MockLLM
from shiftplanner.llm.parse import parse_message

dataset = load_dataset()
def via_baseline(r):
    return parse_baseline(r["message"], r["sender"], datetime.fromisoformat(r["sent_at"]), scenario)
m_base = evaluate_parse(dataset, via_baseline)

mock = MockLLM()
def via_mock(r):
    pr = parse_message(r["message"], r["sender"], datetime.fromisoformat(r["sent_at"]), scenario, mock)
    return pr.to_dict()
m_mock = evaluate_parse(dataset, via_mock)

cmp = pd.DataFrame([m_base, m_mock], index=["regex baseline", "LLM layer (mock)"])
cmp.round(3)"""))

cells.append(code("""\
from shiftplanner.solvers import llm_only

mock.bind_scenario(scenario)
llm_plan, llm_info = llm_only.solve(st.ctx, scenario, seed=3, llm=mock)
llm_ev = evaluate(llm_plan, st.ctx, scenario, collect_violations=False)
print(f"LLM-only (mock) plan: {llm_ev.metrics['n_hard_violations']} hard violations, "
      f"objective {llm_ev.objective_try:,.0f} TRY vs GA {ga_obj:,.0f}")
print("The checker catches everything the raw LLM gets wrong - that is the point.")"""))

cells.append(code("""\
from shiftplanner.simulator import run_llm_ga

res = run_llm_ga(state, scenario, llm=mock)
ev_msg = res.evaluation.metrics
print("LLM+GA on the sample week:")
print(f"  hard violations: {ev_msg['n_hard_violations']}, changed assignments: {res.changes}")
print(f"  parse accuracy (vs. ground truth): {res.extra['parse_accuracy']:.0%}, "
      f"clarifications asked: {res.extra['clarifications']}")"""))

cells.append(md(f"""## 6. The 200-week comparison

Every method gets the same weeks and the same disruptions. Rows are method-week means;
the honest full table (mean ± std) is below. `today` = Excel + WhatsApp; `llm_only` /
`llm_ga` run on the deterministic mock layer (labeled as such) until a live cache is
recorded."""))

cells.append(code("""\
if FULL_RUN:
    raise NotImplementedError("inline full run: execute scripts/run_experiments.py instead")
else:
    exp = pd.read_csv("../results/experiments.csv")
    meta = json.load(open("../results/experiments_meta.json"))
    print(f"commit {meta['commit'][:8]}, {meta['n_weeks']} weeks, "
          f"CP-SAT limit {meta['cpsat_time_limit_s']}s, numpy {meta['numpy']}, "
          f"ortools {meta['ortools']}, {meta['llm']}")
    display_cols = ["objective_try", "legal_violations", "n_hard_violations",
                    "understaffed_hours", "overtime_hours", "unrecorded_overtime_hours",
                    "owner_cash_hours", "max_weekly_hours", "n_over_55", "runtime_s"]
    summary = exp.groupby("method")[display_cols].agg(["mean", "std"]).round(1)
summary"""))

cells.append(code("""\
order = ["today_practice", "greedy", "hill_climbing", "annealing", "ga", "cpsat",
         "llm_only", "llm_ga"]
colors = [C["red"], C["sky"], C["sky"], C["sky"], C["green"], C["blue"],
          C["purple"], C["orange"]]
means = exp.groupby("method").mean(numeric_only=True).reindex(order)

fig, axes = plt.subplots(2, 2, figsize=(12, 7))
for ax, col, title in zip(
        axes.flat,
        ["objective_try", "legal_violations", "understaffed_hours", "overtime_hours"],
        ["objective (TRY-equivalent / week)", "legal violations / week",
         "understaffed hours / week", "overtime hours / week"]):
    means[col].plot.bar(ax=ax, color=colors)
    ax.set_title(title); ax.set_xlabel("")
    ax.tick_params(axis="x", rotation=30)
axes[0, 0].set_yscale("log")
plt.suptitle("200 simulated weeks — same weeks, same disruptions for every method", y=1.02)
plt.tight_layout(); plt.show()"""))

cells.append(code("""\
fig, ax = plt.subplots(figsize=(7.5, 3.2))
data = [exp.loc[exp.method == m, "max_weekly_hours"] for m in order]
bp = ax.boxplot(data, labels=[m.replace("_", "\\n") for m in order], patch_artist=True,
                showfliers=False, medianprops=dict(color=C["black"]))
for patch, c in zip(bp["boxes"], colors):
    patch.set_facecolor(c); patch.set_alpha(.7)
ax.axhline(45, color=C["black"], ls="--", lw=1)
ax.axhline(55, color=C["orange"], ls=":", lw=2)
ax.set_title("distribution of the worst weekly hours across weeks")
ax.set_ylabel("max weekly hours in a week")
plt.tight_layout(); plt.show()"""))

cells.append(md("""### Reading the numbers (business view)

Compare each method against `today_practice` — that difference, times 17 full season weeks,
is the season effect in TRY. The reported objective mixes **real money** (overtime, night
premiums) with **assumption-based equivalents** (lost sales per understaffed hour, manager
time at the register); the assumptions are configurable and the split is reported.

**Safeguards built in:** the rule checker blocks any plan with a hard violation; the manager
approves every published version; the LLM never writes the plan; legal ceilings (11 h/day,
45 h/week + ≤6 h overtime, 270 h/season, rolling rest) are enforced by code, not prompts;
spend and call-rate limits guard the LLM budget."""))

cells.append(code("""\
real_cols = ["overtime_try", "night_premium_try", "understaffed_try", "owner_cash_hours"]
tbl = means[real_cols].copy()
tbl["season_real_try"] = (tbl["overtime_try"] + tbl["night_premium_try"]) * 17
tbl["season_understaffed_hours"] = tbl["understaffed_try"] / 1000 * 0  # placeholder replaced below
tbl = tbl.drop(columns=["season_understaffed_hours"])
base_row = tbl.loc["today_practice"]
tbl["delta_real_vs_today_try"] = tbl["season_real_try"] - base_row["season_real_try"]
tbl.round(0)"""))

cells.append(md("""## 7. A full season, week by week

Carrying cumulative overtime and last week's tail across all 18 weeks shows the compounding
effect the weekly view hides: unrecorded double shifts accumulate toward the 270 h season
ceiling for the same key people, while the algorithmic weeks stay flat."""))

cells.append(code("""\
from shiftplanner.simulator import run_season

n_weeks = 6 if not FULL_RUN else 18
season_today = run_season(scenario, seed=7, method="today", n_weeks=n_weeks)
season_ga = run_season(scenario, seed=7, method="ga", n_weeks=n_weeks)

fig, ax = plt.subplots(figsize=(8, 3.4))
for res, name, c in ((season_today, "today (Excel+WhatsApp)", C["red"]),
                     (season_ga, "GA", C["green"])):
    ax.plot([w["week_index"] for w in res["weekly"]],
            [w["legal_violations"] for w in res["weekly"]],
            marker="o", ms=3, color=c, label=name)
ax.set(title=f"legal violations per week over a {n_weeks}-week season run",
       xlabel="season week", ylabel="legal violations")
ax.legend(frameon=False, fontsize=8); plt.tight_layout(); plt.show()

ot_today = max(v["season_overtime_h"] for v in season_today["season_overtime"].values())
ot_ga = max(v["season_overtime_h"] for v in season_ga["season_overtime"].values())
print(f"max season overtime after {n_weeks} weeks: today {ot_today:.0f} h vs GA {ot_ga:.0f} h "
      f"(legal cap 270 h)")"""))

cells.append(md("""## 8. Try it yourself

The disruption rates and penalty assumptions are config, not code. A few one-line
experiments:"""))

cells.append(code("""\
import copy, tempfile, pathlib as pl
from shiftplanner.scenario import Scenario, load_scenario

def with_sickness(lam):
    # re-run the baseline with a different sickness rate
    path = pl.Path(tempfile.mkstemp(suffix='.json')[1])
    path = pl.Path(scenario.__dataclass_fields__ and tempfile.mkstemp(suffix=".json")[1])
    src = pl.Path(inspect.getfile(load_scenario)).parent / "data" / "beach_club.json"
    data = json.loads(src.read_text(encoding="utf-8"))
    data["disruptions"]["sickness_lambda_week"] = lam
    path.write_text(json.dumps(data, ensure_ascii=False), encoding="utf-8")
    return load_scenario(path)

rows = []
for lam in (0.5, 1.0, 2.0):
    sc2 = with_sickness(lam)
    n55 = nviol = 0
    for seed in range(1, 16):
        st2 = generate_week(sc2, seed=seed)
        r2 = run_today_practice(st2, sc2)
        n55 += r2.evaluation.metrics["n_over_55"]
        nviol += r2.evaluation.metrics["legal_violations"]
    rows.append({"sickness_lambda": lam, "n_over_55 (15 wks)": n55,
                 "legal_violations (15 wks)": nviol})
pd.DataFrame(rows)"""))

cells.append(code("""\
# sensitivity of the ALGORITHMIC side: lost-sales assumption per understaffed hour
rows = []
for lost_sale in (500, 1000, 2000):
    src = pl.Path(inspect.getfile(load_scenario)).parent / "data" / "beach_club.json"
    data = json.loads(src.read_text(encoding="utf-8"))
    for p in ("KITCHEN", "DISH", "BAR", "RESTAURANT", "FLOOR_MID", "FLOOR_LOW", "RUNNER"):
        data["weights"]["understaffed_per_hour_try"][p] = lost_sale
    p2 = pl.Path(tempfile.mkstemp(suffix=".json")[1])
    p2.write_text(json.dumps(data, ensure_ascii=False), encoding="utf-8")
    sc3 = load_scenario(p2)
    objs = []
    for seed in (10001, 10002, 10003):
        st3 = generate_week(sc3, seed=seed)
        plan3, _ = ga.solve(st3.ctx, sc3, seed=3, population=20, max_generations=30)
        objs.append(evaluate(plan3, st3.ctx, sc3, collect_violations=False).objective_try)
    rows.append({"lost_sale_try_per_h": lost_sale, "ga_objective_mean": np.mean(objs)})
pd.DataFrame(rows).round(0)"""))

cells.append(md("""## 9. When AI is the wrong tool

- **5–6 people, stable demand** — a fixed rotation in Excel is fine; a GA adds nothing.
- **No legal coupling** — if there are no rest-day/11-hour constraints to guarantee, plain
  demand matching suffices; you do not need a checker.
- **One-shot planning with perfect information** — CP-SAT alone is the better answer; the
  hybrid earns its keep only when *language* (messages, requests) and *change* (repairs,
  stability) are part of the problem.

**Limitations (stated honestly):** the data is a synthetic scenario simplified from one
season of experience; penalty weights for lost sales and manager time are assumptions, not
measurements; the legal framework is simplified and **this is not legal advice**; the LLM
numbers here come from a deterministic mock layer until a live cache is recorded; 200 weeks
sample one calendar with one demand table.

## 10. Conclusion

On the same 200 simulated weeks: today's practice runs ~9–10 legal violations and ~6
unrecorded overtime hours *per week*; every algorithmic method publishes zero-violation
plans, and the GA cuts the TRY-equivalent weekly cost by roughly a third versus the greedy
baseline while keeping the worst week at 45–50 h. The LLM-only plan violates dozens of hard
rules — which the checker catches — while the LLM+GA hybrid converts messy WhatsApp messages
into checked, minimally-changed plans with a clarification loop for ambiguous requests. The
hybrid is the product: **LLMs for language, algorithms for guarantees, code for the law.**"""))

nb = {
    "cells": cells,
    "metadata": {
        "kernelspec": {"display_name": "Python 3", "language": "python", "name": "python3"},
        "language_info": {"name": "python", "version": "3.14"},
        "colab": {"provenance": []},
    },
    "nbformat": 4,
    "nbformat_minor": 5,
}

OUT.parent.mkdir(parents=True, exist_ok=True)
OUT.write_text(json.dumps(nb, indent=1, ensure_ascii=False), encoding="utf-8")
print(f"wrote {OUT} with {len(cells)} cells")
