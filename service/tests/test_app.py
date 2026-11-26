"""Service tests via FastAPI TestClient (no server process).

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
# a tiny GA keeps the tests fast; the product default is the full GA
FAST = {"params": {"population": 10, "max_generations": 5}}


@pytest.fixture(autouse=True)
def _reset_limits(monkeypatch):
    import app as app_mod
    app_mod._solve_counts.clear()
    app_mod._llm_user_counts.clear()
    # the tests run on the MockLLM even on a machine that has a key set
    monkeypatch.delenv("ANTHROPIC_API_KEY", raising=False)
    yield


@pytest.fixture()
def client():
    return TestClient(app)


@pytest.fixture()
def auth(monkeypatch):
    """Fake PocketBase: 'ok-token' is a manager of b1, 'emp-token' an employee
    of b1, 'new-token' a manager who has not set up a business yet."""

    async def fake_verify(token: str) -> PBUser:
        if token == "emp-token":
            return PBUser(id="u2", role="employee", business="b1")
        if token == "new-token":
            return PBUser(id="u3", role="manager", business=None)
        if token.startswith("ok"):
            return PBUser(id="u1", role="manager", business="b1")
        from fastapi import HTTPException
        raise HTTPException(status_code=401, detail="invalid or expired token")

    monkeypatch.setattr("app.pb_verify", fake_verify)
    return {"Authorization": "Bearer ok-token"}


def test_health_open(client):
    r = client.get("/health")
    assert r.status_code == 200 and r.json()["status"] == "ok"


def test_llm_is_configured_by_the_anthropic_key(client, monkeypatch):
    import app as app_mod
    from shiftplanner.llm.mock import MockLLM
    from shiftplanner.scenario import load_scenario

    user, scenario = PBUser(id="u1", role="manager", business="b1"), load_scenario()
    assert client.get("/health").json()["llm"] == "mock"
    assert isinstance(app_mod.get_llm(user, scenario), MockLLM)

    monkeypatch.setenv("ANTHROPIC_API_KEY", "test-key")
    monkeypatch.setenv("LLM_MODE", "")  # an empty line in the env file
    monkeypatch.delenv("LLM_MODEL", raising=False)
    assert client.get("/health").json()["llm"] == "configured"
    llm = app_mod.get_llm(user, scenario)  # constructing it calls nothing
    assert not isinstance(llm, MockLLM)
    assert llm.mode == "live" and llm.model == "claude-haiku-5-5"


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
                                    **FAST, "seed": 3}, headers=auth)
    assert r.status_code == 200
    body = r.json()
    assert body["solver_info"]["solver"] == "memetic_ga"
    assert body["evaluation"]["metrics"]["n_hard_violations"] == 0
    plan = body["plan"]

    r2 = client.post("/validate", json=plan, headers=auth)
    assert r2.status_code == 200
    assert r2.json()["n_violations"] == 0
    # the same plan and week score the same wherever they are evaluated
    r3 = client.post("/validate", json={**plan, "week": {"week_start": WEEK.isoformat()}},
                     headers=auth)
    assert r3.json()["evaluation"] == body["evaluation"]


def test_repair_endpoint(client, auth):
    solved = client.post("/solve", json={"week": {"week_start": WEEK.isoformat()},
                                         **FAST, "seed": 3}, headers=auth).json()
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
    # the repaired plan comes with its own figures, the ones /validate gives
    again = client.post("/validate", json={**body["plan"], "week": payload["week"]},
                        headers=auth).json()
    assert body["evaluation"] == again["evaluation"]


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
                                         **FAST, "seed": 3}, headers=auth).json()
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
                                           **FAST, "seed": 1},
                           headers=auth).status_code == 200
    r = client.post("/solve", json={"week": {"week_start": WEEK.isoformat()},
                                    **FAST, "seed": 1}, headers=auth)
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


# ------------------------------------------------- product solver and params
def test_solve_offers_only_the_product_solver(client, auth):
    import app as app_mod
    for method in ("greedy", "cpsat", "annealing", "ga"):
        r = client.post("/solve", json={"week": {"week_start": WEEK.isoformat()},
                                        "method": method}, headers=auth)
        assert r.status_code == 400
    r = client.post("/solve", json={"week": {"week_start": WEEK.isoformat()},
                                    "method": app_mod.PRODUCT_SOLVER, **FAST}, headers=auth)
    assert r.status_code == 200


def test_solve_params_are_bounded(client, auth):
    week = {"week_start": WEEK.isoformat()}
    r = client.post("/solve", json={"week": week, "params": {"bogus": 1}}, headers=auth)
    assert r.status_code == 400
    r = client.post("/solve", json={"week": week, "params": {"population": 10_000}}, headers=auth)
    assert r.status_code == 400
    # the local search of the memetic GA is bounded too
    r = client.post("/solve", json={"week": week, "params": {"ls_final_budget": 10**9}},
                    headers=auth)
    assert r.status_code == 400
    r = client.post("/solve", json={"week": week, "params": {"ls_budget": 5, **FAST["params"]}},
                    headers=auth)
    assert r.status_code == 200


# ------------------------------------------------------- the business's data
def business_data(rename: dict[str, str] | None = None) -> dict:
    """The sample as the app stores it, with PocketBase-like record ids."""
    from shiftplanner.business import sample_data

    data = sample_data()
    staff = []
    for i, e in enumerate(data["employees"]):
        e = {**e, "id": f"rec{i:011d}", "collectionId": "pbc_x"}
        if rename and e["display_name"] in rename:
            e["display_name"] = rename[e["display_name"]]
        staff.append(e)
    return {"business": "b1", "employees": staff, "settings": data["settings"]}


def test_sample_endpoint(client, auth):
    assert client.get("/sample").status_code == 401
    r = client.get("/sample", headers=auth)
    assert r.status_code == 200
    body = r.json()
    assert "employees" not in body["settings"]
    assert len(body["employees"]) == 26  # 25 day staff + the night watchman
    first = body["employees"][0]
    assert {"display_name", "role", "positions", "primary", "experience",
            "is_key", "planned", "tags", "active"} <= set(first)


def test_solve_and_validate_with_business_data(client, auth):
    data = business_data()
    r = client.post("/solve", json={"week": {"week_start": WEEK.isoformat()},
                                    **FAST, **data}, headers=auth)
    assert r.status_code == 200, r.text
    plan = r.json()["plan"]
    staff_ids = {e["id"] for e in data["employees"]}
    assert {a["employee_id"] for a in plan["assignments"]} <= staff_ids
    r = client.post("/validate", json={**plan, **data}, headers=auth)
    assert r.status_code == 200 and r.json()["n_violations"] == 0
    # the same plan does not parse against the sample's ids
    assert client.post("/validate", json=plan, headers=auth).status_code == 422


def test_employee_can_score_fatigue_with_previous_week(client, auth):
    data = business_data()
    worker = next(e for e in data["employees"] if e["planned"] and e["primary"])
    payload = {
        **data, "week_start": WEEK.isoformat(),
        "assignments": [{"employee_id": worker["id"], "date": WEEK.isoformat(),
                         "shift": "EVENING", "position": worker["primary"], "overtime_h": 1}],
        "week": {"week_start": WEEK.isoformat(), "prev_tail": {worker["id"]: [0, 0, 0, 0, 1, 2]}},
    }
    r = client.post("/fatigue", json=payload, headers={"Authorization": "Bearer emp-token"})
    assert r.status_code == 200, r.text
    scores = {row["employee_id"]: row for row in r.json()["fatigue"]}
    assert set(scores) == {e["id"] for e in data["employees"] if e["planned"]}
    assert scores[worker["id"]] == {
        "employee_id": worker["id"], "score": 16, "level": "low",
        "weekly_hours": 8.5, "consecutive_days": 3, "late_shifts": 1,
        "strongest_rule": "light_hours",
    }


def test_fatigue_requires_auth_and_own_business(client, auth):
    payload = {**business_data(), "week_start": WEEK.isoformat(), "assignments": []}
    assert client.post("/fatigue", json=payload).status_code == 401
    headers = {"Authorization": "Bearer emp-token"}
    assert client.post("/fatigue", json={**payload, "business": "b2"}, headers=headers).status_code == 403


def test_business_must_be_the_callers(client, auth):
    week = {"week_start": WEEK.isoformat()}
    data = business_data()
    r = client.post("/solve", json={"week": week, **FAST, **data, "business": "b2"}, headers=auth)
    assert r.status_code == 403
    no_business = {k: v for k, v in data.items() if k != "business"}
    r = client.post("/solve", json={"week": week, **FAST, **no_business}, headers=auth)
    assert r.status_code == 403
    r = client.post("/solve", json={"week": week, **FAST, **data},
                    headers={"Authorization": "Bearer new-token"})
    assert r.status_code == 403
    r = client.post("/explain", json={"facts": {}, **data, "business": "b2"},
                    headers={"Authorization": "Bearer emp-token"})
    assert r.status_code == 403


def test_invalid_business_data(client, auth):
    data = business_data()
    data["employees"][3]["positions"] = ["SPACESHIP"]
    r = client.post("/solve", json={"week": {"week_start": WEEK.isoformat()}, **FAST, **data},
                    headers=auth)
    assert r.status_code == 422
    assert "SPACESHIP" in r.json()["detail"]


def test_parse_request_knows_the_business_staff(client, auth):
    data = business_data(rename={"Ece": "Nehir"})
    r = client.post("/parse-request", json={
        "message": "abi yarın gelemiyorum annem hastanede",
        "sender": "Nehir", "sent_at": "2026-07-15T21:30:00", **data}, headers=auth)
    assert r.status_code == 200
    assert r.json()["employee"] == "Nehir"


def test_repair_accepts_staff_record_ids(client, auth):
    data = business_data()
    week = {"week_start": WEEK.isoformat()}
    solved = client.post("/solve", json={"week": week, **FAST, "seed": 3, **data},
                         headers=auth).json()
    buse = next(e["id"] for e in data["employees"] if e["display_name"] == "Buse")
    r = client.post("/repair", json={
        "week": week, "plan": solved["plan"], **data,
        "event": {"kind": "personal", "day": 4, "arrive_day": 3, "arrive_hour": 21,
                  "employee": buse, "message": "yarın gelemiyorum"}}, headers=auth)
    assert r.status_code == 200
    assert all(d["employee"] in {e["display_name"] for e in data["employees"]} | {
        e["id"] for e in data["employees"]} for d in r.json()["diff"])
