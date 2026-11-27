"""The measurements summary a plan's PDF can print after its cover
(plans.pdf_measurements, migration 20261120140000): what the repository
fetches (the plan owner's own patient and fields only, read with the
service role after the access check; an older database tolerated), what
the summary holds, and how every layout prints it (after the cover and
before the days, Western digits, units, inside the margin token)."""

import asyncio
import copy
import re
import sys
from functools import cache
from pathlib import Path

import pytest
from fake_rest import FakeRest

from app import body_metrics as bm
from app import measurement_summary as ms
from app import plan_limits, plan_repository
from app.layouts import LAYOUTS

TOOLS = Path(__file__).resolve().parents[1] / "tools"
sys.path.insert(0, str(TOOLS))

import sample_context as sample

OWNER = "11111111-1111-4111-8111-111111111111"
OTHER = "22222222-2222-4222-8222-222222222222"
F_OWN = "33333333-3333-4333-8333-333333333333"
F_OTHER = "44444444-4444-4444-8444-444444444444"

PLAN = {
    "id": "p1",
    "patient_name": "سارة",
    "dietitian_name": "د",
    "patient_id": "pt1",
    "owner_id": OWNER,
    "pdf_measurements": True,
}
PATIENT = {"id": "pt1", "owner_id": OWNER, "full_name": "سارة", "height_cm": 165}


def _entry(n, on, **values):
    return {
        "id": f"m{n:04d}",
        "patient_id": "pt1",
        "measured_on": on,
        "created_at": f"{on}T09:00:00+00:00",
        "custom_values": values.pop("custom", {}),
        "notes": "ملاحظة خاصة لا تُطبع",
        **values,
    }


ENTRIES = [
    _entry(2, "2026-10-08", weight_kg=79.0, waist_cm=92, custom={F_OWN: 30}),
    _entry(1, "2026-10-01", weight_kg=80.0, height_cm=168, hip_cm=104),
    _entry(3, "2026-10-15", weight_kg=78.2, waist_cm=90, hip_cm=102, systolic_mmhg=125, diastolic_mmhg=82),
]
FIELDS = [
    {"id": F_OWN, "owner_id": OWNER, "label": "قوة القبضة", "unit": "كغ", "decimals": 1, "sort_order": 0},
    {"id": F_OTHER, "owner_id": OTHER, "label": "حقل غيره", "unit": "", "decimals": 0, "sort_order": 0},
]


def _context(tables=None, missing=(), monkeypatch=None, **plan):
    base = {
        "plans": [{**PLAN, **plan}],
        "patients": [dict(PATIENT)],
        "patient_measurements": copy.deepcopy(ENTRIES),
        "measurement_fields": copy.deepcopy(FIELDS),
    }
    base.update(tables or {})
    fake = FakeRest(base, missing=missing).install(monkeypatch)
    return asyncio.run(plan_repository.get_plan_pdf_context("p1")), fake


# --------------------------------------------------------- the repository


def test_the_context_carries_the_summary_when_the_plan_asks(monkeypatch):
    ctx, fake = _context(monkeypatch=monkeypatch)
    m = ctx["measurements"]
    assert m["visit_count"] == 3
    assert [e["id"] for e in m["entries"]] == ["m0001", "m0002", "m0003"]  # sorted here
    assert all("notes" not in e for e in m["entries"])  # never printed, never sent
    assert [f["id"] for f in m["fields"]] == [F_OWN]
    # Each read is the owner's own: by patient id and by owner id.
    reads = {path: params for path, params in fake.calls}
    assert reads["patient_measurements"]["patient_id"] == "eq.pt1"
    assert reads["measurement_fields"]["owner_id"] == f"eq.{OWNER}"


def test_no_summary_when_off_or_without_a_patient_or_entries(monkeypatch):
    ctx, fake = _context(monkeypatch=monkeypatch, pdf_measurements=False)
    assert ctx["measurements"] is None
    assert "patient_measurements" not in {p for p, _ in fake.calls}  # not even read
    ctx, _ = _context(monkeypatch=monkeypatch, patient_id=None)
    assert ctx["measurements"] is None
    ctx, _ = _context({"patient_measurements": []}, monkeypatch=monkeypatch)
    assert ctx["measurements"] is None
    # A plan without the column (an older database) asks for none.
    plan = {k: v for k, v in PLAN.items() if k != "pdf_measurements"}
    ctx, _ = _context({"plans": [plan]}, monkeypatch=monkeypatch)
    assert ctx["measurements"] is None


