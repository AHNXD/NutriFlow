"""The service's own auth: who the caller is, admin-only routes, the
temporary-password change, security headers and the operator CLI."""

import pytest
from fastapi import Depends, FastAPI
from fastapi.testclient import TestClient

from app import accounts, cli, gotrue
from app import supabase_rest as db
from app.main import app
from app.routers import account as account_router

ROWS = {
    "tok-diet": {
        "id": "u-diet",
        "email": "d@x.io",
        "full_name": "د",
        "role": "dietitian",
        "disabled": False,
        "must_change_password": True,
    },
    "tok-admin": {
        "id": "u-admin",
        "email": "a@x.io",
        "full_name": "م",
        "role": "admin",
        "disabled": False,
        "must_change_password": False,
    },
    "tok-plain": {
        "id": "u-plain",
        "email": "p@x.io",
        "full_name": "ع",
        "role": "dietitian",
        "disabled": False,
        "must_change_password": False,
    },
    "tok-off": {
        "id": "u-off",
        "email": "o@x.io",
        "full_name": "و",
        "role": "dietitian",
        "disabled": True,
        "must_change_password": False,
    },
    "tok-ghost": None,  # signed in, but no accounts row
}


@pytest.fixture
def calls(monkeypatch):
    log = {"gotrue": [], "update": [], "logout_others": []}
    # What each account's password is right now (the temporary one for d@x.io).
    passwords = {"d@x.io": "Tmp7kQx9vWm2Pz", "p@x.io": "current-pass-9"}

    async def password_works(email, password):
        return passwords.get(email) == password

    async def logout_others(token):
        log["logout_others"].append(token)

    async def get_user(token):
        if token not in ROWS:
            raise gotrue.AuthError(401)
        uid = ROWS[token]["id"] if ROWS[token] else "u-ghost"
        return {"id": uid}

    async def select_one(path, params):
        uid = params["id"].removeprefix("eq.")
        return next((r for r in ROWS.values() if r and r["id"] == uid), None)

    async def admin_update_user(uid, **fields):
        log["gotrue"].append((uid, sorted(fields)))
        return {"id": uid}

    async def update(path, params, values):
        log["update"].append((path, params, values))
        return [values]

    monkeypatch.setattr(gotrue, "get_user", get_user)
    monkeypatch.setattr(gotrue, "password_works", password_works)
    monkeypatch.setattr(gotrue, "logout_others", logout_others)
    monkeypatch.setattr(gotrue, "admin_update_user", admin_update_user)
    monkeypatch.setattr(db, "select_one", select_one)
    monkeypatch.setattr(db, "update", update)
    account_router.password_limiter.reset()
    return log


client = TestClient(app)


def auth(tok):
    return {"Authorization": f"Bearer {tok}"}


GOOD = "a-long-new-pass-9"


@pytest.mark.parametrize("headers", [{}, {"Authorization": "Basic x"}, auth("expired")])
def test_no_valid_token_is_401(calls, headers):
    r = client.post("/account/password", json={"new_password": GOOD}, headers=headers)
    assert r.status_code == 401
    assert r.json()["detail"]["code"] == "not_authenticated"


def test_no_account_and_disabled_are_403(calls):
    for tok, code in (("tok-ghost", "no_account"), ("tok-off", "account_disabled")):
        r = client.post("/account/password", json={"new_password": GOOD}, headers=auth(tok))
        assert (r.status_code, r.json()["detail"]["code"]) == (403, code)
    assert calls["gotrue"] == [] and calls["update"] == []


def test_password_change_sets_it_and_clears_the_flag(calls):
    r = client.post("/account/password", json={"new_password": GOOD}, headers=auth("tok-diet"))
    assert r.status_code == 200
    assert calls["gotrue"] == [("u-diet", ["password"])]
    assert calls["update"] == [("accounts", {"id": "eq.u-diet"}, {"must_change_password": False})]
    # Sessions opened with the temporary password end; this one stays.
    assert calls["logout_others"] == ["tok-diet"]


def test_the_temporary_password_cannot_be_kept(calls):
    r = client.post("/account/password", json={"new_password": "Tmp7kQx9vWm2Pz"}, headers=auth("tok-diet"))
    assert (r.status_code, r.json()["detail"]["code"]) == (422, "password_unchanged")
    assert calls["gotrue"] == [] and calls["update"] == []


