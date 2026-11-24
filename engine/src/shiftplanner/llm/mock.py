"""MockLLM: scripted, network-free responses for tests and the notebook.

Routes by the system-prompt version tag: parse prompts are answered by the
deterministic regex baseline (so the LLM+GA pipeline runs keyless), explain
prompts by a template, plan prompts by a deliberately naive heuristic plan
(that is the point of the LLM-only comparison: it breaks rules).
"""
from __future__ import annotations

import json
import re
from datetime import datetime

from ..scenario import Scenario
from .client import LLMClient, LLMResponse
from .parse_baseline import parse_baseline


class MockLLM(LLMClient):
    """Drop-in LLMClient that never touches the network."""

    def __init__(self, scripted: dict[str, str] | None = None):
        super().__init__(mode="replay")
        self.scripted = scripted or {}
        self.calls: list[list[dict]] = []

    def chat(self, messages, *, prompt_version="v1", schema=None, effort="low",
             max_tokens=0):
        self.calls.append(messages)
        for key, reply in self.scripted.items():
            if key in messages[-1]["content"]:
                return LLMResponse(reply, "mock", cached=True)
        system = messages[0]["content"] if messages else ""
        user = messages[-1]["content"]
        if "JSON object" in system and "intent" in system:
            sender = self._sender_from(user)
            sent_at = self._sent_at_from(user)
            scenario = self._scenario
            data = parse_baseline(self._message_from(user), sender, sent_at, scenario)
            return LLMResponse(json.dumps(data, ensure_ascii=False), "mock", cached=True)
        if "explanation" in system.lower() or "Facts (JSON)" in user:
            return LLMResponse(
                self._template_explanation(user), "mock", cached=True)
        if "shift plan" in system.lower() or "assignments" in system:
            return LLMResponse(json.dumps(self._naive_plan(user), ensure_ascii=False),
                               "mock", cached=True)
        return LLMResponse(json.dumps({"final_answer": "(mock)", "proposed_action": None}),
                           "mock", cached=True)

    # ------------------------------------------------------------- routing
    _scenario: Scenario | None = None

    def bind_scenario(self, scenario: Scenario) -> None:
        self._scenario = scenario

    @staticmethod
    def _grab(pattern: str, text: str) -> str:
        m = re.search(pattern, text)
        return m.group(1) if m else ""

    def _sender_from(self, user: str) -> str:
        return self._grab(r"Sender:\s*(.+)", user)

    def _sent_at_from(self, user: str) -> datetime:
        raw = self._grab(r"Sent at:\s*([0-9T:\-]+)", user)
        try:
            return datetime.fromisoformat(raw)
        except ValueError:
            return datetime(2026, 7, 13, 12, 0)

    def _message_from(self, user: str) -> str:
        m = re.search(r'Message:\s*"(.*)"\s*\n', user, re.S)
        return m.group(1) if m else user

    def _template_explanation(self, user: str) -> str:
        try:
            facts = json.loads(self._grab(r"Facts \(JSON\):\s*(\{.*)", user))
        except (json.JSONDecodeError, ValueError):
            facts = {}
        from .explain import change_line

        if "Write the English explanation." in user:
            parts = [change_line(change, "en") for change in facts.get("changes", [])[:3]]
            if not parts:
                return "The plan needs no change."
            n = len(facts.get("violations") or [])
            parts.append("The check reports no new rule violation." if not n
                         else f"{n} rule violation{'s' if n > 1 else ''} found.")
            return " ".join(parts)
        parts = [change_line(change) for change in facts.get("changes", [])[:3]]
        if parts:
            parts.append("Denetçi raporunda yeni kural ihlali yok."
                         if not facts.get("violations") else
                         f"{len(facts['violations'])} kural ihlali var.")
            return " ".join(parts)
        return "Planda değişiklik gerekmedi."

    def _naive_plan(self, user: str) -> dict:
        """LLM-only floor: everyone works mornings at their primary position
        with one shared rest day — deliberately ignores most rules."""
        assert self._scenario is not None, "call bind_scenario first"
        week_start = self._grab(r"Week starting (\d{4}-\d{2}-\d{2})", user) or "2026-07-13"
        assignments = []
        for e in self._scenario.planned_employees:
            for d in range(7):
                assignments.append({
                    "employee_id": e.id,
                    "date": f"{week_start}+{d}",
                    "shift": "OFF" if d == 6 else "MORNING",
                    "position": e.primary,
                    "overtime_h": 0,
                })
        return {"week_start": week_start, "assignments": assignments}
