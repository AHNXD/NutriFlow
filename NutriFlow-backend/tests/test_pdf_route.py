"""POST /generate-plan-pdf: authorization and the palette field."""

import pytest
from fastapi.testclient import TestClient

from app import access, main
from app.config import Settings
from app.routers import plan_pdf

CONTEXT = {
    "plan": {"id": "p1", "patient_name": "سارة", "dietitian_name": "د", "pdf_layout": "fresh_ink", "duration_days": 7},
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
    kw.setdefault("pdf_require_auth", False)
    s = Settings(supabase_url="http://supabase.test", supabase_service_role_key="x", **kw)
    monkeypatch.setattr(access, "get_settings", lambda: s)


def visible(monkeypatch, ids):
    async def fake(plan_id, token):
        if token == "bad":
            raise access.NotAuthenticated()
        return ids

    monkeypatch.setattr(access, "_visible_plan_ids", fake)


def test_no_token_works_while_auth_is_optional(client, monkeypatch):
    settings(monkeypatch)
    r = client.post("/generate-plan-pdf", json={"plan_id": "p1"})
    assert r.status_code == 200 and r.content.startswith(b"%PDF")


def test_a_token_is_required_by_default():
    assert Settings.model_fields["pdf_require_auth"].default is True


def test_the_request_gate_answer_is_passed_through(client, monkeypatch):
    settings(monkeypatch, supabase_anon_key="anon", pdf_require_auth=True)

    async def refused(plan_id, token):
        raise access.Refused(402, {"code": "subscription_expired", "message": "m"})

    monkeypatch.setattr(access, "_visible_plan_ids", refused)
    r = client.post("/generate-plan-pdf", json={"plan_id": "p1"}, headers={"Authorization": "Bearer t"})
    assert r.status_code == 402
    assert r.json()["detail"]["code"] == "subscription_expired"


def test_no_token_is_refused_when_auth_is_required(client, monkeypatch):
    settings(monkeypatch, pdf_require_auth=True)
    assert client.post("/generate-plan-pdf", json={"plan_id": "p1"}).status_code == 401


def test_a_caller_who_can_see_the_plan_gets_it(client, monkeypatch):
    settings(monkeypatch, supabase_anon_key="anon", pdf_require_auth=True)
    visible(monkeypatch, ["p1"])
    r = client.post("/generate-plan-pdf", json={"plan_id": "p1"}, headers={"Authorization": "Bearer good"})
    assert r.status_code == 200


def test_someone_elses_plan_looks_missing(client, monkeypatch):
    settings(monkeypatch, supabase_anon_key="anon")
    visible(monkeypatch, [])
    r = client.post("/generate-plan-pdf", json={"plan_id": "p1"}, headers={"Authorization": "Bearer good"})
    assert r.status_code == 404
    assert "context" not in client.rendered  # nothing was read or rendered


def test_an_invalid_token_is_refused(client, monkeypatch):
    settings(monkeypatch, supabase_anon_key="anon")
    visible(monkeypatch, ["p1"])
    r = client.post("/generate-plan-pdf", json={"plan_id": "p1"}, headers={"Authorization": "Bearer bad"})
    assert r.status_code == 401


def test_a_token_without_a_configured_anon_key_cannot_be_checked(client, monkeypatch):
    settings(monkeypatch)
    r = client.post("/generate-plan-pdf", json={"plan_id": "p1"}, headers={"Authorization": "Bearer good"})
    assert r.status_code == 503


def test_palette_is_validated_and_passed_to_the_renderer(client, monkeypatch):
    settings(monkeypatch)
    assert client.post("/generate-plan-pdf", json={"plan_id": "p1", "palette": "neon"}).status_code == 422
    assert client.post("/generate-plan-pdf", json={"plan_id": "p1", "palette": "sunset"}).status_code == 200
    assert client.rendered["context"]["palette"] == "sunset"


def test_bearer_parsing():
    assert access.bearer_token("Bearer abc") == "abc"
    assert access.bearer_token("bearer  abc ") == "abc"
    assert access.bearer_token("Basic abc") is None
    assert access.bearer_token(None) is None
