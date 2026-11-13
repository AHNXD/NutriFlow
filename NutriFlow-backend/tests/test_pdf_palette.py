"""The Fresh Ink document takes its colours from the app's palette."""

from app.pdf_palettes import PALETTES
from app.pdf_renderer import render_plan_html

BASE = {
    "plan": {"id": "p1", "patient_name": "سارة", "dietitian_name": "د", "pdf_layout": "fresh_ink", "duration_days": 7, "target_kcal": 1800, "target_protein_g": 120, "target_carb_g": 180, "target_fat_g": 60},
    "dietitian": {"name": "ع"},
    "days": [],
    "drinks": [],
    "supplements": [],
    "allowed_foods": [],
    "forbidden_foods": [],
}


def test_each_palette_sets_the_document_colours():
    for name, p in PALETTES.items():
        html = render_plan_html({**BASE, "palette": name})
        assert f"--fi-brand: {p['brand']};" in html
        assert f'fill="{p["onBrandAccent"]}">1800' in html  # ring number
        assert p["protein"] in html


def test_missing_or_unknown_palette_uses_the_default():
    html = render_plan_html(dict(BASE))
    assert f"--fi-brand: {PALETTES['ocean']['brand']};" in html


def test_no_forest_or_lime_left():
    html = render_plan_html({**BASE, "palette": "midnight"}).upper()
    assert "#1E4B3C" not in html and "#C6F25B" not in html
