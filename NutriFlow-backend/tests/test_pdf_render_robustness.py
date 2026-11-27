"""The PDF export survives large plans, odd stored shapes, clinic names with
markup characters and a slow logo host, and does not stall the service."""

import asyncio
import copy
import re

import pytest
from fake_rest import FakeRest
from fastapi.testclient import TestClient

from app import access, fetch_policy, logo_image, main
from app.config import Settings
from app.pdf_renderer import render_plan_html
from app.plan_repository import get_plan_pdf_context
from app.routers import plan_pdf

PLAN_ID = "6f1c2a3e-1111-4c4c-9a9a-000000000001"
BASE = {
    "plan": {"id": "p1", "patient_name": "سارة", "dietitian_name": "د", "pdf_layout": "fresh_ink", "duration_days": 1},
    "dietitian": {},
    "days": [],
    "drinks": [],
    "supplements": [],
    "allowed_foods": [],
    "forbidden_foods": [],
}


def run(coro):
    return asyncio.new_event_loop().run_until_complete(coro)


# --- the render does not run on the event loop -------------------------------


def test_the_render_runs_in_a_worker_thread_not_on_the_event_loop(monkeypatch):
    s = Settings(supabase_url="http://supabase.test", supabase_service_role_key="x", supabase_anon_key="anon")
    monkeypatch.setattr(access, "get_settings", lambda: s)
    seen = {}

    async def visible(plan_id, token):
        return [plan_id]

    monkeypatch.setattr(access, "_visible_plan_ids", visible)

    async def fake_context(plan_id):
        return copy.deepcopy(BASE)

    def fake_render(context):
        try:
            asyncio.get_running_loop()
            seen["on_loop"] = True
        except RuntimeError:
            seen["on_loop"] = False
        return b"%PDF-1.7 fake"

    monkeypatch.setattr(plan_pdf.plan_repository, "get_plan_pdf_context", fake_context)
    monkeypatch.setattr(plan_pdf, "render_plan_pdf", fake_render)
    plan_pdf.pdf_limiter.reset()
    r = TestClient(main.app).post(
        "/generate-plan-pdf", json={"plan_id": PLAN_ID}, headers={"Authorization": "Bearer tok"}
    )
    plan_pdf.pdf_limiter.reset()
    assert r.status_code == 200
    # WeasyPrint, Pillow and the logo fetch are blocking: on the loop they
    # would freeze every other request for the length of the render.
    assert seen["on_loop"] is False


# --- every child row is read, past PostgREST's max-rows ----------------------


def test_a_plan_with_more_food_rows_than_max_rows_prints_them_all(monkeypatch):
    days = [{"id": f"d{n:02d}", "plan_id": "p1", "day_number": n} for n in range(1, 32)]
    foods = [
        {
            "id": f"f{d['day_number']:02d}-{i:02d}",
            "plan_day_id": d["id"],
            "meal_type": "lunch",
            "name": f"صنف {i}",
            "portions": 1,
            "sort_order": i,
        }
        for d in days
        for i in range(40)
    ]
    meals = [
        {"id": f"m{d['day_number']:02d}-{i:02d}", "plan_day_id": d["id"], "meal_type": "lunch", "sort_order": i}
        for d in days
        for i in range(40)
    ]
    blocks = [
        {"id": f"b{d['day_number']:02d}-{i:02d}", "plan_day_id": d["id"], "meal_type": "snack", "position": i}
        for d in days
        for i in range(40)
    ]
    tables = {
        "plans": [{"id": "p1", "owner_id": None}],
        "plan_days": days,
        "plan_meals": meals,
        "day_meals": blocks,
        "meal_food_items": foods,
    }
    FakeRest(tables, max_rows=1000).install(monkeypatch)
    ctx = run(get_plan_pdf_context("p1"))
    assert sum(len(d["foods"]) for d in ctx["days"]) == len(foods) == 1240
    assert sum(len(d["meals"]) for d in ctx["days"]) == len(meals)
    assert sum(len(d["blocks"]) for d in ctx["days"]) == len(blocks)
    assert all(len(d["foods"]) == 40 for d in ctx["days"])


# --- the Fresh Ink footer is a CSS string, not HTML ---------------------------

# Each contact value is isolated in the RTL line (item 6): a phone left to
# right with non-breaking spaces, an address in its own first script.
LRI, FSI, PDI, NBSP = "\u2066", "\u2068", "\u2069", "\u00a0"


def _footer(html: str) -> str:
    """The CSS string Fresh Ink fills its @bottom-right box with."""
    return re.search(r"@bottom-right \{\s*content: (.*?);\n", html).group(1).strip()


def test_the_footer_prints_the_clinic_name_and_contact_as_typed():
    ctx = copy.deepcopy(BASE)
    ctx["dietitian"] = {"name": "عيادة الصحة & التغذية", "address": "O'Neil St"}
    footer = _footer(render_plan_html(ctx))
    # The clinic, then its contact on a planned second line ("\\A").
    assert footer == f'"عيادة الصحة & التغذية\\A {FSI}O\'Neil St{PDI}"'
    assert "&amp;" not in footer and "&#39;" not in footer


