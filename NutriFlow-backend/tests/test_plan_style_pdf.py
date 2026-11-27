"""plans.plan_style in the PDF (migration 20261120110000): a recipes plan
prints exactly as before; a portions plan prints each meal as portion
lines with an exchange sum and the day's totals; a mixed plan prints dish
cards and portion lines in the meal's order. Every layout prints all
three."""

import copy
import json
import re
from pathlib import Path

import pytest

pytest.importorskip("weasyprint", reason="the renderer needs WeasyPrint")

from fake_rest import FakeRest

from app import pdf_renderer
from app.layouts import LAYOUTS
from app.plan_repository import get_plan_pdf_context

ARB_AR = Path(__file__).resolve().parents[2] / "nutri_flow" / "lib" / "l10n" / "app_ar.arb"

BLOCKS = [
    {"id": "b-break", "plan_day_id": "d1", "meal_type": "breakfast", "title": None, "position": 0},
    {"id": "b-snack", "plan_day_id": "d1", "meal_type": "snack", "title": "سناك الصباح", "position": 1},
    {"id": "b-lunch", "plan_day_id": "d1", "meal_type": "lunch", "title": None, "position": 2},
    {"id": "b-dinner", "plan_day_id": "d1", "meal_type": "dinner", "title": None, "position": 3},
]
MEALS = [
    {
        "id": "m1",
        "plan_day_id": "d1",
        "meal_type": "breakfast",
        "day_meal_id": "b-break",
        "custom_name": "شكشوكة",
        "custom_ingredients": [{"item": "بيض", "amount": 2, "unit": "حبة"}, {"item": "طماطم"}],
        "custom_steps": ["قلّب الخضار", "أضف البيض"],
        "sort_order": 1,
    },
    {
        "id": "m2",
        "plan_day_id": "d1",
        "meal_type": "lunch",
        "day_meal_id": "b-lunch",
        "custom_name": "دجاج مشوي",
        "sort_order": 0,
    },
]


def group(id_, block, meal_type, g, n, kcal, sort_order, note=None):
    """A group portion as the app writes it: no food, no name."""
    return {
        "id": id_,
        "plan_day_id": "d1",
        "meal_type": meal_type,
        "day_meal_id": block,
        "food_id": None,
        "name": None,
        "exchange_group": g,
        "household_measure": None,
        "portions": n,
        "exchanges": [{"group": g, "count": n}],
        "kcal": kcal,
        "note": note,
        "sort_order": sort_order,
    }


FOODS = [
    group("g1", "b-break", "breakfast", "starch", 2, 160, 0, note="خبز أسمر أو شوفان"),
    {
        "id": "f1",
        "plan_day_id": "d1",
        "meal_type": "breakfast",
        "day_meal_id": "b-break",
        "name": "بيض مسلوق",
        "household_measure": "حبة كبيرة",
        "portions": 2,
        "exchanges": [{"group": "meat", "count": 2}, {"group": "fat", "count": 1}],
        "kcal": 150,
        "sort_order": 1,
    },
    group("g2", "b-break", "breakfast", "vegetable", 1, 25, 2),
    group("g3", "b-snack", "snack", "fruit", 1, 60, 0),
    group("g4", "b-lunch", "lunch", "starch", 1.5, 120, 1),
    group("g5", "b-lunch", "lunch", "fat", 0.5, 23, 2),
]


def context(style=..., layout="aurora", meals=MEALS, foods=FOODS, blocks=BLOCKS):
    plan = {"id": "p1", "patient_name": "سارة", "dietitian_name": "د", "pdf_layout": layout, "duration_days": 1}
    if style is not ...:
        plan["plan_style"] = style
    return {
        "plan": plan,
        "dietitian": {"name": "د. علا"},
        "days": [
            {
                "id": "d1",
                "day_number": 1,
                "meals": copy.deepcopy(meals),
                "foods": copy.deepcopy(foods),
                "blocks": copy.deepcopy(blocks),
            }
        ],
        "drinks": [],
        "supplements": [],
        "allowed_foods": [],
        "forbidden_foods": [],
    }


def model(ctx):
    return pdf_renderer._build_view_model(ctx)


# ---------------------------------------------------------------- labels


def test_group_labels_are_the_apps_arabic_labels():
    arb = json.loads(ARB_AR.read_text())
    app = {
        value: arb["coreExchangeGroup" + value.capitalize()]
        for value in ("milk", "vegetable", "fruit", "starch", "meat", "fat")
    }
    assert app == pdf_renderer.GROUP_META
    assert list(pdf_renderer.GROUP_META) == ["milk", "vegetable", "fruit", "starch", "meat", "fat"]


def test_the_group_values_are_the_databases():
    sql = (
        Path(__file__).resolve().parents[2] / "supabase" / "migrations" / "20261120110000_plan_style.sql"
    ).read_text()
    rule = re.search(r"check \(exchange_group in \(([^)]*)\)\)", sql).group(1)
    assert [v.strip(" '") for v in rule.split(",")] == list(pdf_renderer.GROUP_META)
    styles = re.search(r"check \(plan_style in \(([^)]*)\)\)", sql).group(1)
    assert tuple(v.strip(" '") for v in styles.split(",")) == pdf_renderer.PLAN_STYLES


