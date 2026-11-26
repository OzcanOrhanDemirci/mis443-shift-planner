# Engine HTTP API

Stateless FastAPI wrapper (`service/app.py`) around the `shiftplanner` engine.
It never writes to a database; every request carries its own context.

## Authentication

Every endpoint except `/health` requires:

```
Authorization: Bearer <PocketBase token>
```

The token is verified against PocketBase's `POST /api/collections/users/auth-refresh`
(`PB_URL` env, cached 60 s per token). The user's `role` and `business` come from the
PocketBase record. `solve`, `repair` and `agent` require the **manager** role (403
otherwise); 401 for missing/invalid tokens.

Rate/spend limits (HTTP 429 with a readable message when exceeded):

| Limit | Value |
|---|---|
| solves per user | 60 / hour |
| LLM calls per user | 50 / day |
| LLM calls global | 300 / day |
| request body | 1 MB (413) |

No tokens or raw message texts are logged.

## Language model

The LLM endpoints (`/parse-request`, `/explain`, `/agent`) call Claude through
the Anthropic Messages API with the official `anthropic` Python SDK. The
service's environment decides how:

| Variable | Meaning |
|---|---|
| `ANTHROPIC_API_KEY` | the API key. Unset: the LLM endpoints run on the deterministic MockLLM layer, and `/health` reports `"llm": "mock"` |
| `LLM_MODEL` | model id; default `claude-haiku-5-5` |
| `LLM_MODE` | `live` (default) calls the API; `record` also writes each reply to `data/llm_cache`; `replay` answers only from that cache |

Where the engine needs JSON (a parsed request, an agent step) it sends a JSON
schema as a structured output, so the reply always has that shape. A reply
the model declined or that was cut off never reaches the caller as content:
`/parse-request` falls back to the keyword baseline, `/explain` to its
template, and `/agent` answers that the assistant is unavailable.

## Business data

The service stores nothing. Every POST endpoint accepts the caller's business
data next to its own fields, as the app reads it from PocketBase
(`docs/schema.md`):

```json
{
  "business": "<businesses record id>",
  "employees": ["<employees records as PocketBase returns them>"],
  "settings": {"...": "businesses.settings"}
}
```

- `business` must equal the signed-in user's business: 403 otherwise, also
  when `employees` or `settings` come without it, or from a user who has no
  business yet.
- `employees`: per record `id`, `display_name`, `role`, `positions`, `primary`,
  `experience` (1-3), `is_key`, `planned`, `tags`, `active`; other record
  fields are ignored, inactive staff are left out, at most 200. The record `id`
  is the `employee_id` in plans and the key in `approved_leaves`,
  `season_ot_so_far` and `prev_tail`.
- `settings`: the scenario without employees (the shape of `GET /sample`);
  missing top-level keys fall back to the sample.
- Exactly one staff member must have `planned: false` (the owner, who covers
  the register only as a last resort). Data the engine cannot use returns 422
  with the reason.
- All three absent: the bundled sample beach club is used.

## GET /health

`{"status": "ok", "solver": "memetic_ga", "llm": "mock" | "configured"}`

## GET /sample (any user)

The bundled sample beach club in the app's shape, for "start with the sample
beach club": the app writes `settings` into its business and creates one
`employees` record per entry, best in one `/api/batch` request. `sample_id` is
informational; PocketBase assigns the record ids.

```json
{"settings": {"meta": {}, "season": {}, "shifts": {}, "positions": {},
              "demand": {}, "weights": {}, "...": {}},
 "employees": [{"sample_id": "e01", "display_name": "Hakan", "role": "OWNER",
                "positions": ["CASH", "OFFICE"], "primary": "", "experience": 3,
                "is_key": false, "planned": false,
                "tags": ["owner", "last_resort_cash"], "active": true}]}
```

## POST /solve (manager)

```json
{
  "week": {
    "week_start": "2026-07-13",
    "event_nights": {"5": 5},
    "approved_leaves": {"e18": [3]},
    "season_ot_so_far": {"e16": 24.0},
    "prev_tail": {"e16": [1, 1, 0, 1, 1, 1]}
  },
  "method": "memetic_ga",
  "seed": 3,
  "params": {"population": 40},
  "business": "...", "employees": [...], "settings": {...}
}
```

The service offers only the product's solver, `memetic_ga` (also the
default): the genetic algorithm with local search on its best plans. Any other
`method` returns 400. The comparison methods (greedy, hill climbing, annealing,
the plain GA, CP-SAT) run in the notebook and experiments only. `params` may
tune only the solver's own parameters (unknown key: 400); `population` is at
most 200, `max_generations` at most 1000, `patience` at most 200, and the
local-search ones `ls_every` at most 100, `ls_count` at most 10, `ls_budget`
at most 200, `ls_final_budget` at most 1000 (each at least 1).

A week of the sample club (26 people) answers in about 3 to 5 seconds with
the default parameters.

Response: `plan` (schema below), `evaluation` (below), `violations` (list),
`solver_info` (`solver`, `runtime_s`, `status`).

### The evaluation

`/solve`, `/validate` and `/repair` all return the plan's `evaluation` in one
shape: `objective_try` (the total the solver minimises), `breakdown` (that
total by term) and `metrics` (`understaffed_hours`, `understaffed_peak_hours`,
`owner_cash_hours`, `overtime_hours`, `overtime_try`, `real_cost_try`,
`assumed_cost_try`, `max_weekly_hours`, `evening_to_morning`,
`n_hard_violations` and others). The same plan in the same week context
scores the same on all three. The app stores it with every plan version it
writes (a solve, an approved request, a hand edit), and its screens read the
week's figures from that stored evaluation, so a version never shows the
figures of the version it was made from.

