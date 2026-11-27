"""The page geometry every PDF layout shares (item 6): one margin token
(app/pdf_tokens.py), the running header and footer row on every content
page (continuation sheets too), one logo box and one meal-photo box, the
break rules and the running header's name rule.

The rendered checks use the review samples' plans (tools/make_pdf_samples.py
and tools/sample_context.py): mostly a long recipes plan with a wide logo
and a long Arabic name (one day runs over several sheets) and a mixed plan
with a tall logo and no photos; the edge check runs every sample case, in
every layout."""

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
import sample_context as sample

from app import pdf_tokens as T
from app.layouts import LAYOUTS
from app.pdf_renderer import TEMPLATES_DIR, _image_ratio, header_name, header_name_markup, render_plan_html

PX_PER_MM = 96 / 25.4
M = T.PAGE_MARGIN_MM
# Glyph boxes carry their font's ascent and descent, a little more than
# the ink: what is measured may reach this far past an edge.
SLACK_MM = 0.35

LONG = "wide-logo-long-name-long-plan"
MIXED = "tall-logo-no-images"


def _case(name: str) -> tool.Case:
    return next(c for c in tool.CASES if c.name == name)


@cache
def _render(layout: str, case_name: str, **changes) -> tuple[str, object]:
    ctx = tool.case_context(layout, _case(case_name))
    ctx["plan"].update(changes)
    html = render_plan_html(ctx)
    return html, HTML(string=html, base_url=str(TEMPLATES_DIR)).render()


def _walk(box):
    yield box
    for child in getattr(box, "children", []):
        yield from _walk(child)


def _rect_mm(box) -> tuple[float, float, float, float]:
    x, y = box.border_box_x() / PX_PER_MM, box.border_box_y() / PX_PER_MM
    return x, y, x + box.border_width() / PX_PER_MM, y + box.border_height() / PX_PER_MM


def _classes(box) -> str:
    return (box.element.get("class") or "") if box.element is not None else ""


def _margin_boxes(page) -> dict:
    return {b.at_keyword: b for b in page._page_box.children if isinstance(b, boxes.MarginBox)}


def _text(box) -> str:
    return "".join(b.text for b in _walk(box) if isinstance(b, boxes.TextBox))


def _is_content(page) -> bool:
    return page._page_box.page_type.name == "content"


# ------------------------------------------------------------ the token


def test_the_tokens_add_up():
    assert M == 15
    assert T.CONTENT_TOP_MM == M + T.HEADER_HEIGHT_MM + T.HEADER_GAP_MM
    assert T.CONTENT_BOTTOM_MM == M + T.FOOTER_ROW_MM + T.FOOTER_GAP_MM
    # The page box must be exactly the page's height, or WeasyPrint drops
    # the rest of the document.
    assert T.CONTENT_HEIGHT_MM == 297 - T.CONTENT_TOP_MM - T.CONTENT_BOTTOM_MM
    assert T.LOGO_BOX_MM[1] <= T.HEADER_HEIGHT_MM


def _css(html: str) -> str:
    """Every <style> block of a rendered document, comments removed."""
    css = "\n".join(re.findall(r"<style>(.*?)</style>", html, re.S))
    return re.sub(r"/\*.*?\*/", "", css, flags=re.S)


def _last_rule(css: str, selector: str) -> str:
    """The body of the last top-level rule for [selector] in [css]."""
    found = re.findall(re.escape(selector) + r"\s*\{([^{}]*(?:\{[^{}]*\}[^{}]*)*)\}", css)
    assert found, selector
    return found[-1]


@pytest.mark.parametrize("layout", list(LAYOUTS))
def test_every_layout_prints_on_the_token_geometry(layout):
    html, _ = _render(layout, MIXED)
    top, bottom = f"{T.CONTENT_TOP_MM:g}mm", f"{T.CONTENT_BOTTOM_MM:g}mm"
    # One rule sets the content pages' margins: the token geometry's.
    bodies = [body for selector, body in _rules(_css(html)) if selector == "@page content"]
    margins = [m for body in bodies for m in re.findall(r"(?<![-\w])margin:\s*([^;]+);", body)]
    assert margins == [f"{top} {M}mm {bottom} {M}mm"], margins
    numbered = _last_rule(html, ".page.numbered")
    height = float(re.search(r"min-height: ([\d.]+)mm;", numbered).group(1))
    assert height == 297 - T.CONTENT_TOP_MM - T.CONTENT_BOTTOM_MM
    assert f"--nf-margin: {M}mm;" in html


