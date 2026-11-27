"""The measurements summary a plan's PDF can print after its cover
(plans.pdf_measurements, migration 20261120140000).

MEASUREMENTS is the PDF's copy of the app's one catalog of measurements
(nutri_flow/lib/core/models/measurement_kind.dart): the same columns, groups,
decimals and ranges, with the Arabic label and unit the PDF prints.
tests/test_measurements_db.py checks its ranges against the database's
named checks (patient_measurements_<column>_range), as the app's test does
against the migration. BMI and the waist-to-hip ratio are calculated
(app/body_metrics.py), never stored.

summary_view() turns the repository's {"entries", "fields", "visit_count"}
and the patient record into what partials/measurements.html prints:
- the latest value of every measurement that has one, grouped as in the
  app (basic, circumferences, body composition, other, custom fields),
  each with its unit and its change since the first visit, and BMI with
  its band;
- a compact table of the last LAST_VISITS visits, newest first, one row
  per measurement with a value in them (custom fields with their units).
Numbers are formatted here, with Western digits; a signed change carries
U+2212 and prints left to right (nf-ltr).
"""

from __future__ import annotations

from dataclasses import dataclass
from decimal import ROUND_HALF_UP, Decimal

from . import body_metrics as bm

LAST_VISITS = 6


@dataclass(frozen=True)
class Measurement:
    key: str  # a column, or "bmi" / "whr" (calculated)
    group: str  # basic | circumferences | composition | other
    label: str  # Arabic, as printed
    unit: str  # Arabic, as printed ("" for none)
    decimals: int
    min: float | None = None  # the database's range (None: calculated)
    max: float | None = None

    @property
    def calculated(self) -> bool:
        return self.min is None


MEASUREMENTS: tuple[Measurement, ...] = (
    Measurement("weight_kg", "basic", "الوزن", "كغ", 1, 1, 500),
    Measurement("height_cm", "basic", "الطول", "سم", 1, 40, 260),
    Measurement("bmi", "basic", "مؤشر كتلة الجسم", "كغ/م²", 1),
    Measurement("target_weight_kg", "basic", "الوزن المستهدف", "كغ", 1, 1, 500),
    Measurement("waist_cm", "circumferences", "محيط الخصر", "سم", 1, 20, 300),
    Measurement("hip_cm", "circumferences", "محيط الورك", "سم", 1, 30, 300),
    Measurement("whr", "circumferences", "نسبة الخصر إلى الورك", "", 2),
    Measurement("neck_cm", "circumferences", "محيط الرقبة", "سم", 1, 15, 80),
    Measurement("chest_cm", "circumferences", "محيط الصدر", "سم", 1, 30, 250),
    Measurement("arm_cm", "circumferences", "محيط الذراع", "سم", 1, 8, 80),
    Measurement("thigh_cm", "circumferences", "محيط الفخذ", "سم", 1, 15, 150),
    Measurement("calf_cm", "circumferences", "محيط الساق", "سم", 1, 10, 80),
    Measurement("body_fat_pct", "composition", "نسبة الدهون", "%", 1, 1, 80),
    Measurement("fat_mass_kg", "composition", "كتلة الدهون", "كغ", 1, 0.5, 300),
    Measurement("muscle_mass_kg", "composition", "الكتلة العضلية", "كغ", 1, 1, 200),
    Measurement("body_water_pct", "composition", "نسبة الماء في الجسم", "%", 1, 20, 85),
    Measurement("bone_mass_kg", "composition", "الكتلة العظمية", "كغ", 1, 0.2, 10),
    Measurement("visceral_fat_level", "composition", "مستوى الدهون الحشوية", "", 0, 1, 59),
    Measurement("bmr_kcal", "composition", "معدل الأيض الأساسي من الميزان", "سعرة يوميًا", 0, 300, 5000),
    Measurement("systolic_mmhg", "other", "الضغط الانقباضي", "ملم زئبق", 0, 50, 260),
    Measurement("diastolic_mmhg", "other", "الضغط الانبساطي", "ملم زئبق", 0, 30, 160),
    Measurement("resting_hr_bpm", "other", "نبض القلب أثناء الراحة", "نبضة في الدقيقة", 0, 25, 250),
)
BY_KEY = {m.key: m for m in MEASUREMENTS}
# The typed columns, as stored (everything with a range).
COLUMNS = tuple(m.key for m in MEASUREMENTS if not m.calculated)

