"""The brand PDF design takes its colours from the app's palette."""

from app.pdf_palettes import PALETTE
from app.pdf_renderer import render_plan_html

BASE = {
    "plan": {
        "id": "p1",
        "patient_name": "سارة",
        "dietitian_name": "د",
        "pdf_layout": "fresh_ink",
        "duration_days": 7,
        "target_kcal": 1800,
        "target_protein_g": 120,
        "target_carb_g": 180,
        "target_fat_g": 60,
    },
    "dietitian": {"name": "ع"},
    "days": [],
    "drinks": [],
    "supplements": [],
    "allowed_foods": [],
    "forbidden_foods": [],
}


def test_the_palette_sets_the_document_colours():
    html = render_plan_html(dict(BASE))
    assert f"--fi-brand: {PALETTE['brand']};" in html
    assert f'fill="{PALETTE["onBrandAccent"]}">1800' in html  # ring number
    assert PALETTE["protein"] in html


def test_no_forest_or_lime_left():
    html = render_plan_html(dict(BASE)).upper()
    assert "#1E4B3C" not in html and "#C6F25B" not in html
