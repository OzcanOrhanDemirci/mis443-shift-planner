"""Access-rule tests against a real PocketBase (rules: docs/schema.md).

For each rule: the allowed call passes, the disallowed one is refused, and
another business stays invisible. PocketBase answers a refused create with
400, a refused view/update/delete with 404 (the record is "not there" for
the caller), a locked rule with 403, and filters refused rows out of lists.
"""
from __future__ import annotations

import itertools

import pytest

from conftest import PASSWORD, sign_in

_n = itertools.count()


def col(name: str) -> str:
    return f"/api/collections/{name}/records"


def ids(resp) -> set[str]:
    assert resp.status_code == 200, resp.text
    return {item["id"] for item in resp.json()["items"]}


@pytest.fixture()
def as_(pb):
    clients = []

    def make(token=None):
        c = pb.client(token)
        clients.append(c)
        return c

    yield make
    for c in clients:
        c.close()


# =================================================================== users
def guest_signup(guest, **extra):
    n = next(_n)
    body = {"email": f"guest{n}@example.test", "password": PASSWORD,
            "passwordConfirm": PASSWORD, "name": f"guest{n}", **extra}
    return guest.post(col("users"), json=body)


def test_signup_only_as_manager_without_business(as_, a):
    guest = as_()
    assert guest_signup(guest, role="manager").status_code == 200
    assert guest_signup(guest, role="employee").status_code == 400
    assert guest_signup(guest).status_code == 400
    assert guest_signup(guest, role="manager", business=a.business).status_code == 400
    assert guest_signup(guest, role="manager", employee=a.staff[0]).status_code == 400


def test_new_manager_can_only_link_a_business_they_own(pb, as_, a, b):
    guest = as_()
    email = f"guest{next(_n)}@example.test"
    r = guest.post(col("users"), json={"email": email, "password": PASSWORD,
                                       "passwordConfirm": PASSWORD, "role": "manager"})
    assert r.status_code == 200
    me, token = sign_in(pb, email)
    c = as_(token)
    # someone else's business: refused
    assert c.patch(f"{col('users')}/{me['id']}", json={"business": a.business}).status_code == 404
    # a business owned by someone else cannot be created either
    r = c.post(col("businesses"), json={"name": "x", "owner": a.manager["id"]})
    assert r.status_code == 400
    # their own: allowed, and the owner sees it before linking
    r = c.post(col("businesses"), json={"name": "Own club", "owner": me["id"]})
    assert r.status_code == 200
    own = r.json()["id"]
    assert ids(c.get(col("businesses"))) == {own}
    assert c.patch(f"{col('users')}/{me['id']}", json={"business": own}).status_code == 200
    # leaving or moving away from it again is refused
    assert c.patch(f"{col('users')}/{me['id']}", json={"business": ""}).status_code == 404
    assert c.patch(f"{col('users')}/{me['id']}", json={"business": b.business}).status_code == 404


def test_manager_with_business_cannot_create_another(as_, a):
    r = as_(a.manager_token).post(col("businesses"),
                                  json={"name": "second", "owner": a.manager["id"]})
    assert r.status_code == 400


def test_nobody_changes_own_role(as_, a):
    emp = a.users["emp1"]
    c = as_(a.tokens["emp1"])
    assert c.patch(f"{col('users')}/{emp['id']}", json={"role": "manager"}).status_code == 404
    m = as_(a.manager_token)
    assert m.patch(f"{col('users')}/{a.manager['id']}", json={"role": "employee"}).status_code == 404
    # nor the manager for an employee
    assert m.patch(f"{col('users')}/{emp['id']}", json={"role": "manager"}).status_code == 404


def test_employee_cannot_change_own_business_or_staff_link(as_, a, b):
    emp = a.users["emp1"]
    c = as_(a.tokens["emp1"])
    url = f"{col('users')}/{emp['id']}"
    assert c.patch(url, json={"business": b.business}).status_code == 404
    assert c.patch(url, json={"business": ""}).status_code == 404
    assert c.patch(url, json={"employee": a.staff[3]}).status_code == 404
    # harmless own fields are fine, and sending the same values is fine
    r = c.patch(url, json={"name": "Emp One", "role": "employee", "business": a.business})
    assert r.status_code == 200