def test_another_dietitians_patient_prints_nothing(monkeypatch):
    """Read with the service role: a plan pointing at another dietitian's
    patient gets neither the record nor its measurements."""
    ctx, fake = _context({"patients": [{**PATIENT, "owner_id": OTHER}]}, monkeypatch=monkeypatch)
    assert ctx["patient"] is None and ctx["measurements"] is None
    assert "patient_measurements" not in {p for p, _ in fake.calls}
    # A legacy plan without an owner cannot prove the patient is its own.
    ctx, _ = _context(monkeypatch=monkeypatch, owner_id=None)
    assert ctx["measurements"] is None


def test_rows_of_another_patient_or_owner_are_dropped(monkeypatch):
    stray = _entry(9, "2026-10-20", weight_kg=50)
    stray["patient_id"] = "pt2"
    ctx, _ = _context(
        {"patient_measurements": [*copy.deepcopy(ENTRIES), stray]},
        monkeypatch=monkeypatch,
    )
    assert "m0009" not in [e["id"] for e in ctx["measurements"]["entries"]]


def test_an_older_database_is_tolerated(monkeypatch):
    # Without the custom fields table: the typed values still print; a
    # custom value without its definition is left out.
    ctx, _ = _context(missing=("measurement_fields",), monkeypatch=monkeypatch)
    assert ctx["measurements"]["fields"] == []
    view = ms.summary_view(ctx["measurements"], ctx["patient"])
    labels = [c["label"] for g in view["groups"] for c in g["cards"]]
    assert "الوزن" in labels and "قوة القبضة" not in labels
    # Without the new columns: the first migration's rows.
    old = [
        {"id": "a", "patient_id": "pt1", "measured_on": "2026-01-01", "weight_kg": 90, "waist_cm": 100},
        {"id": "b", "patient_id": "pt1", "measured_on": "2026-02-01", "weight_kg": 88, "body_fat_pct": 30},
    ]
    ctx, _ = _context({"patient_measurements": old}, missing=("measurement_fields",), monkeypatch=monkeypatch)
    view = ms.summary_view(ctx["measurements"], ctx["patient"])
    assert {c["label"] for g in view["groups"] for c in g["cards"]} >= {"الوزن", "مؤشر كتلة الجسم", "محيط الخصر"}
    # Without the table at all: no summary, the export goes on.
    ctx, _ = _context(missing=("patient_measurements", "measurement_fields"), monkeypatch=monkeypatch)
    assert ctx["measurements"] is None


def test_an_outage_fails_the_export(monkeypatch):
    class Down(FakeRest):
        async def select(self, path, params):
            if path == "patient_measurements":
                from app import supabase_rest

                raise supabase_rest.SupabaseRestError(503, "down")
            return await super().select(path, params)

    Down({"plans": [PLAN], "patients": [PATIENT]}).install(monkeypatch)
    from app import supabase_rest

    with pytest.raises(supabase_rest.SupabaseRestError):
        asyncio.run(plan_repository.get_plan_pdf_context("p1"))


def test_a_long_history_stays_small(monkeypatch):
    """1000 entries (the cap): the context holds the last visits and each
    measurement's first, previous and latest, well under the render
    limit, and the summary is the one the whole history gives."""
    rows = [
        _entry(i, f"{2020 + i // 336}-{1 + i // 28 % 12:02d}-{1 + i % 28:02d}", weight_kg=120 - i / 20)
        for i in range(1000)
    ]
    rows[0]["neck_cm"] = 44
    ctx, _ = _context({"patient_measurements": rows}, monkeypatch=monkeypatch)
    m = ctx["measurements"]
    assert m["visit_count"] == 1000 and len(m["entries"]) <= 12
    assert plan_limits.too_large(ctx) is None
    full = ms.summary_view({"entries": rows, "fields": [], "visit_count": 1000}, PATIENT)
    assert ms.summary_view(m, PATIENT) == full


def test_the_render_limits_cover_the_summary():
    ctx = {"measurements": {"entries": [{}] * 1001, "fields": []}}
    assert plan_limits.too_large(ctx) == "1001 measurement entries"
    ctx = {"measurements": {"entries": [], "fields": [{}] * 201}}
    assert plan_limits.too_large(ctx) == "201 measurement fields"
    assert plan_limits.too_large({"measurements": None}) is None


# ------------------------------------------------------------- the summary


