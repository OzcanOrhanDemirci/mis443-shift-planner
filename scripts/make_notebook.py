"""Build notebooks/shift_planner_study.ipynb (plan §9.2) from the cells below.

    python scripts/make_notebook.py            # write the notebook (no outputs)
    python scripts/make_notebook.py --execute  # write it and run it in place

The notebook is English, runs keyless and deterministic, and in fast mode
(FULL_RUN = False) reads the committed 200-week results instead of
re-running them.
"""
from __future__ import annotations

import argparse
import sys
import time
from pathlib import Path

import nbformat as nbf

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "notebooks" / "shift_planner_study.ipynb"

CELLS: list[tuple[str, str]] = []


def md(text: str) -> None:
    CELLS.append(("md", text.strip("\n")))


def code(text: str) -> None:
    CELLS.append(("code", text.strip("\n")))


# --------------------------------------------------------------------- intro
md(r"""
# Beach Shift Planner: an LLM + Genetic Algorithm study

**MIS443 Applied AI in Business · İzmir Bakırçay University · Fall 2026 · course assignment concept**

A three-floor beach club on the Aegean coast plans its staff in Excel every week. The plan is legal on paper.
Then the week happens on WhatsApp: someone is sick, two people swap a shift without telling anyone, a hot
Saturday fills the lower floor. The gaps are closed by "who is free?": a 13-hour double shift, a call on a
day off, a cashier's register left to the owner. The paper plan stays legal; the week that was actually
worked often is not.

This notebook studies a pipeline in which a language model can never break the rules:

**Understand (LLM) → Solve (genetic algorithm) → Validate (rule checker, code) → Explain (LLM) → the manager approves.**

The club, its staff and all data are fictional and simulated. Every cost is in Turkish lira (TRY); the
weights that turn hours into lira are stated assumptions, listed in the problem definition.

**How to run:** *Runtime → Run all.* Fast mode (`FULL_RUN = False`) needs no API key, runs on a free CPU in
about one to two minutes, and reads the committed 200-week results. `FULL_RUN = True` re-runs all 200 weeks
(about an hour and a half).
""")

code(r"""
FULL_RUN = False        # True: re-run the 200-week experiment (about 1.5 h)
FAST_WEEKS = 20         # weeks of today's practice measured live in fast mode
SEED = 10_000           # the first week of the experiment; everything is seeded

import os, subprocess, sys, pathlib, importlib

REPO_URL = "https://github.com/OzcanOrhanDemirci/mis443-shift-planner"

def find_repo():
    here = pathlib.Path.cwd().resolve()
    for c in (here, *here.parents):
        if (c / "engine" / "src" / "shiftplanner").is_dir():
            return c
    return None

ROOT = find_repo()
if ROOT is None:  # e.g. on Colab: get the code from GitHub
    clone = pathlib.Path("mis443-shift-planner")
    if not clone.exists():
        r = subprocess.run(["git", "clone", "--depth", "1", REPO_URL, str(clone)])
        if r.returncode != 0:
            raise RuntimeError("Could not clone the repository (it may still be private). "
                               "Open this notebook from a local clone instead.")
    ROOT = clone.resolve()

sys.path.insert(0, str(ROOT / "engine" / "src"))   # the local engine source
try:
    import ortools  # CP-SAT, the exact reference
except ImportError:
    subprocess.run([sys.executable, "-m", "pip", "install", "-q", "ortools>=9.8,<10"], check=True)
    importlib.invalidate_caches()

import numpy as np
import matplotlib.pyplot as plt
import shiftplanner
print("engine:", pathlib.Path(shiftplanner.__file__).parent)
""")

code(r"""
# Plot style: colour-blind-safe categorical slots, thin marks, recessive grid
BLUE, ORANGE, AQUA, GREY = "#2a78d6", "#eb6834", "#1baf7a", "#a3a29d"
INK, INK2 = "#0b0b0b", "#52514e"
plt.rcParams.update({
    "figure.dpi": 110, "figure.facecolor": "#fcfcfb", "axes.facecolor": "#fcfcfb",
    "axes.edgecolor": "#d9d8d3", "axes.labelcolor": INK2, "xtick.color": INK2, "ytick.color": INK2,
    "axes.spines.top": False, "axes.spines.right": False, "axes.grid": True, "axes.grid.axis": "y",
    "grid.color": "#ebeae6", "grid.linewidth": 0.8, "font.size": 10, "axes.titlesize": 11,
    "axes.titleweight": "bold", "legend.frameon": False,
})
METHOD_LABEL = {
    "today_practice": "Today's practice", "greedy": "Greedy", "hill_climbing": "Hill climbing",
    "annealing": "Simulated annealing", "ga": "GA", "memetic_ga": "Memetic GA", "cpsat": "CP-SAT (exact ref.)",
    "llm_only": "LLM-only (mock)", "llm_ga": "LLM+GA (mock)",
}
def colour(m):
    return {"today_practice": ORANGE, "memetic_ga": BLUE, "llm_ga": BLUE, "cpsat": AQUA}.get(m, GREY)

def md_table(header, rows):
    from IPython.display import Markdown, display
    out = "| " + " | ".join(header) + " |\n|" + "---|" * len(header) + "\n"
    out += "\n".join("| " + " | ".join(str(c) for c in r) + " |" for r in rows)
    display(Markdown(out))
""")

