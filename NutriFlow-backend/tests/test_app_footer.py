"""The app footer on every exported PDF page (item 4, app_settings): the
NutriFlow lockup (the outlined wordmark, as brand/logo draws it) and the
support contact the admin set; with no number, the logo and name only."""

import re
from pathlib import Path

import pytest

pytest.importorskip("weasyprint", reason="the renderer needs WeasyPrint")

from weasyprint import HTML
from weasyprint.formatting_structure import boxes

from app import pdf_tokens
from app.layouts import LAYOUTS
from app.pdf_palettes import PALETTE
from app.pdf_renderer import TEMPLATES_DIR, _app_footer, _env, _footer_room, render_plan_html

REPO = Path(__file__).resolve().parents[2]
# The footer row ends at the margin token (app/pdf_tokens.py): its centre,
# and the page number's, is this far above the sheet edge, in mm.
ROW_CENTRE_MM = pdf_tokens.PAGE_MARGIN_MM + pdf_tokens.FOOTER_ROW_MM / 2
LTR, PDI = "⁦", "⁩"
PHONE = "+966 11 234 5678"
SETTINGS = {
    "support_phone": PHONE,
    "support_email": "help@nutriflow.test",
    "support_website": "https://nutriflow.test/help/",
}


def _ctx(layout="fresh_ink", settings=None, style="recipes", days=()):
    return {
        "plan": {
            "id": "p1",
            "patient_name": "سارة",
            "dietitian_name": "د. لينا",
            "pdf_layout": layout,
            "plan_style": style,
            "duration_days": 7,
            "general_notes": "اشرب الماء.",
        },
        "dietitian": {"name": "عيادة النخيل", "phone": "+966 50 000 0000"},
        "days": list(days),
        "drinks": [],
        "supplements": [],
        "allowed_foods": [{"category": "خضار", "item": "خيار"}],
        "forbidden_foods": [{"category": "سكريات", "item": "حلويات"}],
        "app_settings": settings,
    }


def _footer(html: str) -> str:
    return html.split('<div class="nf-app-footer">', 1)[1].split("</tr></table></div>", 1)[0]


# ------------------------------------------------------------------ the HTML


@pytest.mark.parametrize("layout", list(LAYOUTS))
def test_every_layout_carries_the_footer_once_before_the_pages(layout):
    html = render_plan_html(_ctx(layout, SETTINGS))
    body = html.split("<body", 1)[1]
    assert body.count('class="nf-app-footer"') == 1
    assert body.index('class="nf-app-footer"') < body.index('class="page ')
    assert 'class="nf-brand-lockup"' in _footer(html)


def test_the_number_email_and_website_print_isolated_ltr():
    footer = _footer(render_plan_html(_ctx(settings=SETTINGS)))
    assert f"{LTR}{PHONE}{PDI}" in footer
    assert f"{LTR}help@nutriflow.test{PDI}" in footer
    # Links print without the scheme or a trailing slash.
    assert f"{LTR}nutriflow.test/help{PDI}" in footer
    assert "https://" not in footer
    assert footer.count("nf-app-footer-sep") == 1


@pytest.mark.parametrize("extra", [{}, {"support_email": "help@nutriflow.test"}, {"support_website": "https://a.test"}])
def test_email_and_website_are_optional(extra):
    footer = _footer(render_plan_html(_ctx(settings={"support_phone": PHONE, **extra})))
    assert PHONE in footer
    assert "nf-app-footer-sep" not in footer
    assert ("nf-app-footer-more" in footer) == bool(extra)


@pytest.mark.parametrize(
    "settings",
    [
        None,
        {},
        {"support_phone": None},
        {"support_phone": "   "},
        # No number: the logo and name only, even when an email or link is set.
        {"support_phone": "", "support_email": "help@nutriflow.test", "support_website": "https://a.test"},
    ],
)
def test_without_a_number_the_logo_and_name_only(settings):
    footer = _footer(render_plan_html(_ctx(settings=settings)))
    assert 'class="nf-brand-lockup"' in footer
    assert "nf-app-footer-contact" not in footer
    assert "nf-app-footer-sep" not in footer and "·" not in footer
    assert "help@" not in footer and "a.test" not in footer


