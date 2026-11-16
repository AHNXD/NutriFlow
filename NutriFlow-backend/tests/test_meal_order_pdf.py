"""The PDF follows the day's meal order and names, and prints bank foods
from the plan's own snapshot."""

import pytest

pytest.importorskip("weasyprint", reason="the renderer needs WeasyPrint")

from fake_rest import FakeRest

from app import pdf_renderer
from app.plan_repository import get_plan_pdf_context

PLAN = {"id": "p1", "patient_name": "سارة", "dietitian_name": "د", "pdf_layout": "fresh_ink", "duration_days": 1}
DAY = {"id": "d1", "plan_id": "p1", "day_number": 1}
BLOCKS = [
    {"id": "b-snack1", "plan_day_id": "d1", "meal_type": "snack", "title": "سناك الصباح", "position": 0},
    {"id": "b-break", "plan_day_id": "d1", "meal_type": "breakfast", "title": None, "position": 1},
    {"id": "b-snack2", "plan_day_id": "d1", "meal_type": "snack", "title": None, "position": 2},
    {"id": "b-snack3", "plan_day_id": "d1", "meal_type": "snack", "title": None, "position": 3},
    {"id": "b-lunch", "plan_day_id": "d1", "meal_type": "lunch", "title": None, "position": 4},
]
MEALS = [
    {
        "id": "m1",
        "plan_day_id": "d1",
        "meal_type": "breakfast",
        "day_meal_id": "b-break",
        "custom_name": "بيض",
        "sort_order": 0,
    },
    {
        "id": "m2",
        "plan_day_id": "d1",
        "meal_type": "snack",
        "day_meal_id": "b-snack1",
        "custom_name": "تفاحة",
        "sort_order": 0,
    },
    {
        "id": "m3",
        "plan_day_id": "d1",
        "meal_type": "snack",
        "day_meal_id": "b-snack3",
        "custom_name": "لوز",
        "sort_order": 0,
    },
]
FOODS = [
    {
        "id": "f1",
        "plan_day_id": "d1",
        "meal_type": "breakfast",
        "day_meal_id": "b-break",
        "name": "خبز عربي",
        "household_measure": "نصف رغيف",
        "portions": 2,
        "kcal": 160,
        "sort_order": 0,
    },
]


def fresh(rows):
    import copy

    return copy.deepcopy(rows)


def run(coro):
    import asyncio

    return asyncio.new_event_loop().run_until_complete(coro)


def test_meals_print_in_the_days_order_with_their_names(monkeypatch):
    FakeRest(
        fresh({"plans": [PLAN], "plan_days": [DAY], "plan_meals": MEALS, "day_meals": BLOCKS, "meal_food_items": FOODS})
    ).install(monkeypatch)
    ctx = run(get_plan_pdf_context("p1"))
    views = pdf_renderer._build_view_model(ctx)["days"][0]["meal_views"]
    assert [(v["label"], v["name"]) for v in views] == [
        ("سناك الصباح", "تفاحة"),
        ("فطور", "بيض"),
        ("فطور", "خبز عربي"),
        ("سناك 3", "لوز"),  # empty blocks print nothing; unnamed snacks are numbered
    ]
    assert views[2]["ingredients"][0]["line"] == "2 × نصف رغيف · 160 سعرة"
    html = pdf_renderer.render_plan_html(ctx)
    assert html.index("سناك الصباح") < html.index("بيض") < html.index("لوز")


def test_an_older_database_prints_as_before(monkeypatch):
    FakeRest(
        fresh({"plans": [PLAN], "plan_days": [DAY], "plan_meals": MEALS}), missing=("day_meals", "meal_food_items")
    ).install(monkeypatch)
    ctx = run(get_plan_pdf_context("p1"))
    views = pdf_renderer._build_view_model(ctx)["days"][0]["meal_views"]
    assert [v["name"] for v in views] == ["بيض", "تفاحة", "لوز"]