# ------------------------------------------------------------------ scenario
md(r"""
## 1. The scenario

Twenty-four day staff, one night watchman and the owner. Opening hours 09:00-21:00, two day shifts that
overlap in the afternoon rush, and a night watch. The tables below are read from the scenario file, so they
are exactly what the solvers see.

| Shift | Hours | Who |
|---|---|---|
| Morning (S) | 08:30-16:30 | day staff |
| Evening (A) | 13:30-21:30 | day staff |
| Night (G) | 21:30-05:00 | the night watchman every night; a five-person event team on event Saturdays |

The 13:30-16:30 overlap is the **PEAK** block, where an empty post costs 1.5 times as much.
""")

code(r"""
from shiftplanner.scenario import load_scenario
sc = load_scenario()
roles = {}
for e in sc.employees:
    roles.setdefault(e.role, []).append(e)
md_table(["Role", "People", "Positions they may work", "Notes"],
         [(r, ", ".join(e.name for e in es), ", ".join(es[0].positions),
           "not planned; backs up the till, the office and the night watch" if r == "OWNER" else
           ("mornings only" if es[0].has_tag("morning_only") else
            "nights only, outside the event team" if es[0].has_tag("night_only") else ""))
          for r, es in roles.items()])
print(f"Season {sc.season_start} to {sc.season_end}; special days: "
      + ", ".join(f"{d} ({n})" for d, n in sc.special_days.items()))
""")

code(r"""
dt = sc.demand
md_table(["Position (floor)", "Weekday S/A", "Weekend S/A", "Understaffed TRY/h"],
         [(f"{p} ({sc.position_floor[p]})", "%d/%d" % dt["weekday"][p], "%d/%d" % dt["weekend"][p],
           f"{sc.weights['understaffed_per_hour_try'][p]:,}") for p in sc.positions if p != "NIGHT_WATCH"])
w = sc.weights
print(f"Night watch: {sc.night_watch['headcount']} person every night; a night nobody holds it the owner "
      f"sleeps on site ({w['owner_night_watch_per_night_try']:,} TRY/night, a time cost).")
print(f"Overtime {w['overtime_per_hour_try']} TRY/h and the event-night premium "
      f"{w['night_premium_try']:,} TRY/person are real money; the rest are assumption-based TRY equivalents.")
""")

# ------------------------------------------------------------------- problem
md(r"""
## 2. Problem definition

**Decision variables.** For employee $e$, day $d$, shift $k$ and position $p$:

$$x[e,d,k,p] \in \{0,1\}, \qquad o[e,d] \in \{0,1,2,3\} \ \text{(overtime hours that extend a day shift)}$$

A plan is stored as three $|E| \times 7$ integer arrays (`shift`, `pos`, `ot`): this is also the GA's chromosome.

**Hard rules** (a plan that breaks one is never published; legal ones in **bold**):
H1 eligible positions · **H2** one shift a day · **H3** exactly one weekly OFF · **H4** a rest day in every rolling
7 days · **H5** at most 11 h a day · **H6** at least 11 h rest between shifts · **H7** season overtime ≤ 270 h ·
**H8** no overtime on a night · H9 event-night team (size, a cashier, OFF the next day) · H10 approved leave ·
H11 no OFF on public holidays · H12/H13 paired roles never off together · H14 weekly overtime ≤ 6 h ·
H15 role rules (HR mornings, the watchman nights only, the owner never scheduled).

**Coverage.** A morning shift covers the hourly slots up to 16:30 (plus overtime), an evening shift from
13:30 (minus overtime). With demand $\mathrm{dem}[d,p,t]$ and coverage $\mathrm{cov}[d,p,t]$, the owner fills
an empty register (one slot at a time) and an empty night watch.

**Objective:** minimise the weekly TRY-equivalent cost

$$F = 10^6 \cdot \#\text{hard violations} \;+\; \sum_{d,p,t} w_p\,\mu_t\,\big[\mathrm{dem}-\mathrm{cov}-\mathrm{owner}\big]^+ \;+\; 50\sum \big[\mathrm{cov}-\mathrm{dem}\big]^+ \;+\; 500\,h_{\text{till}} \;+\; 1500\,n_{\text{nights on site}} \;+\; 266.67\,h_{\text{OT}} \;+\; \text{fatigue, fairness, preferences}$$

with $\mu_t = 1.5$ in the PEAK block. The owner takes no salary: the 500 TRY/h prices his time tied to the
till while he cannot run the business, and the 1,500 TRY a night on site is a time cost too, not a wage.
**Every method in this notebook is scored by the same evaluator and the same rule checker.** The huge
$10^6$ term only makes violations impossible to trade away; in the results it is always reported
*separately* from the soft cost.
""")

