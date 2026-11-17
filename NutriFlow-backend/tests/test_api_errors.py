"""Every answer that is not a success has one shape,
{"detail": {"code": str, "message": str}}, carries no internals, and no
upstream failure (Supabase down, a timeout, an answer that is not JSON, a
renderer crash) escapes as an unhandled 500."""

import asyncio

import httpx
import pytest
from fake_rest import FakeRest
from fastapi.testclient import TestClient

from app import access, accounts, cli, gotrue, plan_repository
from app import supabase_rest as db
from app.config import Settings
from app.main import app
from app.routers import account as account_router
from app.routers import admin as admin_router
from app.routers import plan_pdf

PLAN_ID = "6f1c2a3e-1111-4c4c-9a9a-000000000001"
DIET_ID = "00000000-0000-0000-0000-0000000000d1"
CONTEXT = {
    "plan": {"id": PLAN_ID, "patient_name": "سارة", "pdf_layout": "fresh_ink", "duration_days": 7},
    "dietitian": {},
    "days": [],
    "drinks": [],
    "supplements": [],
    "allowed_foods": [],
    "forbidden_foods": [],
}

client = TestClient(app)


def shaped(r, status: int, code: str | None = None) -> dict:
    assert r.status_code == status, r.text
    detail = r.json()["detail"]
    assert set(detail) == {"code", "message"}
    assert isinstance(detail["code"], str) and isinstance(detail["message"], str) and detail["message"]
    if code is not None:
        assert detail["code"] == code
    return detail


def run(coro):
    return asyncio.new_event_loop().run_until_complete(coro)


def mock_httpx(monkeypatch, module, handler):
    """Routes every httpx.AsyncClient that [module] opens through [handler]."""
    real = httpx.AsyncClient

    def factory(*args, **kwargs):
        return real(*args, transport=httpx.MockTransport(handler), **kwargs)

    monkeypatch.setattr(module.httpx, "AsyncClient", factory)


# --------------------------------------------------- framework answers


def test_an_invalid_body_is_422_in_the_app_shape_without_echoing_input():
    r = client.post("/generate-plan-pdf", json={"plan_id": "not-a-uuid-SECRET"})
    detail = shaped(r, 422, "invalid_request")
    assert "plan_id" in detail["message"]
    assert "SECRET" not in r.text


def test_a_body_that_is_not_json_is_422():
    r = client.post("/generate-plan-pdf", content=b"{oops", headers={"Content-Type": "application/json"})
    shaped(r, 422, "invalid_request")


def test_an_unknown_route_and_a_wrong_method_are_shaped():
    shaped(client.get("/nope"), 404, "not_found")
    shaped(client.get("/generate-plan-pdf"), 405, "method_not_allowed")


def test_a_password_that_fails_validation_is_not_echoed(monkeypatch):
    app.dependency_overrides[accounts.current_account] = lambda: accounts.Account(
        id="u", email="u@x.io", full_name="u", role="dietitian", disabled=False, must_change_password=True
    )
    try:
        r = client.post("/account/password", json={"new_password": "Short9"})
    finally:
        app.dependency_overrides.clear()
    shaped(r, 422, "invalid_request")
    assert "Short9" not in r.text


# ------------------------------------------------------------ PDF route


@pytest.fixture
def pdf(monkeypatch):
    s = Settings(
        supabase_url="http://supabase.test",
        supabase_service_role_key="x",
        supabase_anon_key="anon",
        pdf_require_auth=True,
    )
    monkeypatch.setattr(access, "get_settings", lambda: s)

    async def fake_context(plan_id):
        return dict(CONTEXT)

    monkeypatch.setattr(plan_pdf.plan_repository, "get_plan_pdf_context", fake_context)
    monkeypatch.setattr(plan_pdf, "render_plan_pdf", lambda ctx: b"%PDF-1.7 fake")
    plan_pdf.pdf_limiter.reset()
    yield monkeypatch
    plan_pdf.pdf_limiter.reset()


def post_pdf(plan_id=PLAN_ID):
    return client.post("/generate-plan-pdf", json={"plan_id": plan_id}, headers={"Authorization": "Bearer tok"})


