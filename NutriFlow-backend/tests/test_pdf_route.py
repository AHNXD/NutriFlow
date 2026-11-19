"""POST /generate-plan-pdf: authorization and request shape."""

import pytest
from fastapi.testclient import TestClient

from app import access, main
from app.config import Settings
from app.routers import plan_pdf

PLAN_ID = "6f1c2a3e-1111-4c4c-9a9a-000000000001"
CONTEXT = {
    "plan": {
        "id": PLAN_ID,
        "patient_name": "سارة",
        "dietitian_name": "د",
        "pdf_layout": "fresh_ink",
        "duration_days": 7,
    },
    "dietitian": {},
    "days": [],
    "drinks": [],
    "supplements": [],
    "allowed_foods": [],
    "forbidden_foods": [],
}


@pytest.fixture
def client(monkeypatch):
    rendered = {}

    async def fake_context(plan_id):
        return dict(CONTEXT)

    def fake_render(context):
        rendered["context"] = context
        return b"%PDF-1.7 fake"

    monkeypatch.setattr(plan_pdf.plan_repository, "get_plan_pdf_context", fake_context)
    monkeypatch.setattr(plan_pdf, "render_plan_pdf", fake_render)
    c = TestClient(main.app)
    c.rendered = rendered
    return c


def settings(monkeypatch, **kw):
    kw.setdefault("supabase_anon_key", "anon")
    s = Settings(supabase_url="http://supabase.test", supabase_service_role_key="x", **kw)
    monkeypatch.setattr(access, "get_settings", lambda: s)
    plan_pdf.pdf_limiter.reset()


def visible(monkeypatch, ids):
    async def fake(plan_id, token):
        if token == "bad":
            raise access.NotAuthenticated()
        return ids

    monkeypatch.setattr(access, "_visible_plan_ids", fake)


def test_no_token_is_refused_whatever_the_environment_says(client, monkeypatch):
    # The old PDF_REQUIRE_AUTH=false switched the check off (fail open).
    # It is gone: a value left in an environment changes nothing.
    monkeypatch.setenv("PDF_REQUIRE_AUTH", "false")
    s = Settings(supabase_url="http://supabase.test", supabase_service_role_key="x", supabase_anon_key="anon")
    monkeypatch.setattr(access, "get_settings", lambda: s)
    plan_pdf.pdf_limiter.reset()
    r = client.post("/generate-plan-pdf", json={"plan_id": PLAN_ID})
    assert r.status_code == 401
    assert r.json()["detail"]["code"] == "not_authenticated"
    assert "context" not in client.rendered


def test_there_is_no_setting_that_turns_the_token_check_off():
    assert not any("auth" in name for name in Settings.model_fields if name.startswith("pdf"))


def test_the_request_gate_answer_is_passed_through(client, monkeypatch):
    settings(monkeypatch)

    async def refused(plan_id, token):
        raise access.Refused(402, {"code": "subscription_expired", "message": "m"})

    monkeypatch.setattr(access, "_visible_plan_ids", refused)
    r = client.post("/generate-plan-pdf", json={"plan_id": PLAN_ID}, headers={"Authorization": "Bearer t"})
    assert r.status_code == 402
    assert r.json()["detail"]["code"] == "subscription_expired"


def test_no_token_is_refused(client, monkeypatch):
    settings(monkeypatch)
    assert client.post("/generate-plan-pdf", json={"plan_id": PLAN_ID}).status_code == 401
    r = client.post("/generate-plan-pdf", json={"plan_id": PLAN_ID}, headers={"Authorization": "Basic abc"})
    assert r.status_code == 401


def test_a_caller_who_can_see_the_plan_gets_it(client, monkeypatch):
    settings(monkeypatch)
    visible(monkeypatch, [PLAN_ID])
    r = client.post("/generate-plan-pdf", json={"plan_id": PLAN_ID}, headers={"Authorization": "Bearer good"})
    assert r.status_code == 200


def test_someone_elses_plan_looks_missing(client, monkeypatch):
    settings(monkeypatch)
    visible(monkeypatch, [])
    r = client.post("/generate-plan-pdf", json={"plan_id": PLAN_ID}, headers={"Authorization": "Bearer good"})
    assert r.status_code == 404
    assert "context" not in client.rendered  # nothing was read or rendered


def test_an_invalid_token_is_refused(client, monkeypatch):
    settings(monkeypatch)
    visible(monkeypatch, [PLAN_ID])
    r = client.post("/generate-plan-pdf", json={"plan_id": PLAN_ID}, headers={"Authorization": "Bearer bad"})
    assert r.status_code == 401


def test_a_token_without_a_configured_anon_key_cannot_be_checked(client, monkeypatch):
    settings(monkeypatch, supabase_anon_key="")
    r = client.post("/generate-plan-pdf", json={"plan_id": PLAN_ID}, headers={"Authorization": "Bearer good"})
    assert r.status_code == 503


def test_older_clients_sending_a_palette_still_work(client, monkeypatch):
    settings(monkeypatch)
    visible(monkeypatch, [PLAN_ID])
    r = client.post(
        "/generate-plan-pdf", json={"plan_id": PLAN_ID, "palette": "sunset"}, headers={"Authorization": "Bearer good"}
    )
    assert r.status_code == 200
    assert "palette" not in client.rendered["context"]


def test_bearer_parsing():
    assert access.bearer_token("Bearer abc") == "abc"
    assert access.bearer_token("bearer  abc ") == "abc"
    assert access.bearer_token("Basic abc") is None
    assert access.bearer_token(None) is None