# ---------------------------------------------------------------- recipes


@pytest.mark.parametrize("layout", list(LAYOUTS))
def test_a_recipes_plan_prints_as_before(layout):
    """No style, "recipes" and an unknown style print the same document,
    with none of the portions markup or styles.

    When styles came in (item 2) the HTML was also checked byte for byte
    against the renderer before them; no copy of that output was stored.
    Item 6 rebuilt every template on purpose (the page geometry, the
    shared logo and photo boxes, the running header), so that one-off
    comparison is retired: what stays true, and is checked here, is that
    the style switch adds nothing to a recipes plan."""
    html = pdf_renderer.render_plan_html(context(..., layout))
    assert pdf_renderer.render_plan_html(context("recipes", layout)) == html
    assert pdf_renderer.render_plan_html(context("exchange", layout)) == html
    assert pdf_renderer.render_plan_html(context(None, layout)) == html
    assert "pv-" not in html and "حصص اليوم" not in html
    vm = model(context("recipes", layout))
    assert vm["plan_style"] == "recipes"
    assert "block_views" not in vm["days"][0]


def test_a_recipes_plan_keeps_its_cards_and_prints_a_group_portion_as_one():
    views = model(context("recipes"))["days"][0]["meal_views"]
    assert [(v["label"], v["name"]) for v in views] == [
        ("فطور", "شكشوكة"),
        ("فطور", "نشويات"),
        ("فطور", "بيض مسلوق"),
        ("فطور", "خضار"),
        ("سناك الصباح", "فواكه"),
        ("غداء", "دجاج مشوي"),
        ("غداء", "نشويات"),
        ("غداء", "دهون"),
    ]
    assert [i["line"] for i in views[1]["ingredients"]] == ["حصتان · 160 سعرة", "خبز أسمر أو شوفان"]
    assert views[2]["ingredients"][0]["line"] == "2 × حبة كبيرة · 150 سعرة"
    assert model(context("recipes"))["stats"]["meals"] == 8


# ---------------------------------------------------------------- portions


def test_portions_view_model():
    vm = model(context("portions"))
    day = vm["days"][0]
    assert vm["plan_style"] == "portions"
    assert [b["label"] for b in day["block_views"]] == ["فطور", "سناك الصباح", "غداء"]  # empty dinner skipped
    breakfast = day["block_views"][0]
    assert [(e["kind"], e.get("text") or e["name"]) for e in breakfast["entries"]] == [
        ("portion", "حصتان نشويات"),
        ("dish", "شكشوكة"),  # sort_order 1: the dish before the portion with the same number
        ("portion", "2 × حبة كبيرة بيض مسلوق"),
        ("portion", "1\u00a0حصة خضار"),
    ]
    egg = breakfast["entries"][2]
    assert egg["detail"] == "2 بروتين · 1 دهون" and egg["kcal_txt"] == "150 سعرة"
    assert breakfast["entries"][0]["note"] == "خبز أسمر أو شوفان"
    # The quantity tied to its item by no-break spaces (it never wraps alone).
    assert breakfast["entries"][1]["summary"] == "بيض\u00a0—\u00a02\u00a0حبة · طماطم"
    assert [(e["label"], e["count_txt"]) for e in breakfast["exchanges"]] == [
        ("خضار", "1"),
        ("نشويات", "2"),
        ("بروتين", "2"),
        ("دهون", "1"),
    ]
    assert breakfast["show_exchanges"] is True
    # One group line repeats its sum, but every meal's header reads the same.
    assert day["block_views"][1]["show_exchanges"] is True
    assert [(e["group"], e["count_txt"]) for e in day["exchange_totals"]] == [
        ("vegetable", "1"),
        ("fruit", "1"),
        ("starch", "3.5"),
        ("meat", "2"),
        ("fat", "1.5"),
    ]
    # The cover counts meals, not lines.
    assert vm["stats"]["meals"] == 3


@pytest.mark.parametrize("layout", list(LAYOUTS))
def test_a_portions_plan_prints_group_lines_and_the_days_totals(layout):
    html = pdf_renderer.render_plan_html(context("portions", layout))
    assert "حصص اليوم" in html and 'class="pv-totals"' in html
    totals = html.split('class="pv-totals"', 1)[1].split("</table>", 1)[0]
    for number, label in (("1", "خضار"), ("1", "فواكه"), ("3.5", "نشويات"), ("2", "بروتين"), ("1.5", "دهون")):
        assert re.search(rf">{re.escape(number)}</div>\s*<div class=\"pv-total-label\">{label}<", totals)
    assert "حليب" not in totals  # only the groups the day uses
    assert re.search(r'<td class="pv-amount">حصتان</td>\s*<td class="pv-what">\s*<span class="pv-name">نشويات<', html)
    assert "خبز أسمر أو شوفان" in html
    assert 'class="pv-line pv-dish-line"' in html and 'class="pv-dish"' not in html
    assert "None" not in html
    # The layout's own portions styles are in the document.
    assert f".layout-{layout} .pv-" in html