def test_the_plan_id_is_canonicalised_before_the_access_check(pdf):
    seen = []

    async def visible(plan_id, token):
        seen.append(plan_id)
        return [plan_id]

    pdf.setattr(access, "_visible_plan_ids", visible)
    assert post_pdf(PLAN_ID.upper()).status_code == 200
    assert seen == [PLAN_ID]


def test_pdf_errors_are_shaped(pdf):
    shaped(client.post("/generate-plan-pdf", json={"plan_id": PLAN_ID}), 401, "not_authenticated")

    async def nothing(plan_id, token):
        return []

    pdf.setattr(access, "_visible_plan_ids", nothing)
    shaped(post_pdf(), 404, "plan_not_found")


@pytest.mark.parametrize(
    "answer",
    [
        httpx.ConnectError("refused"),
        httpx.ReadTimeout("slow"),
        httpx.Response(500, text="boom"),
        httpx.Response(200, text="<html>not json</html>"),
        httpx.Response(200, json={"id": PLAN_ID}),
    ],
)
def test_a_failed_access_check_is_502_not_500(pdf, answer):
    def handler(request):
        if isinstance(answer, Exception):
            raise answer
        return answer

    mock_httpx(pdf, access, handler)
    detail = shaped(post_pdf(), 502, "access_check_failed")
    assert "boom" not in detail["message"]


def test_the_gate_answer_is_passed_through_as_code_and_message_only(pdf):
    mock_httpx(
        pdf,
        access,
        lambda req: httpx.Response(402, json={"code": "subscription_expired", "message": "انتهى", "hint": "internal"}),
    )
    detail = shaped(post_pdf(), 402, "subscription_expired")
    assert detail["message"] == "انتهى"


def test_a_gate_answer_that_is_not_an_object_still_has_the_shape(pdf):
    mock_httpx(pdf, access, lambda req: httpx.Response(403, json=["odd"]))
    shaped(post_pdf(), 403, "refused")


def test_a_renderer_failure_is_503_and_says_nothing_internal(pdf):
    async def visible(plan_id, token):
        return [plan_id]

    def crash(ctx):
        raise RuntimeError("WeasyPrint: /app/templates/secret.html line 3")

    pdf.setattr(access, "_visible_plan_ids", visible)
    pdf.setattr(plan_pdf, "render_plan_pdf", crash)
    r = post_pdf()
    shaped(r, 503, "pdf_render_failed")
    assert "secret" not in r.text and "WeasyPrint" not in r.text


def test_a_database_outage_while_reading_the_plan_is_503(pdf):
    async def visible(plan_id, token):
        return [plan_id]

    async def down(plan_id):
        raise db.SupabaseRestError(db.UNAVAILABLE, "ConnectError")

    pdf.setattr(access, "_visible_plan_ids", visible)
    pdf.setattr(plan_pdf.plan_repository, "get_plan_pdf_context", down)
    shaped(post_pdf(), 503, "database_unavailable")


def test_a_plan_without_a_patient_name_still_downloads(pdf):
    async def visible(plan_id, token):
        return [plan_id]

    async def nameless(plan_id):
        return {**CONTEXT, "plan": {"id": PLAN_ID}}

    pdf.setattr(access, "_visible_plan_ids", visible)
    pdf.setattr(plan_pdf.plan_repository, "get_plan_pdf_context", nameless)
    r = post_pdf()
    assert r.status_code == 200
    assert "nutriflow-plan.pdf" in r.headers["content-disposition"]


def test_a_patient_name_cannot_break_the_header(pdf):
    async def visible(plan_id, token):
        return [plan_id]

    async def odd(plan_id):
        return {**CONTEXT, "plan": {"id": PLAN_ID, "patient_name": 'سارة\r\nX-Evil: 1"/'}}

    pdf.setattr(access, "_visible_plan_ids", visible)
    pdf.setattr(plan_pdf.plan_repository, "get_plan_pdf_context", odd)
    r = post_pdf()
    assert r.status_code == 200
    assert "x-evil" not in r.headers
    assert "\r" not in r.headers["content-disposition"]