# Page boxes: a layout never pads or offsets them itself (the geometry
# does, from the token).
_PAGE_BOX = re.compile(r"(^|[\s>])\.(page|cover|closing|fi-content|numbered)(\.[\w-]+)*$")
_SPACING = re.compile(r"^(padding|margin)(-(top|right|bottom|left))?$")


def _rules(css: str):
    """(selector, declarations) of every top-level rule; @-blocks yield
    their prelude as the selector."""
    depth, start, selector = 0, 0, ""
    for i, ch in enumerate(css):
        if ch == "{":
            if depth == 0:
                selector, start = css[start:i].strip(), i + 1
            depth += 1
        elif ch == "}":
            depth -= 1
            if depth == 0:
                yield selector, css[start:i]
                start = i + 1


def _layout_css(layout: str) -> str:
    folder = TEMPLATES_DIR / "layouts" / layout
    parts = [p.read_text() for p in sorted(folder.glob("*.css"))]
    for page in sorted(folder.glob("*.html")):
        parts += re.findall(r"<style>(.*?)</style>", page.read_text(), re.S)
    css = re.sub(r"/\*.*?\*/", "", "\n".join(parts), flags=re.S)
    return re.sub(r"\{#.*?#\}", "", css, flags=re.S)


@pytest.mark.parametrize("layout", list(LAYOUTS))
def test_no_layout_sets_its_own_page_edges(layout):
    for selector, body in _rules(_layout_css(layout)):
        if selector.startswith("@page"):
            # A layout may fill a margin box or tint the page, never move it.
            assert not re.search(r"(^|[;{\s])(margin|padding|size)(-\w+)?\s*:", body), (layout, selector, body)
            continue
        if selector.startswith("@") or not any(_PAGE_BOX.search(s.strip()) for s in selector.split(",")):
            continue
        for decl in body.split(";"):
            if ":" not in decl:
                continue
            prop, value = (part.strip() for part in decl.split(":", 1))
            if prop in ("height", "min-height") or _SPACING.match(prop):
                lengths = re.findall(r"-?[\d.]+(?:mm|px|cm|in|pt|%)", value)
                ok = "var(--nf-" in value or all(float(re.match(r"-?[\d.]+", v).group()) == 0 for v in lengths)
                assert ok, (layout, selector, decl.strip())


@pytest.mark.parametrize("case_name", [c.name for c in tool.CASES])
@pytest.mark.parametrize("layout", list(LAYOUTS))
def test_nothing_comes_nearer_than_the_token_to_any_edge(layout, case_name):
    """Every text box and image (the logo, photos, the stamp, the footer's
    lockup) on every page, covers and margin boxes included, is at least
    the margin token from each edge of the sheet; the running header stays
    in its band, clear of the page content."""
    _, doc = _render(layout, case_name)
    for number, page in enumerate(doc.pages, 1):
        root = page._page_box
        width, height = root.margin_width() / PX_PER_MM, root.margin_height() / PX_PER_MM
        for child in root.children:
            header = isinstance(child, boxes.MarginBox) and child.at_keyword == "@top-center"
            for box in _walk(child):
                text = isinstance(box, boxes.TextBox) and box.text.strip()
                if not (text or isinstance(box, boxes.ReplacedBox)):
                    continue
                x0, y0, x1, y1 = _rect_mm(box)
                where = (layout, case_name, number, box.text[:30] if text else _classes(box) or "image")
                assert x0 >= M - SLACK_MM and x1 <= width - M + SLACK_MM, where
                assert y0 >= M - SLACK_MM and y1 <= height - M + SLACK_MM, where
                if header:
                    assert y1 <= M + T.HEADER_HEIGHT_MM + SLACK_MM, where


# ------------------------------------------------- headers and footers


def _squeeze(text: str) -> str:
    """[text] without any white space (a wrapped line, a no-break space)."""
    return re.sub(r"\s", "", text)


