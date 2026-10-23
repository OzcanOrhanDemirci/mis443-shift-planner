"""Record live LLM responses into data/llm_cache for keyless replay.

Özcan runs this ONCE with his own key:
    set LLM_BASE_URL=... LLM_API_KEY=... LLM_MODEL=...
    engine/.venv/Scripts/python scripts/record_llm.py --yes

Prints the estimated call count and token cost first; refuses without --yes.
"""
from __future__ import annotations

import argparse
import sys
from datetime import datetime
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "engine" / "src"))

from shiftplanner.llm.client import LLMClient  # noqa: E402
from shiftplanner.llm.explain import explain_facts  # noqa: E402
from shiftplanner.llm.metrics import load_dataset  # noqa: E402
from shiftplanner.llm.parse import parse_message  # noqa: E402
from shiftplanner.scenario import load_scenario  # noqa: E402
from shiftplanner.simulator import generate_week  # noqa: E402
from shiftplanner.solvers import llm_only  # noqa: E402


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--yes", action="store_true", help="actually run (else dry-run estimate)")
    ap.add_argument("--weeks", type=int, default=3, help="llm-only weeks to record")
    args = ap.parse_args()

    scenario = load_scenario()
    dataset = load_dataset()
    n_parse = len(dataset)
    n_plan = args.weeks
    n_explain = 5
    total = n_parse + n_plan + n_explain
    est_tokens = total * 2600  # rough: ~2.1k in + ~0.5k out per call

    print(f"About to make {total} LLM calls "
          f"({n_parse} parse, {n_plan} plan, {n_explain} explain), "
          f"estimated ~{est_tokens:,} tokens total.")
    print("Model/endpoint come from LLM_BASE_URL / LLM_MODEL env vars.")
    if not args.yes:
        print("Dry run. Re-run with --yes to record.")
        return 0

    client = LLMClient(mode="record")
    print(f"Recording with model={client.model} -> {client.cache_dir}")

    ok = fail = 0
    for i, rec in enumerate(dataset):
        try:
            parse_message(
                rec["message"], rec["sender"],
                datetime.fromisoformat(rec["sent_at"]), scenario, client)
            ok += 1
        except Exception as exc:  # noqa: BLE001 - report and continue
            fail += 1
            print(f"  parse {rec['id']}: {exc}")
        if (i + 1) % 20 == 0:
            print(f"  parse {i + 1}/{n_parse}")

    for w in range(args.weeks):
        state = generate_week(scenario, seed=101 + w)
        try:
            _, info = llm_only.solve(state.ctx, scenario, seed=101 + w, llm=client)
            print(f"  plan week {w + 1}: status={info.status}")
            ok += 1
        except Exception as exc:  # noqa: BLE001
            fail += 1
            print(f"  plan week {w + 1}: {exc}")

    sample_facts = {
        "changes": [{"employee": "Can", "day": 6, "from": "MORNING/FLOOR_MID",
                     "to": "OFF"}],
        "n_changed": 1, "violations": [],
    }
    for k in range(n_explain):
        try:
            explain_facts(sample_facts, scenario, client)
            ok += 1
        except Exception as exc:  # noqa: BLE001
            fail += 1
            print(f"  explain {k + 1}: {exc}")

    print(f"Done: {ok} recorded, {fail} failed. "
          f"Cache files: {len(list(client.cache_dir.glob('*.json')))}")
    return 0 if fail == 0 else 1


if __name__ == "__main__":
    raise SystemExit(main())
