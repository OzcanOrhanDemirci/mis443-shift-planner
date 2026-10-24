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

No tokens or raw message texts are logged. When `LLM_API_KEY` is unset the LLM
endpoints run on the deterministic MockLLM layer (reported by `/health`).

## GET /health

`{"status": "ok", "llm": "mock" | "configured"}`

## POST /solve — manager

```json
{
  "week": {
    "week_start": "2026-07-13",
    "event_nights": {"5": 5},
    "approved_leaves": {"e18": [3]},
    "season_ot_so_far": {"e16": 24.0},
    "prev_tail": {"e16": [1, 1, 0, 1, 1, 1]}
  },
  "method": "ga",            // greedy | hill_climbing | annealing | ga
  "seed": 3,
  "time_limit_s": null,       // cpsat only (via params)
  "params": {"population": 40}
}
```

Response: `plan` (Ek-B schema below), `evaluation` (`objective_try`, `breakdown`,
`metrics`), `violations` (list), `solver_info` (`solver`, `runtime_s`, `status`).

## POST /validate — any user

Body: a plan document (Ek B). Response:
`{"violations": [...], "n_violations": 0}`. Hand-edited plans pass through here
before publication.

## POST /repair — manager

Body: `week` (as in /solve) + `plan` (current, Ek B) + `event`:

```json
{"kind": "personal", "day": 4, "arrive_day": 3, "arrive_hour": 21,
 "employee": "Buse", "counterpart": null, "other_day": null,
 "message": "yarın gelemiyorum"}
```

Response: new `plan`, `diff` (`employee`, `day`, `from`, `to`), `n_changed`,
`accepted` (checker gate), `violations`.

## POST /parse-request — any user

```json
{"message": "abi yarın gelemiyorum annem hastanede",
 "sender": "Ece", "sent_at": "2026-07-15T21:30:00"}
```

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

## POST /explain — any user

Body: `{"facts": {...}}` (repair diff + violation summary).
Response: `{"text": "...", "used_template_fallback": false}`.

## POST /agent — manager

Body: `question`, current `plan`, `week`. The agent answers read-only questions
and at most proposes an action; it never mutates the plan:

Response: `{"answer": "...", "proposed_action": {"type": "repair|swap|none",
"summary": "..."}}`

## Plan document (Ek B)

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