def test_an_oversized_token_is_not_a_token():
    assert access.bearer_token("Bearer " + "a" * (access.MAX_TOKEN_LENGTH + 1)) is None
    assert access.bearer_token("Bearer " + "a" * 100) == "a" * 100


# --------------------------------------------- Supabase REST and Auth


@pytest.fixture
def rest(monkeypatch):
    s = Settings(supabase_url="http://supabase.test", supabase_service_role_key="x", supabase_anon_key="anon")
    monkeypatch.setattr(db, "get_settings", lambda: s)
    monkeypatch.setattr(gotrue, "get_settings", lambda: s)
    return monkeypatch


def rest_answers(monkeypatch, handler):
    real = db._client

    def client_factory():
        c = real()
        c._transport = httpx.MockTransport(handler)
        return c

    monkeypatch.setattr(db, "_client", client_factory)


@pytest.mark.parametrize(
    "answer,status",
    [
        (httpx.ConnectError("down"), db.UNAVAILABLE),
        (httpx.ReadTimeout("slow"), db.UNAVAILABLE),
        (httpx.Response(200, text="not json"), db.BAD_ANSWER),
        (httpx.Response(200, json={"not": "rows"}), db.BAD_ANSWER),
        (httpx.Response(200, json=[1, 2]), db.BAD_ANSWER),
        (httpx.Response(404, json={"code": "PGRST205"}), 404),
    ],
)
def test_every_rest_failure_is_a_supabase_rest_error(rest, answer, status):
    def handler(request):
        if isinstance(answer, Exception):
            raise answer
        return answer

    rest_answers(rest, handler)
    with pytest.raises(db.SupabaseRestError) as e:
        run(db.select("plans", {"select": "id"}))
    assert e.value.status_code == status
    assert e.value.is_client_error is (400 <= status < 500)


def test_an_insert_that_returns_no_row_is_an_error(rest):
    rest_answers(rest, lambda req: httpx.Response(201, json=[]))
    with pytest.raises(db.SupabaseRestError):
        run(db.insert("accounts", {"id": "x"}))


def test_a_void_rpc_answers_none(rest):
    rest_answers(rest, lambda req: httpx.Response(204))
    assert run(db.rpc("revoke_user_sessions", {"uid": "x"})) is None


@pytest.mark.parametrize(
    "answer",
    [
        httpx.ConnectError("down"),
        httpx.Response(200, text="not json"),
        httpx.Response(200, json={"email": "no-id@x.io"}),
        httpx.Response(200, json=["odd"]),
        httpx.Response(500, text="boom"),
    ],
)
def test_every_auth_failure_is_an_auth_error(rest, answer):
    def handler(request):
        if isinstance(answer, Exception):
            raise answer
        return answer

    mock_httpx(rest, gotrue, handler)
    for call in (gotrue.get_user("t"), gotrue.admin_create_user("a@x.io", "pw-123456789")):
        with pytest.raises(gotrue.AuthError) as e:
            run(call)
        assert e.value.status == 502
    if isinstance(answer, Exception) or answer.status_code >= 400:
        with pytest.raises(gotrue.AuthError):
            run(gotrue.logout_others("t"))


def test_password_check_survives_auth_being_down(rest):
    def handler(request):
        raise httpx.ConnectError("down")

    mock_httpx(rest, gotrue, handler)
    with pytest.raises(gotrue.AuthError):
        run(gotrue.password_works("a@x.io", "x"))


def test_auths_sign_in_rate_limit_is_its_own_answer(rest):
    mock_httpx(rest, gotrue, lambda request: httpx.Response(429, json={"msg": "too many"}))
    with pytest.raises(gotrue.AuthError) as e:
        run(gotrue.password_works("a@x.io", "x"))
    assert e.value.status == 429


# ------------------------------------------------ signed-in routes


