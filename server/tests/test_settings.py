"""Server settings set by the migrations: rate limiting, backups, sign-in."""
from __future__ import annotations

import httpx
import pytest

from conftest import PocketBase


@pytest.fixture(scope="module")
def fresh(pb_bin):
    """An instance with the settings exactly as the migrations leave them."""
    server = PocketBase(pb_bin).start()
    yield server
    server.stop()


def test_settings_from_migration(fresh):
    with fresh.client(fresh.superuser_token()) as su:
        s = su.get("/api/settings").json()
    assert s["rateLimits"]["enabled"] is True
    assert s["rateLimits"]["rules"]
    assert s["backups"]["cron"] == "0 3 * * *"
    assert s["backups"]["cronMaxKeep"] == 7
    assert s["trustedProxy"]["headers"] == ["CF-Connecting-IP"]
    assert s["batch"]["enabled"] is True


def test_auth_is_rate_limited(fresh):
    statuses = []
    for _ in range(6):
        r = httpx.post(f"{fresh.url}/api/collections/users/auth-with-password",
                       json={"identity": "nobody@example.test", "password": "wrong-pass-1"})
        statuses.append(r.status_code)
    assert 429 in statuses


def test_email_password_only(fresh):
    methods = httpx.get(f"{fresh.url}/api/collections/users/auth-methods").json()
    assert methods["password"]["enabled"] is True
    assert methods["oauth2"]["enabled"] is False
    assert methods["otp"]["enabled"] is False
