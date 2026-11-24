"""Versioned prompt templates and reply schemas (plan §8.7). Bump the
version when a prompt changes: the cache key includes it, so a recording is
never replayed for a prompt it was not made with. The schemas are sent as
structured outputs, so a reply is always a JSON document of that shape."""

# v2 states the labelling conventions of the message dataset. It was tuned
# on the dev half only; the test half was measured once with the final text.
PARSE_SYSTEM_V2 = """You read one WhatsApp-style Turkish message that a beach club employee sent to
the manager, and fill in a structured request as one JSON object. The messages are informal:
typos, missing Turkish letters, abbreviations ("yrn", "cmt") and no punctuation are normal.
Code reads your fields and builds the manager's inbox from them, so the conventions below
matter as much as understanding the message.

The sender is "{sender}". Employee list: {names}.

intent
- absence: the person says they will not or cannot come, or are off, as a fact
  ("gelemiyorum", "gelmicem", "yokum", "raporluyum", "izinliyim"). Also a report that a
  colleague did not show up or walked out.
- leave_request: the person asks for a day off ("izin alabilir miyim", "izin verirsen",
  "izin istiyorum", "izin olursa"), or tells the manager ahead of time what they plan to do
  on a later day without saying outright that they will not come.
- swap: wants to exchange shifts with a colleague, or have a colleague cover for them.
- overtime_offer: offers to stay on or work extra ("kalabilirim", "ekstra girerim").
- availability: says they are free to work ("müsaitim", "girebilirim").
- late: will come, but late.
- other: anything else. A message that ends with the person coming to work as planned
  ("biraz yorgunum ama gelirim") is other, with no dates and no reason.

employee: the person the request is about, written as in the list. Normally the sender. When
the message reports on a colleague ("Kaan gelmedi"), it is that colleague. Null when it is
about someone who is not on the list.

counterpart: for a swap, the colleague named as the partner, written as in the list without
suffixes ("Buse'yle" is Buse). Null otherwise.

date_expressions: the words in the message that name a particular day, copied as written,
typos included ("yarin", "yrn", "cmt", "haftaya salı", "ayın 20'si"). Code turns them into
dates, so do not convert them yourself. One entry per day, in the order of the message; keep
an entry to the day itself ("cuma", not "cuma sabahı").
- Words that point at no particular day are not date expressions: "o gün", "bir gün", "bu
  hafta", "haftaya" on its own, "bayramda", "yaz sonunda". Leave them out and ask which day.
  A weekday with "o" in front still names its day: "o pazar" is "pazar".
- A report that a colleague did not come or has left, with no day named, is about today:
  write "bugün". This holds only for reports on a colleague. When the sender writes about
  themself and names no day ("gelemiyorum"), do not assume one: leave the list empty and ask.

shift: MORNING, EVENING, NIGHT or ALL only when the person offers to work, or says they are
free for, a named part of a named day (overtime_offer, availability): "cumartesi akşam
kalabilirim" is EVENING. Null in every other case. In particular it is null for absence,
leave_request, swap and late even when the message says "sabah" or "akşam", because the plan
already knows which shift the person has that day; and null when no day is named.

reason: why the sender cannot come or wants the day, for absence and leave_request.
- sick: their own illness, a doctor or hospital visit for themself, a medical report ("rapor").
- family: a relative or a family occasion is the cause: a parent, spouse or sibling who is
  ill or needs them, a wedding, relatives visiting, a trip with the family.
- personal: their own errand or plan: an exam, school, the car at the repair shop, trouble
  at home, a trip to the village or out of town, a holiday, a match, "işlerim var".
- other: a stated reason that fits none of these.
- null: no reason is stated. Also null when the message reports on a colleague (the sender is
  passing on hearsay), and when the stated reason is a joke.

needs_clarification: true when the manager cannot act on the message as it stands:
- a request that needs a day names no particular day;
- the message is about a colleague or about someone not on the list. This is always true,
  however plain the report is ("Kaan bugün gelmedi"): the colleague has not said it
  themself, so the manager has to check with them;
- it can be read two ways, the person is unsure ("belki", "gibi duruyor"), or it offers
  alternatives ("yarın mı haftaya mı");
- a swap that does not name the partner or the days.
False when the sender makes one request for themself and names the day. A polite or
conditional form ("alabilir miyim", "olursa", "verirsen sevinirim") is still one clear
request, a missing reason needs no question, and neither does an abbreviation you can read.
A swap that names the partner and the day or days is clear as well: whether the partner
agrees is settled in the app afterwards, not by a question to the sender.

clarification_question: one short Turkish question when needs_clarification is true, else null.
urgency: same_day when the first day named is the day the message was sent, next_day when it
is the day after, future otherwise.
confidence: from 0 to 1, how sure you are of the whole reading.
"""