@pytest.mark.parametrize("layout", list(LAYOUTS))
def test_every_content_page_repeats_the_header_and_the_footer_row(layout):
    """A long day runs over several sheets; each one, like every other
    content page, shows the running header (the logo box, the patient's
    whole name and the day or section, "تابع" on a sheet a section
    continues onto, only there) and the footer row (the app footer and
    the page number)."""
    html, doc = _render(layout, LONG)
    plan = tool.case_context(layout, _case(LONG))["plan"]
    name = header_name(plan["patient_name"])
    # The long sample name prints whole (on two lines in the header).
    assert "…" not in name and _squeeze(name) == _squeeze(plan["patient_name"])
    content = [p for p in doc.pages if _is_content(p)]
    sections = html.split("<body", 1)[1].count('class="page numbered')
    assert len(content) > sections  # continuation sheets exist
    day_label = re.compile(r"(اليوم|التعليمات|تعليمات|المسموح|المكملات|القياسات)")
    previous = None
    continued = 0
    for page in content:
        margins = _margin_boxes(page)
        head = margins["@top-center"]
        text = _text(head)
        assert _squeeze(name) in _squeeze(text), (layout, page)
        assert day_label.search(text), (layout, text[:80])
        assert any("nf-logo-box--header" in _classes(b) for b in _walk(head)), layout
        # The same section as the sheet before: a continuation, marked.
        section = _squeeze(text.replace("· تابع", ""))
        is_continued = section == previous
        assert ("تابع" in text) == is_continued, (layout, text[:80])
        continued += is_continued
        previous = section
        assert "@bottom-left" in margins and "@bottom-center" in margins, layout
        assert _text(margins["@bottom-center"]).strip().isdigit()
    assert continued, layout


@pytest.mark.parametrize("layout", list(LAYOUTS))
def test_the_cover_prints_the_whole_name(layout):
    html, _ = _render(layout, LONG)
    name = tool.case_context(layout, _case(LONG))["plan"]["patient_name"]
    cover = html.split('class="page ', 1)[1].split('class="page ', 1)[0]
    # Its particles tied to the next word (keep_particles), so it wraps
    # between name parts only.
    assert name in cover.replace("\u00a0", " ")
    assert "آل\u00a0عبداللطيف" in cover and "بن\u00a0محمد" in cover


def test_the_header_name_rule():
    assert header_name("سارة") == "سارة"
    assert header_name("  نورة   عبدالله  ") == "نورة عبدالله"
    # The long sample name (69 characters) prints whole, its particles tied.
    long = sample.LONG_PATIENT_NAME
    assert header_name(long).replace("\u00a0", " ") == long
    assert "nf-head-name--long" in header_name_markup(long)
    assert "nf-head-name--long" not in header_name_markup("نورة عبدالله الحربي")
    # Past HEADER_NAME_CHARS: cut between words, never inside one.
    longer = f"{long} {long}"
    short = header_name(longer)
    assert len(short) <= T.HEADER_NAME_CHARS
    assert short.endswith("…")
    kept = short[:-1].replace("\u00a0", " ").split(" ")
    assert kept == longer.split(" ")[: len(kept)]
    # A first word longer than the limit stays whole.
    word = "ا" * 90
    assert header_name(f"{word} ب") == f"{word}…"


def test_a_long_header_name_is_two_balanced_lines():
    """The long sample name in the header: two lines of about the same
    length, broken between name parts only, so no word is left alone on
    the second line (the review found "الدوسري" alone there)."""
    from app.pdf_renderer import balanced_lines

    markup = str(header_name_markup(sample.LONG_PATIENT_NAME))
    first, second = markup.split(">", 1)[1].rsplit("<", 1)[0].split("<br>")
    assert abs(len(first) - len(second)) <= 12
    assert " " in second  # not one lone word
    # A particle is never a line's last word (its no-break space).
    assert not first.endswith(("بن", "آل"))
    assert str(balanced_lines("عيادة سارة للتغذية العلاجية")) == "عيادة سارة<br>للتغذية العلاجية"
    assert str(balanced_lines("سارة")) == "سارة"


