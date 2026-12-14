"""Understand (Anla): message -> structured ParsedRequest (plan §8.7).

The LLM extracts intent/employee/date-expressions; code resolves the dates
(`dates.py`), validates the name against the employee list and produces the
clarification question when confidence is low.
"""
from __future__ import annotations

import json
import re
from dataclasses import dataclass, field, asdict
from datetime import datetime, timedelta

from ..scenario import Scenario, normalize_name
from .client import LLMClient, LLMError
from .dates import resolve_expressions
from .explain import plain_dashes
from .parse_baseline import parse_baseline
from .prompts import PARSE_SCHEMA, PARSE_SYSTEM_EN_NOTE, PARSE_SYSTEM_V2, PARSE_USER_V2

INTENTS = ("absence", "leave_request", "swap", "availability",
           "overtime_offer", "late", "other")


@dataclass
class ParsedRequest:
    intent: str
    employee: str | None
    counterpart: str | None
    date_expressions: list[str]
    resolved_dates: list[str | None]
    shift: str | None
    reason: str | None
    urgency: str
    confidence: float
    needs_clarification: bool
    clarification_question: str | None
    raw_text: str = ""
    parse_source: str = "llm"

    def to_dict(self) -> dict:
        return asdict(self)


def _extract_json(content: str) -> dict:
    """Parse the first JSON object in an LLM reply (tolerates code fences)."""
    text = content.strip()
    text = re.sub(r"^```(?:json)?|```$", "", text, flags=re.MULTILINE).strip()
    try:
        return json.loads(text)
    except json.JSONDecodeError:
        start = text.find("{")
        end = text.rfind("}")
        if start >= 0 and end > start:
            return json.loads(text[start:end + 1])
        raise


def parse_message(
    message: str,
    sender: str,
    sent_at: datetime,
    scenario: Scenario,
    llm: LLMClient | None = None,
    lang: str = "tr",
) -> ParsedRequest:
    """`lang` "en" only changes the language of the clarification question
    (the app's English interface); the reading itself is the same."""
    names = ", ".join(e.name for e in scenario.employees)
    system = PARSE_SYSTEM_V2.format(sender=sender, names=names)
    if lang == "en":
        system += PARSE_SYSTEM_EN_NOTE
    user = PARSE_USER_V2.format(
        sender=sender, sent_at=sent_at.isoformat(),
        week_start=(sent_at.date() - timedelta(days=sent_at.weekday())).isoformat(),
        message=message,
    )
    source = "llm"
    from_mock = False
    if llm is not None:
        from .mock import MockLLM
        if isinstance(llm, MockLLM) and llm._scenario is None:
            llm.bind_scenario(scenario)
        try:
            resp = llm.chat(
                [{"role": "system", "content": system}, {"role": "user", "content": user}],
                prompt_version="parse_v2", schema=PARSE_SCHEMA,
                effort="low",  # one short message, a fixed set of fields
            )
            from_mock = resp.model == "mock"
            data = _extract_json(resp.content)
            if not isinstance(data, dict):
                raise ValueError("reply is not a JSON object")
        except (LLMError, json.JSONDecodeError, ValueError):
            data = parse_baseline(message, sender, sent_at, scenario)
            source = "baseline_fallback"
    else:
        data = parse_baseline(message, sender, sent_at, scenario)
        source = "baseline"

    employee = data.get("employee")
    if employee is not None and scenario.employee_by_name(str(employee)) is None:
        employee = None  # unknown name -> clarify (plan §8.7)
    counterpart = data.get("counterpart")
    if counterpart is not None and scenario.employee_by_name(str(counterpart)) is None:
        counterpart = None

    date_exprs = [str(x) for x in (data.get("date_expressions") or [])]
    resolved = resolve_expressions(date_exprs, sent_at)

    intent = data.get("intent") if data.get("intent") in INTENTS else "other"
    shift = data.get("shift")
    if shift not in ("MORNING", "EVENING", "NIGHT", "ALL", None):
        shift = None
    confidence = float(data.get("confidence") or 0.0)
    needs_clarification = bool(data.get("needs_clarification")) or employee is None

    # a request that needs a day, and none that the code could turn into a date
    if intent in ("absence", "leave_request", "swap", "overtime_offer") and not any(resolved):
        needs_clarification = True

    question = data.get("clarification_question")
    if question:
        question = plain_dashes(question)
    if lang == "en" and (source != "llm" or from_mock):
        question = None  # the keyword baseline words its question in Turkish
    if needs_clarification and not question and lang == "en":
        if employee is None:
            question = "Who is this about?"
        elif not any(resolved):
            question = "Which day is this for?"
        else:
            question = "Can you make the request clearer?"
    if needs_clarification and not question:
        if employee is None:
            question = "Kim için olduğunu netleştirebilir misiniz?"
        elif not any(resolved):
            question = "Hangi gün için?"
        else:
            question = "Talebi netleştirebilir misiniz?"

    urgency = data.get("urgency")
    if urgency not in ("same_day", "next_day", "future"):
        first = next((r for r in resolved if r), None)
        if first:
            from datetime import date as _d
            delta = (_d.fromisoformat(first) - sent_at.date()).days
            urgency = "same_day" if delta == 0 else "next_day" if delta == 1 else "future"
        else:
            urgency = "future"

    return ParsedRequest(
        intent=intent,
        employee=employee,
        counterpart=counterpart,
        date_expressions=date_exprs,
        resolved_dates=resolved,
        shift=shift,
        reason=data.get("reason") if data.get("reason") in
        ("sick", "family", "personal", "other", None) else "other",
        urgency=urgency,
        confidence=confidence,
        needs_clarification=needs_clarification,
        clarification_question=question,
        raw_text=message,
        parse_source=source,
    )