# ------------------------------------------------------------ today practice
md(r"""
## 3. Today's practice, measured

The baseline is a simulation of the current way of working: a fixed Excel rotation that ignores the demand
mix, and disruptions closed by "who is free?" (45% a double shift, 30% a call on a day off, 25% left open; key
people are called first; 85% of swaps accepted without any check). The same seeded weeks and disruptions
are used for every method later on.
""")

code(r"""
from shiftplanner.simulator import generate_week, run_today_practice
from collections import Counter

today = []
for i in range(FAST_WEEKS):
    st = generate_week(sc, seed=SEED + i)
    today.append(run_today_practice(st, sc))
m = lambda k: np.array([r.evaluation.metrics[k] for r in today], dtype=float)
rules = Counter(v.rule for r in today for v in r.evaluation.violations)
print(f"{FAST_WEEKS} simulated weeks of today's practice")
print(f"  weeks with at least one hard violation: {(m('n_hard_violations') > 0).sum()} of {FAST_WEEKS}")
print(f"  hard violations per week (mean): {m('n_hard_violations').mean():.2f}  by rule: {dict(rules.most_common())}")
print(f"  unrecorded extra hours per week (mean): {m('unrecorded_overtime_hours').mean():.1f} h")
print(f"  owner tied to the till (mean): {m('owner_cash_hours').mean():.1f} h/week; nights on site: {m('owner_night_watch_nights').mean():.2f}")
print(f"  longest working week in the club (mean of weekly max): {m('max_weekly_hours').mean():.1f} h; "
      f"employee-weeks over 50 h: {int(m('n_over_50').sum())}")
""")

code(r"""
hours = []
for r in today:
    w = r.realized
    days = ((w.shift == 1) | (w.shift == 2) | (w.shift == 3)).sum(axis=1) * 7.5 + w.ot.sum(axis=1)
    hours += [h for i, h in enumerate(days) if sc.employees[i].planned]
fig, ax = plt.subplots(figsize=(7, 3.2))
ax.hist(hours, bins=np.arange(0, 68, 2.5), color=ORANGE, edgecolor="#fcfcfb", linewidth=1.5)
ax.axvline(45, color=INK2, linewidth=1, linestyle="--")
ax.text(45.5, ax.get_ylim()[1] * 0.9, "45 h legal week", color=INK2, fontsize=9)
ax.set_title("Hours actually worked per employee-week, today's practice")
ax.set_xlabel("hours in the week"); ax.set_ylabel("employee-weeks")
plt.tight_layout(); plt.show()
""")

md(r"""
**What to notice:** the paper plan has 45-hour weeks; the realized week pushes some people past 50 hours,
and those extra hours are not recorded anywhere. The violations are mostly lost rest days (H4) and the
13-hour double shifts (H5): nobody checks the week as it is actually worked.
""")

# ------------------------------------------------------------------- methods
md(r"""
## 4. Methods, from simple to advanced

All methods plan the same week (seed 10,000, before any disruption) and are scored by the same evaluator.

1. **Greedy:** fill each day's posts in order of importance with whoever is free.
2. **Hill climbing:** from the greedy plan, keep any random change that lowers the cost; stop at a local optimum.
3. **Simulated annealing:** like hill climbing, but sometimes accept a worse plan early on, with a cooling temperature.
4. **Genetic algorithm:** a population of plans; tournament selection, crossover of whole employee-weeks
   or whole days, mutation, a repair operator that restores the structural rules, two elites.
5. **Memetic GA:** the same GA plus a *local search* that works on the coverage gaps: every five generations
   the best plan is hill-climbed with targeted moves (reassign a shift or position, a two-person chain into a
   vacated slot, move a day off) and written back into the population.
6. **CP-SAT:** an exact constraint-programming solver (OR-Tools), the reference. Its own objective holds only
   the linear coverage terms (understaffing, the owner, overstaffing, overtime), so it is optimal for *those*.
""")