def test_values_are_html_escaped():
    html = render_plan_html(
        _ctx(settings={"support_phone": "<b>1</b>", "support_email": '"><script>x</script>', "support_website": "&"})
    )
    footer = _footer(html)
    assert "<b>" not in footer and "<script>" not in footer
    assert "&lt;b&gt;1&lt;/b&gt;" in footer
    assert "&#34;&gt;&lt;script&gt;" in footer
    assert "&amp;" in footer


def test_fresh_ink_no_longer_types_the_name_in_its_footer():
    html = render_plan_html(_ctx(settings=SETTINGS))
    assert 'content: "NutriFlow"' not in html
    # The clinic footer and the page number keep their own boxes (the
    # page geometry places the clinic footer's box; Fresh Ink fills it).
    assert len(re.findall(r"@bottom-right \{\s*content:", html)) == 1
    # The phone isolated left to right, its spaces non-breaking.
    assert f'content: "عيادة النخيل\\A {LTR}+966\u00a050\u00a0000\u00a00000{PDI}";' in html


def test_the_footer_uses_the_light_lockup_on_white():
    footer = _footer(render_plan_html(_ctx(settings=SETTINGS)))
    assert f"background: {PALETTE['onCompanion']}" in footer
    fills = set(re.findall(r'fill="([^"]+)"', footer))
    assert fills == {PALETTE["companion"], PALETTE["ink"]}


def _shapes(svg: str) -> tuple:
    view_box = tuple(float(v) for v in re.search(r'viewBox="([^"]+)"', svg).group(1).split())
    paths = re.findall(r'<path d="([^"]+)" fill="([^"]+)"/>', svg)
    groups = re.findall(r'<g transform="([^"]+)">', svg)
    return view_box, paths, groups


def test_the_lockup_is_the_brand_files_rtl_lockup():
    """brand_mark.html is generated by brand/tools/build_brand.py; the
    footer's lockup must be exactly brand/logo's right-to-left light lockup."""
    macro = _env.get_template("brand_mark.html").module.brand_lockup_rtl
    ours = str(macro(PALETTE["companion"], PALETTE["companion"], PALETTE["ink"]))
    brand = (REPO / "brand" / "logo" / "lockup-horizontal-rtl-light.svg").read_text()
    assert _shapes(ours) == _shapes(brand)
    assert _shapes(ours)[0] == (0, 0, 160.5, 48)
    assert 'class="nf-brand-lockup"' in ours


# ------------------------------------------------------------- the layout

FOODS_PER_DAY = 18


def _day(n: int, meals: int) -> dict:
    day_id = f"d{n}"
    long_steps = [f"خطوة طويلة لتحضير الوجبة رقم {i} مع شرح وافٍ للمقادير والطريقة." for i in range(6)]
    return {
        "id": day_id,
        "day_number": n,
        "motivational_text": "يوم جديد.",
        "meals": [
            {
                "id": f"{day_id}-m{i}",
                "meal_type": ["breakfast", "lunch", "dinner", "snack"][i % 4],
                "custom_name": f"وجبة رقم {i} باسم طويل نسبيًا لاختبار الطي",
                "custom_ingredients": [{"item": f"مكوّن {j}", "amount": j + 1, "unit": "غرام"} for j in range(6)],
                "custom_steps": long_steps,
                "sort_order": i,
            }
            for i in range(meals)
        ],
        "foods": [
            {
                "id": f"{day_id}-f{i}",
                "meal_type": ["breakfast", "lunch", "dinner", "snack"][i % 4],
                "exchange_group": ["starch", "meat", "vegetable", "fruit", "milk", "fat"][i % 6],
                "portions": 1 + i % 3,
                "exchanges": [{"group": ["starch", "meat", "vegetable", "fruit", "milk", "fat"][i % 6], "count": 1}],
                "kcal": 80,
                "note": "ملاحظة قصيرة على الحصة",
                "sort_order": 100 + i,
            }
            for i in range(FOODS_PER_DAY)
        ],
    }


# Day 1 is far too much for one sheet (continuation pages); day 2 is short.
DAYS = [_day(1, 14), _day(2, 1)]