def test_an_ordinary_change_needs_the_current_password(calls):
    for body in ({"new_password": GOOD}, {"new_password": GOOD, "current_password": "wrong-pass-1"}):
        r = client.post("/account/password", json=body, headers=auth("tok-plain"))
        assert (r.status_code, r.json()["detail"]["code"]) == (403, "current_password_wrong")
    assert calls["gotrue"] == []
    r = client.post(
        "/account/password",
        json={"new_password": GOOD, "current_password": "current-pass-9"},
        headers=auth("tok-plain"),
    )
    assert r.status_code == 200 and calls["logout_others"] == ["tok-plain"]


@pytest.mark.parametrize("pw", ["short", "1234567890123", "aaaaaaaaaaaa", "ب" * 40])
def test_weak_or_too_long_passwords_are_refused(calls, pw):
    r = client.post("/account/password", json={"new_password": pw}, headers=auth("tok-diet"))
    assert r.status_code == 422
    assert calls["gotrue"] == []


def test_auths_own_sign_in_limit_is_a_429_not_auth_down(calls, monkeypatch):
    async def limited(email, password):
        raise gotrue.AuthError(429, "sign-in rate limit")

    monkeypatch.setattr(gotrue, "password_works", limited)
    r = client.post("/account/password", json={"new_password": GOOD}, headers=auth("tok-diet"))
    assert (r.status_code, r.json()["detail"]["code"]) == (429, "rate_limited")
    assert calls["gotrue"] == [] and calls["update"] == []


def test_password_change_is_rate_limited(calls):
    codes = [
        client.post("/account/password", json={"new_password": "1234567890123"}, headers=auth("tok-diet")).status_code
        for _ in range(6)
    ]
    assert codes == [422] * 5 + [429]


def test_only_admins_pass_require_admin(calls):
    probe = FastAPI()

    @probe.get("/x")
    async def x(a=Depends(accounts.require_admin)):
        return {"id": a.id}

    c = TestClient(probe)
    assert c.get("/x", headers=auth("tok-admin")).json() == {"id": "u-admin"}
    r = c.get("/x", headers=auth("tok-diet"))
    assert (r.status_code, r.json()["detail"]["code"]) == (403, "admin_only")
    assert c.get("/x").status_code == 401


def test_security_headers(calls):
    r = client.post("/account/password", json={"new_password": GOOD}, headers=auth("tok-diet"))
    assert r.headers["x-content-type-options"] == "nosniff"
    assert r.headers["x-frame-options"] == "DENY"
    assert r.headers["cache-control"] == "no-store"
    assert "default-src 'none'" in r.headers["content-security-policy"]


def test_cli_create_admin_never_prints_the_password(monkeypatch, capsys):
    secret = "operator-chosen-secret-1"
    monkeypatch.setenv("ADMIN_EMAIL", "Boss@Clinic.io")
    monkeypatch.setenv("ADMIN_PASSWORD", secret)
    monkeypatch.setenv("ADMIN_NAME", "المدير")
    monkeypatch.setattr(cli, "get_settings", lambda: type("S", (), {"is_configured": True})())
    inserted = []

    async def select_one(path, params):
        return None

    async def create_user(email, password):
        assert (email, password) == ("boss@clinic.io", secret)
        return {"id": "u-new"}

    async def insert(path, row):
        inserted.append((path, row))
        return row

    monkeypatch.setattr(db, "select_one", select_one)
    monkeypatch.setattr(gotrue, "admin_create_user", create_user)
    monkeypatch.setattr(db, "insert", insert)
    assert cli.main(["create-admin"]) == 0
    out = capsys.readouterr()
    assert secret not in out.out + out.err
    assert inserted == [
        (
            "accounts",
            {
                "id": "u-new",
                "email": "boss@clinic.io",
                "full_name": "المدير",
                "role": "admin",
                "must_change_password": False,
            },
        )
    ]


def test_cli_refuses_missing_or_weak_input(monkeypatch, capsys):
    monkeypatch.setattr(cli, "get_settings", lambda: type("S", (), {"is_configured": True})())
    monkeypatch.delenv("ADMIN_EMAIL", raising=False)
    assert cli.main(["create-admin"]) == 1
    monkeypatch.setenv("ADMIN_EMAIL", "a@b.io")
    monkeypatch.setenv("ADMIN_PASSWORD", "short")
    monkeypatch.setenv("ADMIN_NAME", "x")
    assert cli.main(["create-admin"]) == 1
    assert cli.main(["assign-existing-data", "--dietitian-id", "not-a-uuid"]) == 1
    assert "short" not in capsys.readouterr().err
