"""Record real LLM replies into data/llm_cache for keyless replay.

Run once with an Anthropic API key:
    engine/.venv/Scripts/python scripts/record_llm.py          (dry run)
    engine/.venv/Scripts/python scripts/record_llm.py --yes    (records)

The key is read from the ANTHROPIC_API_KEY environment variable, or from
the `.env` file given with --env-file (default: the repository root's .env,
if it exists). It is never printed. The model is claude-haiku-5-5 unless
LLM_MODEL or --model says otherwise.

Without --yes nothing is called: the script prints how many calls it would
make. A rerun skips every reply that is already recorded, so an interrupted
run can simply be started again. At the end it prints the calls made, the
input and output tokens the API reported, and their cost.
"""
from __future__ import annotations

import argparse
import os
import sys
from datetime import datetime, time, timedelta
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "engine" / "src"))

from shiftplanner.llm.client import (  # noqa: E402
    PRICE_INPUT_PER_MTOK, PRICE_OUTPUT_PER_MTOK, LLMClient, count_cache_files,
)
from shiftplanner.llm.explain import build_repair_facts, explain_facts  # noqa: E402
from shiftplanner.llm.metrics import load_dataset  # noqa: E402
from shiftplanner.llm.parse import parse_message  # noqa: E402
from shiftplanner.scenario import load_scenario  # noqa: E402
from shiftplanner.simulator import generate_week  # noqa: E402
from shiftplanner.repair import repair_for_event  # noqa: E402
from shiftplanner.solvers import get_solver, llm_only  # noqa: E402

N_EXPLAIN = 5
PLAN_SEED = 101  # the LLM-only weeks are generate_week(seed=PLAN_SEED + w)
WALK_SEED = 10_000  # the week the notebook walks one message through
PARTS = ("parse", "plan", "explain", "walk")
KEY_VAR = "ANTHROPIC_API_KEY"
# errors that will repeat on every call: stop instead of failing 128 times
FATAL_REASONS = ("auth", "config")


def read_env_file(path: Path, name: str) -> str | None:
    """The value of `name` in a KEY=VALUE file, or None."""
    for raw in path.read_text(encoding="utf-8-sig").splitlines():
        line = raw.strip()
        if not line or line.startswith("#") or "=" not in line:
            continue
        key, _, value = line.partition("=")
        if key.strip().removeprefix("export ").strip() == name:
            value = value.strip()
            if len(value) >= 2 and value[0] == value[-1] and value[0] in "\"'":
                value = value[1:-1]
            return value or None
    return None


def find_key(env_file: Path | None) -> tuple[str | None, str]:
    """The API key and where it came from (the key itself is never shown)."""
    if os.environ.get(KEY_VAR):
        return os.environ[KEY_VAR], "the environment"
    if env_file is not None and env_file.is_file():
        key = read_env_file(env_file, KEY_VAR)
        if key:
            return key, str(env_file)
    return None, ""


def sample_facts(scenario, k: int) -> dict:
    """Facts in the shape `build_repair_facts` produces, different for each k
    so that each explanation is a recording of its own."""
    staff = scenario.planned_employees
    first, second = staff[k % len(staff)], staff[(k + 7) % len(staff)]
    day = 2 + k
    pos1 = first.primary or first.positions[0]
    pos2 = second.primary or second.positions[0]
    changes = [{"employee": first.name, "day": day, "from": f"MORNING/{pos1}", "to": "OFF"}]
    if k % 2:
        changes.append({"employee": second.name, "day": day,
                        "from": "OFF", "to": f"MORNING/{pos1}"})
    if k >= 3:
        changes.append({"employee": second.name, "day": day + 1,
                        "from": f"EVENING/{pos2}", "to": "OFF"})
    return {"changes": changes, "n_changed": len(changes), "violations": [],
            "overtime_try_delta": None}


