"""Server settings set by the migrations: rate limiting, backups, sign-in."""
from __future__ import annotations

import time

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


def test_seeding_the_sample_fits_the_rate_limits(fresh):
    """A manager creates ~25 staff records at once when seeding the sample;
    the default 20 creates per 5 s would refuse that."""
    from conftest import sign_up_manager

    time.sleep(3.5)  # let the auth bucket emptied by the test above refill
    manager, token = sign_up_manager(fresh, "seeder@example.test")
    with fresh.client(token) as c:
        business = c.post("/api/collections/businesses/records",
                          json={"name": "Seeded", "owner": manager["id"]}).json()["id"]
        c.patch(f"/api/collections/users/records/{manager['id']}",
                json={"business": business}).raise_for_status()
        r = c.post("/api/batch", json={"requests": [
            {"method": "POST", "url": "/api/collections/employees/records",
             "body": {"business": business, "display_name": f"staff {i}"}}
            for i in range(25)]})
    assert r.status_code == 200, r.text