@pytest.fixture
def signed_in(monkeypatch):
    rows = {
        "tok-admin": {
            "id": "00000000-0000-0000-0000-0000000000aa",
            "email": "a@x.io",
            "full_name": "م",
            "role": "admin",
            "disabled": False,
            "must_change_password": False,
        },
        "tok-diet": {
            "id": "00000000-0000-0000-0000-0000000000bb",
            "email": "d@x.io",
            "full_name": "د",
            "role": "dietitian",
            "disabled": False,
            "must_change_password": True,
        },
        "tok-partial": {"id": "00000000-0000-0000-0000-0000000000cc", "email": "p@x.io", "role": "dietitian"},
    }
    targets = {DIET_ID: {"id": DIET_ID, "role": "dietitian"}}
    state = {"db_down": False}

    async def get_user(token):
        if token not in rows:
            raise gotrue.AuthError(401)
        return {"id": rows[token]["id"]}

    async def select_one(path, params):
        uid = params.get("id", "").removeprefix("eq.")
        if state["db_down"] == "accounts":
            raise db.SupabaseRestError(db.UNAVAILABLE, "ConnectError")
        return next((r for r in rows.values() if r["id"] == uid), None) or targets.get(uid)

    async def broken(*args, **kwargs):
        raise db.SupabaseRestError(500, "relation secret_table")

    async def ok_auth(*args, **kwargs):
        return {"id": "x"}

    async def works(*args, **kwargs):
        return False

    async def nothing(*args, **kwargs):
        return None

    monkeypatch.setattr(gotrue, "get_user", get_user)
    monkeypatch.setattr(gotrue, "admin_update_user", ok_auth)
    monkeypatch.setattr(gotrue, "password_works", works)
    monkeypatch.setattr(gotrue, "logout_others", nothing)
    monkeypatch.setattr(db, "select_one", select_one)
    monkeypatch.setattr(db, "update", broken)
    monkeypatch.setattr(db, "rpc", broken)
    admin_router.admin_limiter.reset()
    account_router.password_limiter.reset()
    return state


def auth(tok):
    return {"Authorization": f"Bearer {tok}"}


def test_accounts_table_unreachable_is_503(signed_in):
    signed_in["db_down"] = "accounts"
    r = client.post(f"/admin/dietitians/{DIET_ID}/enable", headers=auth("tok-admin"))
    shaped(r, 503, "accounts_unavailable")


def test_an_accounts_row_missing_its_flags_is_treated_as_disabled(signed_in):
    r = client.post("/account/password", json={"new_password": "a-long-new-pass-9"}, headers=auth("tok-partial"))
    shaped(r, 403, "account_disabled")


@pytest.mark.parametrize("action", ["disable", "enable", "reset-password"])
def test_a_database_error_in_an_admin_action_is_502_without_internals(signed_in, action):
    r = client.post(f"/admin/dietitians/{DIET_ID}/{action}", headers=auth("tok-admin"))
    shaped(r, 502, "database_error")
    assert "secret_table" not in r.text


def test_a_database_error_after_a_password_change_is_502(signed_in):
    r = client.post("/account/password", json={"new_password": "a-long-new-pass-9"}, headers=auth("tok-diet"))
    shaped(r, 502, "database_error")


def test_an_admin_target_id_is_canonicalised(signed_in, monkeypatch):
    seen = []

    async def update(path, params, values):
        seen.append(params["id"])
        return [values]

    async def rpc(name, args):
        return None

    monkeypatch.setattr(db, "update", update)
    monkeypatch.setattr(db, "rpc", rpc)
    r = client.post(f"/admin/dietitians/{DIET_ID.upper()}/enable", headers=auth("tok-admin"))
    assert r.status_code == 200
    assert seen == [f"eq.{DIET_ID}"]


@pytest.mark.parametrize(
    "body",
    [
        {"email": "not-an-email", "full_name": "ن"},
        {"email": "n@x.io", "full_name": "   "},
        {"email": "n@x.io", "full_name": "ن\nX"},
        {"email": "n@x.io", "full_name": "ن" * 121},
        {"email": "n@x.io", "full_name": "ن", "phone": "call me maybe"},
        {"email": "n@x.io", "full_name": "ن", "phone": "1" * 41},
        {"email": "n@x.io", "full_name": "ن", "phone": "+-"},
        {"email": "n@x.io"},
    ],
)
def test_new_dietitian_input_is_validated(signed_in, body):
    r = client.post("/admin/dietitians", json=body, headers=auth("tok-admin"))
    shaped(r, 422, "invalid_request")


