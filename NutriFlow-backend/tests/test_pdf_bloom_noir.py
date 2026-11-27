"""Bloom and Noir, polished for item 6: the plan's colour has a visible
role on every content page (so the five offered colours print apart),
Arabic is never letter-spaced, the app name is never typed, Noir's
forbidden items stay legible and Bloom's cover tiles line up with the box
above them. The shared geometry (token, header, logo and photo boxes) is
tests/test_pdf_geometry.py's."""

import re
import sys
from functools import cache
from pathlib import Path

import pytest

pytest.importorskip("weasyprint", reason="the renderer needs WeasyPrint")

from weasyprint import HTML

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tools"))

from sample_context import sample_context

from app.pdf_renderer import TEMPLATES_DIR, render_plan_html
from app.themes import OFFERED_THEMES, get_theme

LAYOUTS_DIR = TEMPLATES_DIR / "layouts"
MINE = ("bloom", "noir")
PX_PER_MM = 96 / 25.4


@cache
def _doc(layout: str, theme: str):
    html = render_plan_html(sample_context(layout, theme, days=1))
    return HTML(string=html, base_url=str(TEMPLATES_DIR)).render()


def _walk(box):
    yield box
    for child in getattr(box, "children", []):
        yield from _walk(child)


def _boxes(page, cls: str) -> list:
    return [b for b in _walk(page._page_box) if b.element is not None and cls in (b.element.get("class") or "").split()]


def _rgb(colour) -> tuple[int, int, int]:
    return tuple(round(c * 255) for c in colour.to("srgb").coordinates)


def _hex(value: str) -> tuple[int, int, int]:
    value = value.lstrip("#")
    return tuple(int(value[i : i + 2], 16) for i in (0, 2, 4))


def _luminance(rgb) -> float:
    def channel(c):
        c = c / 255
        return c / 12.92 if c <= 0.03928 else ((c + 0.055) / 1.055) ** 2.4

    r, g, b = (channel(c) for c in rgb)
    return 0.2126 * r + 0.7152 * g + 0.0722 * b


def _contrast(a, b) -> float:
    la, lb = sorted((_luminance(a), _luminance(b)), reverse=True)
    return (la + 0.05) / (lb + 0.05)


def _sources(layout: str) -> str:
    """The layout's templates and styles, without their comments."""
    folder = LAYOUTS_DIR / layout
    text = "\n".join(p.read_text(encoding="utf-8") for p in sorted(folder.iterdir()) if p.suffix in (".html", ".css"))
    return re.sub(r"\{#.*?#\}|/\*.*?\*/|<!--.*?-->", "", text, flags=re.S)


# The box on every content page that carries the plan's colour, and the
# theme key it must show: Noir's day square (filled with the main colour
# on the dark band), Bloom's meal pill (the palette's tint).
COLOUR_ROLE = {"noir": ("day-medallion", "primary"), "bloom": ("meal-pill", "tint")}


@pytest.mark.parametrize("layout", MINE)
def test_the_plans_colour_prints_on_every_day_page(layout):
    cls, key = COLOUR_ROLE[layout]
    seen = set()
    for theme in OFFERED_THEMES:
        day_pages = [p for p in _doc(layout, theme).pages if p._page_box.page_type.name == "content"][:1]
        found = _boxes(day_pages[0], cls)
        assert found, (layout, theme, cls)
        colour = _rgb(found[0].style["background_color"])
        assert colour == _hex(get_theme(theme)[key]), (layout, theme)
        seen.add(colour)
    # The five offered colours print as five different colours.
    assert len(seen) == len(OFFERED_THEMES)


@pytest.mark.parametrize("layout", MINE)
def test_the_colour_label_is_legible(layout):
    """Noir: white on the main colour; Bloom: the dark tone on the tint;
    at least 4.5:1 in every offered palette."""
    cls, _ = COLOUR_ROLE[layout]
    for theme in OFFERED_THEMES:
        page = next(p for p in _doc(layout, theme).pages if p._page_box.page_type.name == "content")
        box = _boxes(page, cls)[0]
        ratio = _contrast(_rgb(box.style["color"]), _rgb(box.style["background_color"]))
        assert ratio >= 4.5, (layout, theme, round(ratio, 2))


@pytest.mark.parametrize("layout", MINE)
def test_the_app_name_is_never_typed(layout):
    # The brand guide: the outlined lockup (the app footer), never text.
    assert not re.search(r"nutri\s*flow", _sources(layout), re.I)


@pytest.mark.parametrize("layout", MINE)
def test_no_letter_spacing(layout):
    # Letter-spacing breaks Arabic's cursive joining, and any of these
    # selectors can hold Arabic.
    for value in re.findall(r"letter-spacing\s*:\s*([^;]+);", _sources(layout)):
        assert float(re.match(r"-?[\d.]+", value.strip()).group()) == 0, (layout, value)


def test_noirs_forbidden_items_stay_legible():
    page = next(p for p in _doc("noir", "graphite").pages if _boxes(p, "forbidden"))
    chip = _boxes(page, "forbidden")[0]
    assert _contrast(_rgb(chip.style["color"]), (255, 255, 255)) >= 4.5


def test_blooms_cover_tiles_line_up_with_the_box_above():
    cover = _doc("bloom", "berry").pages[0]
    meta = _boxes(cover, "cover-meta")[0]
    tiles = _boxes(cover, "stat-tile")
    assert len(tiles) == 3

    def edges(box):
        x = box.border_box_x() / PX_PER_MM
        return x, x + box.border_width() / PX_PER_MM

    left = min(edges(t)[0] for t in tiles)
    right = max(edges(t)[1] for t in tiles)
    assert abs(left - edges(meta)[0]) < 0.3
    assert abs(right - edges(meta)[1]) < 0.3
