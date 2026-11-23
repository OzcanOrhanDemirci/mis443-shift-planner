"""Summarize the recorded real-LLM replies as Markdown (replay, no key).

    engine/.venv/Scripts/python scripts/summarize_llm.py

Reads data/llm_cache, which scripts/record_llm.py fills, and prints:
  1. message understanding on the test half: keyword baseline vs the LLM
  2. the LLM-only weeks beside the memetic GA on the same weeks
  3. the recorded explanations and whether each passed the validator
  4. the recording's tokens and cost, summed from the cache files

The parse prompt was tuned on the dev half of the dataset only; the test
half is what the headline table reports. `--misses dev` lists the dev
messages the LLM got wrong (the view used for tuning). `--prune` deletes
cache files that the code no longer replays.
"""
from __future__ import annotations

import argparse
import json
import sys
from collections import Counter
from datetime import datetime
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "engine" / "src"))
sys.path.insert(0, str(ROOT / "scripts"))

from shiftplanner.evaluate import evaluate  # noqa: E402
from shiftplanner.llm.client import DEFAULT_CACHE_DIR, LLMClient, cost_usd  # noqa: E402
from shiftplanner.llm.explain import explain_facts  # noqa: E402
from shiftplanner.llm.metrics import evaluate_parse, load_dataset  # noqa: E402
from shiftplanner.llm.parse import parse_message  # noqa: E402
from shiftplanner.llm.parse_baseline import parse_baseline  # noqa: E402
from shiftplanner.rules import validate  # noqa: E402
from shiftplanner.scenario import load_scenario  # noqa: E402
from shiftplanner.simulator import generate_week  # noqa: E402
from shiftplanner.solvers import get_solver, llm_only  # noqa: E402

import record_llm  # noqa: E402

METRICS = (
    ("acc_intent", "Intent"),
    ("acc_employee", "Employee"),
    ("acc_counterpart", "Swap partner"),
    ("acc_shift", "Shift"),
    ("acc_reason", "Reason"),
    ("acc_date", "Date (after the code resolves it)"),
    ("acc_exact_match", "All fields right"),
    ("clarification_precision", "Asks the manager: precision"),
    ("clarification_recall", "Asks the manager: recall"),
)
MISS_FIELDS = ("intent", "employee", "counterpart", "shift", "reason",
               "resolved_dates", "needs_clarification")


def sent_at(rec: dict) -> datetime:
    return datetime.fromisoformat(rec["sent_at"])


def table(header: list[str], rows: list[list[str]]) -> str:
    out = ["| " + " | ".join(header) + " |", "|" + "---|" * len(header)]
    out += ["| " + " | ".join(r) + " |" for r in rows]
    return "\n".join(out)


