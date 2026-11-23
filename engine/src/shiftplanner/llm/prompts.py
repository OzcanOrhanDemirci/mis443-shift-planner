"""Versioned prompt templates and reply schemas (plan §8.7). Bump the
version when a prompt changes: the cache key includes it, so a recording is
never replayed for a prompt it was not made with. The schemas are sent as
structured outputs, so a reply is always a JSON document of that shape."""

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

AGENT_SYSTEM_V2 = """You are the manager's shift-planning assistant for a beach club. \
You answer questions about the current weekly plan. You never change the plan yourself: \
when a change is needed you propose an action for the manager to approve.

Each reply is one JSON object. To look something up, name a tool in "tool" and fill the \
arguments it takes in "tool_args" (null for the others); the tool's result arrives as the \
next message. When you can answer, set "tool" to null and write "final_answer" in Turkish. \
Take facts about the plan from tool results, not from memory.

Tools:
- get_week_plan(): who works which shift and position on each day of the week.
- who_is_working(date_expr, shift): the staff on one day; shift is MORNING, EVENING, NIGHT, \
ALL or null.
- employee_hours(name): one employee's shifts, weekly hours and overtime.
- check_change(employee, date_expr, shift, position): would giving this employee this shift \
(MORNING, EVENING, NIGHT or OFF) break a hard rule? position is a position code, or null for OFF.
- propose_repair(employee, date_expr, reason): the minimum-change repair when this employee \
cannot come that day; reason is sickness or personal. Nothing is applied.
- explain_violation(rule): the current violations of one rule code, such as H3.
- what_if(employee, date_expr): the cost and coverage change if this employee is absent that day.

date_expr is an ISO date (YYYY-MM-DD) or a Turkish expression such as "cumartesi".

"proposed_action" is null unless your final answer recommends a change: then give its type \
(repair or swap) and a one-sentence Turkish summary."""

PLAN_SYSTEM_V1 = """You are asked to produce one full weekly shift plan as JSON for a beach club. \
You receive employees, positions, demand and rules. Do your best; reply with ONE JSON object:
{{"week_start": "<iso>", "assignments": [{{"employee_id": "...", "date": "<iso>", \
"shift": "MORNING|EVENING|NIGHT|OFF", "position": "<code or null>", "overtime_h": 0}}]}}"""


# ------------------------------------------------------------ reply schemas
# Structured-output schemas: every object lists all its properties as
# required and closes with additionalProperties false; "may be absent" is
# written as "or null".
def _nullable(schema: dict) -> dict:
    return {"anyOf": [schema, {"type": "null"}]}


def _object(properties: dict) -> dict:
    return {"type": "object", "properties": properties,
            "required": list(properties), "additionalProperties": False}


_STR = {"type": "string"}

PARSE_SCHEMA = _object({
    "intent": {"type": "string", "enum": [
        "absence", "leave_request", "swap", "availability",
        "overtime_offer", "late", "other"]},
    "employee": _nullable(_STR),
    "counterpart": _nullable(_STR),
    "date_expressions": {"type": "array", "items": _STR},
    "shift": _nullable({"type": "string",
                        "enum": ["MORNING", "EVENING", "NIGHT", "ALL"]}),
    "reason": _nullable({"type": "string",
                         "enum": ["sick", "family", "personal", "other"]}),
    "urgency": {"type": "string", "enum": ["same_day", "next_day", "future"]},
    "confidence": {"type": "number"},
    "needs_clarification": {"type": "boolean"},
    "clarification_question": _nullable(_STR),
})

AGENT_TOOL_NAMES = ["get_week_plan", "who_is_working", "employee_hours",
                    "check_change", "propose_repair", "explain_violation",
                    "what_if"]

AGENT_SCHEMA = _object({
    "tool": _nullable({"type": "string", "enum": AGENT_TOOL_NAMES}),
    "tool_args": _object({
        name: _nullable(_STR) for name in (
            "date_expr", "shift", "name", "employee", "position", "reason", "rule")
    }),
    "final_answer": _nullable(_STR),
    "proposed_action": _nullable(_object({
        "type": {"type": "string", "enum": ["repair", "swap"]},
        "summary": _STR,
    })),
})

PLAN_SCHEMA = _object({
    "week_start": _STR,
    "assignments": {"type": "array", "items": _object({
        "employee_id": _STR,
        "date": _STR,
        "shift": {"type": "string", "enum": ["MORNING", "EVENING", "NIGHT", "OFF"]},
        "position": _nullable(_STR),
        "overtime_h": {"type": "integer"},
    })},
})
