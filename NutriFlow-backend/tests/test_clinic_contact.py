"""Clinic contact details print on the Fresh Ink document."""

from app.pdf_renderer import render_plan_html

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
    assert "عيادة النخيل · +966 50 000 0000 · clinic@example.com" in html  # page footer
    assert 'class="fi-contact"' in html


def test_no_contact_prints_the_name_only():
    html = render_plan_html({**BASE, "dietitian": {"name": "عيادة النخيل"}})
    assert 'content: "عيادة النخيل";' in html
    assert 'class="fi-contact"' not in html


def test_quotes_cannot_break_out_of_the_css_string():
    html = render_plan_html({**BASE, "dietitian": {"name": 'a"; } body { color: red'}})
    # The quote is escaped (and printed), not able to end the string.
    assert 'content: "a\\"; } body { color: red";' in html