@pytest.mark.parametrize("layout", [lid for lid in LAYOUTS if lid != "fresh_ink"])
def test_the_header_patient_block_keeps_one_place(layout):
    """The patient block has one fixed width on every content page,
    whatever the page's title, so a long title never squeezes the name
    into it ("…الدوسري المشروبات"): measured on the day and the section
    pages of the long-name sample, with a gap on both sides."""
    _, doc = _render(layout, LONG)
    lefts, rights, widths = set(), set(), set()
    for page in (p for p in doc.pages if _is_content(p)):
        head = _margin_boxes(page)["@top-center"]
        cell = next(b for b in _walk(head) if "hdr-patient" in _classes(b) and "box" not in _classes(b))
        x0, _, x1, _ = _rect_mm(cell)
        lefts.add(round(x0, 1))
        rights.add(round(x1, 1))
        widths.add(round(x1 - x0, 1))
        title = next(b for b in _walk(head) if "hdr-titles" in _classes(b))
        name = next(b for b in _walk(cell) if b.element is not None and b.element.tag == "strong")
        # The name's ink stays inside the cell's padding: a gap to the title.
        assert _rect_mm(name)[2] <= _rect_mm(title)[0] - T.HEADER_PATIENT_GAP_MM + 0.5, layout
    assert widths == {float(T.HEADER_PATIENT_MM)}, (layout, widths)
    assert len(lefts) == 1 and len(rights) == 1, (layout, lefts, rights)


def _stamp_layer(page):
    """The page's background image layer (the watermark), or None."""
    background = page._page_box.background
    layers = [layer for layer in (background.layers if background else []) if layer.image is not None]
    return layers[0] if layers else None


@pytest.mark.parametrize("shape", ["wide", "tall", "square-flat"])
@pytest.mark.parametrize("layout", list(LAYOUTS))
def test_the_stamp_is_under_every_content_page_only_and_centred(layout, shape):
    """The watermark is the content pages' background (under the cards and
    photos, never over them), on every content page, continuation sheets
    included, never on a cover or a closing; fitted in its box and centred
    on the sheet whatever the logo's shape; faint and grey."""
    ctx = sample.sample_context(layout, "nutriflow", logo_shape=shape, extra_days=("crowded",))
    html = render_plan_html(ctx)
    assert "nf-stamp" not in html and "@top-left-corner" not in _css(html)
    doc = HTML(string=html, base_url=str(TEMPLATES_DIR)).render()
    ratio = _image_ratio(ctx["dietitian"]["logo_url"])
    w, h = T.fit(ratio, T.WATERMARK_BOX_MM)
    for page in doc.pages:
        layer = _stamp_layer(page)
        if not _is_content(page):
            assert layer is None, layout
            continue
        assert layer is not None, layout
        (size_w, size_h) = (v / PX_PER_MM for v in layer.size)
        assert abs(size_w - w) < 0.1 and abs(size_h - h) < 0.1, (layout, shape)
        # Placed in the page area (inside the margins): its centre on the
        # sheet's centre.
        area_x, area_y = (v / PX_PER_MM for v in layer.positioning_area[:2])
        x, y = (v / PX_PER_MM for v in layer.position)
        assert abs(area_x + x + size_w / 2 - 105) < 0.2, (layout, shape)
        assert abs(area_y + y + size_h / 2 - 148.5) < 0.2, (layout, shape)


def test_the_stamp_is_faint_grey():
    import base64
    import io

    from PIL import Image, ImageChops

    ctx = sample.sample_context("aurora", "berry", logo_shape="wide", days=1)
    url = re.search(r'background-image: url\("(data:image/png;base64,[^"]+)"\)', render_plan_html(ctx)).group(1)
    img = Image.open(io.BytesIO(base64.b64decode(url.split(",", 1)[1]))).convert("RGBA")
    assert img.getchannel("A").getextrema()[1] <= round(255 * T.WATERMARK_OPACITY)
    r, g, b, _ = img.split()
    assert ImageChops.difference(r, g).getbbox() is None and ImageChops.difference(g, b).getbbox() is None


# ------------------------------------------------------------ the logo box


def _cell_and_image(doc, where: str) -> list:
    """(logo cell, logo image) of every logo box in the running headers of
    the content pages, or on the cover."""
    pairs = []
    pages = doc.pages[:1] if where == "cover" else [p for p in doc.pages if _is_content(p)]
    for page in pages:
        scope = _margin_boxes(page).get("@top-center") if where == "header" else page._page_box
        cell = None
        for box in _walk(scope) if scope else ():
            if isinstance(box, boxes.TableCellBox) and "nf-logo-cell" in _classes(box):
                cell = box
            elif cell is not None and isinstance(box, boxes.ReplacedBox) and "nf-logo-img" in _classes(box):
                pairs.append((cell, box))
                cell = None
    return pairs