code(r"""
import time
from shiftplanner.evaluate import evaluate
from shiftplanner.solvers import get_solver

week = generate_week(sc, seed=SEED)
COVER = ("understaffed", "overstaffed", "owner_cash", "owner_night_watch", "overtime")
solved = {}
for name in ("greedy", "hill_climbing", "annealing", "ga", "memetic_ga", "cpsat"):
    kw = {"time_limit_s": 20} if name == "cpsat" else {}
    t0 = time.perf_counter()
    plan, info = get_solver(name).solve(week.ctx, sc, seed=SEED, **kw)
    ev = evaluate(plan, week.ctx, sc, collect_violations=False)
    solved[name] = dict(plan=plan, info=info, runtime=time.perf_counter() - t0,
                        soft=ev.objective_try - ev.breakdown["hard_violations"],
                        cover=sum(ev.breakdown[k] for k in COVER), viol=int(ev.metrics["n_hard_violations"]))
md_table(["Method", "Soft cost (TRY)", "Coverage terms only (TRY)", "Hard violations", "Runtime (s)"],
         [(METHOD_LABEL[k], f"{v['soft']:,.0f}", f"{v['cover']:,.0f}", v["viol"], f"{v['runtime']:.1f}")
          for k, v in solved.items()])
cp = solved["cpsat"]["info"]
print(f"CP-SAT status: {cp.status}; its own objective {cp.extra['objective']:,.0f}, bound {cp.extra['bound']:,.0f}")
""")

md(r"""
### The GA's main functions

The code below is the engine's own source, shown with `inspect`: the generation loop of the GA, where the
memetic step is the call to `improve` every `ls_every` generations.
""")

code(r"""
import inspect
from shiftplanner.solvers import ga, local_search
src = inspect.getsource(ga.solve)
start = src.index("    for gen in range")
print(src[start:src.index("    if cfg[\"ls_final_budget\"]")])
print(inspect.getdoc(local_search)[:900])
""")

code(r"""
hist = {k: np.array(solved[k]["info"].extra["history"]) for k in ("ga", "memetic_ga")}
fig, (a1, a2) = plt.subplots(1, 2, figsize=(10, 3.4))
for k, c in (("ga", GREY), ("memetic_ga", BLUE)):
    h = hist[k]
    a1.plot(h[:, 0] / 1000, color=c, linewidth=2, label=METHOD_LABEL[k])
    a2.plot(h[:, 2], color=c, linewidth=2, label=METHOD_LABEL[k])
a1.axhline(solved["cpsat"]["soft"] / 1000, color=AQUA, linewidth=1.2, linestyle="--")
a1.text(1, solved["cpsat"]["soft"] / 1000, " CP-SAT plan", color=INK2, va="bottom", fontsize=9)
a1.set_title("Best plan per generation"); a1.set_xlabel("generation"); a1.set_ylabel("cost (thousand TRY)")
a1.set_ylim(0, max(hist["ga"][:, 0].max(), hist["memetic_ga"][:, 0].max()) / 1000 * 1.05)
a2.set_title("Population diversity"); a2.set_xlabel("generation")
a2.set_ylabel("share of differing employee-days"); a2.set_ylim(0, None)
for a in (a1, a2):
    a.legend(loc="upper right")
plt.tight_layout(); plt.show()
""")

md(r"""
**What to notice:** both start from the same population. The plain GA improves in small random steps; the
memetic GA drops sharply whenever the local search runs, because its moves are aimed at the gaps. Diversity
falls as the population converges on good plans; the local search does not stop the GA from exploring
(diversity stays above zero), it finishes what the GA found.
""")

code(r"""
names = ["greedy", "hill_climbing", "annealing", "ga", "memetic_ga", "cpsat"]
fig, ax = plt.subplots(figsize=(8, 3.2))
vals = [solved[k]["soft"] / 1000 for k in names]
bars = ax.bar([METHOD_LABEL[k] for k in names], vals, color=[colour(k) for k in names], width=0.6)
ax.bar_label(bars, labels=[f"{v:,.1f}" for v in vals], padding=2, color=INK, fontsize=9)
ax.set_ylabel("soft cost (thousand TRY)"); ax.set_title("One week, week-start plan, same evaluator")
plt.xticks(rotation=15); plt.tight_layout(); plt.show()
g = solved
print("Optimality gap of the memetic GA vs CP-SAT on this week:")
print(f"  on the full evaluator: {100 * (g['memetic_ga']['soft'] / g['cpsat']['soft'] - 1):+.1f}%")
print(f"  on CP-SAT's own coverage objective: {100 * (g['memetic_ga']['cover'] / g['cpsat']['cover'] - 1):+.1f}%")
""")