def _walk(box):
    yield box
    for child in getattr(box, "children", []):
        yield from _walk(child)


@pytest.mark.parametrize("style", ["recipes", "portions", "mixed"])
@pytest.mark.parametrize("layout", list(LAYOUTS))
def test_every_page_prints_the_footer_inside_the_sheet(layout, style):
    import copy

    html = render_plan_html(_ctx(layout, SETTINGS, style, copy.deepcopy(DAYS)))
    doc = HTML(string=html, base_url=str(TEMPLATES_DIR)).render()
    sheets = html.split("<body", 1)[1].count('class="page ')
    # Some page broke across sheets: the continuation pages are covered too.
    assert len(doc.pages) > sheets, (layout, style, len(doc.pages), sheets)

    for number, page in enumerate(doc.pages, 1):
        root = page._page_box
        width, height = root.margin_width(), root.margin_height()
        margins = {b.at_keyword: b for b in root.children if isinstance(b, boxes.MarginBox)}
        where = (layout, style, number)
        assert "@bottom-left" in margins, where
        footer = list(_walk(margins["@bottom-left"]))
        svgs = [b for b in footer if isinstance(b, boxes.ReplacedBox) and "svg" in (b.element_tag or "")]
        assert len(svgs) == 1, where
        text = "".join(b.text for b in footer if isinstance(b, boxes.TextBox))
        assert PHONE in text and "help@nutriflow.test" in text, where

        pill = next(b for b in footer if isinstance(b, boxes.TableBox))
        x0, y0 = pill.border_box_x(), pill.border_box_y()
        x1, y1 = x0 + pill.border_width(), y0 + pill.border_height()
        assert 0 < x0 < x1 < width and 0 < y0 < y1 < height, where
        # It ends at the margin token: its centre is the footer row's
        # (96 px per inch).
        assert abs((height - (y0 + y1) / 2) / 96 * 25.4 - ROW_CENTRE_MM) < 1, where
        assert (height - y1) / 96 * 25.4 > pdf_tokens.PAGE_MARGIN_MM - 0.2, where
        # Clear of the page number and the clinic footer.
        for other in ("@bottom-center", "@bottom-right"):
            if other not in margins:
                continue
            for b in _walk(margins[other]):
                if isinstance(b, boxes.TextBox):
                    assert b.position_x > x1, (where, other, b.text)


# The longest contact the database allows (support_phone 40 characters,
# email and website 120) and the longest names (200, input_limits).
WORST = {
    "support_phone": "+966 (011) 234-5678 . 9999 . 8888 . 7777",
    "support_email": "a" * 100 + "@nutriflow.test.sa",
    "support_website": "https://" + "nutriflow-help-" * 7 + "x.test",
}
LONG_NAME = ("عيادة الدكتورة سارة بنت عبدالله العتيبي للتغذية العلاجية والرياضية المتقدمة " * 3)[:200]


def _rect(b):
    x, y = b.border_box_x(), b.border_box_y()
    return x, y, x + b.border_width(), y + b.border_height()