def test_manager_creates_employee_accounts_only_in_own_business(as_, a, b):
    m = as_(a.manager_token)

    def new_user(**extra):
        n = next(_n)
        return m.post(col("users"), json={"email": f"made{n}@example.test", "password": PASSWORD,
                                          "passwordConfirm": PASSWORD, **extra})

    assert new_user(role="employee", business=a.business, employee=a.staff[3]).status_code == 200
    assert new_user(role="employee", business=b.business).status_code == 400
    assert new_user(role="manager", business=a.business).status_code == 400
    assert new_user(role="employee", business=a.business, employee=b.staff[0]).status_code == 400
    # employees cannot open accounts
    e = as_(a.tokens["emp1"])
    r = e.post(col("users"), json={"email": "x@example.test", "password": PASSWORD,
                                   "passwordConfirm": PASSWORD, "role": "employee",
                                   "business": a.business})
    assert r.status_code == 400


def test_manager_manages_own_employees_only(as_, a, b):
    m = as_(a.manager_token)
    unlinked = a.users["unlinked"]
    # link to a staff record of the own business: yes; of another: no
    url = f"{col('users')}/{unlinked['id']}"
    assert m.patch(url, json={"employee": b.staff[0]}).status_code == 404
    assert m.patch(url, json={"employee": a.staff[2]}).status_code == 200
    assert m.patch(url, json={"employee": ""}).status_code == 200
    # cannot move an employee to another business
    assert m.patch(url, json={"business": b.business}).status_code == 404
    # password reset without the old password (manage rule)
    assert m.patch(url, json={"password": PASSWORD, "passwordConfirm": PASSWORD}).status_code == 200
    # another business's users: invisible and untouchable
    other = b.users["emp1"]["id"]
    assert m.get(f"{col('users')}/{other}").status_code == 404
    assert m.patch(f"{col('users')}/{other}", json={"name": "x"}).status_code == 404
    assert m.delete(f"{col('users')}/{other}").status_code == 404
    # an employee cannot edit a colleague
    e = as_(a.tokens["emp1"])
    assert e.patch(f"{col('users')}/{a.users['emp2']['id']}", json={"name": "x"}).status_code == 404


def test_users_visible_within_business_only(as_, a, b):
    expected = {a.manager["id"], *(u["id"] for u in a.users.values())}
    seen = ids(as_(a.tokens["emp1"]).get(col("users"), params={"perPage": 200}))
    assert expected <= seen
    assert not seen & {b.manager["id"], *(u["id"] for u in b.users.values())}
    assert ids(as_().get(col("users"))) == set()


def test_delete_user_only_manager_of_own_employee(pb, as_, a):
    m = as_(a.manager_token)
    r = m.post(col("users"), json={"email": f"tmp{next(_n)}@example.test", "password": PASSWORD,
                                   "passwordConfirm": PASSWORD, "role": "employee",
                                   "business": a.business})
    victim = r.json()["id"]
    assert as_(a.tokens["emp1"]).delete(f"{col('users')}/{victim}").status_code == 404
    assert m.delete(f"{col('users')}/{a.manager['id']}").status_code == 404
    assert m.delete(f"{col('users')}/{victim}").status_code == 204


# ============================================================== businesses
def test_business_visibility_and_update(as_, a, b):
    e = as_(a.tokens["emp1"])
    assert ids(e.get(col("businesses"))) == {a.business}
    assert e.get(f"{col('businesses')}/{b.business}").status_code == 404
    assert e.patch(f"{col('businesses')}/{a.business}", json={"name": "x"}).status_code == 404
    m = as_(a.manager_token)
    url = f"{col('businesses')}/{a.business}"
    assert m.patch(url, json={"settings": {"seed": "a", "edited": True}}).status_code == 200
    assert m.patch(url, json={"owner": b.manager["id"]}).status_code == 404
    assert m.patch(f"{col('businesses')}/{b.business}", json={"name": "x"}).status_code == 404
    assert m.delete(url).status_code == 403


# =============================================================== employees
def test_employees_scoped_and_manager_written(as_, a, b):
    e = as_(a.tokens["emp1"])
    assert ids(e.get(col("employees"))) == set(a.staff)
    assert e.get(f"{col('employees')}/{b.staff[0]}").status_code == 404
    assert e.post(col("employees"), json={"business": a.business, "display_name": "x"}).status_code == 400
    assert e.patch(f"{col('employees')}/{a.staff[0]}", json={"experience": 3}).status_code == 404
    m = as_(a.manager_token)
    assert m.post(col("employees"), json={"business": b.business, "display_name": "x"}).status_code == 400
    assert m.patch(f"{col('employees')}/{a.staff[3]}", json={"business": b.business}).status_code == 404
    assert m.patch(f"{col('employees')}/{a.staff[3]}", json={"is_key": True}).status_code == 200
    r = m.post(col("employees"), json={"business": a.business, "display_name": "Temp"})
    assert r.status_code == 200
    assert m.delete(f"{col('employees')}/{r.json()['id']}").status_code == 204
    # batch writes go through the same rules
    r = e.post("/api/batch", json={"requests": [
        {"method": "POST", "url": col("employees"),
         "body": {"business": a.business, "display_name": "sneaky"}}]})
    assert r.status_code == 400