md(r"""
**Reading the gap honestly:** CP-SAT is optimal for its own linear objective, and on those coverage terms it
stays ahead. On the full evaluator (which also prices evening-to-morning turnarounds, the key waiter on
weekend evenings, fairness and the like) the memetic GA can match or beat it, because it optimises the full
cost directly. Both readings are reported in the 200-week results.
""")

# ----------------------------------------------------------------------- LLM
md(r"""
## 5. The language-model part

**Important:** everything in this section runs on the deterministic **MockLLM**, so the notebook needs no key
and gives the same result every time. The mock's message reader *is* the keyword/regex baseline. Numbers
labelled "mock" therefore describe the pipeline, **not** a language model. A real model's numbers come from
one recording run with the owner's own key (`scripts/record_llm.py --yes`), which fills `data/llm_cache/` for
keyless replay; it has not been run yet.

### 5.1 Understanding a message
A WhatsApp message becomes a structured request. The model only *extracts* (intent, names, the date as written);
code resolves dates, checks names against the staff list and asks the manager when unsure.
""")

code(r"""
from datetime import datetime
from shiftplanner.llm.metrics import load_dataset, evaluate_parse
from shiftplanner.llm.parse_baseline import parse_baseline
from shiftplanner.llm.parse import parse_message
from shiftplanner.llm.mock import MockLLM

data = load_dataset(ROOT / "data" / "messages_labeled.jsonl")
test = [r for r in data if r["split"] == "test"]
mock = MockLLM(); mock.bind_scenario(sc)
base = evaluate_parse(test, lambda r: parse_baseline(r["message"], r["sender"], datetime.fromisoformat(r["sent_at"]), sc))
mocked = evaluate_parse(test, lambda r: parse_message(r["message"], r["sender"], datetime.fromisoformat(r["sent_at"]), sc, mock).to_dict())
keys = ("acc_intent", "acc_employee", "acc_date", "acc_exact_match", "clarification_recall")
md_table(["Metric (test split, %d messages)" % len(test), "Regex baseline", "MockLLM pipeline", "Real LLM"],
         [(k, f"{base[k]:.0%}", f"{mocked[k]:.0%}", "not recorded yet") for k in keys])
ex = test[0]
print("Example:", ex["message"])
shown = ("intent", "employee", "counterpart", "date_expressions", "resolved_dates", "reason", "needs_clarification")
got = parse_message(ex["message"], ex["sender"], datetime.fromisoformat(ex["sent_at"]), sc, mock).to_dict()
print("Parsed by the mock (= regex baseline):", {k: got.get(k) for k in shown})
print("Gold label:                           ", {k: ex["gold"].get(k) for k in shown})
""")

md(r"""
### 5.2 LLM-only planning
Asking a model to write the whole week as JSON, with no checker, is the comparison floor. The mock's plan
is deliberately naive; a real model's plan will be better-looking, but the point stands: nothing guarantees
the rules unless code checks them.
""")

code(r"""
from shiftplanner.solvers import llm_only
from shiftplanner.rules import validate
plan, info = llm_only.solve(week.ctx, sc, seed=SEED, llm=mock)
v = validate(plan, week.ctx, sc)
print(f"LLM-only (mock) plan: status {info.status}, {len(v)} hard violations:", dict(Counter(x.rule for x in v)))
""")

md(r"""
### 5.3 The hybrid pipeline, one message from start to finish
""")

code(r"""
from datetime import time as dtime, timedelta
from shiftplanner.repair import repair_for_event
from shiftplanner.llm.explain import build_repair_facts, explain_facts

current = solved["memetic_ga"]["plan"]
ev = next(e for e in week.disruptions if e.kind in ("sickness", "personal"))
sent = datetime.combine(week.ctx.week_start + timedelta(days=ev.arrive_day), dtime(ev.arrive_hour))
print("1. Message from", ev.employee, "at", sent, ":", repr(ev.message))
pr = parse_message(ev.message, ev.employee, sent, sc, mock)
print("2. Understood (mock):", pr.intent, pr.employee, pr.resolved_dates, "| ask the manager:", pr.needs_clarification)
out = repair_for_event(current, week.ctx, sc, ev, seed=1, hot_days=week.hot_days)
print(f"3. Minimum-change repair: {out.n_changed} assignments changed")
for d in out.diff[:6]:
    print("     ", d["employee"], "day", d["day"] + 1, ":", d["from"], "->", d["to"])
print("4. Rule checker:", "no violations, publishable" if out.accepted else f"{len(out.violations)} violations, sent to the manager")
print("5. Explanation (template, mock):", explain_facts(build_repair_facts(out, sc), sc, mock).text)
print("6. The manager approves or rejects; nothing is published before that.")
""")

