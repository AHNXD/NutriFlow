"""The PDF reads with the service-role key, so it scopes everything to the
plan's owner itself, fetches images only from this project's storage, and
answers errors without internals."""

import asyncio
import copy

import pytest
from fake_rest import FakeRest
from fastapi.testclient import TestClient

from app import fetch_policy
from app.config import Settings
from app.plan_repository import get_plan_pdf_context

A, B = "owner-a", "owner-b"
PLAN = {"id": "p1", "patient_name": "م", "dietitian_name": "د", "owner_id": B}
DAY = {"id": "d1", "plan_id": "p1", "day_number": 1}
TABLES = {
    "plans": [PLAN],
    "plan_days": [DAY],
    "plan_meals": [
        {"id": "m1", "plan_day_id": "d1", "meal_type": "lunch", "recipe": {"name": "سر أ", "owner_id": A}},
        {"id": "m2", "plan_day_id": "d1", "meal_type": "dinner", "recipe": {"name": "وصفة ب", "owner_id": B}},
    ],
    "plan_drinks": [
        {"plan_id": "p1", "drink": {"name": "مشروب أ", "owner_id": A}},
        {"plan_id": "p1", "drink": {"name": "مشروب ب", "owner_id": B}},
    ],
    "plan_supplements": [{"plan_id": "p1", "supplement": {"name": "مكمل أ", "owner_id": A}}],
    "plan_food_lists": [{"plan_id": "p1", "food_list_id": "fa"}, {"plan_id": "p1", "food_list_id": "fb"}],
    "food_lists": [
        {"id": "fa", "owner_id": A, "list_type": "allowed", "item": "قائمة أ"},
        {"id": "fb", "owner_id": B, "list_type": "allowed", "item": "قائمة ب"},
    ],
    "dietitian_profile": [
        {"id": "pa", "owner_id": A, "name": "عيادة أ", "phone": "111"},
        {"id": "pb", "owner_id": B, "name": "عيادة ب", "phone": "222"},
    ],
}


def context(monkeypatch, tables=TABLES):
    FakeRest(copy.deepcopy(tables)).install(monkeypatch)
    return asyncio.new_event_loop().run_until_complete(get_plan_pdf_context("p1"))


def test_the_pdf_carries_its_owners_clinic_only(monkeypatch):
    ctx = context(monkeypatch)
    assert ctx["dietitian"]["name"] == "عيادة ب"


def test_rows_of_another_dietitian_are_dropped(monkeypatch):
    ctx = context(monkeypatch)
    meals = ctx["days"][0]["meals"]
    assert [m["recipe"] and m["recipe"]["name"] for m in meals] == [None, "وصفة ب"]
    assert [d["name"] for d in ctx["drinks"]] == ["مشروب ب"]
    assert [s["supplement"] for s in ctx["supplements"]] == [None]
    assert [f["item"] for f in ctx["allowed_foods"]] == ["قائمة ب"]


def test_a_plan_without_an_owner_prints_no_clinic(monkeypatch):
    tables = copy.deepcopy(TABLES)
    tables["plans"][0]["owner_id"] = None
    assert context(monkeypatch, tables)["dietitian"] == {}


@pytest.fixture
def project(monkeypatch):
    s = Settings(supabase_url="https://proj.supabase.co", supabase_service_role_key="x")
    monkeypatch.setattr(fetch_policy, "get_settings", lambda: s)


@pytest.mark.parametrize(
    "url,ok",
    [
        ("https://proj.supabase.co/storage/v1/object/public/recipe-images/u/r.jpg", True),
        ("https://proj.supabase.co/storage/v1/object/public/dietitian-logo/u/logo.png?t=1", True),
        ("data:image/png;base64,AAAA", True),
        ("http://proj.supabase.co/storage/v1/object/public/x.jpg", False),
        ("https://proj.supabase.co/rest/v1/plans", False),
        ("https://evil.example/storage/v1/object/public/x.jpg", False),
        ("https://proj.supabase.co.evil.example/storage/v1/object/public/x.jpg", False),
        ("https://user:pw@proj.supabase.co/storage/v1/object/public/x.jpg", False),
        ("http://169.254.169.254/latest/meta-data/", False),
        ("file:///etc/passwd", False),
        ("", False),
    ],
)
def test_image_fetch_policy(project, url, ok):
    assert fetch_policy.allowed_image_url(url) is ok


def test_the_renderer_refuses_other_urls(project):
    with pytest.raises(ValueError):
        fetch_policy.safe_url_fetcher("http://169.254.169.254/latest/meta-data/")
    with pytest.raises(ValueError):
        fetch_policy.safe_url_fetcher("file:///etc/passwd")
    assert fetch_policy.allowed_local_file((fetch_policy.APP_DIR / "templates" / "shared.css").as_uri())


def test_the_logo_is_not_fetched_from_elsewhere(project, monkeypatch):
    from app import logo_image

    def boom(*a, **k):
        raise AssertionError("must not fetch")

    monkeypatch.setattr(fetch_policy.httpx, "stream", boom)
    logo_image._fetch_transparent_logo.cache_clear()
    assert logo_image.transparent_logo_uri("http://10.0.0.1/logo.png") == ""


def test_pdf_errors_say_nothing_internal_and_are_rate_limited(monkeypatch):
    from app import access, supabase_rest
    from app.main import app
    from app.routers import plan_pdf

    s = Settings(supabase_url="http://supabase.test", supabase_service_role_key="x", supabase_anon_key="anon")
    monkeypatch.setattr(access, "get_settings", lambda: s)

    async def visible(plan_id, token):
        return [plan_id]

    async def broken(plan_id):
        raise supabase_rest.SupabaseRestError(500, 'relation "secret_table" column "owner_id" hint ...')

    monkeypatch.setattr(access, "_visible_plan_ids", visible)
    monkeypatch.setattr(plan_pdf.plan_repository, "get_plan_pdf_context", broken)
    plan_pdf.pdf_limiter.reset()
    client = TestClient(app)
    plan_id = "6f1c2a3e-1111-4c4c-9a9a-000000000001"
    auth = {"Authorization": "Bearer tok"}
    r = client.post("/generate-plan-pdf", json={"plan_id": plan_id}, headers=auth)
    assert r.status_code == 502 and "secret_table" not in r.text
    assert r.json()["detail"]["code"] == "database_error"
    codes = [client.post("/generate-plan-pdf", json={"plan_id": plan_id}, headers=auth).status_code for _ in range(25)]
    assert 429 in codes
    plan_pdf.pdf_limiter.reset()