@pytest.mark.parametrize("shape", ["wide", "tall", "square-flat"])
@pytest.mark.parametrize("layout", list(LAYOUTS))
def test_the_logo_is_fitted_in_its_box_whatever_its_shape(layout, shape):
    """The clinic logo sits in one fixed box (30 x 14mm in every header,
    48 x 24mm on the cover; a tile insets it by its pad), fitted (contain):
    its ratio kept, never stretched or cropped, as large as the box
    allows."""
    ctx = sample.sample_context(layout, "nutriflow", logo_shape=shape, days=1)
    ratio = _image_ratio(ctx["dietitian"]["logo_url"])
    assert ratio
    doc = HTML(string=render_plan_html(ctx), base_url=str(TEMPLATES_DIR)).render()
    for where, (box_w, box_h) in (("header", T.LOGO_BOX_MM), ("cover", T.COVER_LOGO_BOX_MM)):
        pairs = _cell_and_image(doc, where)
        assert pairs, (layout, where)
        for cell, img in pairs:
            pad = 2 * T.LOGO_TILE_PAD_MM if cell.padding_left > 0 else 0
            # The box, padding included, is the token's size.
            assert abs(cell.border_width() / PX_PER_MM - box_w) < 0.1, (layout, where)
            x0, y0, x1, y1 = _rect_mm(img)
            w, h = x1 - x0, y1 - y0
            assert abs(w / h - ratio) < 0.02 * ratio, (layout, where, shape, w, h)
            assert w <= box_w - pad + 0.1 and h <= box_h - pad + 0.1, (layout, where, w, h)
            assert abs(w - (box_w - pad)) < 0.1 or abs(h - (box_h - pad)) < 0.1, (layout, where, w, h)


@pytest.mark.parametrize("layout", list(LAYOUTS))
def test_the_logo_is_centred_in_its_box(layout):
    ctx = sample.sample_context(layout, "nutriflow", logo_shape="tall", days=1)
    doc = HTML(string=render_plan_html(ctx), base_url=str(TEMPLATES_DIR)).render()
    for where in ("header", "cover"):
        pairs = _cell_and_image(doc, where)
        assert pairs, (layout, where)
        for cell, img in pairs:
            cx = cell.content_box_x() + cell.width / 2
            cy = cell.content_box_y() + cell.height / 2
            x0, y0, x1, y1 = (v * PX_PER_MM for v in _rect_mm(img))
            assert abs((x0 + x1) / 2 - cx) / PX_PER_MM < 0.3, (layout, where)
            assert abs((y0 + y1) / 2 - cy) / PX_PER_MM < 0.3, (layout, where)


@pytest.mark.parametrize("layout", list(LAYOUTS))
def test_every_header_uses_the_shared_logo_box(layout):
    html, _ = _render(layout, MIXED)
    body = html.split("<body", 1)[1]
    heads = body.split('<div class="nf-run-head')[1:]
    assert len(heads) == body.count('class="page numbered')
    for head in heads:
        assert head.count("nf-logo-box nf-logo-box--header") == 1
    cover = body.split('class="page ', 1)[1].split('class="page ', 1)[0]
    assert "nf-logo-box nf-logo-box--cover" in cover


@pytest.mark.parametrize("layout", list(LAYOUTS))
def test_without_a_logo_the_box_holds_the_clinics_name(layout):
    """No logo: every header's logo box sets the clinic's name (never the
    app's mark, which the footer carries, and never an empty frame); a
    cover box, where the layout keeps one, does too; no watermark."""
    ctx = sample.sample_context(layout, "nutriflow", with_logo=False, days=1)
    html = render_plan_html(ctx)
    clinic = sample.DIETITIAN["clinic_name"]
    found = re.findall(r'<div class="nf-logo-box [^"]*">(.*?)</div></div>', html, re.S)
    assert found
    for box in found:
        # On two balanced lines (pdf_renderer.balanced_lines).
        assert "nf-logo-name" in box and clinic in box.replace("<br>", " "), layout
        assert "<img" not in box and "nf-brand-mark" not in box
    assert "nf-logo-box--mark" in html and not re.search(r"@page content\s*\{\s*background-image", _css(html))
    # The app prints its lockup in the footer only, never its mark.
    assert "nf-brand-mark" not in html.split("<body", 1)[1]


