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


def test_without_a_clinic_logo_the_cover_shows_the_nutriflow_mark():
    """The default PDF header is the brand mark in the palette's brand blue
    (brand_mark.html, generated from brand/ by brand/tools/build_brand.py)."""
    html = render_plan_html(dict(BASE))
    head = html.split('class="fi-logo"', 1)[1].split("</div>", 1)[0]
    assert 'class="nf-brand-mark"' in head
    assert f'fill="{PALETTE["brand"]}"' in head


def test_every_layout_falls_back_to_the_mark_not_initials():
    from app.layouts import LAYOUTS

    for layout in LAYOUTS:
        ctx = dict(BASE)
        ctx["plan"] = {**BASE["plan"], "pdf_layout": layout}
        html = render_plan_html(ctx)
        assert 'class="nf-brand-mark"' in html, layout
        assert 'class="fallback-mark"' not in html, layout


def test_with_a_clinic_logo_the_mark_is_not_printed():
    ctx = dict(BASE)
    ctx["dietitian"] = {"name": "ع", "logo_url": "data:image/png;base64,iVBORw0KGgo="}
    html = render_plan_html(ctx)
    assert 'class="nf-brand-mark"' not in html
