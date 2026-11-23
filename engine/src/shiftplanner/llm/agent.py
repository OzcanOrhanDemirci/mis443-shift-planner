"""Tool-using agent loop for the manager chat (plan §8.7).

Max 6 tool steps; the agent proposes actions but never mutates the plan.
Each model turn is one JSON object (structured outputs) that either names a
tool to run or gives the final answer.
"""
from __future__ import annotations

import inspect
import json
from dataclasses import dataclass, field
from datetime import date, timedelta

from .client import LLMClient, LLMError
from .prompts import AGENT_SCHEMA, AGENT_SYSTEM_V2
from .tools import TOOLS, AgentContext

MAX_STEPS = 6


@dataclass
class AgentReply:
    answer: str
    proposed_action: dict | None
    tool_trace: list[dict] = field(default_factory=dict)


def _call_tool(fn, ac: AgentContext, raw_args: dict) -> tuple[dict, dict]:
    """Run a tool with the arguments it takes: the reply schema carries every
    possible argument and leaves the unused ones null."""
    accepted = set(inspect.signature(fn).parameters) - {"ac"}
    args = {k: v for k, v in raw_args.items() if k in accepted and v is not None}
    try:
        return args, fn(ac, **args)
    except (TypeError, KeyError, ValueError) as exc:
        return args, {"error": f"{type(exc).__name__}: {exc}"}


def run_agent(
    question: str, ac: AgentContext, llm: LLMClient, max_steps: int = MAX_STEPS,
    today: date | None = None,
) -> AgentReply:
    week_start = ac.ctx.week_start
    context = [f"The plan week is {week_start.isoformat()} (Monday) to "
               f"{(week_start + timedelta(days=6)).isoformat()} (Sunday)."]
    if today is not None:
        context.append(f"Today is {today.isoformat()}.")
    context.append("Position codes: " + ", ".join(ac.scenario.positions) + ".")
    messages = [
        {"role": "system", "content": AGENT_SYSTEM_V2},
        {"role": "user", "content": " ".join(context) + f"\n\n{question}"},
    ]
    trace: list[dict] = []
    for _ in range(max_steps):
        try:
            # medium effort: choosing a tool and reading its result is the
            # one place in the product where the model has to reason
            resp = llm.chat(messages, prompt_version="agent_v2", schema=AGENT_SCHEMA,
                            effort="medium", max_tokens=8000)
            data = json.loads(resp.content)
            if not isinstance(data, dict):
                raise ValueError("reply is not a JSON object")
        except (LLMError, json.JSONDecodeError, ValueError):
            return AgentReply(
                "Asistan şu an kullanılamıyor (LLM yanıtını çözümleyemedi).",
                None, trace)
        tool = data.get("tool")
        if not tool:
            action = data.get("proposed_action")
            return AgentReply(str(data.get("final_answer") or ""),
                              action if isinstance(action, dict) else None, trace)
        # the model's own turn goes back, with the tool result after it
        messages.append({"role": "assistant", "content": resp.content})
        fn = TOOLS.get(tool)
        if fn is None:
            messages.append({"role": "user", "content":
                             json.dumps({"error": f"unknown tool {tool}"})})
            continue
        raw_args = data.get("tool_args")
        args, result = _call_tool(fn, ac, raw_args if isinstance(raw_args, dict) else {})
        trace.append({"tool": tool, "args": args, "result": result})
        messages.append({"role": "user", "content": json.dumps(result, ensure_ascii=False)})
    return AgentReply(
        "Araç adımı sınırına ulaşıldı; işlemi yönetici olarak sürdürün.",
        None, trace)