def test_without_any_name_the_box_holds_the_mark():
    ctx = sample.sample_context("aurora", "nutriflow", with_logo=False, days=1)
    ctx["dietitian"].update(name=None, clinic_name=None)
    ctx["plan"]["dietitian_name"] = None
    html = render_plan_html(ctx)
    for box in re.findall(r'<div class="nf-logo-box [^"]*">(.*?)</div></div>', html, re.S):
        assert 'class="nf-brand-mark"' in box


# ------------------------------------------------------------- photos


@pytest.mark.parametrize("style", ["recipes", "mixed"])
@pytest.mark.parametrize("layout", list(LAYOUTS))
def test_every_meal_photo_is_the_shared_photo_box(layout, style):
    """Every layout (Fresh Ink too) prints each dish's photo, through the
    one photo box: 32 x 24mm, cropped to fill (cover), rounded, with a
    hairline border; a dish without a photo, in a plan with photos, the
    placeholder plate in the same box (no hole); no other picture in the
    document."""
    ctx = sample.sample_context(layout, "nutriflow", style=style, photo_shapes=True)
    dishes = [m for day in ctx["days"] for m in day["meals"]]
    with_photo = sum(1 for m in dishes if m.get("custom_image_url") or (m.get("recipe") or {}).get("image_url"))
    assert 0 < with_photo < len(dishes)  # the salad has none
    html = render_plan_html(ctx)
    body = html.split("<body", 1)[1]
    imgs = re.findall(r"<img [^>]*>", body)
    photos = [i for i in imgs if 'class="nf-photo"' in i]
    assert len(photos) == len(dishes), (layout, style, len(photos), len(dishes))
    others = [i for i in imgs if 'class="nf-photo"' not in i and 'class="nf-logo-img"' not in i]
    assert not others
    doc = HTML(string=html, base_url=str(TEMPLATES_DIR)).render()
    seen = 0
    for page in doc.pages:
        for box in _walk(page._page_box):
            if isinstance(box, boxes.ReplacedBox) and "nf-photo" in _classes(box):
                x0, y0, x1, y1 = _rect_mm(box)
                assert abs((x1 - x0) - T.PHOTO_BOX_MM[0]) < 0.1 and abs((y1 - y0) - T.PHOTO_BOX_MM[1]) < 0.1
                assert box.style["object_fit"] == "cover"
                assert box.style["border_top_width"] > 0
                seen += 1
    assert seen == len(dishes)


def test_without_photos_no_photo_box_prints():
    for layout in LAYOUTS:
        html = render_plan_html(sample.sample_context(layout, "nutriflow", style="mixed", photos=False))
        assert "nf-photo" not in html.split("<body", 1)[1], layout


# ------------------------------------------------------------- breaks


def _pages_of(doc, cls: str) -> dict:
    """element -> the pages it prints on, for elements with class [cls]."""
    seen: dict = {}
    for number, page in enumerate(doc.pages, 1):
        for box in _walk(page._page_box):
            if box.element is not None and cls in (box.element.get("class") or "").split():
                seen.setdefault(box.element, set()).add(number)
    return seen


@pytest.mark.parametrize("layout", list(LAYOUTS))
def test_meal_blocks_and_rows_do_not_split(layout):
    for case_name, classes in ((LONG, ["meal-row", "meal-item"]), (MIXED, ["pv-block", "pv-dish", "pv-line"])):
        _, doc = _render(layout, case_name)
        for cls in classes:
            for pages in _pages_of(doc, cls).values():
                assert len(pages) == 1, (layout, case_name, cls, sorted(pages))


@pytest.mark.parametrize("layout", list(LAYOUTS))
def test_a_heading_never_ends_a_page(layout):
    """No meal title, block heading or section heading is the last thing on
    a sheet: what follows it is on the same sheet."""
    _, doc = _render(layout, MIXED)
    headings = ("pv-block-head", "meal-head", "fi-h", "group-label", "steps-label", "pv-steps-label")
    for number, page in enumerate(doc.pages, 1):
        flow = [
            b
            for child in page._page_box.children
            if not isinstance(child, boxes.MarginBox)
            for b in _walk(child)
            if isinstance(b, (boxes.TextBox, boxes.ReplacedBox))
        ]
        if not flow:
            continue
        last = flow[-1]
        for b in _walk(page._page_box):
            if any(h in _classes(b).split() for h in headings) and last in list(_walk(b)):
                pytest.fail(f"{layout} page {number} ends with a heading")