# =============================================================== schedules
@pytest.fixture(scope="module")
def plans(pb, a):
    c = pb.client(a.manager_token)
    out = {}
    for status, version in (("draft", 1), ("published", 2)):
        r = c.post(col("schedules"), json={
            "business": a.business, "week_start": "2026-07-13 00:00:00.000Z",
            "status": status, "version": version, "plan": {"assignments": []},
            "created_by": a.manager["id"]})
        assert r.status_code == 200, r.text
        out[status] = r.json()["id"]
    c.close()
    return out


def test_employee_reads_only_published_schedules(as_, a, plans):
    e = as_(a.tokens["emp1"])
    assert ids(e.get(col("schedules"))) == {plans["published"]}
    assert e.get(f"{col('schedules')}/{plans['draft']}").status_code == 404
    assert ids(as_(a.manager_token).get(col("schedules"))) == set(plans.values())


def test_schedules_written_by_manager_only(as_, a, b, plans):
    e = as_(a.tokens["emp1"])
    body = {"business": a.business, "week_start": "2026-07-20 00:00:00.000Z",
            "status": "draft", "version": 1, "created_by": a.users["emp1"]["id"]}
    assert e.post(col("schedules"), json=body).status_code == 400
    assert e.patch(f"{col('schedules')}/{plans['published']}", json={"version": 9}).status_code == 404
    m = as_(a.manager_token)
    assert m.post(col("schedules"), json={**body, "created_by": a.users["emp1"]["id"]}).status_code == 400
    assert m.post(col("schedules"), json={**body, "business": b.business,
                                          "created_by": a.manager["id"]}).status_code == 400
    assert m.patch(f"{col('schedules')}/{plans['draft']}", json={"status": "published"}).status_code == 200
    assert m.patch(f"{col('schedules')}/{plans['draft']}", json={"status": "draft"}).status_code == 200


def test_other_business_sees_no_schedules(as_, b, plans):
    assert ids(as_(b.manager_token).get(col("schedules"))) == set()
    assert as_(b.manager_token).get(f"{col('schedules')}/{plans['published']}").status_code == 404


# ================================================================ requests
def new_request(client, t, employee, counterpart="", **extra):
    body = {"business": t.business, "employee": employee, "counterpart": counterpart,
            "raw_text": "cumartesi takas yapalım mı", "source": "app",
            "status": "pending", **extra}
    return client.post(col("requests"), json=body)


def test_employee_requests_only_in_own_name(as_, a, b):
    e = as_(a.tokens["emp1"])
    me, mate = a.staff[0], a.staff[1]
    assert new_request(e, a, me).status_code == 200
    assert new_request(e, a, mate).status_code == 400
    assert new_request(e, a, me, status="approved").status_code == 400
    assert new_request(e, a, me, decided_by=a.manager["id"]).status_code == 400
    assert new_request(e, a, me, counterpart=b.staff[0]).status_code == 400
    assert new_request(e, a, me, counterpart=me).status_code == 400
    assert new_request(e, a, me, status="needs_clarification").status_code == 200
    # an account without a staff record cannot file requests at all
    assert new_request(as_(a.tokens["unlinked"]), a, me).status_code == 400
    # the manager may file on anyone's behalf, inside the business
    m = as_(a.manager_token)
    assert new_request(m, a, mate, source="manager").status_code == 200
    assert new_request(m, a, b.staff[0]).status_code == 400


