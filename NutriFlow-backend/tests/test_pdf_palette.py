"""The brand PDF design takes its colours from the app's palette."""

import re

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


def test_the_brand_band_is_the_companion_and_the_green_is_unchanged():
    """The single source (nutri_flow/tool/palette_seeds.json): the cover band
    is the companion, Forest; the brand green keeps its exact value."""
    import json
    from pathlib import Path

    seeds = json.loads((Path(__file__).resolve().parents[2] / "nutri_flow" / "tool" / "palette_seeds.json").read_text())
    assert PALETTE["companion"] == PALETTE["brand"] == seeds["companion"].upper()
    assert PALETTE["accent"] == seeds["green"].upper()
    assert PALETTE["onCompanion"] == "#FFFFFF"


def test_without_a_clinic_logo_the_cover_prints_the_clinics_name():
    """No clinic logo (item 6): the Fresh Ink cover keeps no logo box; the
    clinic's name beside it is its mark. The app's own mark never stands in
    for the clinic's: the footer already carries the NutriFlow lockup."""
    html = render_plan_html(dict(BASE))
    cover = html.split('class="page cover"', 1)[1].split('class="page ', 1)[0]
    assert "nf-logo-box" not in cover
    assert '<div class="fi-clinic-title">ع</div>' in cover
    assert 'class="nf-brand-mark"' not in html


def test_every_layout_sets_the_clinics_name_not_the_app_mark():
    from app.layouts import LAYOUTS

    for layout in LAYOUTS:
        ctx = dict(BASE)
        ctx["plan"] = {**BASE["plan"], "pdf_layout": layout}
        ctx["days"] = [{"id": "d1", "day_number": 1, "meals": [], "foods": []}]
        html = render_plan_html(ctx)
        boxes = re.findall(r'<div class="nf-logo-box [^"]*">(.*?)</div></div>', html, re.S)
        assert boxes, layout
        assert all('class="nf-logo-name' in b and b.endswith('">ع') for b in boxes), layout
        assert 'class="nf-brand-mark"' not in html, layout
        assert 'class="fallback-mark"' not in html, layout


def test_with_a_clinic_logo_the_mark_is_not_printed():
    ctx = dict(BASE)
    ctx["dietitian"] = {"name": "ع", "logo_url": "data:image/png;base64,iVBORw0KGgo="}
    html = render_plan_html(ctx)
    assert 'class="nf-brand-mark"' not in html


def test_page_numbers_and_shared_greys_take_the_palette_neutrals():
    """shared.css prints page numbers in a cool blue-grey (#9CA3AF, 2.5:1)
    and defines blue-grey --muted/--faint/--border. The brand document
    overrides all of them with the palette's green-tinted neutrals."""
    import re

    html = render_plan_html(dict(BASE))
    # Fresh Ink's own @page content block comes after shared.css's.
    last = html.rsplit("@bottom-center", 1)[1].split("}", 1)[0]
    assert re.search(rf"color:\s*{PALETTE['inkMuted']}\s*;", last)
    root = html.split("--fi-brand:", 1)[1].split("}", 1)[0]
    assert f"--muted: {PALETTE['inkMuted']};" in root
    assert f"--faint: {PALETTE['inkMuted']};" in root
    assert f"--border: {PALETTE['hairline']};" in root