def test_the_clinic_name_is_printed_when_set_and_the_name_signs():
    ctx = copy.deepcopy(BASE)
    ctx["dietitian"] = {"name": "د. سارة", "clinic_name": "عيادة النور", "phone": "+966 1"}
    html = render_plan_html(ctx)
    assert _footer(html) == f'"عيادة النور\\A {LRI}+966{NBSP}1{PDI}"'
    assert '<div class="fi-clinic-title">عيادة النور</div>' in html
    # The dietitian's own name stays the "prepared by" signature.
    aurora = copy.deepcopy(ctx)
    aurora["plan"]["pdf_layout"] = "aurora"
    html = render_plan_html(aurora)
    assert "بإعداد د. سارة" in html


@pytest.mark.parametrize(
    ("dietitian", "expected"),
    [
        ({"name": "د. سارة", "clinic_name": "  "}, "د. سارة"),
        ({"name": "د. سارة", "clinic_name": None}, "د. سارة"),
        ({"name": "", "clinic_name": None}, "د"),
        ({}, "د"),
    ],
)
def test_without_a_clinic_name_the_name_then_the_plan_name_is_printed(dietitian, expected):
    ctx = copy.deepcopy(BASE)
    ctx["dietitian"] = dietitian
    html = render_plan_html(ctx)
    assert _footer(html) == f'"{expected}"'
    assert f'<div class="fi-clinic-title">{expected}</div>' in html


@pytest.mark.parametrize("layout", ["fresh_ink", "aurora", "bloom", "editorial", "minimal", "noir"])
def test_an_older_plans_typed_name_gives_way_to_the_profile_name(layout):
    # Saved before migration 20261120100000: dietitian_name is free text.
    ctx = copy.deepcopy(BASE)
    ctx["plan"].update(pdf_layout=layout, dietitian_name="اسم مستعار")
    ctx["dietitian"] = {"name": "د. سارة"}
    html = render_plan_html(ctx)
    assert "اسم مستعار" not in html
    assert "د. سارة" in html
    # With no profile name the plan's own is all there is.
    ctx["dietitian"] = {"name": "  "}
    assert "اسم مستعار" in render_plan_html(ctx)


def test_the_footer_cannot_break_out_of_its_css_string_or_style_block():
    ctx = copy.deepcopy(BASE)
    ctx["dietitian"] = {"name": 'د "سارة"\\', "address": "</style><h1>x</h1>"}
    html = render_plan_html(ctx)
    footer = _footer(html)
    assert footer == f'"د \\"سارة\\"\\\\\\A {FSI}\\3c /style>\\3c h1>x\\3c /h1>{PDI}"'
    assert "</style><h1>" not in html


# --- ingredient entries that are not objects ----------------------------------


def test_ingredients_that_are_not_objects_are_skipped_not_fatal():
    ctx = copy.deepcopy(BASE)
    ctx["days"] = [
        {
            "id": "d1",
            "day_number": 1,
            "meals": [
                {"meal_type": "breakfast", "custom_name": "فطور", "custom_ingredients": ["زبادي", {"item": "خيار"}]},
                {
                    "meal_type": "lunch",
                    "recipe": {
                        "name": "شاورما",
                        "ingredients": [{"item": "مايونيز", "sub": {"ingredients": ["بيض", {"item": "زيت"}]}}, 7],
                    },
                },
                {"meal_type": "dinner", "custom_name": "عشاء", "custom_ingredients": "زبادي"},
            ],
            "foods": [],
        }
    ]
    ctx["drinks"] = [{"name": "مشروب", "ingredients": ["ليمون", {"item": "نعناع"}]}]
    html = render_plan_html(ctx)
    assert "خيار" in html and "زيت" in html and "نعناع" in html


# --- a failed logo fetch is not remembered -------------------------------------


def test_a_failed_logo_fetch_is_retried_on_the_next_export(monkeypatch):
    s = Settings(supabase_url="https://proj.supabase.co", supabase_service_role_key="x")
    monkeypatch.setattr(fetch_policy, "get_settings", lambda: s)
    url = "https://proj.supabase.co/storage/v1/object/public/dietitian-logo/u/logo.png"

    import io

    from PIL import Image

    buf = io.BytesIO()
    Image.new("RGB", (4, 4), (0, 0, 0)).save(buf, format="PNG")
    png = buf.getvalue()
    attempts = []

    class Ok:
        def __enter__(self):
            return self

        def __exit__(self, *a):
            return False

        def __init__(self):
            self.headers = {"content-type": "image/png"}

        def raise_for_status(self):
            return None

        def iter_bytes(self):
            yield png

    def stream(*a, **k):
        attempts.append(1)
        if len(attempts) == 1:
            raise fetch_policy.httpx.ConnectTimeout("slow storage")
        return Ok()

    monkeypatch.setattr(fetch_policy.httpx, "stream", stream)
    clear = getattr(logo_image, "_fetch_transparent_logo", logo_image.transparent_logo_uri).cache_clear
    clear()
    try:
        assert logo_image.transparent_logo_uri(url) == url  # the fallback
        assert logo_image.transparent_logo_uri(url).startswith("data:image/png;base64,")
        # A success is cached: the next export does not fetch again.
        assert logo_image.transparent_logo_uri(url).startswith("data:image/png;base64,")
        assert len(attempts) == 2
    finally:
        clear()


@pytest.fixture(autouse=True)
def _no_stray_limiter_state():
    yield
    plan_pdf.pdf_limiter.reset()