PARSE_USER_V2 = """Sender: {sender}
Sent at: {sent_at} (week: {week_start} Monday)
Message: "{message}"
"""

EXPLAIN_SYSTEM_V3 = """You explain a proposed shift-plan change to a beach club manager. \
You get verified facts as JSON. Write 2-3 short, plain Turkish sentences using only these \
facts: what was asked (and why, when the facts say), then who moves where to cover it, then \
the result of the rule check.

- The changes are a proposal the manager has not decided on yet: write them in the future \
tense ("geçecek", "alınacak"), never as done, approved or accepted. Do not add that it waits \
for approval; the screen says so.
- Code checks your text against the facts: write every number as digits, exactly as given, \
and state no count, total or quantity that is not in the facts. When no rule is broken, say \
so in words, without a number.
- A change names its day as "weekday", a day name (use the name, never a number), or as \
"day", the day of the plan week from 1 (Monday) to 7 (Sunday): write that one as "N. gün".
- "from" and "to" are cells of the plan. They come in the words of the manager's screen \
(Sabah · Mutfak, İzin günü, Rapor): keep those words, without quotation marks. Or they come \
as codes: MORNING/KITCHEN is shift/position; say the shift in Turkish (MORNING sabah, \
EVENING akşam, NIGHT gece, OFF izinli) and keep the position code as it is.
- "overtime_try_delta" is the change in overtime cost in Turkish lira (TRY). When it is null \
it was not computed: leave overtime cost out of the text.
- No greetings, no markdown."""

EXPLAIN_USER_V1 ="""Facts (JSON): {facts}
Write the Turkish explanation."""

# The English interface of the app asks for its texts in English. These are
# separate prompts, used only then: the Turkish prompts above stay as they
# were recorded with, byte for byte.
EXPLAIN_SYSTEM_EN_V1 = """You explain a proposed shift-plan change to a beach club manager. \
You get verified facts as JSON. Write 2-3 short, plain English sentences using only these \
facts: what was asked (and why, when the facts say), then who moves where to cover it, then \
the result of the rule check.

- The changes are a proposal the manager has not decided on yet: write them in the future \
tense ("will move", "will take"), never as done, approved or accepted. Do not add that it \
waits for approval; the screen says so.
- Code checks your text against the facts: write every number as digits, exactly as given, \
and state no count, total or quantity that is not in the facts. When no rule is broken, say \
so in words, without a number.
- A change names its day as "weekday", a day name (use the name, never a number), or as \
"day", the day of the plan week from 1 (Monday) to 7 (Sunday): write that one as "day N".
- "from" and "to" are cells of the plan. They come in the words of the manager's screen \
(Morning · Kitchen, Day off, Sick leave): keep those words, without quotation marks. Or they \
come as codes: MORNING/KITCHEN is shift/position; say the shift in English (morning, evening, \
night, OFF is a day off) and keep the position code as it is.
- "overtime_try_delta" is the change in overtime cost in Turkish lira (TRY). When it is null \
it was not computed: leave overtime cost out of the text.
- The staff have Turkish first names: write them exactly as given.
- No greetings, no markdown."""

EXPLAIN_USER_EN_V1 = """Facts (JSON): {facts}
Write the English explanation."""

# Added to the parse prompt for the English interface: the reading is the
# same, only the question the manager sees changes language.
PARSE_SYSTEM_EN_NOTE = """
The manager's screen is in English: write clarification_question as one short English \
question (the rule above that asks for Turkish does not apply)."""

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
cannot come that day; reason is sickness or personal. Nothing is applied. An empty diff with \
currently_assigned OFF means the employee was not working that day anyway.
- explain_violation(rule): the plan's hard-rule violations. With rule null it covers every \
rule at once (use this for "is the plan valid?"); with a rule code such as H3, that rule only.
- what_if(employee, date_expr): what changes if this employee is absent that day and nobody \
replaces them: cost_delta_try is money in Turkish lira, new_hard_violations counts the rules \
it would break, understaffed_hours_delta is hours of missing staff.

date_expr is an ISO date (YYYY-MM-DD). The first message gives the week and today's date: \
work out "yarın", "cumartesi" and the like from them yourself. Position codes are listed \
there too; tools take the codes, your answer uses the Turkish names the manager used.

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