@pytest.mark.parametrize("layout", list(LAYOUTS))
def test_no_page_text_runs_under_the_footer(layout):
    """Margin boxes paint over the page, so text that reaches the footer's
    corner would be hidden by its white backing (editorial's closing
    signature once did, with a long clinic name)."""
    import copy

    ctx = _ctx(layout, WORST, "mixed", copy.deepcopy(DAYS))
    assert all(len(v) <= (40 if k == "support_phone" else 120) for k, v in WORST.items())
    ctx["plan"]["dietitian_name"] = LONG_NAME
    ctx["dietitian"] = {"name": LONG_NAME, "clinic_name": LONG_NAME, "phone": "+966 50 000 0000"}
    html = render_plan_html(ctx)
    doc = HTML(string=html, base_url=str(TEMPLATES_DIR)).render()
    for number, page in enumerate(doc.pages, 1):
        root = page._page_box
        margins = {b.at_keyword: b for b in root.children if isinstance(b, boxes.MarginBox)}
        pill = next(b for b in _walk(margins["@bottom-left"]) if isinstance(b, boxes.TableBox))
        px0, py0, px1, py1 = _rect(pill)
        for child in root.children:
            if isinstance(child, boxes.MarginBox):
                continue
            for b in _walk(child):
                if not isinstance(b, boxes.TextBox) or not b.text.strip():
                    continue
                x0, y0, x1, y1 = _rect(b)
                overlaps = x0 < px1 and px0 < x1 and y0 < py1 and py0 < y1
                assert not overlaps, (layout, number, b.text[:40])
        # The page number keeps its place (the footer row's centre); it and
        # the clinic footer stay clear of the app footer, which is inside
        # the sheet.
        assert 0 < px0 < px1 < root.margin_width() and 0 < py0 < py1 < root.margin_height()
        for other in ("@bottom-center", "@bottom-right"):
            for b in _walk(margins[other]) if other in margins else ():
                if isinstance(b, boxes.TextBox):
                    x0, y0, x1, y1 = _rect(b)
                    assert x0 > px1, (layout, number, other)
                    # (A 200-character clinic footer wraps upwards: only
                    # the page number has one line.)
                    if other == "@bottom-center":
                        centre = (root.margin_height() - (y0 + y1) / 2) / 96 * 25.4
                        assert abs(centre - ROW_CENTRE_MM) < 0.6, (layout, number, centre)


def test_only_a_footer_taller_than_the_lockup_row_takes_more_room():
    """The content pages keep the token geometry's bottom margin (the token,
    the footer row and a gap: pdf_tokens.CONTENT_BOTTOM_MM) unless the
    contact wraps beyond the lockup row; then the margin grows by the
    difference, the page box shrinks by as much, and the page number and
    clinic footer boxes stay in the footer row."""
    for settings in (None, {"support_phone": PHONE}, SETTINGS):
        html = render_plan_html(_ctx(settings=settings))
        assert "@bottom-center { margin-top:" not in html
    realistic = {
        "support_phone": PHONE,
        "support_email": "support@nutriflow-clinic.com",
        "support_website": "https://www.nutriflow-clinic.com/support",
    }
    assert _footer_room(_app_footer(realistic)) is None
    room = _footer_room(_app_footer(WORST))
    row_top = pdf_tokens.PAGE_MARGIN_MM + pdf_tokens.FOOTER_ROW_MM
    assert room and room["margin_mm"] > pdf_tokens.CONTENT_BOTTOM_MM
    assert room["box_offset_mm"] == round(room["margin_mm"] - row_top, 1)
    # The page box is the page's height, or WeasyPrint drops the rest.
    assert room["content_height_mm"] == round(297 - pdf_tokens.CONTENT_TOP_MM - room["margin_mm"], 1)
    html = render_plan_html(_ctx(settings=WORST))
    assert f"margin-bottom: {room['margin_mm']}mm;" in html
    assert f"@bottom-center {{ margin-top: {room['box_offset_mm']}mm; }}" in html
    assert f".page.numbered {{ min-height: {room['content_height_mm']}mm; }}" in html


@pytest.mark.parametrize("settings", [{"support_phone": PHONE}, WORST])
def test_noir_footer_sits_below_its_frame_on_the_frame_line(settings):
    """Noir's cover and closing draw a hairline frame at the margin token;
    the footer sits in the band under it, its left edge on the frame's
    line, even with the longest contact."""
    html = render_plan_html(_ctx("noir", settings, days=[_day(1, 1)]))
    doc = HTML(string=html, base_url=str(TEMPLATES_DIR)).render()
    framed = 0
    for page in doc.pages:
        root = page._page_box
        frames = [
            b
            for b in _walk(root)
            if isinstance(b, boxes.FlexBox) and b.element is not None and "frame" in (b.element.get("class") or "")
        ]
        if not frames:
            continue
        framed += 1
        margins = {b.at_keyword: b for b in root.children if isinstance(b, boxes.MarginBox)}
        pill = next(b for b in _walk(margins["@bottom-left"]) if isinstance(b, boxes.TableBox))
        fx0, _, _, fy1 = _rect(frames[0])
        px0, py0, _, _ = _rect(pill)
        assert py0 > fy1
        assert abs(px0 - fx0) < 1
    assert framed == 2
