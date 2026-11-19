"""The service's own auth: who the caller is, admin-only routes, the
temporary-password change, security headers and the operator CLI."""

import json

import httpx
import pytest
from fastapi import Depends, FastAPI
from fastapi.testclient import TestClient

from app import accounts, cli, gotrue
from app import supabase_rest as db
from app.config import Settings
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
    log = {"gotrue": [], "update": [], "tickets": [], "audit": []}
    # What each account's password is right now (the temporary one for d@x.io).
    passwords = {"d@x.io": "Tmp7kQx9vWm2Pz", "p@x.io": "current-pass-9"}

    async def password_works(email, password):
        return passwords.get(email) == password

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

    async def rpc(name, args):
        assert name in ("allow_password_change", "cancel_password_change")
        log["tickets"].append((name, args["uid"]))

    async def insert(path, row):
        assert path == "admin_audit"
        log["audit"].append(row)
        return row

    monkeypatch.setattr(db, "rpc", rpc)
    monkeypatch.setattr(db, "insert", insert)
    monkeypatch.setattr(gotrue, "get_user", get_user)
    monkeypatch.setattr(gotrue, "password_works", password_works)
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
    assert r.status_code == 200 and calls["gotrue"] == [("u-plain", ["password"])]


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


class FakeGoTrue:
    """Supabase Auth's HTTP API, as far as the password change uses it,
    with its session rules: a token is only good while its session exists,
    and an admin password update ends every session of that user
    (GoTrue's `UpdatePassword(tx, nil)` logs the user out everywhere)."""

    def __init__(self, users: dict[str, tuple[str, str]]):
        self.users = dict(users)  # email -> (id, password)
        self.sessions: dict[str, str] = {}  # access token -> user id
        self._n = 0

    def sign_in(self, email: str) -> str:
        self._n += 1
        token = f"s-{self._n}"
        self.sessions[token] = self.users[email][0]
        return token

    def handler(self, request: httpx.Request) -> httpx.Response:
        path = request.url.path.removeprefix("/auth/v1")
        token = request.headers.get("authorization", "").removeprefix("Bearer ")
        gone = httpx.Response(403, json={"code": "session_not_found", "msg": "Session does not exist"})
        if path == "/token":
            body = json.loads(request.content)
            user = self.users.get(body["email"])
            if user is None or user[1] != body["password"]:
                return httpx.Response(400, json={"code": "invalid_credentials"})
            return httpx.Response(200, json={"access_token": self.sign_in(body["email"])})
        if path == "/user":
            if token not in self.sessions:
                return gone
            return httpx.Response(200, json={"id": self.sessions[token]})
        if path == "/logout":
            if token not in self.sessions:
                return gone
            uid = self.sessions[token]
            scope = request.url.params.get("scope")
            for t, u in list(self.sessions.items()):
                if u == uid and (t == token) == (scope == "local"):
                    del self.sessions[t]
            return httpx.Response(204)
        if path.startswith("/admin/users/") and request.method == "PUT":
            uid = path.rsplit("/", 1)[1]
            fields = json.loads(request.content)
            if "password" in fields:
                email = next(e for e, (i, _) in self.users.items() if i == uid)
                self.users[email] = (uid, fields["password"])
                self.sessions = {t: u for t, u in self.sessions.items() if u != uid}
            return httpx.Response(200, json={"id": uid})
        return httpx.Response(404)


@pytest.fixture
def real_auth(monkeypatch):
    """The real gotrue module against FakeGoTrue; accounts rows in memory."""
    s = Settings(supabase_url="http://supabase.test", supabase_service_role_key="x", supabase_anon_key="anon")
    monkeypatch.setattr(gotrue, "get_settings", lambda: s)
    fake = FakeGoTrue({"d@x.io": ("u-diet", "Tmp7kQx9vWm2Pz")})
    real = httpx.AsyncClient

    def factory(*args, **kwargs):
        return real(*args, transport=httpx.MockTransport(fake.handler), **kwargs)

    monkeypatch.setattr(gotrue.httpx, "AsyncClient", factory)
    rows = {"u-diet": dict(ROWS["tok-diet"])}

    async def select_one(path, params):
        return rows.get(params["id"].removeprefix("eq."))

    async def update(path, params, values):
        rows[params["id"].removeprefix("eq.")].update(values)
        return [values]

    async def rpc(name, args):
        return None  # the password tickets; the database side is test_password_guard_db

    async def insert(path, row):
        return row  # the audit row

    monkeypatch.setattr(db, "select_one", select_one)
    monkeypatch.setattr(db, "update", update)
    monkeypatch.setattr(db, "rpc", rpc)
    monkeypatch.setattr(db, "insert", insert)
    account_router.password_limiter.reset()
    return fake, rows


def test_the_forced_change_clears_the_flag_although_auth_ends_every_session(real_auth):
    fake, rows = real_auth
    app_session = fake.sign_in("d@x.io")
    other_session = fake.sign_in("d@x.io")  # e.g. another device, same temporary password
    r = client.post("/account/password", json={"new_password": GOOD}, headers=auth(app_session))
    assert r.status_code == 200, r.text
    assert rows["u-diet"]["must_change_password"] is False
    assert fake.users["d@x.io"][1] == GOOD
    # No session opened with the temporary password survives; the app signs
    # in again with the new password.
    assert other_session not in fake.sessions and app_session not in fake.sessions