# ------------------------------------------------------------------- results
md(r"""
## 6. Results over 200 simulated weeks

Every method gets the same 200 seeded weeks and the same disruptions. The algorithmic methods plan the week
and then share one repair machinery for the disruptions (a minimum-change memetic GA repair; swaps only if the
checker allows them). Numbers are per realized week: **soft cost** is the full objective *without* the
violation penalty, and violations are counted on their own.
""")

code(r"""
import csv, json
res_csv = ROOT / "results" / "experiments.csv"
if FULL_RUN:
    subprocess.run([sys.executable, str(ROOT / "scripts" / "run_experiments.py"), "--weeks", "200"], check=True)
meta = json.loads((ROOT / "results" / "experiments_meta.json").read_text(encoding="utf-8"))
rows = list(csv.DictReader(res_csv.open(encoding="utf-8")))
print(f"{len(rows)} rows, {meta['n_weeks']} weeks (seeds {meta['seeds'][0]}-{meta['seeds'][1]}), "
      f"engine commit {meta['commit'][:10]}, run took {meta['duration_s'] / 60:.0f} min")
print("LLM rows:", meta["llm"])
by = {}
for r in rows:
    by.setdefault(r["method"], []).append(r)
def col(mth, k):
    return np.array([float(r[k]) for r in by[mth] if r.get(k) not in ("", None)], dtype=float)
ORDER = [m for m in METHOD_LABEL if m in by]
def ms(a, f="{:,.0f}"):
    return (f + " ± " + f).format(a.mean(), a.std())
md_table(["Method", "Soft cost TRY/week", "Weeks with a hard violation", "Legal viol./week",
          "Understaffed h", "Longest week h", "Unrecorded extra h", "Owner at till h", "Owner nights on site", "Runtime s"],
         [(METHOD_LABEL[m], ms(col(m, "soft_objective_try")),
           f"{(col(m, 'n_hard_violations') > 0).mean():.1%}", f"{col(m, 'legal_violations').mean():.2f}",
           ms(col(m, "understaffed_hours"), "{:.0f}"), f"{col(m, 'max_weekly_hours').mean():.1f}",
           f"{col(m, 'unrecorded_overtime_hours').mean():.1f}", f"{col(m, 'owner_cash_hours').mean():.1f}",
           f"{col(m, 'owner_night_watch_nights').mean():.2f}", f"{col(m, 'runtime_s').mean():.1f}")
          for m in ORDER])
""")

code(r"""
show = [m for m in ORDER if m != "llm_only"]
fig, ax = plt.subplots(figsize=(9, 3.6))
means = [col(m, "soft_objective_try").mean() / 1000 for m in show]
sds = [col(m, "soft_objective_try").std() / 1000 for m in show]
bars = ax.bar([METHOD_LABEL[m] for m in show], means, yerr=sds, capsize=3, color=[colour(m) for m in show],
              width=0.6, error_kw=dict(ecolor=INK2, linewidth=1))
ax.bar_label(bars, labels=[f"{v:,.0f}" for v in means], padding=2, color=INK, fontsize=9, label_type="center")
ax.set_ylabel("thousand TRY per week (mean ± std)")
ax.set_title("Soft cost of the realized week, 200 weeks (LLM-only left out: off the scale)")
plt.xticks(rotation=15); plt.tight_layout(); plt.show()
""")

