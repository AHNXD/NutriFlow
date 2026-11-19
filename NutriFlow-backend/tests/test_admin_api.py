"""Admin account routes: admin only, dietitian targets only, temporary
passwords returned once and never logged."""

import logging

import pytest
from fastapi.testclient import TestClient

from app import gotrue
from app import supabase_rest as db
from app.main import app
from app.routers import admin as admin_router

ADMIN = {
    "id": "00000000-0000-0000-0000-0000000000aa",
    "email": "a@x.io",
    "full_name": "م",
    "role": "admin",
    "disabled": False,
    "must_change_password": False,
}
FRESH_ADMIN = {**ADMIN, "id": "00000000-0000-0000-0000-0000000000ab", "must_change_password": True}
DIET = {
    "id": "00000000-0000-0000-0000-0000000000d1",
    "email": "d@x.io",
    "full_name": "د",
    "role": "dietitian",
    "disabled": False,
    "must_change_password": False,
    "phone": None,
    "created_at": "2026-11-14T00:00:00Z",
}
TOKENS = {"tok-admin": ADMIN, "tok-fresh-admin": FRESH_ADMIN, "tok-diet": DIET}


@pytest.fixture
def world(monkeypatch):
    rows = {r["id"]: dict(r) for r in (ADMIN, FRESH_ADMIN, DIET)}
    log = {"gotrue": [], "insert": [], "update": [], "deleted": [], "revoked": [], "tickets": [], "audit": []}

    async def rpc(name, args):
        if name in ("allow_password_change", "cancel_password_change"):
            log["tickets"].append((name, args["uid"]))
            return None
        assert name == "revoke_user_sessions"
        log["revoked"].append(args["uid"])

    async def get_user(token):
        if token not in TOKENS:
            raise gotrue.AuthError(401)
        return {"id": TOKENS[token]["id"]}

    async def select_one(path, params):
        if "id" in params:
            return rows.get(params["id"].removeprefix("eq."))
        email = params["email"].removeprefix("eq.")
        return next((r for r in rows.values() if r["email"] == email), None)

    async def create_user(email, password):
        log["gotrue"].append(("create", email))
        return {"id": "00000000-0000-0000-0000-0000000000d2"}

    async def update_user(uid, **fields):
        log["gotrue"].append(("update", uid, sorted(fields), fields.get("ban_duration")))
        return {"id": uid}

    async def delete_user(uid):
        log["deleted"].append(uid)

    async def insert(path, row):
        if path == "admin_audit":
            log["audit"].append(row)
            return row
        log["insert"].append((path, row))
        rows[row["id"]] = {**row, "disabled": False, "created_at": "now"}
        return rows[row["id"]]

    async def update(path, params, values):
        uid = params["id"].removeprefix("eq.")
        log["update"].append((uid, values))
        rows[uid].update(values)
        return [rows[uid]]

    monkeypatch.setattr(gotrue, "get_user", get_user)
    monkeypatch.setattr(gotrue, "admin_create_user", create_user)
    monkeypatch.setattr(gotrue, "admin_update_user", update_user)
    monkeypatch.setattr(gotrue, "admin_delete_user", delete_user)
    monkeypatch.setattr(db, "select_one", select_one)
    monkeypatch.setattr(db, "insert", insert)
    monkeypatch.setattr(db, "update", update)
    monkeypatch.setattr(db, "rpc", rpc)
    admin_router.admin_limiter.reset()
    return log


client = TestClient(app)


def auth(tok):
    return {"Authorization": f"Bearer {tok}"}


ROUTES = [
    ("/admin/dietitians", {"email": "n@x.io", "full_name": "ن"}),
    (f"/admin/dietitians/{DIET['id']}/disable", None),
    (f"/admin/dietitians/{DIET['id']}/enable", None),
    (f"/admin/dietitians/{DIET['id']}/reset-password", None),
]


