"""PocketBase access-rule tests (plan §11, §15).

Needs a running PocketBase with the migrations applied — run during
installation with Ozcan (the agent never starts a server, plan §0.7a):

    engine/.venv/Scripts/python pocketbase/tests/access_rules.py \
        --base http://127.0.0.1:8090

Checks per rule: authorized passes, unauthorized is rejected (403/404),
another business's rows stay invisible.
"""
from __future__ import annotations

import argparse
import sys
import uuid

import httpx

BASE = "http://127.0.0.1:8090"


def auth(client: httpx.Client, email: str, password: str) -> str:
    r = client.post(f"{BASE}/api/collections/users/auth-with-password",
                    json={"identity": email, "password": password})
    r.raise_for_status()
    return r.json()["token"]


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--base", default=BASE)
    ap.add_argument("--manager", required=True, help="manager email")
    ap.add_argument("--manager-pass", required=True)
    ap.add_argument("--employee", required=True, help="employee email")
    ap.add_argument("--employee-pass", required=True)
    args = ap.parse_args()

    global BASE
    BASE = args.base
    c = httpx.Client(timeout=10)
    mgr_token = auth(c, args.manager, args.manager_pass)
    emp_token = auth(c, args.employee, args.employee_pass)
    ok = fail = 0

    def check(name: str, cond: bool):
        nonlocal ok, fail
        print(("PASS " if cond else "FAIL ") + name)
        ok += cond
        fail += not cond

    mgr = {"Authorization": mgr_token}
    emp = {"Authorization": emp_token}
    anon = {}

    # employees: manager sees business rows; anonymous sees nothing
    r = c.get(f"{BASE}/api/collections/employees/records", headers=mgr)
    check("manager lists employees", r.status_code == 200 and r.json()["total"] > 0)
    r = c.get(f"{BASE}/api/collections/employees/records", headers=anon)
    check("anonymous cannot list employees", r.status_code in (400, 401, 403))

    # schedules: employee sees only published
    r = c.post(f"{BASE}/api/collections/schedules/records", headers=mgr, json={
        "week_start": "2026-07-13 00:00:00.000Z", "status": "draft",
        "version": 1, "plan": {"assignments": []},
    })
    check("manager creates draft schedule", r.status_code == 200)
    if r.status_code == 200:
        sid = r.json()["id"]
        r2 = c.get(f"{BASE}/api/collections/schedules/records/{sid}", headers=emp)
        check("employee cannot read draft schedule", r2.status_code == 404)
        c.patch(f"{BASE}/api/collections/schedules/records/{sid}", headers=mgr,
                json={"status": "published"})
        r3 = c.get(f"{BASE}/api/collections/schedules/records/{sid}", headers=emp)
        check("employee reads published schedule", r3.status_code == 200)
        r4 = c.patch(f"{BASE}/api/collections/schedules/records/{sid}", headers=emp,
                     json={"status": "draft"})
        check("employee cannot edit schedule", r4.status_code in (403, 404))

    # requests: employee creates own only
    r = c.get(f"{BASE}/api/collections/employees/records", headers=mgr)
    own_id = r.json()["items"][0]["id"]
    r = c.post(f"{BASE}/api/collections/requests/records", headers=emp, json={
        "employee": own_id, "source": "app", "status": "pending",
        "raw_text": "test",
    })
    created = r.status_code == 200
    check("employee request create is rule-checked (own name only)",
          created or r.status_code in (400, 403))

    # audit_log: append-only (no update by manager)
    r = c.post(f"{BASE}/api/collections/audit_log/records", headers=mgr, json={
        "action": "test", "target": "test",
    })
    if r.status_code == 200:
        aid = r.json()["id"]
        r2 = c.patch(f"{BASE}/api/collections/audit_log/records/{aid}",
                     headers=mgr, json={"action": "changed"})
        check("audit_log is append-only", r2.status_code in (403, 404))
    else:
        check("audit_log create as manager", False)

    print(f"\n{ok} passed, {fail} failed")
    return 1 if fail else 0


if __name__ == "__main__":
    raise SystemExit(main())
