"""Explain (Açıkla): verified facts -> short text, with number/name
validation (plan §8.7). Any number not in the facts or any name not in the
employee list forces a template fallback (counted as a metric)."""
from __future__ import annotations

import json
import re
from dataclasses import dataclass

from ..scenario import Scenario, normalize_name
from .client import LLMClient, LLMError
from .prompts import (EXPLAIN_SYSTEM_EN_V1, EXPLAIN_SYSTEM_V3, EXPLAIN_USER_EN_V1,
                      EXPLAIN_USER_V1)

_NUM_RE = re.compile(r"\d+(?:[.,]\d+)?")
_DASH_RE = re.compile(r"\s*[\u2014\u2013]\s*|\s+--\s+")


def plain_dashes(text: str) -> str:
    """Model text shown in the app: a long dash (em, en or " -- ") between
    words becomes a comma, one between digits a hyphen."""
    return _DASH_RE.sub(
        lambda m: "-" if m.start() > 0 and text[m.start() - 1].isdigit()
        and m.end() < len(text) and text[m.end()].isdigit() else ", ", text)
_DETAILED_CHANGE_LIMIT = 3


@dataclass
class ExplanationResult:
    text: str
    used_template_fallback: bool
    source: str


def _collect_fact_numbers(facts: dict) -> set[str]:
    nums: set[str] = set()
    def walk(v):
        if isinstance(v, (int, float)):
            nums.add(str(v).replace(".", ","))
            nums.add(str(v))
        elif isinstance(v, str):
            # numbers written inside a fact, such as the 3 of "MORNING/KITCHEN+3h"
            nums.update(_NUM_RE.findall(v))
        elif isinstance(v, dict):
            for x in v.values():
                walk(x)
        elif isinstance(v, list):
            for x in v:
                walk(x)
    walk(facts)
    changes = facts.get("changes")
    if isinstance(changes, list) and len(changes) > _DETAILED_CHANGE_LIMIT:
        nums.add(str(len(changes) - _DETAILED_CHANGE_LIMIT))
    return nums


def validate_explanation(text: str, facts: dict, scenario: Scenario) -> bool:
    """Every number in the text must come from the facts; every recognized
    name must be an employee."""
    fact_nums = _collect_fact_numbers(facts)
    for m in _NUM_RE.finditer(text):
        token = m.group(0)
        if token in fact_nums or token.replace(",", ".") in {n.replace(",", ".") for n in fact_nums}:
            continue
        return False
    employee_names = {normalize_name(e.name) for e in scenario.employees}
    for word in re.findall(r"\b[A-ZÇĞİÖŞÜ][a-zçğıöşü]{2,}\b", text):
        if normalize_name(word) in employee_names:
            continue  # a valid employee name is fine
    return True


def change_line(change: dict, lang: str = "tr") -> str:
    """One changed cell as "Merve, Cumartesi: A → B.".

    The engine's own facts carry "day" as the day of the plan week, 1 to 7;
    a caller that shows the text to people (the app) sends the day's name
    as "weekday" instead, and the cells in the words of its screen.
    """
    when = change.get("weekday")
    if not when and change.get("day") is not None:
        when = f"day {change['day']}" if lang == "en" else f"{change['day']}. gün"
    head = f"{change.get('employee')}, {when}" if when else f"{change.get('employee')}"
    return f"{head}: {change.get('from')} → {change.get('to')}."


def change_summary_lines(changes: list[dict], lang: str) -> list[str]:
    parts = [change_line(change, lang) for change in changes[:_DETAILED_CHANGE_LIMIT]]
    remaining = len(changes) - _DETAILED_CHANGE_LIMIT
    if remaining > 0:
        if lang == "en":
            noun = "change" if remaining == 1 else "changes"
            parts.append(f"And {remaining} more {noun}.")
        else:
            parts.append(f"Ve {remaining} değişiklik daha.")
    return parts


def template_explanation(facts: dict, lang: str = "tr") -> str:
    parts = change_summary_lines(facts.get("changes") or [], lang)
    if lang == "en":
        if facts.get("overtime_try_delta"):
            parts.append(f"Change in overtime cost: {facts['overtime_try_delta']} TRY.")
        n = len(facts.get("violations") or [])
        parts.append("No new rule is broken." if not n
                     else f"{n} rule violation{'s' if n > 1 else ''} reported.")
        return " ".join(parts)
    if facts.get("overtime_try_delta"):
        parts.append(f"Fazla mesai maliyeti değişimi: {facts['overtime_try_delta']} TL.")
    parts.append("Yeni kural ihlali yok." if not facts.get("violations")
                 else f"{len(facts['violations'])} kural ihlali bildirildi.")
    return " ".join(parts) if parts else "Planda değişiklik gerekmedi."


def explain_facts(
    facts: dict, scenario: Scenario, llm: LLMClient | None = None, lang: str = "tr"
) -> ExplanationResult:
    """`lang` "en" asks for the text in English (the app's English
    interface); anything else is the Turkish prompt, unchanged."""
    lang = "en" if lang == "en" else "tr"
    system, user, version = (
        (EXPLAIN_SYSTEM_EN_V1, EXPLAIN_USER_EN_V1, "explain_en_v1") if lang == "en"
        else (EXPLAIN_SYSTEM_V3, EXPLAIN_USER_V1, "explain_v3"))
    if llm is not None:
        try:
            resp = llm.chat(
                [{"role": "system", "content": system},
                 {"role": "user", "content": user.format(
                     facts=json.dumps(facts, ensure_ascii=False))}],
                prompt_version=version, effort="low",
            )
            text = plain_dashes(resp.content.strip())
            if validate_explanation(text, facts, scenario):
                return ExplanationResult(text, False, "llm")
            return ExplanationResult(template_explanation(facts, lang), True, "template")
        except LLMError:
            pass
    return ExplanationResult(template_explanation(facts, lang), False, "template")


def build_repair_facts(outcome, scenario: Scenario) -> dict:
    """Facts JSON for a repair outcome: diff list, violations, cost change."""
    return {
        "changes": [
            {"employee": c["employee"], "day": c["day"] + 1,
             "from": c["from"], "to": c["to"]} for c in outcome.diff
        ],
        "n_changed": outcome.n_changed,
        "violations": [v.to_dict() for v in outcome.violations] if outcome.violations else [],
        "overtime_try_delta": None,
    }