def test_swap_flow(as_, a, b):
    me, mate, third = a.staff[0], a.staff[1], a.staff[2]
    e1, e2 = as_(a.tokens["emp1"]), as_(a.tokens["emp2"])
    r = new_request(e1, a, me, counterpart=mate)
    assert r.status_code == 200
    url = f"{col('requests')}/{r.json()['id']}"

    # who sees it
    assert e2.get(url).status_code == 200
    assert as_(a.tokens["unlinked"]).get(url).status_code == 404
    assert ids(as_(a.tokens["unlinked"]).get(col("requests"))) == set()
    assert as_(b.manager_token).get(url).status_code == 404

    # only the counterpart accepts, and changes nothing else
    assert e1.patch(url, json={"status": "counterpart_accepted"}).status_code == 404
    assert e2.patch(url, json={"status": "approved"}).status_code == 404
    assert e2.patch(url, json={"status": "counterpart_accepted", "raw_text": "x"}).status_code == 404
    assert e2.patch(url, json={"status": "counterpart_accepted", "counterpart": third}).status_code == 404
    assert e2.patch(url, json={"status": "counterpart_accepted"}).status_code == 200
    assert e2.patch(url, json={"status": "pending"}).status_code == 404

    # only a manager decides, and signs the decision
    m = as_(a.manager_token)
    assert e1.patch(url, json={"status": "approved"}).status_code == 404
    assert m.patch(url, json={"status": "approved"}).status_code == 404
    assert m.patch(url, json={"status": "approved", "decided_by": a.users["emp1"]["id"]}).status_code == 404
    assert as_(b.manager_token).patch(url, json={"status": "approved",
                                                 "decided_by": b.manager["id"]}).status_code == 404
    r = m.patch(url, json={"status": "approved", "decided_by": a.manager["id"],
                           "decided_at": "2026-07-15 10:00:00.000Z"})
    assert r.status_code == 200
    assert m.patch(url, json={"counterpart": b.staff[0]}).status_code == 404
    assert e1.delete(url).status_code == 404


def test_swap_decline(as_, a, b):
    me, mate, third = a.staff[0], a.staff[1], a.staff[2]
    e1, e2 = as_(a.tokens["emp1"]), as_(a.tokens["emp2"])
    m = as_(a.manager_token)
    signed = {"decided_by": a.manager["id"], "decided_at": "2026-07-15 10:00:00.000Z"}
    r = new_request(e1, a, me, counterpart=mate)
    assert r.status_code == 200
    url = f"{col('requests')}/{r.json()['id']}"

    # nobody files a request that is already declined
    assert new_request(e1, a, me, counterpart=mate,
                       status="counterpart_declined").status_code == 400

    # only the counterpart declines, and changes nothing else
    assert e1.patch(url, json={"status": "counterpart_declined"}).status_code == 404
    assert as_(a.tokens["unlinked"]).patch(
        url, json={"status": "counterpart_declined"}).status_code == 404
    assert as_(b.tokens["emp1"]).patch(
        url, json={"status": "counterpart_declined"}).status_code == 404
    assert e2.patch(url, json={"status": "counterpart_declined",
                               "explanation": "x"}).status_code == 404
    assert e2.patch(url, json={"status": "counterpart_declined",
                               "counterpart": third}).status_code == 404
    assert e2.patch(url, json={"status": "counterpart_declined"}).status_code == 200

    # the requester and the manager see the answer
    assert e1.get(url).json()["status"] == "counterpart_declined"
    assert m.get(url).json()["status"] == "counterpart_declined"

    # the answer is final for both employees
    for status in ["pending", "counterpart_accepted", "counterpart_declined"]:
        assert e2.patch(url, json={"status": status}).status_code == 404
        assert e1.patch(url, json={"status": status}).status_code == 404

    # a manager cannot approve a declined swap, directly or by reopening it
    assert m.patch(url, json={"status": "approved", **signed}).status_code == 404
    assert m.patch(url, json={"status": "pending"}).status_code == 404
    assert m.patch(url, json={"status": "counterpart_accepted"}).status_code == 404
    assert m.get(url).json()["status"] == "counterpart_declined"
    # ... but still edits its other fields, and rejects it with a signature
    assert m.patch(url, json={"explanation": "karşı taraf kabul etmedi"}).status_code == 200
    assert m.patch(url, json={"status": "rejected"}).status_code == 404
    assert m.patch(url, json={"status": "rejected", **signed}).status_code == 200

    # an accepted request can no longer be declined
    r = new_request(e1, a, me, counterpart=mate)
    url = f"{col('requests')}/{r.json()['id']}"
    assert e2.patch(url, json={"status": "counterpart_accepted"}).status_code == 200
    assert e2.patch(url, json={"status": "counterpart_declined"}).status_code == 404

    # a declined request is deleted by a manager only
    r = new_request(e1, a, me, counterpart=mate)
    url = f"{col('requests')}/{r.json()['id']}"
    assert e2.patch(url, json={"status": "counterpart_declined"}).status_code == 200
    assert e1.delete(url).status_code == 404
    assert e2.delete(url).status_code == 404
    assert m.delete(url).status_code == 204


