# PocketBase schema

Collections and access rules of the shift planner's PocketBase (v0.40), as
defined in `server/pb_migrations/`. The migrations are the source of truth;
`server/tests/test_access.py` checks every rule against a real PocketBase.
Every collection also has `id`, `created` and `updated`.

All data is scoped to the caller's business: a record is visible only when its
`business` equals the signed-in user's `business`. Managers write; employees
read what concerns them.

## Collections

| Collection | Fields |
|---|---|
| `users` (auth) | `email`, `password`, `name`, `role` (select: `manager`, `employee`; required), `business` (relation → businesses), `employee` (relation → employees, the staff record this account belongs to) |
| `businesses` | `name` (text, required), `owner` (relation → users, required), `settings` (JSON: the scenario without its employees, as returned by the engine's `GET /sample`) |
| `employees` | `business`, `display_name` (required), `role` (text, e.g. `COOK`), `positions` (JSON array of position codes), `primary` (text, a position code or empty), `experience` (1-3), `is_key` (bool), `planned` (bool; false for the owner who is not on the roster), `tags` (JSON array of strings), `active` (bool) |
| `schedules` | `business`, `week_start` (date, Monday), `status` (`draft`, `published`), `version` (int), `plan` (JSON, plan document of `docs/api.md`), `evaluation`, `violations`, `solver_info` (JSON), `created_by` (relation → users) |
| `requests` | `business`, `employee` (relation → employees, required), `counterpart` (relation → employees, for swaps), `raw_text` (≤ 1000 chars), `source` (`app`, `share`, `manager`), `parsed` (JSON, `ParsedRequest`), `status` (`pending`, `counterpart_accepted`, `counterpart_declined`, `approved`, `rejected`, `needs_clarification`), `validation` (JSON), `explanation` (text), `decided_by` (relation → users), `decided_at` (date) |
| `events` | `business`, `date` (required), `staff_needed` (int), `note` |
| `overtime_log` | `business`, `employee` (required), `date` (required), `hours` (0-24), `approved_by` (relation → users) |
| `audit_log` | `business`, `actor` (relation → users, required), `action` (text, required), `target` (text), `diff` (JSON) |

`business` is a required relation to `businesses` everywhere it appears outside
`users`. Deleting a business deletes its records (only a superuser can delete a
business). Unique: `schedules (business, week_start, version)`.

The link between an account and its staff record lives only on
`users.employee`, which only a manager can set. Employees and plans refer to
staff by the `employees` record id; that id is the `employee_id` in plan
documents.

## Registration flow (no server code)

1. A guest signs up: `POST /api/collections/users/records` with `email`,
   `password`, `passwordConfirm`, `name`, `role: "manager"` and no business.
   Any other role, or a business, is refused.
2. The manager creates a business: `businesses` with `owner` = own id. Only a
   manager without a business can create one.
3. The manager sets their own `business` to it. A user may set their own
   business only to one they own.
4. The manager opens employee accounts: `users` with `role: "employee"`,
   `business` = the manager's business, optionally `employee` = a staff record
   of that business.

"Start with the sample beach club": the app takes `GET /sample` from the engine
and writes `settings` into the business and one `employees` record per staff
member, through the same rules.

## Rules in short

| Collection | Read | Write |
|---|---|---|
| `users` | self; members of the same business | sign-up as manager (step 1); manager creates, edits, deletes and resets passwords of employee accounts in their business; nobody changes their own `role` or `employee`, and their own `business` only as in step 3 |
| `businesses` | members; the owner | create: step 2; update: its managers, `owner` fixed; delete: nobody |
| `employees` | members | managers of the business |
| `schedules` | managers: all; employees: `published` only | managers; `created_by` must be the caller |
| `requests` | managers: all; employees: those where they are `employee` or `counterpart` | create: managers, or an employee in their own name only, with status `pending` or `needs_clarification` and no decision; update: managers (an `approved` or `rejected` status must carry `decided_by` = the manager; the status of a `counterpart_declined` request changes only to `rejected`), or the swap counterpart changing a `pending` request addressed to them to `counterpart_accepted` or `counterpart_declined` and nothing else; delete: managers |
| `events` | members | managers |
| `overtime_log` | managers: all; employees: their own | managers; `approved_by` must be the caller |
| `audit_log` | managers | create: any member, `actor` must be the caller; never updated or deleted |

Relations must stay inside the business: an `employee` or `counterpart` of
another business is refused.

A swap request names a `counterpart`. That employee answers it once, while it
is `pending`: `counterpart_accepted` sends it on to the manager,
`counterpart_declined` closes it. The requester reads the answer on the same
record. A declined swap cannot be approved: a manager can only reject it
(which signs it off) or delete it, and cannot reopen it as `pending`.

## Server settings

- Sign-in is email and password only.
- Built-in rate limiting is on, with PocketBase's default rules (among them
  2 sign-ins per 3 s and 20 creates per 5 s per IP) plus `employees:create`
  at 60 per 10 s for signed-in callers, so seeding the sample's 26 staff
  records fits. Batch sub-requests count against these limits too.
- The batch API (`POST /api/batch`, up to 100 requests) is on; the app seeds
  the sample staff with it in one atomic request. Every sub-request goes
  through the same rules.
- The client IP is read from Cloudflare's `CF-Connecting-IP` header, so the
  per-IP limits still work behind the tunnel.
- Built-in backups run daily at 03:00 server time and keep the last 7.
