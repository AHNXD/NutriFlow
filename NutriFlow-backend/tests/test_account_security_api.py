"""The service's side of the password guard and the audit trail: every
password it sets goes through a ticket, a take-over never adopts a user
someone has used, each admin action leaves an audit row without a
password, and refusals are logged without tokens."""

import asyncio
import json
import logging

import httpx
import pytest
import test_admin_api as admin_world
from fastapi.testclient import TestClient

from app import accounts, gotrue
from app import supabase_rest as db
from app.config import Settings
from app.main import app
from app.routers import account as account_router

# The admin routes' world (accounts in memory, Auth and the database faked).
world = admin_world.world
orphan = admin_world.orphan
ADMIN, DIET, ORPHAN, auth = admin_world.ADMIN, admin_world.DIET, admin_world.ORPHAN, admin_world.auth

client = TestClient(app)


def _audit(log, action):
    return [r for r in log["audit"] if r["action"] == action]


# ------------------------------------------------------ admin audit rows


def test_reset_password_takes_a_ticket_and_is_audited(world):
    r = client.post(f"/admin/dietitians/{DIET['id']}/reset-password", headers=auth("tok-admin"))
    assert r.status_code == 200
    pw = r.json()["temporary_password"]
    assert world["tickets"] == [("allow_password_change", DIET["id"])]
    (row,) = _audit(world, "password_reset")
    assert (row["actor"], row["target"]) == (ADMIN["id"], DIET["id"])
    assert pw not in json.dumps(world["audit"])


def test_create_disable_enable_are_audited(world):
    r = client.post("/admin/dietitians", json={"email": "n@x.io", "full_name": "ن"}, headers=auth("tok-admin"))
    assert r.status_code == 201
    pw = r.json()["temporary_password"]
    new_id = r.json()["account"]["id"]
    client.post(f"/admin/dietitians/{DIET['id']}/disable", headers=auth("tok-admin"))
    client.post(f"/admin/dietitians/{DIET['id']}/enable", headers=auth("tok-admin"))
    assert [(r["action"], r["actor"], r["target"]) for r in world["audit"]] == [
        ("dietitian_created", ADMIN["id"], new_id),
        ("dietitian_disabled", ADMIN["id"], DIET["id"]),
        ("dietitian_enabled", ADMIN["id"], DIET["id"]),
    ]
    # Creating a user sets its password at creation (an INSERT): no ticket.
    assert world["tickets"] == []
    assert pw not in json.dumps(world["audit"])


def test_refused_actions_leave_no_audit_row(world):
    for action in ("disable", "enable", "reset-password"):
        client.post(f"/admin/dietitians/{ADMIN['id']}/{action}", headers=auth("tok-admin"))
        client.post(f"/admin/dietitians/{DIET['id']}/{action}", headers=auth("tok-diet"))
    assert world["audit"] == [] and world["tickets"] == []


def test_a_failed_audit_write_is_logged_and_does_not_undo_the_action(world, monkeypatch, caplog):
    async def broken(path, row):
        raise db.SupabaseRestError(503, "down")

    monkeypatch.setattr(db, "insert", broken)
    caplog.set_level(logging.ERROR)
    r = client.post(f"/admin/dietitians/{DIET['id']}/reset-password", headers=auth("tok-admin"))
    assert r.status_code == 200
    pw = r.json()["temporary_password"]
    assert "password_reset" in caplog.text and DIET["id"] in caplog.text
    assert pw not in caplog.text


def test_audit_refuses_a_password_or_token_in_detail():
    for key in ("password", "temporary_password", "access_token"):
        with pytest.raises(ValueError):
            asyncio.run(accounts.audit("a", "password_reset", "b", {key: "x"}))
    with pytest.raises(ValueError):
        asyncio.run(accounts.audit("a", "anything", "b"))


# ------------------------------------------------------------ take-over


@pytest.mark.parametrize(
    "used",
    [
        {"last_sign_in_at": "2026-11-18T10:00:00Z"},
        {"factors": [{"id": "f1", "factor_type": "totp", "status": "verified"}]},
    ],
)
def test_a_user_someone_has_used_is_never_taken_over(orphan, monkeypatch, used, caplog):
    async def find(email):
        return {"id": ORPHAN, "email": email, **used}

    monkeypatch.setattr(gotrue, "admin_find_user_by_email", find)
    caplog.set_level(logging.WARNING)
    r = client.post("/admin/dietitians", json={"email": "o@x.io", "full_name": "أ"}, headers=auth("tok-admin"))
    assert (r.status_code, r.json()["detail"]["code"]) == (409, "email_taken")
    assert orphan["insert"] == [] and orphan["tickets"] == [] and orphan["revoked"] == []
    assert [c for c in orphan["gotrue"] if c[0] == "update"] == []
    assert orphan["audit"] == []
    assert ORPHAN in caplog.text


def test_a_take_over_confirms_the_email_ends_sessions_and_is_audited(orphan):
    r = client.post("/admin/dietitians", json={"email": "o@x.io", "full_name": "أ"}, headers=auth("tok-admin"))
    assert r.status_code == 201
    assert orphan["gotrue"][-1] == ("update", ORPHAN, ["email_confirm", "password"], None)
    assert orphan["tickets"] == [("allow_password_change", ORPHAN)]
    assert orphan["revoked"] == [ORPHAN]
    (row,) = _audit(orphan, "dietitian_taken_over")
    assert (row["actor"], row["target"]) == (ADMIN["id"], ORPHAN)


# ------------------------------------------------- the own password change