def test_the_summary_groups_units_bmi_whr_and_changes():
    view = ms.summary_view({"entries": ENTRIES, "fields": FIELDS[:1], "visit_count": 3}, PATIENT)
    groups = {g["id"]: {c["label"]: c for c in g["cards"]} for g in view["groups"]}
    assert list(groups) == ["basic", "circumferences", "other", "custom"]
    weight = groups["basic"]["الوزن"]
    assert (weight["value"], weight["unit"], weight["since_first"]) == ("78.2", "كغ", "−1.8")
    bmi = groups["basic"]["مؤشر كتلة الجسم"]
    # The latest weight with the visit-1 height (168), not the record's 165.
    assert bmi["value"] == ms.fmt(bm.bmi(78.2, 168), 1) == "27.7"
    assert bmi["band"] == "زيادة في الوزن" and bmi["unit"] == "كغ/م²"
    assert groups["basic"]["الطول"]["on"] == "2026-10-01"  # older than the last visit: dated
    whr = groups["circumferences"]["نسبة الخصر إلى الورك"]
    assert whr["value"] == "0.88" and whr["unit"] == ""
    assert groups["circumferences"]["محيط الخصر"]["since_first"] == "−2.0"
    assert groups["other"]["ضغط الدم"]["value"] == "125/82"
    grip = groups["custom"]["قوة القبضة"]
    assert (grip["value"], grip["unit"], grip["since_first"], grip["on"]) == ("30.0", "كغ", None, "2026-10-08")
    table = view["table"]
    assert table["dates"] == ["2026-10-15", "2026-10-08", "2026-10-01"]  # newest first
    rows = {r["label"]: r for r in table["rows"]}
    assert rows["الوزن"]["cells"] == ["78.2", "79.0", "80.0"] and rows["الوزن"]["unit"] == "كغ"
    assert rows["قوة القبضة"]["cells"] == ["", "30.0", ""]
    assert "محيط الرقبة" not in rows  # never measured: no row


def test_the_table_shows_the_last_six_visits():
    rows = [_entry(i, f"2026-01-{i + 1:02d}", weight_kg=90 - i) for i in range(9)]
    view = ms.summary_view({"entries": rows, "fields": [], "visit_count": 9}, PATIENT)
    assert view["table"]["dates"] == [f"2026-01-{d:02d}" for d in range(9, 3, -1)]
    assert view["visit_count"] == 9


def test_numbers_and_signs():
    assert ms.fmt(-0.04, 1) == "0.0" and ms.fmt(-1.25, 1) == "−1.3"
    assert ms.fmt_change(0.0, 1) == "0.0" and ms.fmt_change(2, 0) == "+2" and ms.fmt_change(-0.5, 1) == "−0.5"
    assert ms.fmt_change(None, 1) is None


def test_long_custom_labels_and_units_are_kept_within_their_limits():
    long = {"id": F_OWN, "label": "  " + "ق" * 60 + "  ", "unit": "u" * 30, "decimals": 7, "sort_order": 0}
    view = ms.summary_view({"entries": ENTRIES, "fields": [long], "visit_count": 3}, PATIENT)
    card = next(c for g in view["groups"] if g["id"] == "custom" for c in g["cards"])
    assert card["label"] == "ق" * 40 and card["unit"] == "u" * 12 and card["value"] == "30.0"


# --------------------------------------------------------------- printing

pytest.importorskip("weasyprint", reason="the renderer needs WeasyPrint")

from weasyprint import HTML
from weasyprint.formatting_structure import boxes

from app.pdf_renderer import TEMPLATES_DIR, render_plan_html

PX_PER_MM = 96 / 25.4
SLACK_MM = 0.35
GLYPH_SLACK_MM = 1.0
LONG_LABEL = "BioimpedancePhaseAngleOfTheLeftSideXyz12"  # 40 characters, one word
LONG_UNIT = "mmol/kg/hour"


def _sample(layout: str, on: bool = True) -> dict:
    return sample.sample_context(layout, "nutriflow", measurements=on, days=1)


def _extreme(layout: str) -> dict:
    """The sample summary plus a custom field with a 40-character word for
    a label, a 12-character unit and a 13-character value."""
    ctx = _sample(layout)
    fid = "00000000-0000-4000-8000-0000000000ff"
    field = {"id": fid, "label": LONG_LABEL, "unit": LONG_UNIT, "decimals": 2, "sort_order": 9}
    rows = copy.deepcopy(list(sample.MEASUREMENTS))
    rows[-1]["custom_values"][fid] = 999999999.99
    ctx["measurements"] = ms.pdf_context(rows, [*copy.deepcopy(sample.MEASUREMENT_FIELDS), field], 164)
    return ctx


@cache
def _doc(layout: str):
    html = render_plan_html(_extreme(layout))
    return html, HTML(string=html, base_url=str(TEMPLATES_DIR)).render()


def _body(html: str) -> str:
    return html.split("<body", 1)[1]


@pytest.mark.parametrize("layout", list(LAYOUTS))
def test_every_layout_prints_every_part_with_its_units(layout):
    html = _body(render_plan_html(_sample(layout)))
    assert html.count('class="nf-ms"') == 1
    summary = html[html.index('class="nf-ms"') :]
    for text in ("القياسات الأساسية", "المحيطات", "تركيب الجسم", "قياسات أخرى", "قياسات إضافية", "سجل الزيارات"):
        assert text in summary, text
    for unit in ("كغ", "سم", "كغ/م²", "ملم زئبق", "نبضة في الدقيقة", "سعرة يوميًا", "%"):
        assert unit in summary, unit
    assert "قوة قبضة اليد اليمنى بجهاز القياس الرقمي" in summary
    assert "سمنة من الدرجة الأولى" in summary  # the BMI band


