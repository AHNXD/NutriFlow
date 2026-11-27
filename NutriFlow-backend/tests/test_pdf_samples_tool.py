"""tools/make_pdf_samples.py (the review samples in docs/pdf-samples/)
covers every design in the owner's four cases, each case's data is what
its name promises, and a case renders through the real renderer."""

import base64
import io
import sys
from pathlib import Path

import pytest
from PIL import Image

TOOLS = Path(__file__).resolve().parents[1] / "tools"
sys.path.insert(0, str(TOOLS))

import make_pdf_samples as tool
import sample_context as sample

from app.layouts import LAYOUTS
from app.themes import OFFERED_THEMES

CASE_NAMES = {
    "wide-logo-long-name-long-plan",
    "tall-logo-no-images",
    "square-logo-portions",
    "no-logo-single-meal",
}


def case(name: str) -> tool.Case:
    return next(c for c in tool.CASES if c.name == name)


def image(uri: str) -> Image.Image:
    assert uri.startswith("data:image/")
    return Image.open(io.BytesIO(base64.b64decode(uri.split(",", 1)[1])))


def photos(ctx: dict) -> list[str]:
    out = []
    for day in ctx["days"]:
        for meal in day["meals"]:
            url = meal.get("custom_image_url") or (meal.get("recipe") or {}).get("image_url")
            if url:
                out.append(url)
    return out


def test_every_design_in_each_of_the_four_cases():
    assert {c.name for c in tool.CASES} == CASE_NAMES
    assert len(tool.CASES) == len(CASE_NAMES)
    pairs = [(layout, c.name) for layout, c in tool.jobs()]
    assert sorted(pairs) == sorted((layout, name) for layout in LAYOUTS for name in CASE_NAMES)
    assert len(pairs) == len(set(pairs))


def test_fresh_ink_prints_in_the_brand_colours_and_the_others_rotate_the_offered_ones():
    seen = set()
    for layout in LAYOUTS:
        themes = [tool.theme_for(layout, c) for c in tool.CASES]
        if layout == tool.FIXED_LAYOUT:
            assert set(themes) == {"nutriflow"}
            continue
        assert set(themes) <= set(OFFERED_THEMES)
        assert len(set(themes)) == len(tool.CASES), (layout, themes)
        seen |= set(themes)
    assert seen == set(OFFERED_THEMES)


def test_each_case_holds_what_its_name_promises():
    layout = "aurora"
    wide = tool.case_context(layout, case("wide-logo-long-name-long-plan"))
    w, h = image(wide["dietitian"]["logo_url"]).size
    assert w / h == pytest.approx(4, rel=0.05)
    name = wide["plan"]["patient_name"]
    assert len(name) >= 60 and len(name.split()) >= 5
    assert len(wide["dietitian"]["clinic_name"]) > 60
    assert len(wide["days"]) == 4
    assert max(len(d["meals"]) for d in wide["days"]) >= 9  # the day too long for one sheet
    shapes = {image(u).size for u in photos(wide)}
    assert any(w > h for w, h in shapes) and any(w < h for w, h in shapes) and any(w == h for w, h in shapes)
    # The measurements summary: several visits, custom fields (one with a
    # 40-character label, one archived), as the repository hands them over.
    assert wide["plan"]["pdf_measurements"] is True
    summary = wide["measurements"]
    assert summary["visit_count"] == len(sample.MEASUREMENTS) >= 7 and summary["entries"]
    labels = {f["label"] for f in summary["fields"]}
    assert max(len(label) for label in labels) == 40
    assert any(f.get("archived") for f in summary["fields"])

    tall = tool.case_context(layout, case("tall-logo-no-images"))
    w, h = image(tall["dietitian"]["logo_url"]).size
    assert h / w == pytest.approx(3, rel=0.05)
    assert tall["plan"]["plan_style"] == "mixed"
    assert photos(tall) == []
    assert any(d["meals"] for d in tall["days"]) and any(d["foods"] for d in tall["days"])

    square = tool.case_context(layout, case("square-logo-portions"))
    logo = image(square["dietitian"]["logo_url"])
    assert logo.size[0] == logo.size[1]
    # Opaque, on a flat white background: the renderer's knock-out case.
    assert logo.mode == "RGB"
    assert all(logo.getpixel(p) == (255, 255, 255) for p in ((0, 0), (logo.size[0] - 1, logo.size[1] - 1)))
    assert square["plan"]["plan_style"] == "mixed" and photos(square)
    assert any(d["foods"] and not d["meals"] and len(d["foods"]) >= 8 for d in square["days"])

    for other in ("tall-logo-no-images", "square-logo-portions", "no-logo-single-meal"):
        ctx = tool.case_context(layout, case(other))
        assert ctx["plan"]["pdf_measurements"] is False and ctx["measurements"] is None

    bare = tool.case_context(layout, case("no-logo-single-meal"))
    assert bare["dietitian"]["logo_url"] is None
    assert not any(bare["app_settings"].values())
    assert photos(bare)
    assert any(len(d["meals"]) == 1 for d in bare["days"])


def test_a_sample_logo_is_prepared_as_a_stored_one_so_the_flat_background_is_knocked_out():
    from app.logo_image import transparent_logo_uri

    ctx = tool.case_context("aurora", case("square-logo-portions"))
    with tool.stored_logo(ctx["dietitian"]["logo_url"]) as url:
        assert url.startswith("https://samples.invalid/")
        prepared = image(transparent_logo_uri(url))
    assert prepared.mode == "RGBA"
    assert prepared.getpixel((0, 0))[3] == 0  # the white corner is gone
    assert prepared.getpixel((prepared.size[0] // 2, round(prepared.size[1] * 0.42)))[3] == 255  # the mark stays


def test_the_sample_defaults_still_build_the_thumbnails_plan():
    # The thumbnails' plan: the square ring logo, three days, short names,
    # 4:3 photos, the support contact set.
    ctx = sample.sample_context()
    assert ctx["dietitian"]["logo_url"] == sample.logo()
    assert ctx["plan"]["patient_name"] == "نورة عبدالله الحربي"
    assert len(ctx["days"]) == 3
    assert {image(u).size for u in photos(ctx)} == {(480, 360)}
    assert ctx["app_settings"] == sample.APP_SETTINGS
    # The summary is off by default: the thumbnails show none.
    assert ctx["plan"]["pdf_measurements"] is False and ctx["measurements"] is None


def test_a_case_renders_through_the_real_renderer():
    pdfium = pytest.importorskip("pypdfium2")
    bare = case("no-logo-single-meal")
    pdf = tool.render_case("minimal", bare)
    assert pdf.startswith(b"%PDF")
    doc = pdfium.PdfDocument(pdf)
    try:
        assert len(doc) >= max(bare.min_pages, 4)
    finally:
        doc.close()
