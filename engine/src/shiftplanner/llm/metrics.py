"""Parse-quality metrics for the labeled message dataset (plan §8.7)."""
from __future__ import annotations

import json
from pathlib import Path
from typing import Callable

DEFAULT_PATH = Path(__file__).resolve().parents[4] / "data" / "messages_labeled.jsonl"


def load_dataset(path: str | Path | None = None) -> list[dict]:
    p = Path(path) if path else DEFAULT_PATH
    return [json.loads(line) for line in p.read_text(encoding="utf-8").splitlines() if line.strip()]


def _dates_match(pred: list[str] | None, gold: list[str] | None) -> bool:
    """The first date decides. "No date" is an empty list or an expression
    the resolver could not read, on either side."""
    first_pred = pred[0] if pred else None
    first_gold = gold[0] if gold else None
    return first_pred == first_gold


def evaluate_parse(
    records: list[dict],
    parse_fn: Callable[[dict], dict],
) -> dict:
    """parse_fn(record) -> ParsedRequest.to_dict()."""
    fields = ("intent", "employee", "counterpart", "shift", "reason")
    hits = {f: 0 for f in fields}
    date_hits = exact = 0
    clar_tp = clar_fp = clar_fn = 0
    per_field_totals = {f: 0 for f in fields}

    for rec in records:
        gold = rec["gold"]
        pred = parse_fn(rec)
        for f in fields:
            g = gold.get(f)
            if g is None and pred.get(f) is None:
                hits[f] += 1
                per_field_totals[f] += 1
            elif g is not None and pred.get(f) == g:
                hits[f] += 1
                per_field_totals[f] += 1
            elif g is not None:
                per_field_totals[f] += 1
        if _dates_match(pred.get("resolved_dates"), gold.get("resolved_dates")):
            date_hits += 1
        exact += int(
            all(pred.get(f) == gold.get(f) for f in fields)
            and _dates_match(pred.get("resolved_dates"), gold.get("resolved_dates"))
            and bool(pred.get("needs_clarification")) == bool(gold.get("needs_clarification"))
        )
        p_clar, g_clar = bool(pred.get("needs_clarification")), bool(gold.get("needs_clarification"))
        if p_clar and g_clar:
            clar_tp += 1
        elif p_clar and not g_clar:
            clar_fp += 1
        elif g_clar and not p_clar:
            clar_fn += 1

    n = len(records)
    out = {"n": n}
    for f in fields:
        out[f"acc_{f}"] = hits[f] / max(1, per_field_totals[f])
    out["acc_date"] = date_hits / max(1, n)
    out["acc_exact_match"] = exact / max(1, n)
    prec = clar_tp / max(1, clar_tp + clar_fp)
    rec = clar_tp / max(1, clar_tp + clar_fn)
    out["clarification_precision"] = prec
    out["clarification_recall"] = rec
    return out