def walkthrough(scenario, client) -> dict:
    """One message from start to finish, on the week the notebook shows.

    The memetic GA plans week WALK_SEED; the week's first absence message is
    read by the LLM, the minimum-change repair answers it, the rule checker
    gates the result and the LLM explains the change. The same steps run in
    the service when a manager pastes a message. Returns what each step
    produced."""
    state = generate_week(scenario, seed=WALK_SEED)
    plan, _ = get_solver("memetic_ga").solve(state.ctx, scenario, seed=WALK_SEED)
    ev = next(e for e in state.disruptions if e.kind in ("sickness", "personal"))
    sent = datetime.combine(
        state.ctx.week_start + timedelta(days=ev.arrive_day), time(ev.arrive_hour))
    parsed = parse_message(ev.message, ev.employee, sent, scenario, client)
    outcome = repair_for_event(plan, state.ctx, scenario, ev, seed=1,
                               hot_days=state.hot_days)
    explanation = explain_facts(build_repair_facts(outcome, scenario), scenario, client)
    return {"event": ev, "sent_at": sent, "parsed": parsed, "outcome": outcome,
            "explanation": explanation}


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--yes", action="store_true", help="record (without it: dry run)")
    ap.add_argument("--weeks", type=int, default=3, help="LLM-only weeks to record")
    ap.add_argument("--env-file", type=Path, default=None,
                    help="file with ANTHROPIC_API_KEY=... (default: .env in the repository root)")
    ap.add_argument("--model", default=None, help="model id (default: LLM_MODEL or claude-haiku-5-5)")
    ap.add_argument("--parts", default=",".join(PARTS),
                    help="what to record, comma separated: parse, plan, explain, walk "
                         "(walk: the notebook's one-message walkthrough, 2 calls)")
    ap.add_argument("--split", choices=("all", "dev", "test"), default="all",
                    help="which half of the labeled messages to parse")
    ap.add_argument("--cache-dir", type=Path, default=None,
                    help="where the replies are written (default: data/llm_cache)")
    args = ap.parse_args()

    env_file = args.env_file if args.env_file is not None else ROOT / ".env"
    if args.env_file is not None and not env_file.is_file():
        print(f"--env-file {env_file} does not exist.")
        return 2
    key, key_source = find_key(env_file)

    parts = [x.strip() for x in args.parts.split(",") if x.strip()]
    if not parts or set(parts) - set(PARTS):
        print(f"--parts takes a comma separated list of: {', '.join(PARTS)}")
        return 2
    scenario = load_scenario()
    dataset = [r for r in load_dataset()
               if "parse" in parts and args.split in ("all", r["split"])]
    n_parse = len(dataset)
    n_plan = args.weeks if "plan" in parts else 0
    n_explain = N_EXPLAIN if "explain" in parts else 0
    n_walk = 2 if "walk" in parts else 0
    total = n_parse + n_plan + n_explain + n_walk
    est_tokens = total * 2600  # rough: ~2.1k in + ~0.5k out per call
    est_cost = total * (2100 * PRICE_INPUT_PER_MTOK + 500 * PRICE_OUTPUT_PER_MTOK) / 1e6

    client = LLMClient(mode="record", api_key=key, model=args.model,
                       cache_dir=args.cache_dir)
    print(f"{total} LLM calls planned "
          f"({n_parse} parse, {n_plan} plan, {n_explain} explain, {n_walk} walkthrough), "
          f"roughly {est_tokens:,} tokens, about ${est_cost:.2f}.")
    print(f"Model: {client.model}. Cache: {client.cache_dir} "
          f"({count_cache_files(client.cache_dir)} replies recorded so far; "
          "those are skipped).")
    print(f"API key: found in {key_source}." if key else
          f"API key: not found (set {KEY_VAR} or put it in {env_file}).")
    if not args.yes:
        print("Dry run, nothing was called. Re-run with --yes to record.")
        return 0
    if not key:
        print("Cannot record without a key.")
        return 2

    ok = 0
    failures: list[str] = []

    def failed(label: str, detail: str) -> bool:
        """Note a failure; True when it will repeat and the run must stop."""
        failures.append(label)
        print(f"  {label}: {detail}")
        err = client.last_error
        return err is not None and err.reason in FATAL_REASONS

    def run() -> None:
        nonlocal ok
        for i, rec in enumerate(dataset):
            client.last_error = None
            pr = parse_message(
                rec["message"], rec["sender"],
                datetime.fromisoformat(rec["sent_at"]), scenario, client)
            if pr.parse_source == "llm":
                ok += 1
            elif failed(f"parse {rec['id']}", str(client.last_error or "unreadable reply")):
                return
            if (i + 1) % 20 == 0 or i + 1 == n_parse:
                print(f"  parse {i + 1}/{n_parse}")

        for w in range(n_plan):
            client.last_error = None
            state = generate_week(scenario, seed=PLAN_SEED + w)
            _, info = llm_only.solve(state.ctx, scenario, seed=PLAN_SEED + w, llm=client)
            print(f"  plan week {w + 1}: status={info.status}")
            if info.status in ("ok", "empty"):
                ok += 1
            elif failed(f"plan week {w + 1}",
                        (info.extra or {}).get("detail") or info.status):
                return

        for k in range(n_explain):
            client.last_error = None
            explain_facts(sample_facts(scenario, k), scenario, client)
            if client.last_error is None:
                ok += 1  # recorded, whether or not the text passed validation
            elif failed(f"explain {k + 1}", str(client.last_error)):
                return

        if n_walk:
            client.last_error = None
            walk = walkthrough(scenario, client)
            print(f"  walkthrough: message read by {walk['parsed'].parse_source}, "
                  f"explanation from {walk['explanation'].source}")
            if client.last_error is None and walk["parsed"].parse_source == "llm":
                ok += n_walk
            else:
                failed("walkthrough", str(client.last_error or "unreadable reply"))

    try:
        run()
    except KeyboardInterrupt:
        print("Interrupted; what was recorded stays, a rerun continues from here.")

    stopped = len(failures) and client.last_error is not None \
        and client.last_error.reason in FATAL_REASONS
    if stopped:
        print("Stopped: this error would repeat on every call.")
    print(f"Done: {ok} replies available, {len(failures)} failed. "
          f"Cache files: {count_cache_files(client.cache_dir)}.")
    print(f"API calls made: {client.n_calls}. "
          f"Input tokens: {client.input_tokens:,}. "
          f"Output tokens: {client.output_tokens:,}. "
          f"Cost: ${client.cost_usd:.4f} "
          f"(${PRICE_INPUT_PER_MTOK:.2f} in / ${PRICE_OUTPUT_PER_MTOK:.2f} out per million tokens).")
    return 0 if not failures else 1


if __name__ == "__main__":
    raise SystemExit(main())