code(r"""
fig, (a1, a2) = plt.subplots(1, 2, figsize=(10, 3.4))
show2 = [m for m in ORDER]
share = [100 * (col(m, "n_hard_violations") > 0).mean() for m in show2]
b = a1.barh([METHOD_LABEL[m] for m in show2][::-1], share[::-1], color=[colour(m) for m in show2][::-1], height=0.6)
a1.bar_label(b, labels=[f"{s:.1f}%" for s in share[::-1]], padding=3, color=INK, fontsize=9)
a1.set_title("Weeks that end with a hard violation"); a1.set_xlabel("% of 200 weeks"); a1.grid(axis="x"); a1.grid(axis="y", visible=False)
a1.set_xlim(0, 115)
for m, c in (("today_practice", ORANGE), ("memetic_ga", BLUE)):
    h = col(m, "max_weekly_hours")
    a2.hist(h, bins=np.arange(40, 70, 1.25), color=c, alpha=0.75, label=METHOD_LABEL[m], edgecolor="#fcfcfb")
a2.axvline(45, color=INK2, linestyle="--", linewidth=1)
a2.set_title("Longest working week in the club"); a2.set_xlabel("hours"); a2.set_ylabel("weeks"); a2.legend()
plt.tight_layout(); plt.show()
""")

code(r"""
# planner quality: the week-start plan before disruptions, GA vs memetic GA vs CP-SAT
plan_soft = {m: col(m, "plan_soft_objective_try") for m in ("ga", "memetic_ga", "cpsat")}
plan_cov = {m: col(m, "plan_coverage_try") for m in ("ga", "memetic_ga", "cpsat")}
md_table(["Week-start plan", "Full evaluator TRY", "Gap to CP-SAT", "CP-SAT's coverage objective TRY", "Gap to CP-SAT"],
         [(METHOD_LABEL[m], ms(plan_soft[m]), f"{100 * (plan_soft[m].mean() / plan_soft['cpsat'].mean() - 1):+.1f}%",
           ms(plan_cov[m]), f"{100 * (plan_cov[m].mean() / plan_cov['cpsat'].mean() - 1):+.1f}%")
          for m in plan_soft])
wins = (plan_soft["memetic_ga"] < plan_soft["cpsat"]).mean()
print(f"Memetic GA plan cheaper than CP-SAT's on the full evaluator in {wins:.0%} of weeks.")
print(f"CP-SAT status: " + str(dict(Counter(r.get('solver_status') for r in by['cpsat']))))
""")

md(r"""
**What to notice:** the plain GA is the one that stays far from the reference; the memetic step closes most of
that gap. On CP-SAT's own coverage objective CP-SAT is ahead (it is proven optimal there), on the full cost the
two are close. The large drop against today's practice comes from the realized week: rest days kept,
13-hour days gone, gaps closed by a checked repair instead of a phone call.
""")

# ------------------------------------------------------------------ business
md(r"""
## 7. Business reading

What the numbers mean for the club, in money and in risk. Real money (overtime and the event premium) is kept
apart from the assumption-based equivalents (lost sales from an empty post, the owner's time).
""")

code(r"""
SEASON_WEEKS = 18
t, mga = "today_practice", "memetic_ga"
d_soft = col(t, "soft_objective_try").mean() - col(mga, "soft_objective_try").mean()
d_real = col(t, "real_cost_try").mean() - col(mga, "real_cost_try").mean()
print(f"Soft cost, today's practice minus memetic GA: {d_soft:,.0f} TRY a week, about {d_soft * SEASON_WEEKS:,.0f} TRY over an {SEASON_WEEKS}-week season")
print(f"  of which real money (overtime, event premium): {d_real:,.0f} TRY a week")
print(f"Understaffed hours a week: {col(t, 'understaffed_hours').mean():.0f} -> {col(mga, 'understaffed_hours').mean():.0f}")
print(f"Owner tied to the till: {col(t, 'owner_cash_hours').mean():.1f} -> {col(mga, 'owner_cash_hours').mean():.1f} h a week")
print(f"Weeks ending with a legal violation: {(col(t, 'legal_violations') > 0).mean():.0%} -> {(col(mga, 'legal_violations') > 0).mean():.1%}")
""")

md(r"""
**Risk and safeguards.** The design assumes the model will sometimes be wrong and makes that harmless:

* **Validator gate.** No plan is published unless the rule checker, written in code, reports zero hard
  violations; otherwise the case goes to the manager with the exact rule and person.
* **Human approval.** Every change is a proposal; the manager approves it.
* **The LLM never writes the plan.** It reads messages and explains changes; the algorithm plans, the
  checker decides. Explanations are checked too: every number and name must come from the facts, or a
  template is used.
* **Legal caps in code.** 45-hour weeks, 11 h a day, rest days, 270 h of season overtime are hard rules.
* **Spend and rate limits.** LLM calls are cached and replayable, limited per user and per day, and the
  key never sits in the app.

What it does **not** promise: a better plan than the data allows. Some posts stay open by design (two
grounds keepers for 14 shifts), and every TRY weight is an assumption the owner should set.
""")