def soft_cost(ev) -> float:
    return ev.objective_try - ev.breakdown.get("hard_violations", 0.0)


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--cache-dir", type=Path, default=DEFAULT_CACHE_DIR)
    ap.add_argument("--misses", choices=("dev",), default=None,
                    help="list the dev messages the LLM got wrong, then stop")
    ap.add_argument("--weeks", type=int, default=3, help="LLM-only weeks recorded")
    ap.add_argument("--prune", action="store_true",
                    help="delete cache files this summary did not replay")
    args = ap.parse_args()
    sys.stdout.reconfigure(encoding="utf-8")

    scenario = load_scenario()
    client = LLMClient(mode="replay", cache_dir=args.cache_dir)
    dataset = load_dataset()
    parsed: dict[str, object] = {}

    def llm_parse(rec: dict) -> dict:
        if rec["id"] not in parsed:
            parsed[rec["id"]] = parse_message(
                rec["message"], rec["sender"], sent_at(rec), scenario, client)
        return parsed[rec["id"]].to_dict()

    def baseline(rec: dict) -> dict:
        return parse_baseline(rec["message"], rec["sender"], sent_at(rec), scenario)

    def split(name: str) -> list[dict]:
        return [r for r in dataset if r["split"] == name]

    if args.misses:
        recs = split(args.misses)
        print(f"{args.misses} split, {len(recs)} messages; LLM misses:")
        for r in recs:
            p, g = llm_parse(r), r["gold"]
            bad = [f for f in MISS_FIELDS if (p.get(f) or None) != (g.get(f) or None)
                   and not (f == "resolved_dates"
                            and (p.get(f) or [None])[0] == (g.get(f) or [None])[0])]
            if bad:
                print(f"- {r['id']} [{r['kind']}] {r['message']!r} ({r['sender']}, "
                      f"{r['sent_at']}): " + "; ".join(
                          f"{f}: got {p.get(f)!r} want {g.get(f)!r}" for f in bad)
                      + f" | wrote dates {p.get('date_expressions')!r}"
                      + f" (gold {g.get('date_expressions')!r})"
                      + f" | source {p.get('parse_source')}")
        m = evaluate_parse(recs, llm_parse)
        print("\n" + ", ".join(f"{k} {m[k]:.1%}" for k, _ in METRICS))
        return 0

    # ------------------------------------------------ 1. message understanding
    print("## Understanding a message: keyword baseline vs the real LLM\n")
    models = Counter(json.loads(p.read_text(encoding="utf-8"))["model"]
                     for p in args.cache_dir.glob("*.json"))
    print(f"Model: {', '.join(sorted(models)) or 'none recorded'}. The prompt was tuned "
          "on the dev half of the labeled messages only; the test half was "
          "measured once, after the prompt was final.\n")
    for name, title in (("test", "Test half (the reported result)"),
                        ("dev", "Dev half (used for tuning)")):
        recs = split(name)
        base, real = evaluate_parse(recs, baseline), evaluate_parse(recs, llm_parse)
        print(f"**{title}, {len(recs)} messages**\n")
        print(table(["Metric", "Keyword baseline", "LLM"],
                    [[label, f"{base[k]:.1%}", f"{real[k]:.1%}"] for k, label in METRICS]))
        print()
    fallbacks = sum(p.parse_source != "llm" for p in parsed.values())
    print(f"Replies that fell back to the baseline (not recorded or unreadable): "
          f"{fallbacks} of {len(parsed)}.\n")

    # ------------------------------------------------------- 2. LLM-only weeks
    print("## LLM-only planning beside the memetic GA\n")
    rows = []
    for w in range(args.weeks):
        seed = record_llm.PLAN_SEED + w
        state = generate_week(scenario, seed=seed)
        plan, info = llm_only.solve(state.ctx, scenario, seed=seed, llm=client)
        violations = validate(plan, state.ctx, scenario)
        ev = evaluate(plan, state.ctx, scenario, collect_violations=False)
        ga_plan, _ = get_solver("memetic_ga").solve(state.ctx, scenario, seed=seed)
        ga_violations = validate(ga_plan, state.ctx, scenario)
        ga_ev = evaluate(ga_plan, state.ctx, scenario, collect_violations=False)
        by_rule = Counter(v.rule for v in violations)
        rows.append([
            f"{w + 1} ({state.ctx.week_start.isoformat()})", info.status,
            str(len(violations)),
            ", ".join(f"{r} x{n}" for r, n in sorted(by_rule.items(),
                                                     key=lambda kv: (-kv[1], kv[0]))) or "-",
            f"{soft_cost(ev):,.0f}", str(len(ga_violations)), f"{soft_cost(ga_ev):,.0f}"])
    print(table(["Week", "LLM status", "LLM hard violations", "By rule",
                 "LLM soft cost (TRY)", "GA hard violations", "GA soft cost (TRY)"], rows))
    print("\nThe LLM's plan is scored as returned, with no repair.\n")

    # --------------------------------------------------------- 3. explanations
    print("## Explanations\n")
    rows = []
    for k in range(record_llm.N_EXPLAIN):
        res = explain_facts(record_llm.sample_facts(scenario, k), scenario, client)
        verdict = ("not recorded" if res.source != "llm" and not res.used_template_fallback
                   else "failed, template used" if res.used_template_fallback else "passed")
        rows.append([str(k + 1), verdict, res.text.replace("\n", " ").replace("|", "/")])
    print(table(["#", "Validator", "Text shown to the manager"], rows))
    print()

    # ------------------------------------------------------------ 4. recording
    print("## The recording\n")
    per: dict[str, list[int]] = {}
    unused = []
    for path in sorted(args.cache_dir.glob("*.json")):
        if path.name not in client.replayed:
            unused.append(path)
            continue
        d = json.loads(path.read_text(encoding="utf-8"))
        row = per.setdefault(f"{d['prompt_version']} (effort {d['effort']})", [0, 0, 0])
        row[0] += 1
        row[1] += d.get("input_tokens", 0)
        row[2] += d.get("output_tokens", 0)
    rows = [[k, str(v[0]), f"{v[1]:,}", f"{v[2]:,}", f"${cost_usd(v[1], v[2]):.4f}"]
            for k, v in sorted(per.items())]
    tot = [sum(v[i] for v in per.values()) for i in range(3)]
    rows.append(["**Total**", str(tot[0]), f"{tot[1]:,}", f"{tot[2]:,}",
                 f"${cost_usd(tot[1], tot[2]):.4f}"])
    print(table(["Prompt", "Replies", "Input tokens", "Output tokens", "Cost"], rows))
    print("\nTokens are the API's own usage figures; output includes the "
          "model's thinking.")
    if unused:
        if args.prune:
            for path in unused:
                path.unlink()
            print(f"\nDeleted {len(unused)} cache files that are no longer replayed.")
        else:
            print(f"\n{len(unused)} cache files are no longer replayed "
                  "(`--prune` deletes them).")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
