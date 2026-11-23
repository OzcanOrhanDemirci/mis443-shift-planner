"""Turkish date-expression resolver (pure code, no LLM — plan §8.7).

Resolves expressions like "bugün", "yarın", "öbür gün", "cumartesi",
"haftaya salı", "ayın 18'i", "yarın akşam" to ISO dates relative to the
message timestamp and the plan week (Monday-based).
"""
from __future__ import annotations

import re
from datetime import date, datetime, timedelta

WEEKDAYS_TR = {
    "pazartesi": 0, "salı": 1, "çarşamba": 2, "perşembe": 3,
    "cuma": 4, "cumartesi": 5, "pazar": 6,
}
# common misspellings seen in chat Turkish
WEEKDAY_VARIANTS = {
    "pazartesi": "pazartesi", "pazartes": "pazartesi", "pzt": "pazartesi",
    "sali": "salı", "çarşamba": "çarşamba", "carsamba": "çarşamba", "çrş": "çarşamba",
    "perşembe": "perşembe", "persembe": "perşembe", "perfembe": "perşembe", "prş": "perşembe",
    "cuma": "cuma", "cumartesi": "cumartesi", "cmt": "cumartesi", "cts": "cumartesi",
    "pazar": "pazar", "pazr": "pazar", "pzr": "pazar",
}

_NUM_WORDS = {
    "1": 1, "2": 2, "3": 3, "4": 4, "5": 5, "6": 6, "7": 7, "8": 8, "9": 9,
    "10": 10, "11": 11, "12": 12, "13": 13, "14": 14, "15": 15, "16": 16,
    "17": 17, "18": 18, "19": 19, "20": 20, "21": 21, "22": 22, "23": 23,
    "24": 24, "25": 25, "26": 26, "27": 27, "28": 28, "29": 29, "30": 30,
    "31": 31,
}
_ORDINAL_SUFFIX = re.compile(r"\b(\d{1,2})['’]?(?:i|si|sı|ü|üü|u|ı)\b")


def _normalize(text: str) -> str:
    # Turkish dotted/dotless capitals first: str.lower() would turn "İ" into
    # "i" + a combining dot (so "CUMARTESİ" no longer matched "cumartesi")
    # and "I" into "i" instead of "ı"
    s = text.replace("İ", "i").replace("I", "ı").lower().replace("̇", "")
    return " ".join(s.split())


_FOLD = str.maketrans("ıışçğöü", "iiscgou")


def _fold(word: str) -> str:
    return word.translate(_FOLD)


def resolve_date(expression: str, sent_at: datetime) -> date | None:
    """Resolve one Turkish date expression to a concrete date."""
    s = _normalize(expression)
    today = sent_at.date()

    if "bugün" in s or "bu gün" in s:
        return today
    if "öbür gün" in s or "ertesi gün" in s:
        return today + timedelta(days=2)
    if "yarın" in s or "yarin" in s or "yrn" in s:
        return today + timedelta(days=1)

    m = _ORDINAL_SUFFIX.search(s)
    if m and ("ayın" in s or "ayin" in s):
        day = min(int(m.group(1)), 28) or 28
        candidate = today.replace(day=day)
        if candidate < today:
            candidate = (candidate + timedelta(days=32)).replace(day=day)
        return candidate

    haftaya = s.startswith("haftaya") or " haftaya" in s or "gelecek hafta" in s
    tokens = s.replace(".", " ").replace(",", " ").split()
    weekday = None
    for tok in tokens:
        if tok in WEEKDAY_VARIANTS:
            weekday = WEEKDAYS_TR[WEEKDAY_VARIANTS[tok]]
            break
        # longest names first, so "cumartesi" is tried before its prefix
        # "cuma"; compared without Turkish diacritics ("cumartesı", "carsamba")
        ft = _fold(tok)
        for canon, wd in sorted(WEEKDAYS_TR.items(), key=lambda kv: -len(kv[0])):
            fc = _fold(canon)
            if len(tok) >= 4 and (ft in fc or fc in ft):
                weekday = wd
                break
        if weekday is not None:
            break
    if weekday is None:
        return None

    # next occurrence of that weekday (today counts), optionally next week
    delta = (weekday - today.weekday()) % 7
    result = today + timedelta(days=delta)
    if haftaya:
        monday_this = today - timedelta(days=today.weekday())
        monday_next = monday_this + timedelta(days=7)
        result = monday_next + timedelta(days=weekday)
    return result


def resolve_expressions(expressions: list[str], sent_at: datetime) -> list[str | None]:
    out: list[str | None] = []
    for e in expressions:
        d = resolve_date(e, sent_at)
        out.append(d.isoformat() if d else None)
    return out