@pytest.mark.parametrize("path,body", ROUTES)
def test_only_an_admin_gets_through(world, path, body):
    assert client.post(path, json=body).status_code == 401
    r = client.post(path, json=body, headers=auth("tok-diet"))
    assert (r.status_code, r.json()["detail"]["code"]) == (403, "admin_only")
    r = client.post(path, json=body, headers=auth("tok-fresh-admin"))
    assert (r.status_code, r.json()["detail"]["code"]) == (403, "password_change_required")
    assert world["gotrue"] == [] and world["insert"] == [] and world["update"] == []


def test_create_dietitian(world, caplog):
    caplog.set_level(logging.DEBUG)
    r = client.post(
        "/admin/dietitians",
        json={"email": "  New@Clinic.IO ", "full_name": " سارة ", "phone": ""},
        headers=auth("tok-admin"),
    )
    assert r.status_code == 201
    body = r.json()
    pw = body["temporary_password"]
    assert len(pw) == 14 and any(c.isdigit() for c in pw) and not set(pw) & set("0O1lI")
    assert body["account"]["email"] == "new@clinic.io" and body["account"]["full_name"] == "سارة"
    assert body["account"]["must_change_password"] is True
    assert pw not in str(body["account"]) and "temporary_password" not in body["account"]
    ((_, row),) = world["insert"]
    assert row["role"] == "dietitian" and row["created_by"] == ADMIN["id"] and row["phone"] is None
    assert r.headers["cache-control"] == "no-store"
    assert pw not in caplog.text


def test_create_refuses_bad_or_taken_input(world):
    for body in ({"email": "nope", "full_name": "x"}, {"email": "a@b.io", "full_name": "  "}, {"email": "a@b.io"}):
        assert client.post("/admin/dietitians", json=body, headers=auth("tok-admin")).status_code == 422
    r = client.post("/admin/dietitians", json={"email": "D@x.io", "full_name": "x"}, headers=auth("tok-admin"))
    assert (r.status_code, r.json()["detail"]["code"]) == (409, "email_taken")
    assert world["gotrue"] == []


def test_a_failed_account_row_removes_the_sign_in_user(world, monkeypatch):
    async def broken(path, row):
        raise db.SupabaseRestError(500, "x")

    monkeypatch.setattr(db, "insert", broken)
    r = client.post("/admin/dietitians", json={"email": "z@x.io", "full_name": "ز"}, headers=auth("tok-admin"))
    assert r.status_code == 502
    assert world["deleted"] == ["00000000-0000-0000-0000-0000000000d2"]


def test_disable_then_enable(world):
    r = client.post(f"/admin/dietitians/{DIET['id']}/disable", headers=auth("tok-admin"))
    assert r.status_code == 200
    assert world["update"] == [(DIET["id"], {"disabled": True})]
    assert world["gotrue"] == [("update", DIET["id"], ["ban_duration"], "876000h")]
    assert world["revoked"] == [DIET["id"]]  # its sessions end now
    client.post(f"/admin/dietitians/{DIET['id']}/enable", headers=auth("tok-admin"))
    assert world["update"][-1] == (DIET["id"], {"disabled": False})
    assert world["gotrue"][-1][3] == "none"


def test_reset_password_forces_a_change(world, caplog):
    caplog.set_level(logging.DEBUG)
    r = client.post(f"/admin/dietitians/{DIET['id']}/reset-password", headers=auth("tok-admin"))
    pw = r.json()["temporary_password"]
    assert r.status_code == 200 and len(pw) == 14
    assert world["gotrue"] == [("update", DIET["id"], ["password"], None)]
    assert world["update"] == [(DIET["id"], {"must_change_password": True})]
    assert world["revoked"] == [DIET["id"]]
    assert pw not in caplog.text


@pytest.mark.parametrize("target", [ADMIN["id"], "not-a-uuid", "00000000-0000-0000-0000-000000000999"])
def test_only_dietitian_accounts_are_targets(world, target):
    for action in ("disable", "enable", "reset-password"):
        r = client.post(f"/admin/dietitians/{target}/{action}", headers=auth("tok-admin"))
        assert r.status_code == 404
    assert world["gotrue"] == [] and world["update"] == []


