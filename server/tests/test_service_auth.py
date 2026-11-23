"""The engine service verifying real PocketBase tokens (no mocks)."""
from __future__ import annotations

import sys
from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "service"))
sys.path.insert(0, str(ROOT / "engine" / "src"))

fastapi = pytest.importorskip("fastapi")
from fastapi.testclient import TestClient  # noqa: E402

import app as service  # noqa: E402

WEEK = {"week_start": "2026-07-13"}
FAST = {"params": {"population": 10, "max_generations": 5}}


@pytest.fixture()
def engine(pb, monkeypatch):
    monkeypatch.setattr(service, "PB_URL", pb.url)
    service._auth_cache.clear()
    return TestClient(service.app)


def bearer(token: str) -> dict:
    return {"Authorization": f"Bearer {token}"}


def test_tokens_verified_against_pocketbase(engine, a):
    assert engine.get("/sample", headers=bearer("not-a-token")).status_code == 401
    assert engine.get("/sample", headers=bearer(a.tokens["emp1"])).status_code == 200
    r = engine.post("/solve", json={"week": WEEK, **FAST}, headers=bearer(a.tokens["emp1"]))
    assert r.status_code == 403
    r = engine.post("/solve", json={"week": WEEK, **FAST}, headers=bearer(a.manager_token))
    assert r.status_code == 200


def test_business_comes_from_the_token(engine, a, b):
    data = engine.get("/sample", headers=bearer(a.manager_token)).json()
    staff = [{**e, "id": f"rec{i:03d}"} for i, e in enumerate(data["employees"])]
    body = {"week": WEEK, **FAST, "employees": staff, "settings": data["settings"]}
    ok = engine.post("/solve", json={**body, "business": a.business},
                     headers=bearer(a.manager_token))
    assert ok.status_code == 200, ok.text
    other = engine.post("/solve", json={**body, "business": b.business},
                        headers=bearer(a.manager_token))
    assert other.status_code == 403