GROUPS: tuple[tuple[str, str], ...] = (
    ("basic", "القياسات الأساسية"),
    ("circumferences", "المحيطات"),
    ("composition", "تركيب الجسم"),
    ("other", "قياسات أخرى"),
    ("custom", "قياسات إضافية"),
)

# The app's Arabic coreBmi* strings (nutri_flow/lib/l10n/app_ar.arb).
BMI_BANDS_AR = {
    "underweight": "نقص في الوزن",
    "normal": "وزن طبيعي",
    "overweight": "زيادة في الوزن",
    "obese1": "سمنة من الدرجة الأولى",
    "obese2": "سمنة من الدرجة الثانية",
    "obese3": "سمنة مفرطة",
}

# Blood pressure prints as one reading ("120/80") in the latest values;
# its two columns stay two rows in the table.
BLOOD_PRESSURE_LABEL = "ضغط الدم"
BLOOD_PRESSURE_UNIT = "ملم زئبق"

MINUS = "−"
_LABEL_CHARS = 40
_UNIT_CHARS = 12


def fmt(value: float, decimals: int) -> str:
    """[value] with [decimals] decimals, Western digits, U+2212 for a
    negative value; "-0.0" prints as "0.0". A tie rounds away from zero
    (0.625 -> "0.63"), as the app's toStringAsFixed does: the float's exact
    value is rounded, so 1.005 (a little under) prints "1.00" in both."""
    text = str(Decimal(value).quantize(Decimal(1).scaleb(-decimals), rounding=ROUND_HALF_UP))
    if text.startswith("-"):
        text = text[1:]
        return text if float(text) == 0 else MINUS + text
    return text


def fmt_change(value: float | None, decimals: int) -> str | None:
    """A change as printed: "+1.2", "−0.8", "0.0" (no sign for none)."""
    if value is None:
        return None
    text = fmt(value, decimals)
    if text.startswith(MINUS) or float(text) == 0:
        return text
    return "+" + text


def _clean(text, limit: int) -> str:
    return " ".join(str(text or "").split())[:limit]


def _field_decimals(field: dict) -> int:
    d = bm.number(field.get("decimals"))
    return int(d) if d is not None and 0 <= d <= 2 else 1


def _custom_measurements(fields: list[dict], keys: list[str]) -> list[Measurement]:
    """The custom fields with a value, as measurements, in the dietitian's
    order (sort_order, then label, then id; archived ones too: the
    history keeps them). A key without its definition is left out."""
    wanted = {k[len(bm.CUSTOM_PREFIX) :] for k in keys}
    defs = [f for f in fields if isinstance(f, dict) and str(f.get("id")) in wanted]
    defs.sort(
        key=lambda f: (bm.number(f.get("sort_order")) or 0, _clean(f.get("label"), _LABEL_CHARS), str(f.get("id")))
    )
    return [
        Measurement(
            bm.CUSTOM_PREFIX + str(f["id"]),
            "custom",
            _clean(f.get("label"), _LABEL_CHARS) or "—",
            _clean(f.get("unit"), _UNIT_CHARS),
            _field_decimals(f),
        )
        for f in defs
    ]


def summary_keys(entries: list[dict]) -> list[str]:
    """Every key a summary of [entries] may print (the repository trims
    the history to what these need: body_metrics.summary_rows)."""
    return [m.key for m in MEASUREMENTS] + bm.custom_keys(entries)


def pdf_context(rows: list[dict], fields: list[dict], patient_height_cm=None) -> dict | None:
    """What the repository hands the renderer for a patient's [rows]
    (patient_measurements, any order) and the owner's custom [fields]
    (measurement_fields): the entries a summary needs (body_metrics.
    summary_rows: the last LAST_VISITS visits and each measurement's
    first, previous and latest, so the context stays small whatever the
    history's length), without their notes (never printed); the
    definitions of the custom fields those entries hold; the number of
    visits. None without an entry."""
    rows = [r for r in rows or [] if isinstance(r, dict)]
    if not rows:
        return None
    entries = bm.summary_rows(rows, summary_keys(rows), patient_height_cm, LAST_VISITS)
    wanted = {k[len(bm.CUSTOM_PREFIX) :] for k in bm.custom_keys(entries)}
    return {
        "entries": [{k: v for k, v in e.items() if k != "notes"} for e in entries],
        "fields": [f for f in fields or [] if isinstance(f, dict) and str(f.get("id")) in wanted],
        "visit_count": len(rows),
    }