@pytest.mark.parametrize("phone", ["+964 770 123 4567", "٠٧٧٠١٢٣٤٥٦٧", "(07) 70-12.34", "", None])
def test_real_phone_numbers_are_accepted(phone):
    body = admin_router.NewDietitian(email="N@X.io", full_name=" ن ", phone=phone)
    assert body.email == "n@x.io" and body.full_name == "ن"
    assert body.phone == (phone.strip() if phone else None)


# ------------------------------------------- PDF data: degrade vs fail


class _Down(FakeRest):
    def __init__(self, tables, down: str, status: int):
        super().__init__(tables)
        self.down, self.status = down, status

    async def select(self, path, params):
        if path == self.down:
            raise db.SupabaseRestError(self.status, "x")
        return await super().select(path, params)


TABLES = {
    "plans": [{"id": "p1", "patient_name": "م", "owner_id": "o", "patient_id": "pt"}],
    "plan_days": [{"id": "d1", "plan_id": "p1", "day_number": 1}],
    "plan_meals": [],
    "plan_drinks": [],
    "plan_supplements": [],
}


@pytest.mark.parametrize("table", ["day_meals", "meal_food_items", "plan_food_lists", "dietitian_profile", "patients"])
def test_an_older_database_degrades_but_an_outage_fails_the_export(monkeypatch, table):
    _Down(dict(TABLES), table, 404).install(monkeypatch)
    run(plan_repository.get_plan_pdf_context("p1"))  # 4xx: printed without it
    _Down(dict(TABLES), table, db.UNAVAILABLE).install(monkeypatch)
    with pytest.raises(db.SupabaseRestError):
        run(plan_repository.get_plan_pdf_context("p1"))


def test_the_cli_reports_a_database_failure_without_a_traceback(monkeypatch, capsys):
    s = Settings(supabase_url="http://supabase.test", supabase_service_role_key="x")
    monkeypatch.setattr(cli, "get_settings", lambda: s)

    async def down(*args):
        raise db.SupabaseRestError(db.UNAVAILABLE, "ConnectError")

    monkeypatch.setenv("ADMIN_EMAIL", "admin@x.io")
    monkeypatch.setenv("ADMIN_PASSWORD", "a-long-operator-pass")
    monkeypatch.setenv("ADMIN_NAME", "م")
    monkeypatch.setattr(db, "select_one", down)
    assert cli.main(["create-admin"]) == 1
    err = capsys.readouterr().err
    assert "status 503" in err and "a-long-operator-pass" not in err


def test_the_cli_names_an_existing_account_even_without_its_role(monkeypatch, capsys):
    s = Settings(supabase_url="http://supabase.test", supabase_service_role_key="x")
    monkeypatch.setattr(cli, "get_settings", lambda: s)

    async def existing(*args):
        return {"id": "u1"}

    monkeypatch.setenv("ADMIN_EMAIL", "admin@x.io")
    monkeypatch.setenv("ADMIN_PASSWORD", "a-long-operator-pass")
    monkeypatch.setenv("ADMIN_NAME", "م")
    monkeypatch.setattr(db, "select_one", existing)
    assert cli.main(["create-admin"]) == 1
    assert "already exists" in capsys.readouterr().err


def test_the_cli_prints_an_assignment_answer_that_is_not_an_object(monkeypatch, capsys):
    s = Settings(supabase_url="http://supabase.test", supabase_service_role_key="x")
    monkeypatch.setattr(cli, "get_settings", lambda: s)

    async def rpc(*args):
        return None

    monkeypatch.setattr(db, "rpc", rpc)
    assert cli.main(["assign-existing-data", "--dietitian-id", DIET_ID]) == 0
    assert capsys.readouterr().out.strip() == "assigned: None"
