"""Keyword/regex baseline parser (no AI) — the comparison floor for the
LLM message-understanding task (plan §8.7)."""
from __future__ import annotations

import re
from datetime import datetime

from ..scenario import Scenario, normalize_name
from .dates import WEEKDAY_VARIANTS, resolve_expressions

_INTENT_RULES: list[tuple[str, re.Pattern[str]]] = [
    ("swap", re.compile(r"değiş|degis|takas|yerime|benim yerime|onun yerime", re.I)),
    ("overtime_offer", re.compile(r"kalabilirim|kalırım|extra|ekstra|fazla mesai|fazladan|yazarım", re.I)),
    ("late", re.compile(r"ge[çc] kal|ge[çc]ik|biraz sonra", re.I)),
    ("leave_request", re.compile(r"izin (?:al|ver|olabilir)|iznimi|izinli olabilirmiyim|izin alabilir", re.I)),
    ("absence", re.compile(r"gelem|gelmi|gelmez|gelmedi|gelmiyor|emicem|emiyorum|emiyce?m|[çc]ıkama|rapor|hasta|gelmice?m", re.I)),
    ("availability", re.compile(r"m[üu]sait|boştayım|girebilirim|varım ben", re.I)),
]

_DATE_PATTERNS = [
    re.compile(r"\böbür gün\b", re.I),
    re.compile(r"\bertesi gün\b", re.I),
    re.compile(r"\bhaftaya\s+\w+", re.I),
    re.compile(r"\bgelecek hafta\b", re.I),
    re.compile(r"\bayın\s*\d{1,2}['’]?(?:i|si|sı|ü|u|ı)?\b", re.I),
    re.compile(r"\bbugün\b|\bbu gün\b", re.I),
    re.compile(r"\byarın\b|\byarin\b|\byrn\b", re.I),
]
for _canon in WEEKDAY_VARIANTS:
    _DATE_PATTERNS.append(re.compile(rf"\b{_canon}\b", re.I))

_SHIFT_RULES = [
    ("EVENING", re.compile(r"akşam|aksam|evening", re.I)),
    ("MORNING", re.compile(r"sabah|morning", re.I)),
    ("NIGHT", re.compile(r"gece|night", re.I)),
]

_REASON_RULES = [
    ("family", re.compile(r"annem|babam|aile|düğün|dugun|akraba|torun|eşim", re.I)),
    ("sick", re.compile(r"hasta|rapor|ateş|ateşim|hastane|doktor|kustum|zatre", re.I)),
    ("personal", re.compile(r"işler|isler|kişi|kendim|tatil|köy|okul|sınav|sinav|dişçi", re.I)),
]


def find_names(text: str, scenario: Scenario) -> list[str]:
    """Employee names mentioned in the text, in order of appearance."""
    found = []
    low = normalize_name(text)
    for e in scenario.employees:
        nm = normalize_name(e.name)
        if nm and nm in low and e.name not in found:
            found.append(e.name)
    return found


def parse_baseline(message: str, sender: str, sent_at: datetime, scenario: Scenario) -> dict:
    """Rule-based parse producing the ParsedRequest fields (best effort)."""
    intent = "other"
    for name, pattern in _INTENT_RULES:
        if pattern.search(message):
            intent = name
            break

    names = find_names(message, scenario)
    if intent == "swap":
        # "değişsek/takas" phrasings swap the sender's own shift
        subject = sender
    elif names:
        # the first name not equal to the sender is the subject, else the sender
        subject = next((n for n in names if normalize_name(n) != normalize_name(sender)), names[0])
        if normalize_name(subject) == normalize_name(sender):
            subject = sender
    else:
        subject = sender
    counterpart = None
    if intent == "swap":
        others = [n for n in names if normalize_name(n) != normalize_name(subject)]
        if others:
            counterpart = others[0]

    date_exprs: list[str] = []
    for pat in _DATE_PATTERNS:
        m = pat.search(message)
        if m and m.group(0) not in date_exprs:
            date_exprs.append(m.group(0).strip())

    shift = None
    for sh, pat in _SHIFT_RULES:
        if pat.search(message):
            shift = sh
            break

    reason = None
    for r, pat in _REASON_RULES:
        if pat.search(message):
            reason = r
            break

    resolved = resolve_expressions(date_exprs, sent_at)
    urgency = "future"
    if date_exprs and resolved and resolved[0]:
        from datetime import date as _date
        target = _date.fromisoformat(resolved[0])
        delta = (target - sent_at.date()).days
        urgency = "same_day" if delta == 0 else "next_day" if delta == 1 else "future"

    needs_clarification = intent in ("absence", "leave_request", "swap", "overtime_offer") \
        and not date_exprs

    return {
        "intent": intent,
        "employee": subject,
        "counterpart": counterpart,
        "date_expressions": date_exprs,
        "resolved_dates": resolved,
        "shift": shift,
        "reason": reason,
        "urgency": urgency,
        "confidence": 0.6 if date_exprs else 0.3,
        "needs_clarification": needs_clarification,
        "clarification_question": "Hangi gün için?" if needs_clarification else None,
    }