def _card(m: Measurement, found: dict, visits: list[dict], latest_on) -> dict:
    on = visits[found["latest_index"]].get("measured_on")
    return {
        "label": m.label,
        "value": fmt(found["latest"], m.decimals),
        "unit": m.unit,
        "since_first": fmt_change(found["since_first"], m.decimals),
        "band": BMI_BANDS_AR.get(bm.bmi_band(found["latest"])) if m.key == "bmi" else None,
        # A value older than the latest visit says when it was measured.
        "on": str(on)[:10] if on and on != latest_on else None,
    }


def summary_view(measurements: dict | None, patient: dict | None) -> dict | None:
    """What the summary prints, or None when there is nothing to print."""
    if not measurements:
        return None
    visits = bm.sort_visits(measurements.get("entries") or [])
    if not visits:
        return None
    height = (patient or {}).get("height_cm")
    fields = [f for f in measurements.get("fields") or [] if isinstance(f, dict)]
    customs = _custom_measurements(fields, bm.custom_keys(visits))
    catalog = list(MEASUREMENTS) + customs

    found = {}
    for m in catalog:
        result = bm.changes(bm.series(visits, m.key, height))
        if result:
            found[m.key] = result
    if not found:
        return None
    latest_on = visits[-1].get("measured_on")

    groups = []
    for group, title in GROUPS:
        cards = []
        for m in catalog:
            if m.group != group or m.key not in found:
                continue
            if m.key == "diastolic_mmhg":
                continue  # printed with the systolic value
            if m.key == "systolic_mmhg":
                cards.append(_pressure_card(visits, found, latest_on))
                continue
            cards.append(_card(m, found[m.key], visits, latest_on))
        cards = [c for c in cards if c]
        if cards:
            groups.append({"id": group, "title": title, "cards": cards})

    recent = visits[-LAST_VISITS:][::-1]
    rows = []
    for m in catalog:
        # Over the whole history first, so a recent BMI uses the height of
        # an older visit.
        values = bm.series(visits, m.key, height)[-LAST_VISITS:][::-1]
        if all(v is None for v in values):
            continue
        rows.append(
            {
                "label": m.label,
                "unit": m.unit,
                "cells": [fmt(v, m.decimals) if v is not None else "" for v in values],
            }
        )
    return {
        "latest_on": str(latest_on)[:10] if latest_on else None,
        "first_on": str(visits[0].get("measured_on") or "")[:10] or None,
        "visit_count": int(measurements.get("visit_count") or len(visits)),
        "groups": groups,
        "table": {
            "columns": LAST_VISITS,
            "dates": [str(v.get("measured_on") or "")[:10] for v in recent],
            "rows": rows,
        },
    }


def _pressure_card(visits: list[dict], found: dict, latest_on) -> dict | None:
    """Blood pressure as one reading: the latest visit with both values
    (the database keeps them together), its change since the first."""
    readings = [
        (i, bm.number(v.get("systolic_mmhg")), bm.number(v.get("diastolic_mmhg"))) for i, v in enumerate(visits)
    ]
    readings = [(i, s, d) for i, s, d in readings if s is not None and d is not None]
    if not readings:
        return None
    (_, fs, fd), (li, ls, ld) = readings[0], readings[-1]
    on = visits[li].get("measured_on")
    since = None
    if len(readings) > 1:
        since = f"{fmt_change(ls - fs, 0)}/{fmt_change(ld - fd, 0)}"
    return {
        "label": BLOOD_PRESSURE_LABEL,
        "value": f"{fmt(ls, 0)}/{fmt(ld, 0)}",
        "unit": BLOOD_PRESSURE_UNIT,
        "since_first": since,
        "band": None,
        "on": str(on)[:10] if on and on != latest_on else None,
    }
