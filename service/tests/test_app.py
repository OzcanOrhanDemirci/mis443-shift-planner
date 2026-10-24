"""Service tests via FastAPI TestClient (no server process, plan §15).

PocketBase auth is faked by monkeypatching pb_verify.
"""
from __future__ import annotations

import sys
from datetime import date, datetime
from pathlib import Path

import pytest

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "engine" / "src"))

from fastapi.testclient import TestClient  # noqa: E402

from app import PBUser, app, pb_verify  # noqa: E402

WEEK = date(2026, 7, 13)


@pytest.fixture(autouse=True)
def _reset_limits():
    import app as app_mod
    app_mod._solve_counts.clear()
    app_mod._llm_user_counts.clear()
    yield


@pytest.fixture()
def client():
    return TestClient(app)


@pytest.fixture()
def auth(monkeypatch):
    """Fake PocketBase: any 'ok-token' is a manager, 'emp-token' an employee."""

    async def fake_verify(token: str) -> PBUser:
        if token == "emp-token":
            return PBUser(id="u2", role="employee", business="b1")
        if token.startswith("ok"):
            return PBUser(id="u1", role="manager", business="b1")
        from fastapi import HTTPException
        raise HTTPException(status_code=401, detail="invalid or expired token")

    monkeypatch.setattr("app.pb_verify", fake_verify)
    return {"Authorization": "Bearer ok-token"}


def test_health_open(client):
    r = client.get("/health")
    assert r.status_code == 200 and r.json()["status"] == "ok"


def test_missing_token_rejected(client):
    r = client.post("/validate", json={"week_start": WEEK.isoformat(), "assignments": []})
    assert r.status_code in (401, 422)


def test_invalid_token_rejected(client, auth):
    r = client.post("/validate", json={"week_start": WEEK.isoformat(), "assignments": []},
                    headers={"Authorization": "Bearer bad"})
    assert r.status_code == 401


def test_employee_cannot_solve(client, auth):
    r = client.post("/solve", json={"week": {"week_start": WEEK.isoformat()}},
                    headers={"Authorization": "Bearer emp-token"})
    assert r.status_code == 403


def test_solve_and_validate_roundtrip(client, auth):
    r = client.post("/solve", json={"week": {"week_start": WEEK.isoformat()},
                                    "method": "greedy", "seed": 3}, headers=auth)
    assert r.status_code == 200
    body = r.json()
    assert body["solver_info"]["solver"] == "greedy"
    assert body["evaluation"]["metrics"]["n_hard_violations"] == 0
    plan = body["plan"]

    r2 = client.post("/validate", json=plan, headers=auth)
    assert r2.status_code == 200
    assert r2.json()["n_violations"] == 0


def test_repair_endpoint(client, auth):
    solved = client.post("/solve", json={"week": {"week_start": WEEK.isoformat()},
                                         "method": "greedy", "seed": 3}, headers=auth).json()
    payload = {
        "week": {"week_start": WEEK.isoformat()},
        "plan": solved["plan"],
        "event": {"kind": "personal", "day": 4, "arrive_day": 3, "arrive_hour": 21,
                  "employee": "Buse", "message": "yarın gelemiyorum"},
    }
    r = client.post("/repair", json=payload, headers=auth)
    assert r.status_code == 200
    body = r.json()
    assert "diff" in body and isinstance(body["n_changed"], int)


def test_parse_request(client, auth):
    r = client.post("/parse-request", json={
        "message": "abi yarın gelemiyorum annem hastanede",
        "sender": "Ece", "sent_at": "2026-07-15T21:30:00"}, headers=auth)
    assert r.status_code == 200
    data = r.json()
    assert data["employee"] == "Ece"
    assert data["resolved_dates"] and data["resolved_dates"][0] == "2026-07-16"
    assert "raw_text" not in data  # message text not echoed


def test_parse_request_too_long(client, auth):
    r = client.post("/parse-request", json={
        "message": "x" * 2000, "sender": "Ece",
        "sent_at": "2026-07-15T21:30:00"}, headers=auth)
    assert r.status_code == 422


def test_explain(client, auth):
    facts = {"changes": [{"employee": "Can", "day": 6, "from": "MORNING", "to": "OFF"}],
             "n_changed": 1, "violations": []}
    r = client.post("/explain", json={"facts": facts}, headers=auth)
    assert r.status_code == 200 and len(r.json()["text"]) > 5


def test_agent_endpoint(client, auth):
    solved = client.post("/solve", json={"week": {"week_start": WEEK.isoformat()},
                                         "method": "greedy", "seed": 3}, headers=auth).json()
    r = client.post("/agent", json={
        "question": "Ali kaç saat çalışıyor bu hafta?",
        "plan": solved["plan"], "week": {"week_start": WEEK.isoformat()}}, headers=auth)
    assert r.status_code == 200
    assert "answer" in r.json()


def test_solve_rate_limit(client, auth, monkeypatch):
    import app as app_mod
    monkeypatch.setattr(app_mod, "SOLVE_PER_USER_HOUR", 2)
    for _ in range(2):
        assert client.post("/solve", json={"week": {"week_start": WEEK.isoformat()},
                                           "method": "greedy", "seed": 1},
                           headers=auth).status_code == 200
    r = client.post("/solve", json={"week": {"week_start": WEEK.isoformat()},
                                    "method": "greedy", "seed": 1}, headers=auth)
    assert r.status_code == 429


def test_llm_budget_limit(client, auth, monkeypatch):
    import app as app_mod
    monkeypatch.setattr(app_mod, "LLM_PER_USER_DAY", 1)
    facts = {"changes": [], "n_changed": 0, "violations": []}
    assert client.post("/explain", json={"facts": facts}, headers=auth).status_code == 200
    r = client.post("/explain", json={"facts": facts}, headers=auth)
    assert r.status_code == 429


def test_body_size_limit(client, auth):
    big = {"week_start": WEEK.isoformat(), "assignments":
           [{"employee_id": f"e{i}", "date": WEEK.isoformat(), "shift": "OFF",
             "position": None, "overtime_h": 0} for i in range(30000)]}
    r = client.post("/validate", json=big, headers=auth)
    assert r.status_code in (413, 422)