def test_temporary_passwords_differ():
    assert len({admin_router.temporary_password() for _ in range(50)}) == 50


# ------------------------------------------- a sign-in user left behind

ORPHAN = "00000000-0000-0000-0000-0000000000e1"


@pytest.fixture
def orphan(world, monkeypatch):
    """Auth already has o@x.io (a create that timed out after Auth made the
    user, or a cleanup that failed), but there is no accounts row."""

    async def taken(email, password):
        world["gotrue"].append(("create", email))
        raise gotrue.AuthError(409, "email already registered")

    async def find(email):
        world["gotrue"].append(("find", email))
        return {"id": ORPHAN, "email": email} if email == "o@x.io" else None

    monkeypatch.setattr(gotrue, "admin_create_user", taken)
    monkeypatch.setattr(gotrue, "admin_find_user_by_email", find, raising=False)
    return world


def test_a_sign_in_user_without_an_account_is_taken_over(orphan, caplog):
    caplog.set_level(logging.DEBUG)
    r = client.post("/admin/dietitians", json={"email": "O@x.io", "full_name": "أ"}, headers=auth("tok-admin"))
    assert r.status_code == 201, r.text
    body = r.json()
    pw = body["temporary_password"]
    assert body["account"]["id"] == ORPHAN and body["account"]["email"] == "o@x.io"
    ((_, row),) = orphan["insert"]
    assert row["id"] == ORPHAN and row["role"] == "dietitian" and row["must_change_password"] is True
    # The row is claimed first, then the left-behind user gets a fresh
    # password (through a ticket) and a confirmed email, and loses any session.
    assert orphan["gotrue"][-1] == ("update", ORPHAN, ["email_confirm", "password"], None)
    assert orphan["tickets"] == [("allow_password_change", ORPHAN)]
    assert orphan["revoked"] == [ORPHAN]
    assert orphan["deleted"] == []
    assert pw not in caplog.text


def test_an_email_auth_has_for_no_one_found_stays_taken(orphan):
    r = client.post("/admin/dietitians", json={"email": "p@x.io", "full_name": "ب"}, headers=auth("tok-admin"))
    assert (r.status_code, r.json()["detail"]["code"]) == (409, "email_taken")
    assert orphan["insert"] == [] and orphan["deleted"] == []


def test_a_take_over_that_loses_the_race_changes_nothing(orphan, monkeypatch):
    async def conflict(path, row):
        raise db.SupabaseRestError(409, "duplicate key")

    monkeypatch.setattr(db, "insert", conflict)
    r = client.post("/admin/dietitians", json={"email": "o@x.io", "full_name": "أ"}, headers=auth("tok-admin"))
    assert (r.status_code, r.json()["detail"]["code"]) == (409, "email_taken")
    # Whoever won keeps their user and password.
    assert [c for c in orphan["gotrue"] if c[0] == "update"] == [] and orphan["deleted"] == []


def test_a_failed_cleanup_is_logged_for_an_operator(world, monkeypatch, caplog):
    async def broken(path, row):
        raise db.SupabaseRestError(500, "x")

    async def delete_fails(uid):
        raise gotrue.AuthError(502)

    monkeypatch.setattr(db, "insert", broken)
    monkeypatch.setattr(gotrue, "admin_delete_user", delete_fails)
    caplog.set_level(logging.WARNING)
    r = client.post("/admin/dietitians", json={"email": "z@x.io", "full_name": "ز"}, headers=auth("tok-admin"))
    assert r.status_code == 502
    assert "00000000-0000-0000-0000-0000000000d2" in caplog.text


def test_auth_refusing_the_password_is_not_a_taken_email(world, monkeypatch):
    async def weak(email, password):
        raise gotrue.AuthError(422, "weak password")

    monkeypatch.setattr(gotrue, "admin_create_user", weak)
    r = client.post("/admin/dietitians", json={"email": "w@x.io", "full_name": "و"}, headers=auth("tok-admin"))
    assert r.status_code == 502 and r.json()["detail"]["code"] != "email_taken"