@pytest.fixture
def own(monkeypatch):
    """A dietitian on its temporary password; Auth and the database faked,
    every call in one ordered list."""
    me = {
        "id": "u-diet",
        "email": "d@x.io",
        "full_name": "د",
        "role": "dietitian",
        "disabled": False,
        "must_change_password": True,
    }
    events = []

    async def get_user(token):
        if token != "tok-me":
            raise gotrue.AuthError(401)
        return {"id": me["id"]}

    async def select_one(path, params):
        return me

    async def password_works(email, password):
        return False

    async def update_user(uid, **fields):
        events.append(("auth", uid, sorted(fields)))
        return {"id": uid}

    async def rpc(name, args):
        events.append(("rpc", name, args["uid"]))

    async def insert(path, row):
        events.append(("insert", path, row))
        return row

    async def update(path, params, values):
        events.append(("update", path, values))
        return [values]

    monkeypatch.setattr(gotrue, "get_user", get_user)
    monkeypatch.setattr(gotrue, "password_works", password_works)
    monkeypatch.setattr(gotrue, "admin_update_user", update_user)
    monkeypatch.setattr(db, "select_one", select_one)
    monkeypatch.setattr(db, "rpc", rpc)
    monkeypatch.setattr(db, "insert", insert)
    monkeypatch.setattr(db, "update", update)
    account_router.password_limiter.reset()
    return events


def test_the_own_change_takes_a_ticket_first_and_is_audited(own):
    new = "a-long-new-pass-9"
    r = client.post("/account/password", json={"new_password": new}, headers=auth("tok-me"))
    assert r.status_code == 200
    assert own[0] == ("rpc", "allow_password_change", "u-diet")
    assert own[1] == ("auth", "u-diet", ["password"])
    audit = [e[2] for e in own if e[:2] == ("insert", "admin_audit")]
    assert audit == [{"actor": "u-diet", "action": "password_changed", "target": "u-diet", "detail": {"forced": True}}]
    assert new not in json.dumps(own)


def test_rate_limited_password_changes_are_logged_without_the_token(own, caplog):
    caplog.set_level(logging.WARNING)
    for _ in range(6):
        r = client.post("/account/password", json={"new_password": "1234567890123"}, headers=auth("tok-me"))
    assert r.status_code == 429
    assert "429 rate_limited" in caplog.text and "u-diet" in caplog.text
    assert "tok-me" not in caplog.text


def test_refusals_are_logged_without_the_token(world, caplog):
    caplog.set_level(logging.WARNING)
    client.post(f"/admin/dietitians/{DIET['id']}/disable", headers=auth("tok-diet"))
    client.post(f"/admin/dietitians/{DIET['id']}/disable", headers=auth("tok-unknown"))
    assert f"403 admin_only (account {DIET['id']})" in caplog.text
    assert "401 not_authenticated" in caplog.text
    assert "tok-diet" not in caplog.text and "tok-unknown" not in caplog.text


# --------------------------------------------- gotrue.admin_set_password


@pytest.fixture
def real_gotrue(monkeypatch):
    """The real gotrue module: Auth answered by [handler], the ticket RPCs
    recorded in order with the Auth requests."""
    s = Settings(supabase_url="http://supabase.test", supabase_service_role_key="x", supabase_anon_key="anon")
    monkeypatch.setattr(gotrue, "get_settings", lambda: s)
    state = {"events": [], "answer": httpx.Response(200, json={"id": "u1"}), "rpc_fails": False}

    async def rpc(name, args):
        state["events"].append(("rpc", name, args["uid"]))
        if state["rpc_fails"]:
            raise db.SupabaseRestError(503, "down")

    def handler(request):
        state["events"].append(("auth", request.method, request.url.path, sorted(json.loads(request.content))))
        return state["answer"]

    real = httpx.AsyncClient

    def factory(*args, **kwargs):
        return real(*args, transport=httpx.MockTransport(handler), **kwargs)

    monkeypatch.setattr(gotrue.httpx, "AsyncClient", factory)
    monkeypatch.setattr(db, "rpc", rpc)
    return state


def test_set_password_issues_the_ticket_then_calls_auth(real_gotrue):
    asyncio.run(gotrue.admin_set_password("u1", "pw-1234567890", email_confirm=True))
    assert real_gotrue["events"] == [
        ("rpc", "allow_password_change", "u1"),
        ("auth", "PUT", "/auth/v1/admin/users/u1", ["email_confirm", "password"]),
    ]


def test_a_refused_change_withdraws_the_ticket(real_gotrue):
    real_gotrue["answer"] = httpx.Response(500, json={"msg": "Database error updating user"})
    with pytest.raises(gotrue.AuthError):
        asyncio.run(gotrue.admin_set_password("u1", "pw-1234567890"))
    assert real_gotrue["events"][-1] == ("rpc", "cancel_password_change", "u1")


def test_no_ticket_no_call(real_gotrue):
    real_gotrue["rpc_fails"] = True
    with pytest.raises(db.SupabaseRestError):
        asyncio.run(gotrue.admin_set_password("u1", "pw-1234567890"))
    assert [ev for ev in real_gotrue["events"] if ev[0] == "auth"] == []


def test_no_ticket_no_reset(world, monkeypatch):
    async def down(name, args):
        raise db.SupabaseRestError(503, "ConnectError")

    monkeypatch.setattr(db, "rpc", down)
    r = client.post(f"/admin/dietitians/{DIET['id']}/reset-password", headers=auth("tok-admin"))
    assert (r.status_code, r.json()["detail"]["code"]) == (503, "database_unavailable")
    assert world["gotrue"] == [] and world["update"] == [] and world["audit"] == []