@pytest.mark.parametrize("layout", list(LAYOUTS))
def test_the_day_totals_travel_with_the_first_block(layout):
    """The day's portion totals never sit alone at the foot of a sheet, or
    at the top of the next without their day: the first meal block under
    them prints on the same sheet."""
    for case_name in (MIXED, "square-logo-portions"):
        _, doc = _render(layout, case_name)
        totals, blocks = _pages_of(doc, "pv-totals"), _pages_of(doc, "pv-block")
        assert totals, (layout, case_name)
        # Both in document order (first seen): the block after a strip is
        # the first one whose first page is not before the strip's.
        for pages in totals.values():
            assert len(pages) == 1, (layout, case_name)
            (page,) = pages
            first = next(p for p in blocks.values() if min(p) >= page)
            assert page in first, (layout, case_name, page, sorted(first))


# The short boxes of the notes pages: one of these never splits.
_SHORT_BOXES = ("prose", "fi-prose", "chip-list", "fi-items", "drink-card", "sub-recipe", "simple-table")


@pytest.mark.parametrize("layout", list(LAYOUTS))
def test_short_boxes_do_not_split(layout):
    _, doc = _render(layout, LONG)
    found = 0
    for cls in _SHORT_BOXES:
        for pages in _pages_of(doc, cls).values():
            found += 1
            assert len(pages) == 1, (layout, cls, sorted(pages))
    assert found >= 3, layout


# ------------------------------------------------- text (review follow-up)


def test_free_text_prints_western_digits_tied_to_their_word():
    """The sample's steps and notes are typed with Arabic-Indic digits
    ("١٥ دقيقة"); the document prints the Western digits its own numbers
    use, each tied to the word after it."""
    html = render_plan_html(tool.case_context("aurora", _case(LONG)))
    body = html.split("<body", 1)[1]
    assert not re.search("[٠-٩۰-۹]", body)
    # A dashed range stays in the Unicode bidi order: in the Arabic line it
    # reads right to left, its first number on the right, as Arabic
    # print sets a range.
    assert "15\u00a0دقيقة" in body and "2–2.5\u00a0لتر" in body


def test_arabic_counts_agree_with_their_noun():
    from app.pdf_renderer import ar_count, ar_noun

    assert [ar_noun(n, "portion") for n in (1, 2, 3, 10, 11, 0.5)] == ["حصة", "حصتان", "حصص", "حصص", "حصة", "حصة"]
    assert ar_count(2, "meal") == "وجبتان" and ar_count(4, "day") == "4 أيام"
    assert ar_count(21, "meal") == "21 وجبة" and ar_count(30, "day") == "30 يومًا"


def test_a_quantity_never_wraps_apart_from_its_item():
    from app.pdf_renderer import _ingredient_line, nf_join

    # A short line is one unbreakable run: a sub-recipe's line of
    # ingredients wraps between items, never inside "عصير ليمون".
    assert _ingredient_line({"item": "عصير ليمون", "amount": 1, "unit": "ملعقة صغيرة"}) == (
        "عصير\u00a0ليمون\u00a0—\u00a01\u00a0ملعقة\u00a0صغيرة"
    )
    # A longer one may wrap between the words of its name, never between
    # its quantity and unit or at the dash.
    line = _ingredient_line({"item": "صدر دجاج مشوي متبل بالأعشاب", "amount": 150, "unit": "غرام"})
    assert line == "صدر دجاج مشوي متبل بالأعشاب\u00a0—\u00a0150\u00a0غرام"
    # A wrapped list starts its next line with the separator, never ends on it.
    assert str(nf_join(["أ", "ب"])) == "أ · ب"


def test_a_meals_second_dish_prints_as_part_of_it():
    ctx = tool.case_context("minimal", _case(LONG))
    html = render_plan_html(ctx)
    assert "مع الغداء" in html and "مع العشاء" in html


