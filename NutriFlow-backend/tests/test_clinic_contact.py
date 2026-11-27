"""Clinic contact details print on the Fresh Ink document: on the cover and
in every content page's clinic footer, the phone and email in their own
left-to-right order inside the Arabic line (item 6)."""

import pytest

from app.pdf_renderer import TEMPLATES_DIR, render_plan_html

LTR, FSI, PDI, NBSP = "⁦", "⁨", "⁩", " "

BASE = {
    "plan": {
        "id": "p1",
        "patient_name": "سارة",
        "dietitian_name": "د. لينا",
        "pdf_layout": "fresh_ink",
        "duration_days": 7,
    },
    "days": [],
    "drinks": [],
    "supplements": [],
    "allowed_foods": [],
    "forbidden_foods": [],
}


def test_contact_prints_in_footer_and_cover():
    html = render_plan_html(
        {**BASE, "dietitian": {"name": "عيادة النخيل", "phone": "+966 50 000 0000", "email": "clinic@example.com"}}
    )
    # The page footer: each value isolated, so the phone and the email keep
    # their order in the RTL line; the phone's spaces do not break, so a
    # wrapping footer never splits the number.
    # Two planned lines: the clinic, then its contact ("\\A"); each
    # separator kept with the value after it (a no-break space).
    phone = f"{LTR}+966{NBSP}50{NBSP}000{NBSP}0000{PDI}"
    assert f'content: "عيادة النخيل\\A {phone} ·{NBSP}{LTR}clinic@example.com{PDI}";' in html
    assert 'class="fi-contact"' in html


def test_an_address_takes_its_own_direction():
    html = render_plan_html({**BASE, "dietitian": {"name": "عيادة النخيل", "address": "الرياض، حي النخيل"}})
    assert f'content: "عيادة النخيل\\A {FSI}الرياض، حي النخيل{PDI}";' in html


def test_no_contact_prints_the_name_only():
    html = render_plan_html({**BASE, "dietitian": {"name": "عيادة النخيل"}})
    assert 'content: "عيادة النخيل";' in html
    assert 'class="fi-contact"' not in html


def test_quotes_cannot_break_out_of_the_css_string():
    html = render_plan_html({**BASE, "dietitian": {"name": 'a"; } body { color: red'}})
    # The quote is escaped (and printed), not able to end the string.
    assert 'content: "a\\"; } body { color: red";' in html


def _footer_glyphs(pdf: bytes, page_index: int) -> list[tuple[float, str]]:
    """(x, character) of every glyph in the bottom-right corner of a page
    (the clinic footer), from the PDF itself: what a reader sees."""
    pdfium = pytest.importorskip("pypdfium2", reason="the dev requirements rasterize PDFs")
    doc = pdfium.PdfDocument(pdf)
    try:
        page = doc[page_index]
        width = page.get_width()
        text = page.get_textpage()
        out = []
        for i in range(text.count_chars()):
            left, _, _, top = text.get_charbox(i)
            char = text.get_text_range(i, 1)
            # The clinic footer: the right of the sheet's bottom 40mm
            # (PDF points; y from the bottom).
            if left > width * 0.6 and top < 40 / 25.4 * 72 and char.strip():
                out.append((left, char))
        return out
    finally:
        doc.close()


def test_the_phone_reads_in_order_on_the_printed_page():
    """Fresh Ink's clinic footer once printed "+966 50 123 4567" as
    "4567 123 50 966+": its digit groups reversed by the RTL line. Read
    back from the PDF, left to right, the number is in order, even when a
    long clinic name wraps the footer."""
    pytest.importorskip("weasyprint", reason="the renderer needs WeasyPrint")
    from weasyprint import HTML

    for clinic in ("عيادة النخيل", "مركز الدكتورة سارة بنت عبدالله العتيبي للتغذية العلاجية وإدارة الوزن"):
        ctx = {
            **BASE,
            "dietitian": {"name": "د. سارة", "clinic_name": clinic, "phone": "+966 50 123 4567"},
            "days": [{"id": "d1", "day_number": 1, "meals": [], "foods": []}],
        }
        pdf = HTML(string=render_plan_html(ctx), base_url=str(TEMPLATES_DIR)).write_pdf()
        glyphs = _footer_glyphs(pdf, 1)
        number = "".join(c for _, c in sorted(glyphs) if c in "+0123456789")
        assert number == "+966501234567", (clinic, number)


def test_the_cover_contact_reads_in_the_footers_order():
    """The Fresh Ink cover prints the contact as the footer does: read
    right to left, the phone, then the email, then the address; the phone's
    digit groups and the email keep their own left-to-right order."""
    pytest.importorskip("weasyprint", reason="the renderer needs WeasyPrint")
    pdfium = pytest.importorskip("pypdfium2", reason="the dev requirements rasterize PDFs")
    from weasyprint import HTML

    dietitian = {
        "name": "د. سارة",
        "phone": "+966 50 123 4567",
        "email": "clinic@example.com",
        "address": "الرياض، حي النخيل",
    }
    html = render_plan_html({**BASE, "dietitian": dietitian})
    pdf = HTML(string=html, base_url=str(TEMPLATES_DIR)).write_pdf()
    doc = pdfium.PdfDocument(pdf)
    try:
        text = doc[0].get_textpage()
        glyphs = []
        for i in range(text.count_chars()):
            left, bottom, _, _ = text.get_charbox(i)
            glyphs.append((round(bottom), left, text.get_text_range(i, 1)))
    finally:
        doc.close()
    line = next(y for y, _, c in glyphs if c == "@")
    row = sorted((x, c) for y, x, c in glyphs if abs(y - line) <= 1 and c.strip())
    latin = "".join(c for _, c in row if c.isascii())
    assert "+966501234567" in latin.replace("·", "")
    assert "clinic@example.com" in latin
    plus = next(x for x, c in row if c == "+")
    at = next(x for x, c in row if c == "@")
    arabic = [x for x, c in row if not c.isascii() and c != "·"]
    # Right to left: the phone, the email, the address.
    assert plus > at > max(arabic)
