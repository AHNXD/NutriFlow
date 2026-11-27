"""The Editorial and Minimal designs after the item 6 polish: no typed app
name, no letter-spaced Arabic, the colour of the plan visible in each,
Editorial's full-height binding bar on every content sheet and its cover
logo clear of the top rule."""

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

import sample_context as sample

from app.pdf_renderer import TEMPLATES_DIR, render_plan_html
from app.themes import OFFERED_THEMES, THEMES

PX_PER_MM = 96 / 25.4
LAYOUTS = ("editorial", "minimal")


@cache
def _doc(layout: str, theme: str = "nutriflow", **options):
    html = render_plan_html(sample.sample_context(layout, theme, **options))
    return HTML(string=html, base_url=str(TEMPLATES_DIR)).render()


def _walk(box):
    yield box
    for child in getattr(box, "children", []):
        yield from _walk(child)


def _classes(box) -> list[str]:
    return (box.element.get("class") or "").split() if box.element is not None else []


def _rect_mm(box) -> tuple[float, float, float, float]:
    x, y = box.border_box_x() / PX_PER_MM, box.border_box_y() / PX_PER_MM
    return x, y, x + box.border_width() / PX_PER_MM, y + box.border_height() / PX_PER_MM


def _first(root, cls: str):
    return next((b for b in _walk(root) if cls in _classes(b)), None)


def _rgb(colour) -> tuple[int, int, int]:
    return tuple(round(c * 255) for c in colour[:3])


def _hex(value: str) -> tuple[int, int, int]:
    return tuple(int(value[i : i + 2], 16) for i in (1, 3, 5))


def _contrast(a: tuple[int, int, int], b: tuple[int, int, int]) -> float:
    def lum(rgb):
        out = []
        for c in rgb:
            c /= 255
            out.append(c / 12.92 if c <= 0.03928 else ((c + 0.055) / 1.055) ** 2.4)
        return 0.2126 * out[0] + 0.7152 * out[1] + 0.0722 * out[2]

    hi, lo = sorted((lum(a), lum(b)), reverse=True)
    return (hi + 0.05) / (lo + 0.05)


def _folder(layout: str) -> Path:
    return TEMPLATES_DIR / "layouts" / layout


@pytest.mark.parametrize("layout", LAYOUTS)
def test_the_app_name_is_never_typed(layout):
    """The brand guide: the app is named by the outlined lockup (the app
    footer) only, never set in type."""
    for page in sorted(_folder(layout).glob("*.html")):
        text = re.sub(r"\{#.*?#\}|<!--.*?-->", "", page.read_text(), flags=re.S)
        assert not re.search(r"nutri\s*flow", text, re.I), page.name


@pytest.mark.parametrize("layout", LAYOUTS)
def test_no_arabic_is_letter_spaced(layout):
    """Letter-spacing breaks Arabic joining. Only Editorial's cover numeral
    (digits) is tracked."""
    css = "\n".join(p.read_text() for p in sorted(_folder(layout).glob("*.css")))
    css = re.sub(r"/\*.*?\*/", "", css, flags=re.S)
    for selector, body in re.findall(r"([^{}]+)\{([^{}]*)\}", css):
        for value in re.findall(r"letter-spacing:\s*([^;]+);", body):
            if value.strip() not in ("0", "0px", "normal"):
                assert selector.strip() == ".cover-figure .fig-num", (layout, selector.strip(), value)


def test_editorial_has_no_ghost_numeral():
    assert "ghost-num" not in (_folder("editorial") / "day.html").read_text()
    assert "ghost-num" not in (_folder("editorial") / "styles.css").read_text()


def test_editorial_bar_runs_the_full_height_of_every_content_sheet():
    """A long day's continuation sheets included: the bar is a running
    element in the top-right corner, from the top edge to the bottom one,
    on the binding edge, in the plan's colour."""
    doc = _doc("editorial", "terracotta", logo_shape="wide", long_names=True, extra_days=("crowded",))
    content = [p for p in doc.pages if p._page_box.page_type.name == "content"]
    assert len(content) > 6
    for page in content:
        strip = _first(page._page_box, "ed-bar-strip")
        assert strip is not None
        x0, y0, x1, y1 = _rect_mm(strip)
        assert abs(x1 - 210) < 0.1 and abs(x1 - x0 - 5) < 0.1
        assert y0 < 0.1 and y1 > 296.9
        assert _rgb(strip.style["background_color"]) == _hex(THEMES["terracotta"]["primary"])


@pytest.mark.parametrize("shape", ["wide", "tall", "square-flat"])
def test_editorial_cover_logo_sits_clear_of_the_top_rule(shape):
    doc = _doc("editorial", "nutriflow", logo_shape=shape, days=1)
    cover = doc.pages[0]._page_box
    band, logo = _first(cover, "cover-top"), _first(cover, "nf-logo-box--cover")
    rule_top = _rect_mm(band)[3] - band.style["border_bottom_width"] / PX_PER_MM
    assert _rect_mm(logo)[3] <= rule_top + 0.01


@pytest.mark.parametrize("theme", OFFERED_THEMES)
def test_editorial_second_title_word_reads_on_white(theme):
    """The light second word of the cover title reaches 3:1 (large text)
    on white in every offered colour."""
    cover = _doc("editorial", theme, days=1).pages[0]._page_box
    word = _first(cover, "line-3")
    assert _contrast(_rgb(word.style["color"]), (255, 255, 255)) >= 3


@pytest.mark.parametrize("theme", OFFERED_THEMES)
def test_minimal_shows_the_plan_colour(theme):
    """Minimal keeps its quiet look but gives the plan's colour a visible
    role on every content page: the solid day disc and the header rule."""
    primary = _hex(THEMES[theme]["primary"])
    doc = _doc("minimal", theme, days=1)
    for page in (p for p in doc.pages if p._page_box.page_type.name == "content"):
        head = next(
            b for b in page._page_box.children if isinstance(b, boxes.MarginBox) and b.at_keyword == "@top-center"
        )
        disc, header = _first(head, "day-medallion"), _first(head, "page-header")
        assert _rgb(disc.style["background_color"]) == primary
        assert _rgb(header.style["border_bottom_color"]) == primary


@pytest.mark.parametrize("layout", LAYOUTS)
def test_forbidden_foods_read_as_text(layout):
    """The forbidden list is not faded out: 4.5:1 or more on white."""
    doc = _doc(layout, "nutriflow", days=1)
    chips = [b for p in doc.pages for b in _walk(p._page_box) if "forbidden" in _classes(b) and "chip" in _classes(b)]
    assert chips
    for chip in chips:
        assert _contrast(_rgb(chip.style["color"]), (255, 255, 255)) >= 4.5