## POST /validate (any user)

Body: a plan document (below), optionally with `week` (as in /solve) and the
business data. Response:
`{"violations": [...], "n_violations": 0, "evaluation": {...}}`. Hand-edited
plans pass through here before publication. Without `week` the plan is scored
in an empty week context (no approved leaves, no season overtime, no previous
week); send `week` when the evaluation is to be stored.

## POST /fatigue (any user)

Body: the same plan document, optional `week` and business data as
`/validate`. If supplied, `week.prev_tail` lets a run of working days carry
over from the previous week. Hours include overtime and late shifts count
both EVENING and NIGHT in the plan week.

Response: one row per planned employee.

```json
{"fatigue": [{"employee_id": "e02", "score": 75, "level": "high",
              "weekly_hours": 51.0, "consecutive_days": 6, "late_shifts": 5,
              "strongest_rule": "hours_and_run"}]}
```

The score is an integer from 0 to 100. Levels are `low` below 40, `medium`
from 40 through 69 and `high` from 70. The app localizes the level and rule
id. The score helps managers read the plan alongside the hard-rule checks.

## POST /repair (manager)

Body: `week` (as in /solve) + `plan` (current) + `event` + business data.
`employee` and `counterpart` may be a staff record id or a display name:

```json
{"kind": "personal", "day": 4, "arrive_day": 3, "arrive_hour": 21,
 "employee": "Buse", "counterpart": null, "other_day": null,
 "message": "yarın gelemiyorum"}
```

Response: new `plan`, `diff` (`employee`, `day`, `from`, `to`), `n_changed`,
`accepted` (checker gate), `violations`, `evaluation` (of the new plan, in the
week as sent).

## POST /parse-request (any user)

```json
{"message": "abi yarın gelemiyorum annem hastanede",
 "sender": "Ece", "sent_at": "2026-07-15T21:30:00"}
```

Optional `"lang": "en"` (the app's English interface): the reading is the
same, only `clarification_question` comes in English. Without it, or with any
other value, the question is Turkish and the prompt is the recorded one.

Response: `ParsedRequest` (below). The raw message text is never echoed.

```json
{
  "intent": "absence",
  "employee": "Ece",
  "counterpart": null,
  "date_expressions": ["yarın"],
  "resolved_dates": ["2026-07-16"],
  "shift": null,
  "reason": "family",
  "urgency": "next_day",
  "confidence": 0.86,
  "needs_clarification": false,
  "clarification_question": null
}
```

## POST /explain (any user)

Body: `{"facts": {...}}` plus the business data. The facts are what the text
may say; nothing else reaches the model. The app sends them in the words of
its screen, so the text reads like the table above it:

```json
{"facts": {
  "request": {"employee": "Deniz", "wants": "Gelemeyecek", "with": "Tolga",
              "weekday": "Pazar", "reason": "aile"},
  "changes": [
    {"employee": "Deniz", "weekday": "Pazar", "from": "Akşam · Bar", "to": "İzin"},
    {"employee": "Mehmet", "weekday": "Pazar", "from": "İzin günü",
     "to": "Akşam · Bar (+3 saat)"}
  ],
  "rule_check": "kural ihlali yok"
}}
```

- `request`: who asked for what; `with` only for a swap, `weekday` and
  `reason` when the message gave them.
- `changes`: one entry per changed cell. `weekday` is the day's name; `from`
  and `to` are the cells as the screen shows them (a weekly day off as
  "İzin günü", an approved absence as "İzin", the person's own sick leave as
  "Rapor", overtime as "(+3 saat)").
- `rule_check`: a phrase, sent when no rule is broken (never a zero count).
  Otherwise `violations`: the messages of the broken rules, at most five.

The engine's own experiments send the same `changes` with `day` (1 to 7, the
day of the plan week) in place of `weekday` and cells as codes
(`MORNING/KITCHEN+1h`, `OFF`), and may add `overtime_try_delta`; both forms
are accepted.

Optional `"lang": "en"` beside `facts`: the text is written in English (its
own prompt, `explain_en_v1`; the app then sends the facts in English words
too: "Absence", "Sunday", "Evening · Bar", "Day off", "Sick leave", "no rule
is broken"). Without it, or with any other value, the text is Turkish and the
prompt is the recorded `explain_v3`, unchanged. The template follows the
language as well ("Merve, Saturday: Morning · Reception → Leave. No new rule
is broken.").

Response: `{"text": "...", "used_template_fallback": false}`. Every number in
the model's text must appear in the facts; when one does not, or the model is
unavailable, the text is the template instead ("Merve, Cumartesi: Sabah ·
Karşılama → İzin. Yeni kural ihlali yok.") and `used_template_fallback` is
true.

## POST /agent (manager)

Body: `question`, current `plan`, `week`. The agent answers read-only questions
and at most proposes an action; it never mutates the plan:

Response: `{"answer": "...", "proposed_action": {"type": "repair|swap",
"summary": "..."}}`; `proposed_action` is `null` when the answer recommends
no change.

## Plan document

```json
{
  "week_start": "2026-07-13",
  "assignments": [
    {"employee_id": "e16", "date": "2026-07-13", "shift": "MORNING",
     "position": "RUNNER", "overtime_h": 0},
    {"employee_id": "e16", "date": "2026-07-14", "shift": "OFF",
     "position": null, "overtime_h": 0}
  ]
}
```

## Violation record

```json
{"rule": "H5", "category": "legal", "employee_id": "e16",
 "employee_name": "Ali", "day": 5,
 "message_tr": "Ali, gün 6: günlük çalışma 11 saati aşıyor.",
 "message_en": "Ali, day 6: daily work exceeds 11 h.",
 "values": {}}
```