def test_a_mixed_days_further_dish_reads_as_part_of_its_meal():
    """In a mixed day the second dish of a meal is labelled "مع الغداء" in
    every layout (the card and the compact line), as in a recipes day."""
    html, _ = _render("noir", "square-logo-portions")
    body = html.split("<body", 1)[1]
    assert re.search(r'class="pv-dish-with">مع الغداء<', body)
    assert body.count('class="pv-dish pv-dish--with"') >= 1


def test_a_dish_card_sets_its_method_beside_its_ingredients():
    """A mixed day's dish card: the ingredients and the method (a
    sub-recipe's preparation, the steps, the tip) in two columns; a
    sub-recipe is no longer nested in an ingredient's list item, so no
    layout's ingredient-row style reaches its steps."""
    html, _ = _render("editorial", "square-logo-portions")
    body = html.split("<body", 1)[1]
    assert 'class="pv-col pv-col-ings"' in body and 'class="pv-col pv-col-method"' in body
    for item in re.findall(r'<ul class="pv-ings ingredients">(.*?)</ul>', body, re.S):
        assert "sub-recipe" not in item and "<ol" not in item


def test_a_steps_last_word_never_stands_alone():
    from app.pdf_renderer import _steps

    assert _steps(["يُخلط الزبادي مع الثوم والليمون حتى يتجانس."]) == ["يُخلط الزبادي مع الثوم والليمون حتى\u00a0يتجانس."]
    # A short step (three words or fewer) is left as it is.
    assert _steps(["يُقدَّم فورًا."]) == ["يُقدَّم فورًا."]


def test_a_white_full_bleed_page_takes_the_flat_footer():
    """On a white cover or closing (layouts.py "white_pages") the app
    footer is the content pages' flat copy, so its lockup starts on the
    margin token there too (the review measured it 14px in)."""
    for layout, kinds in (("minimal", ("cover", "closing")), ("editorial", ("cover",))):
        css = _css(render_plan_html(tool.case_context(layout, _case(MIXED))))
        for kind in kinds:
            assert f".page.{kind} {{ page: nf-white; }}" in css, layout
        assert re.search(r"@page nf-white \{\s*@bottom-left \{\s*content: element\(nfAppFooterFlat\)", css)
    _, doc = _render("minimal", MIXED)

    def left_edge(page):
        footer = _margin_boxes(page)["@bottom-left"]
        return min(_rect_mm(b)[0] for b in _walk(footer) if isinstance(b, boxes.TextBox))

    inner = left_edge(next(p for p in doc.pages if _is_content(p)))
    assert abs(inner - M) < 0.5
    for page in (doc.pages[0], doc.pages[-1]):
        assert abs(left_edge(page) - inner) < 0.3


def test_a_short_footer_contact_prints_larger():
    from app.pdf_renderer import _app_footer, _footer_room

    short = _app_footer(sample.APP_SETTINGS)
    assert short["roomy"] and _footer_room(short) is None
    long = _app_footer({**sample.APP_SETTINGS, "support_email": "patients.support@nutrition-clinic-example.com"})
    assert not long["roomy"]


def test_no_icon_prints_as_a_colour_emoji():
    html = render_plan_html(tool.case_context("bloom", _case(MIXED)))
    assert "\u2615" not in html and "h-cup" in html


def test_a_sample_dish_crops_the_same_from_any_photo_shape():
    """The samples' photos come in several shapes; each dish is composed in
    its photo's centre 4:3, so the photo box's one crop rule (cover,
    centred) shows the same dish from a portrait, square or wide photo."""
    import base64
    import io

    from PIL import Image, ImageChops, ImageStat

    def img(uri):
        return Image.open(io.BytesIO(base64.b64decode(uri.split(",", 1)[1]))).convert("RGB")

    for name, (w, h) in sample.PHOTO_SHAPES.items():
        shaped = img(sample.photo(name, (w, h)))
        fw, fh = (w, w * 3 // 4) if w * 3 <= h * 4 else (h * 4 // 3, h)
        crop = shaped.crop(((w - fw) // 2, (h - fh) // 2, (w + fw) // 2, (h + fh) // 2)).resize((160, 120))
        plain = img(sample.photo(name)).resize((160, 120))
        diff = ImageStat.Stat(ImageChops.difference(crop, plain)).mean
        assert max(diff) < 6, (name, diff)
