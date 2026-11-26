"""Seed a local development PocketBase with demo accounts.

Creates a superuser and, through the public API and its rules, the way the
app does it: a manager who signs up, creates a business seeded with the
engine's sample beach club, and opens one employee account linked to a staff
record. Passwords are random; everything is written to a gitignored file.

    python server/seed_dev.py --pb-exe server/bin/pocketbase.exe \
        --data-dir server/pb_data/dev --pb http://127.0.0.1:8190 \
        --engine http://127.0.0.1:8191 --out server/dev-credentials.local.md
"""
from __future__ import annotations

import argparse
import secrets
import subprocess
from pathlib import Path

import httpx

MANAGER_EMAIL = "manager@demo.test"
EMPLOYEE_EMAIL = "employee@demo.test"
SUPERUSER_EMAIL = "superuser@demo.test"
OWNER_ROLE_NAME = "İşletme Sahibi"
EMPLOYEE_STAFF_NAME = "Ece"


def password() -> str:
    return secrets.token_urlsafe(12)


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--pb-exe", required=True)
    ap.add_argument("--data-dir", required=True)
    ap.add_argument("--pb", required=True)
    ap.add_argument("--engine", required=True)
    ap.add_argument("--out", required=True)
    args = ap.parse_args()

    su_pw, mgr_pw, emp_pw = password(), password(), password()
    subprocess.run([args.pb_exe, "superuser", "upsert", SUPERUSER_EMAIL, su_pw,
                    "--dir", args.data_dir], check=True, capture_output=True)

    pb = httpx.Client(base_url=args.pb, timeout=15)

    r = pb.post("/api/collections/users/records", json={
        "email": MANAGER_EMAIL, "password": mgr_pw, "passwordConfirm": mgr_pw,
        "name": OWNER_ROLE_NAME, "role": "manager"})
    r.raise_for_status()
    auth = pb.post("/api/collections/users/auth-with-password",
                   json={"identity": MANAGER_EMAIL, "password": mgr_pw}).json()
    manager, token = auth["record"], auth["token"]
    pb.headers["Authorization"] = token

    sample = httpx.get(f"{args.engine}/sample", headers={"Authorization": f"Bearer {token}"},
                       timeout=15)
    sample.raise_for_status()
    sample = sample.json()
    owner = next((e for e in sample["employees"] if e.get("role") == "OWNER"), {})
    manager_name = (owner.get("display_name") or "").strip() or OWNER_ROLE_NAME

    r = pb.post("/api/collections/businesses/records", json={
        "name": "Örnek Beach Club", "owner": manager["id"], "settings": sample["settings"]})
    r.raise_for_status()
    business = r.json()["id"]
    pb.patch(f"/api/collections/users/records/{manager['id']}",
             json={"business": business, "name": manager_name}).raise_for_status()

    staff_body = [{k: v for k, v in e.items() if k != "sample_id"} | {"business": business}
                  for e in sample["employees"]]
    r = pb.post("/api/batch", json={"requests": [
        {"method": "POST", "url": "/api/collections/employees/records", "body": b}
        for b in staff_body]})
    if r.status_code != 200:
        raise SystemExit(f"seeding staff failed: {r.status_code} {r.text[:2000]}")
    staff = {item["body"]["display_name"]: item["body"]["id"] for item in r.json()}

    r = pb.post("/api/collections/users/records", json={
        "email": EMPLOYEE_EMAIL, "password": emp_pw, "passwordConfirm": emp_pw,
        "name": EMPLOYEE_STAFF_NAME, "role": "employee", "business": business,
        "employee": staff[EMPLOYEE_STAFF_NAME]})
    r.raise_for_status()

    Path(args.out).write_text(f"""# Local development credentials (gitignored, do not commit)

Demo data only; a fresh dev instance generates new passwords.

| What | URL |
|---|---|
| PocketBase API | {args.pb} (Android emulator: replace 127.0.0.1 with 10.0.2.2) |
| PocketBase admin UI | {args.pb}/_/ |
| Engine service | {args.engine} |

| Account | Email | Password |
|---|---|---|
| Superuser (admin UI) | {SUPERUSER_EMAIL} | {su_pw} |
| Manager of "Örnek Beach Club" | {MANAGER_EMAIL} | {mgr_pw} |
| Employee "{EMPLOYEE_STAFF_NAME}" of that business | {EMPLOYEE_EMAIL} | {emp_pw} |

Business id: {business}
""", encoding="utf-8")
    print(f"seeded business {business} with {len(staff)} staff; credentials in {args.out}")


if __name__ == "__main__":
    main()