# ---------------------------------------------------------------- mixed


@pytest.mark.parametrize("layout", list(LAYOUTS))
def test_a_mixed_plan_interleaves_dishes_and_portions_in_order(layout):
    html = pdf_renderer.render_plan_html(context("mixed", layout))
    body = html.split('class="pv pv-mixed"', 1)[1]
    names = ("نشويات", "شكشوكة", "بيض مسلوق", "خضار", "فواكه")
    order = [
        body.index(f'class="pv-name">{n}<') if n != "شكشوكة" else body.index(f'class="pv-dish-name">{n}<')
        for n in names
    ]
    assert order == sorted(order)
    assert body.index("دجاج مشوي") < body.index("1.5\u00a0حصة")
    assert 'class="pv-dish"' in body and "pv-dish-line" not in body
    assert "قلّب الخضار" in body  # the dish keeps its method
    assert "حصص اليوم" in body
    assert model(context("mixed", layout))["stats"]["meals"] == 3


def test_one_order_ties_put_the_dish_first():
    """Items share one sort_order sequence per block; a tie (older rows,
    numbered per table from 0) puts the dish first, then the id decides."""
    meals = [
        {
            "id": "a",
            "plan_day_id": "d1",
            "meal_type": "lunch",
            "day_meal_id": "b-lunch",
            "custom_name": "أ",
            "sort_order": 0,
        },
        {
            "id": "b",
            "plan_day_id": "d1",
            "meal_type": "lunch",
            "day_meal_id": "b-lunch",
            "custom_name": "ب",
            "sort_order": 2,
        },
    ]
    foods = [
        {**group("y", "b-lunch", "lunch", "fruit", 1, 60, 1), "name": "تفاح"},
        {**group("x", "b-lunch", "lunch", "starch", 1, 80, 0), "name": "خبز"},
        {**group("w", "b-lunch", "lunch", "starch", 1, 80, 0), "name": "توست"},
    ]
    entries = model(context("mixed", meals=meals, foods=foods))["days"][0]["block_views"][0]["entries"]
    assert [e["name"] for e in entries] == ["أ", "توست", "خبز", "تفاح", "ب"]


# ---------------------------------------------------------------- edges


@pytest.mark.parametrize("style", ["portions", "mixed"])
def test_a_group_portion_without_a_name_or_exchanges_still_prints(style):
    bare = {**group("g", "b-snack", "snack", "milk", 1, None, 0), "exchanges": None}
    vm = model(context(style, meals=[], foods=[bare]))
    entry = vm["days"][0]["block_views"][0]["entries"][0]
    assert (entry["text"], entry["kcal_txt"]) == ("1\u00a0حصة حليب", None)
    assert [(e["group"], e["count_txt"]) for e in vm["days"][0]["exchange_totals"]] == [("milk", "1")]
    html = pdf_renderer.render_plan_html(context(style, meals=[], foods=[bare]))
    assert "None" not in html and "حليب" in html


def test_an_unknown_group_or_bad_exchanges_are_skipped_not_fatal():
    odd = {
        **group("g", "b-snack", "snack", "protein", 1, 10, 0),
        "name": "شيء",
        "exchanges": [
            {"group": "nope", "count": 1},
            {"group": "fat", "count": "x"},
            "junk",
            {"group": "fat", "count": 1},
        ],
    }
    day = model(context("portions", meals=[], foods=[odd]))["days"][0]
    assert day["block_views"][0]["entries"][0]["text"] == "1\u00a0حصة شيء"
    assert [(e["group"], e["count_txt"]) for e in day["exchange_totals"]] == [("fat", "1")]


def test_a_day_without_blocks_groups_by_meal_type():
    day = model(context("portions", blocks=None))["days"][0]
    assert [b["label"] for b in day["block_views"]] == ["فطور", "غداء", "سناك"]


def test_an_empty_portions_day_says_so():
    html = pdf_renderer.render_plan_html(context("portions", meals=[], foods=[]))
    assert 'class="no-content pv-empty"' in html and 'class="pv-totals"' not in html


def test_style_and_group_come_through_the_repository(monkeypatch):
    plan = {"id": "p1", "patient_name": "سارة", "dietitian_name": "د", "plan_style": "portions", "duration_days": 1}
    FakeRest(
        copy.deepcopy(
            {
                "plans": [plan],
                "plan_days": [{"id": "d1", "plan_id": "p1", "day_number": 1}],
                "plan_meals": [],
                "day_meals": BLOCKS,
                "meal_food_items": FOODS,
            }
        )
    ).install(monkeypatch)
    import asyncio

    ctx = asyncio.new_event_loop().run_until_complete(get_plan_pdf_context("p1"))
    vm = model(ctx)
    assert vm["plan_style"] == "portions"
    assert vm["days"][0]["block_views"][0]["entries"][0]["text"] == "حصتان نشويات"


@pytest.mark.parametrize("layout", list(LAYOUTS))
def test_every_layout_renders_portions_and_mixed_to_pdf(layout):
    for style in ("portions", "mixed"):
        pdf = pdf_renderer.render_plan_pdf(context(style, layout))
        assert pdf.startswith(b"%PDF")
