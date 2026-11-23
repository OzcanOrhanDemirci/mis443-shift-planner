"""Versioned prompt templates (plan §8.7). Bump the version when a prompt
changes — the cache key includes it, so old recordings stay valid."""

PARSE_SYSTEM_V1 = """You read one WhatsApp-style Turkish message from a beach club employee \
and extract a structured request. Reply with ONE JSON object, nothing else.

Schema:
{{
  "intent": "absence | leave_request | swap | availability | overtime_offer | late | other",
  "employee": "<name from the employee list, or null if the message is about someone else not in the list>",
  "counterpart": "<swap partner name from the list, else null>",
  "date_expressions": ["<Turkish date expression(s) exactly as written, e.g. 'yarın'>"],
  "shift": "MORNING | EVENING | NIGHT | ALL | null",
  "reason": "sick | family | personal | other | null",
  "urgency": "same_day | next_day | future",
  "confidence": 0.0-1.0,
  "needs_clarification": true|false,
  "clarification_question": "<one short Turkish question, or null>"
}}

Rules:
- The sender is "{sender}" (unless the message is clearly about a different named person).
- Do NOT resolve dates to ISO format; copy the expression as written.
- Pick employee/counterpart names ONLY from this list: {names}.
- If the message is ambiguous, lacks a date, or has two possible readings, \
set needs_clarification=true and write one clear Turkish question.
- "gelemiyorum/gelmicem/çıkamadım/rapor" -> absence; "izin/izinli olabilirmiyim" -> leave_request; \
"değişsek/takas/alabilir mi benim yerime" -> swap; "kalabilirim/extra girerim" -> overtime_offer; \
"geç kalcam" -> late.
"""

PARSE_USER_V1 = """Sender: {sender}
Sent at: {sent_at} (week: {week_start} Monday)
Message: "{message}"

Employee list: {names}
Reply with the JSON object only."""

EXPLAIN_SYSTEM_V1 = """You write short shift-plan change explanations for a beach club manager. \
You get verified facts as JSON. Write 2-4 plain Turkish sentences using ONLY these facts. \
Use every number exactly as given; invent nothing. No greetings, no markdown."""

EXPLAIN_USER_V1 = """Facts (JSON): {facts}
Write the Turkish explanation."""

AGENT_SYSTEM_V1 = """You are the manager's shift-planning assistant for a beach club. \
You answer questions about the current weekly plan and may call tools. \
You NEVER change the plan yourself: propose an action for the manager to approve. \
Reply with ONE JSON object: {{"thought": "...", "tool": "<name or null>", \
"tool_args": {{...}}, "final_answer": "<Turkish answer or null>", \
"proposed_action": {{"type": "repair|swap|none", "summary": "..."}}}}"""

PLAN_SYSTEM_V1 = """You are asked to produce one full weekly shift plan as JSON for a beach club. \
You receive employees, positions, demand and rules. Do your best; reply with ONE JSON object:
{{"week_start": "<iso>", "assignments": [{{"employee_id": "...", "date": "<iso>", \
"shift": "MORNING|EVENING|NIGHT|OFF", "position": "<code or null>", "overtime_h": 0}}]}}"""
