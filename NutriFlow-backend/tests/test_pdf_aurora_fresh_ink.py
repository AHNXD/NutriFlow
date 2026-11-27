"""Aurora and Fresh Ink, polished for item 6: regressions of the defects
the review samples showed (tools/make_pdf_samples.py), checked on the
rendered boxes.

- Aurora: the cover's logo badge and its facts (with their labels) print,
  centred top to bottom without flex; a sub-recipe's numbered steps carry
  no ingredient dot over the number; the app name is never typed.
- Fresh Ink: the meal photo's table inside a row draws no second hairline.
- Both: Arabic is never letter-spaced, and no flex layout is left."""

import re
import sys
from functools import cache
from pathlib import Path

import pytest

pytest.importorskip("weasyprint", reason="the renderer needs WeasyPrint")

from weasyprint import HTML
from weasyprint.formatting_structure import boxes

TOOLS = Path(__file__).resolve().parents[1] / "tools"
sys.path.insert(0, str(TOOLS))

import make_pdf_samples as tool

from app import pdf_tokens as T
from app.pdf_renderer import TEMPLATES_DIR, render_plan_html

PX_PER_MM = 96 / 25.4
LAYOUTS_DIR = TEMPLATES_DIR / "layouts"
LONG = "wide-logo-long-name-long-plan"


@cache
def _render(layout: str, case_name: str = LONG):
    case = next(c for c in tool.CASES if c.name == case_name)
    ctx = tool.case_context(layout, case)
    return HTML(string=render_plan_html(ctx), base_url=str(TEMPLATES_DIR)).render()


def _walk(box):
    yield box
    for child in getattr(box, "children", []):
        yield from _walk(child)


def _classes(box) -> list[str]:
    element = getattr(box, "element", None)
    return (element.get("class") or "").split() if element is not None else []


def _text(box) -> str:
    return "".join(b.text for b in _walk(box) if isinstance(b, boxes.TextBox))


@pytest.mark.parametrize("layout", ["aurora", "fresh_ink"])
def test_no_typed_app_name_no_letter_spacing_no_flex(layout):
    for path in sorted((LAYOUTS_DIR / layout).iterdir()):
        source = path.read_text(encoding="utf-8")
        assert "NUTRIFLOW" not in source, path.name
        assert not re.search(r"display:\s*(inline-)?flex", source), path.name
        for value in re.findall(r"letter-spacing:\s*([^;]+);", source):
            assert float(re.match(r"-?[\d.]+", value.strip()).group()) == 0, (path.name, value)


def test_aurora_cover_prints_the_badge_and_the_facts_centred():
    cover = _render("aurora").pages[0]._page_box
    every = list(_walk(cover))
    badge = next(b for b in every if "clinic-badge" in _classes(b))
    logo = [b for b in _walk(badge) if isinstance(b, boxes.ReplacedBox)]
    assert logo and logo[0].height > 0
    text = _text(cover)
    for label in ("إعداد", "مدة الخطة", "الصيام المتقطع"):
        assert label in text
    # The centring cell fills the page box (the sheet less the token and
    # the footer row), so its content sits mid-sheet.
    cell = next(b for b in every if "cover-content" in _classes(b) and isinstance(b, boxes.TableCellBox))
    expected = 297 - T.PAGE_MARGIN_MM - T.CONTENT_BOTTOM_MM
    assert abs(cell.border_height() / PX_PER_MM - expected) < 0.5
    top = badge.border_box_y() / PX_PER_MM
    assert top > T.PAGE_MARGIN_MM + 20


def test_aurora_sub_recipe_steps_have_no_dot_over_the_number():
    doc = _render("aurora")
    steps = 0
    for page in doc.pages:
        for lst in _walk(page._page_box):
            if "sub-steps" not in _classes(lst):
                continue
            for box in _walk(lst):
                # The step number's box (absolutely placed, so behind a
                # placeholder), not its line or text.
                # Item 6: the number sits in the card's own step badge (as
                # the method's steps), never under the ingredient's 5px dot.
                tag = getattr(box, "element_tag", "")
                if tag == "li::before" and not isinstance(box, (boxes.LineBox, boxes.TextBox)):
                    steps += 1
                    assert box.width > 10, box.width
                    assert _text(box).strip().isdigit()
    assert steps


def test_fresh_ink_photo_table_draws_no_second_rule():
    doc = _render("fresh_ink")
    cells = 0
    for page in doc.pages:
        for box in _walk(page._page_box):
            if isinstance(box, boxes.TableCellBox) and {"nf-photo-cell", "nf-photo-text"} & set(_classes(box)):
                cells += 1
                assert box.style["border_bottom_width"] == 0
    assert cells