def test_employee_sees_own_and_addressed_requests_only(as_, a):
    me, mate, third = a.staff[0], a.staff[1], a.staff[2]
    m = as_(a.manager_token)
    unrelated = new_request(m, a, third).json()["id"]
    addressed = new_request(m, a, mate, counterpart=me).json()["id"]
    seen = ids(as_(a.tokens["emp1"]).get(col("requests"), params={"perPage": 200}))
    assert addressed in seen and unrelated not in seen
    assert unrelated in ids(m.get(col("requests"), params={"perPage": 200}))


# ========================================================== events, overtime
def test_events_scoped_and_manager_written(as_, a, b):
    m = as_(a.manager_token)
    r = m.post(col("events"), json={"business": a.business, "date": "2026-07-18 00:00:00.000Z",
                                    "staff_needed": 5, "note": "night event"})
    assert r.status_code == 200
    ev = r.json()["id"]
    e = as_(a.tokens["emp1"])
    assert ev in ids(e.get(col("events")))
    assert e.post(col("events"), json={"business": a.business,
                                       "date": "2026-07-19 00:00:00.000Z"}).status_code == 400
    assert e.patch(f"{col('events')}/{ev}", json={"staff_needed": 1}).status_code == 404
    assert as_(b.manager_token).get(f"{col('events')}/{ev}").status_code == 404
    assert m.post(col("events"), json={"business": b.business,
                                       "date": "2026-07-19 00:00:00.000Z"}).status_code == 400


def test_overtime_log(as_, a, b):
    m = as_(a.manager_token)
    body = {"business": a.business, "date": "2026-07-14 00:00:00.000Z", "hours": 2}
    mine = m.post(col("overtime_log"), json={**body, "employee": a.staff[0],
                                             "approved_by": a.manager["id"]})
    assert mine.status_code == 200
    other = m.post(col("overtime_log"), json={**body, "employee": a.staff[1],
                                              "approved_by": a.manager["id"]})
    assert other.status_code == 200
    assert m.post(col("overtime_log"), json={**body, "employee": a.staff[0],
                                             "approved_by": a.users["emp1"]["id"]}).status_code == 400
    assert m.post(col("overtime_log"), json={**body, "employee": b.staff[0],
                                             "approved_by": a.manager["id"]}).status_code == 400
    e = as_(a.tokens["emp1"])
    assert ids(e.get(col("overtime_log"))) == {mine.json()["id"]}
    assert e.post(col("overtime_log"), json={**body, "employee": a.staff[0],
                                             "approved_by": a.manager["id"]}).status_code == 400
    assert ids(as_(b.manager_token).get(col("overtime_log"))) == set()


# =============================================================== audit_log
def test_audit_log_append_only(as_, a, b):
    e = as_(a.tokens["emp1"])
    body = {"business": a.business, "action": "swap_accepted", "target": "requests/x",
            "diff": {"status": ["pending", "counterpart_accepted"]}}
    r = e.post(col("audit_log"), json={**body, "actor": a.users["emp1"]["id"]})
    assert r.status_code == 200
    entry = r.json()["id"]
    assert e.post(col("audit_log"), json={**body, "actor": a.manager["id"]}).status_code == 400
    assert ids(e.get(col("audit_log"))) == set()
    m = as_(a.manager_token)
    assert entry in ids(m.get(col("audit_log")))
    assert m.patch(f"{col('audit_log')}/{entry}", json={"action": "x"}).status_code == 403
    assert m.delete(f"{col('audit_log')}/{entry}").status_code == 403
    assert ids(as_(b.manager_token).get(col("audit_log"))) == set()
    assert as_(b.tokens["emp1"]).post(col("audit_log"), json={
        **body, "actor": b.users["emp1"]["id"]}).status_code == 400


# ================================================================== guests
@pytest.mark.parametrize("name", ["businesses", "employees", "schedules", "requests",
                                  "events", "overtime_log", "audit_log"])
def test_guest_sees_and_writes_nothing(as_, a, name):
    guest = as_()
    r = guest.get(col(name))
    assert r.status_code in (200, 403)
    if r.status_code == 200:
        assert r.json()["items"] == []
    assert guest.post(col(name), json={"business": a.business}).status_code in (400, 403)