@pytest.mark.parametrize("layout", list(LAYOUTS))
def test_the_summary_follows_the_cover_page(layout):
    _, doc = _doc(layout)
    texts = ["".join(b.text for b in _walk(p._page_box) if isinstance(b, boxes.TextBox)) for p in doc.pages]
    first = next(i for i, t in enumerate(texts) if "القياسات الأساسية" in t)
    assert first == 1, layout  # the page after the cover
    day = next(i for i, t in enumerate(texts) if re.search(r"اليوم|الإفطار", t) and i > 0)
    assert day > first


@pytest.mark.parametrize("layout", list(LAYOUTS))
def test_no_summary_when_off_or_empty(layout):
    for ctx in (_sample(layout, on=False), {**_sample(layout), "measurements": None}):
        html = render_plan_html(ctx)
        assert "nf-ms" not in html and "ملخص القياسات" not in html
    # On, but nothing measured in what was handed over.
    ctx = _sample(layout)
    ctx["measurements"] = {"entries": [], "fields": [], "visit_count": 0}
    assert "nf-ms" not in render_plan_html(ctx)


@pytest.mark.parametrize("layout", list(LAYOUTS))
def test_the_summary_prints_western_digits(layout):
    html = _body(render_plan_html(_sample(layout)))
    part = html[html.index('class="nf-ms"') :]
    part = part[: part.index('class="page numbered', 1)] if 'class="page numbered' in part else part
    assert not re.search(r"[٠-٩۰-۹]", part)
    assert "85.8" in part and "2026-11-13" in part and "122/80" in part
    # Signed changes keep their sign before the number, left to right.
    assert "⁦−6.6⁩" in part


def _walk(box):
    yield box
    for child in getattr(box, "children", []):
        yield from _walk(child)


def _summary_boxes(box, inside=False):
    """Every box of the summary (under an element of class nf-ms)."""
    if box.element is not None and "nf-ms" in (box.element.get("class") or "").split():
        inside = True
    if inside:
        yield box
    for child in getattr(box, "children", []):
        yield from _summary_boxes(child, inside)


@pytest.mark.parametrize("layout", list(LAYOUTS))
def test_every_summary_element_stays_inside_the_margin_token(layout):
    """Every box of the summary (cards, tables, text) on every page it
    takes, a 40-character one-word label, a 12-character unit and a
    13-character value included, is inside the page's content box: the
    margin token from each side."""
    from app import pdf_tokens as T

    html, doc = _doc(layout)
    assert LONG_LABEL in html and LONG_UNIT in html and "999999999.99" in html
    m = T.PAGE_MARGIN_MM
    seen = 0
    for page in doc.pages:
        root = page._page_box
        width = root.margin_width() / PX_PER_MM
        height = root.margin_height() / PX_PER_MM
        for box in _summary_boxes(root):
            if isinstance(box, boxes.TextBox) and not box.text.strip():
                continue
            x0 = box.border_box_x() / PX_PER_MM
            y0 = box.border_box_y() / PX_PER_MM
            x1 = x0 + box.border_width() / PX_PER_MM
            y1 = y0 + box.border_height() / PX_PER_MM
            where = (
                layout,
                getattr(box, "text", "")[:30] or (box.element.get("class") if box.element is not None else ""),
            )
            assert x0 >= m - SLACK_MM and x1 <= width - m + SLACK_MM, where
            # A heading's glyph box (Cairo's tall ascent over a tight line
            # height) may rise a little into the gap under the header band.
            slack = GLYPH_SLACK_MM if isinstance(box, boxes.TextBox) else SLACK_MM
            assert y0 >= T.CONTENT_TOP_MM - slack and y1 <= height - T.CONTENT_BOTTOM_MM + slack, where
            assert y0 >= m and y1 <= height - m, where
            seen += 1
    assert seen > 200, seen


@pytest.mark.parametrize("layout", list(LAYOUTS))
def test_summary_cards_and_rows_do_not_split(layout):
    """A card row and a table row never break across sheets: each lies on
    a single page (the history's header row repeats on every sheet)."""
    _, doc = _doc(layout)
    pages_of: dict[int, set[int]] = {}
    for number, page in enumerate(doc.pages):
        for box in _summary_boxes(page._page_box):
            # The history's header row repeats on each sheet by design.
            if isinstance(box, boxes.TableRowGroupBox) and not box.is_header:
                for row in box.children:
                    pages_of.setdefault(id(row.element), set()).add(number)
    assert pages_of and all(len(p) == 1 for p in pages_of.values())
