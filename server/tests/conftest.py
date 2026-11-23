"""Throwaway PocketBase for the access-rule tests.

Each test session starts the pinned PocketBase binary on a free port with a
temporary data directory, applies server/pb_migrations, creates a superuser
and builds two businesses through the public API, the way the app does it.

The binary is server/bin/pocketbase(.exe) (server/download.ps1), or the path
in PB_BIN. Without it the tests are skipped.
"""
from __future__ import annotations

import os
import shutil
import socket
import subprocess
import sys
import tempfile
import time
from dataclasses import dataclass, field
from pathlib import Path

import httpx
import pytest

SERVER_DIR = Path(__file__).resolve().parents[1]
MIGRATIONS = SERVER_DIR / "pb_migrations"
SU_EMAIL = "superuser@example.test"
SU_PASSWORD = "superuser-pass-123"
PASSWORD = "user-pass-12345"


def pb_binary() -> Path | None:
    env = os.environ.get("PB_BIN")
    if env:
        return Path(env)
    exe = "pocketbase.exe" if sys.platform == "win32" else "pocketbase"
    path = SERVER_DIR / "bin" / exe
    return path if path.exists() else None


def free_port() -> int:
    with socket.socket() as s:
        s.bind(("127.0.0.1", 0))
        return s.getsockname()[1]


class PocketBase:
    """A PocketBase process on a free port with its own data directory."""

    def __init__(self, binary: Path):
        self.binary = binary
        self.tmp = Path(tempfile.mkdtemp(prefix="pb-test-"))
        self.data = self.tmp / "pb_data"
        self.port = free_port()
        self.url = f"http://127.0.0.1:{self.port}"
        self.proc: subprocess.Popen | None = None

    def _run(self, *args: str) -> None:
        subprocess.run([str(self.binary), *args, "--dir", str(self.data),
                        "--migrationsDir", str(MIGRATIONS)],
                       check=True, capture_output=True, timeout=60)

    def start(self) -> "PocketBase":
        self._run("migrate", "up")
        self._run("superuser", "upsert", SU_EMAIL, SU_PASSWORD)
        self.proc = subprocess.Popen(
            [str(self.binary), "serve", "--http", f"127.0.0.1:{self.port}",
             "--dir", str(self.data), "--migrationsDir", str(MIGRATIONS)],
            stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        deadline = time.time() + 20
        while time.time() < deadline:
            try:
                if httpx.get(f"{self.url}/api/health", timeout=1).status_code == 200:
                    return self
            except httpx.HTTPError:
                pass
            time.sleep(0.1)
        self.stop()
        raise RuntimeError("PocketBase did not start")

    def stop(self) -> None:
        if self.proc and self.proc.poll() is None:
            self.proc.terminate()
            try:
                self.proc.wait(timeout=10)
            except subprocess.TimeoutExpired:
                self.proc.kill()
        shutil.rmtree(self.tmp, ignore_errors=True)

    def client(self, token: str | None = None) -> httpx.Client:
        headers = {"Authorization": token} if token else {}
        return httpx.Client(base_url=self.url, headers=headers, timeout=10)

    def superuser_token(self) -> str:
        r = httpx.post(f"{self.url}/api/collections/_superusers/auth-with-password",
                       json={"identity": SU_EMAIL, "password": SU_PASSWORD})
        r.raise_for_status()
        return r.json()["token"]


@pytest.fixture(scope="session")
def pb_bin() -> Path:
    binary = pb_binary()
    if binary is None:
        pytest.skip("PocketBase binary not found (run server/download.ps1 or set PB_BIN)")
    return binary


@pytest.fixture(scope="session")
def pb(pb_bin):
    server = PocketBase(pb_bin).start()
    # The tests sign in many accounts from one IP; exempt it from the
    # per-IP limits here. test_settings.py checks the limits on their own
    # instance.
    with server.client(server.superuser_token()) as su:
        settings = su.get("/api/settings").json()
        rl = settings["rateLimits"]
        rl["excludedIPs"] = ["127.0.0.1"]
        su.patch("/api/settings", json={"rateLimits": rl}).raise_for_status()
    yield server
    server.stop()


# ---------------------------------------------------------------- the world
@dataclass
class Tenant:
    """One business with its manager, staff records and employee accounts."""

    business: str
    manager: dict
    manager_token: str
    staff: list[str] = field(default_factory=list)  # employees record ids
    users: dict[str, dict] = field(default_factory=dict)  # label -> user record
    tokens: dict[str, str] = field(default_factory=dict)  # label -> token


def sign_in(pb: PocketBase, email: str) -> tuple[dict, str]:
    r = httpx.post(f"{pb.url}/api/collections/users/auth-with-password",
                   json={"identity": email, "password": PASSWORD})
    assert r.status_code == 200, r.text
    return r.json()["record"], r.json()["token"]


def sign_up_manager(pb: PocketBase, email: str) -> tuple[dict, str]:
    with pb.client() as guest:
        r = guest.post("/api/collections/users/records", json={
            "email": email, "password": PASSWORD, "passwordConfirm": PASSWORD,
            "name": email.split("@")[0], "role": "manager"})
        assert r.status_code == 200, r.text
    return sign_in(pb, email)


def build_tenant(pb: PocketBase, tag: str, n_staff: int) -> Tenant:
    """Registration flow of docs/schema.md, all through public rules."""
    manager, token = sign_up_manager(pb, f"manager-{tag}@example.test")
    with pb.client(token) as c:
        r = c.post("/api/collections/businesses/records",
                   json={"name": f"Club {tag}", "owner": manager["id"],
                         "settings": {"seed": tag}})
        assert r.status_code == 200, r.text
        business = r.json()["id"]
        r = c.patch(f"/api/collections/users/records/{manager['id']}",
                    json={"business": business})
        assert r.status_code == 200, r.text
    manager, token = sign_in(pb, f"manager-{tag}@example.test")
    tenant = Tenant(business=business, manager=manager, manager_token=token)

    # staff records in one batch request, as the app seeds the sample
    with pb.client(token) as c:
        r = c.post("/api/batch", json={"requests": [
            {"method": "POST", "url": "/api/collections/employees/records",
             "body": {"business": business, "display_name": f"{tag}-staff-{i}",
                      "role": "POOL", "positions": ["FLOOR_LOW"], "primary": "FLOOR_LOW",
                      "experience": 2, "planned": True, "active": True, "tags": []}}
            for i in range(n_staff)]})
        assert r.status_code == 200, r.text
        tenant.staff = [item["body"]["id"] for item in r.json()]

        # employee accounts; the last one is not linked to a staff record
        for i, label in enumerate(["emp1", "emp2", "unlinked"]):
            body = {"email": f"{label}-{tag}@example.test", "password": PASSWORD,
                    "passwordConfirm": PASSWORD, "name": label, "role": "employee",
                    "business": business}
            if label != "unlinked":
                body["employee"] = tenant.staff[i]
            r = c.post("/api/collections/users/records", json=body)
            assert r.status_code == 200, r.text
    for label in ["emp1", "emp2", "unlinked"]:
        tenant.users[label], tenant.tokens[label] = sign_in(pb, f"{label}-{tag}@example.test")
    return tenant


@pytest.fixture(scope="session")
def a(pb) -> Tenant:
    return build_tenant(pb, "a", 4)


@pytest.fixture(scope="session")
def b(pb) -> Tenant:
    return build_tenant(pb, "b", 2)