# ---------------------------------------------------------------- try it
md(r"""
## 8. Try it yourself

Change the knobs and run the cell. It re-runs a few weeks of today's practice and of the memetic GA with
repairs (about five seconds a week).
""")

code(r"""
SICKNESS_PER_WEEK = 1.0      # expected sick calls a week (scenario default 1.0)
SWAPS_PER_WEEK = 3.0         # expected swap requests a week (default 3.0)
LOST_SALES_TRY = 1000        # TRY per empty hour at a main post (default 1000)
GA_POPULATION = 40           # GA population (default 40)
GA_GENERATIONS = 120         # GA generations (default 120)
WEEKS = 3

import copy
from shiftplanner.business import SAMPLE_PATH
from shiftplanner.scenario import scenario_from_dict
from shiftplanner.simulator import run_method
raw = json.loads(SAMPLE_PATH.read_text(encoding="utf-8"))
raw["disruptions"]["sickness_lambda_week"] = SICKNESS_PER_WEEK
raw["disruptions"]["swap_lambda_week"] = SWAPS_PER_WEEK
for p, v in raw["weights"]["understaffed_per_hour_try"].items():
    if v == 1000:
        raw["weights"]["understaffed_per_hour_try"][p] = LOST_SALES_TRY
sc2 = scenario_from_dict(raw)
rows2 = []
for i in range(WEEKS):
    st = generate_week(sc2, seed=SEED + i)
    a = run_today_practice(st, sc2).evaluation
    b = run_method(st, sc2, method="memetic_ga", population=GA_POPULATION, max_generations=GA_GENERATIONS).evaluation
    rows2.append((SEED + i, len(st.disruptions),
                  f"{a.objective_try - a.breakdown['hard_violations']:,.0f} / {a.metrics['n_hard_violations']}",
                  f"{b.objective_try - b.breakdown['hard_violations']:,.0f} / {b.metrics['n_hard_violations']}"))
md_table(["Week seed", "Disruptions", "Today: soft TRY / violations", "Memetic GA: soft TRY / violations"], rows2)
""")

# --------------------------------------------------------------- limitations
md(r"""
## 9. When AI is not needed, and the limits of this study

* **A small fixed team does not need it.** Five or six people with the same shifts every week fit in a
  spreadsheet; the search space is tiny and the manager knows everyone's week.
* **Stable demand does not need it.** If every day needs the same people, a fixed rotation is already the
  answer; the value here comes from the demand mix, the event nights and the disruptions.
* **The language model is not needed to plan.** Reading messages is where it helps; planning is search.
* **Synthetic data.** Weeks, disruptions and messages are simulated from stated rates; real records would
  change the numbers.
* **A simplified scenario.** Breaks, wages by person, skills beyond eligibility and many real habits are
  left out.
* **Assumed weights.** Every TRY value that is not overtime or a premium is an assumption; the
  try-it-yourself cell shows how the comparison moves with one of them.
* **No real LLM measured yet.** The LLM rows use the mock until the recording run exists.
""")

md(r"""
## 10. Conclusion

A week planned by an algorithm and checked by code keeps the legal limits that the WhatsApp week breaks, and
it costs less in the club's own TRY terms. The plain GA alone was not enough to come close to the exact
reference; adding a local search that aims at the coverage gaps (a memetic GA) did. The language model's
place is at the edges: reading the messages and explaining the changes, never writing the plan, always
behind the rule checker and the manager's approval.

*MIS443 Applied AI in Business, İzmir Bakırçay University, Fall 2026. A course assignment concept, not a product.*
""")


def build() -> nbf.NotebookNode:
    nb = nbf.v4.new_notebook()
    nb.metadata["kernelspec"] = {"name": "python3", "display_name": "Python 3", "language": "python"}
    nb.metadata["language_info"] = {"name": "python"}
    nb.metadata["colab"] = {"provenance": []}
    for kind, text in CELLS:
        nb.cells.append(nbf.v4.new_markdown_cell(text) if kind == "md" else nbf.v4.new_code_cell(text))
    return nb


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--execute", action="store_true")
    args = ap.parse_args()
    nb = build()
    OUT.parent.mkdir(parents=True, exist_ok=True)
    if args.execute:
        from nbclient import NotebookClient
        t0 = time.perf_counter()
        NotebookClient(nb, timeout=900, kernel_name="python3",
                       resources={"metadata": {"path": str(OUT.parent)}}).execute()
        print(f"executed in {time.perf_counter() - t0:.1f} s")
    nbf.write(nb, OUT)
    print(f"wrote {OUT}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
