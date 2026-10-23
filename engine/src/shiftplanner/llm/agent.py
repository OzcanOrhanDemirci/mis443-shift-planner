"""Tool-using agent loop for the manager chat (plan §8.7).

Max 6 tool steps; the agent proposes actions but never mutates the plan.
"""
from __future__ import annotations

import json
from dataclasses import dataclass, field

from .client import LLMClient, LLMError
from .prompts import AGENT_SYSTEM_V1
from .tools import TOOLS, AgentContext

MAX_STEPS = 6


@dataclass
class AgentReply:
    answer: str
    proposed_action: dict | None
    tool_trace: list[dict] = field(default_factory=dict)


def run_agent(
    question: str, ac: AgentContext, llm: LLMClient, max_steps: int = MAX_STEPS
) -> AgentReply:
    messages = [
        {"role": "system", "content": AGENT_SYSTEM_V1},
        {"role": "user", "content": question},
    ]
    trace: list[dict] = []
    for _ in range(max_steps):
        try:
            resp = llm.chat(messages, prompt_version="agent_v1", json_mode=True)
            data = json.loads(resp.content)
        except (LLMError, json.JSONDecodeError, ValueError):
            return AgentReply(
                "Asistan şu an kullanılamıyor (LLM yanıtını çözümleyemedi).",
                None, trace)
        tool = data.get("tool")
        if not tool:
            return AgentReply(str(data.get("final_answer") or ""), data.get("proposed_action"), trace)
        fn = TOOLS.get(tool)
        if fn is None:
            messages.append({"role": "user", "content":
                             json.dumps({"error": f"unknown tool {tool}"})})
            continue
        args = data.get("tool_args") or {}
        try:
            result = fn(ac, **args)
        except TypeError as exc:
            result = {"error": str(exc)}
        trace.append({"tool": tool, "args": args, "result": result})
        messages.append({"role": "user", "content": json.dumps(result, ensure_ascii=False)})
    return AgentReply(
        "Araç adımı sınırına ulaşıldı; işlemi yönetici olarak sürdürün.",
        None, trace)
