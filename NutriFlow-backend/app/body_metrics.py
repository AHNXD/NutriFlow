"""The calculated body measurements, from a patient's measurement entries
(patient_measurements, migration 20261120140000).

Pure functions, mirrored by the app's lib/core/nutrition/body_metrics.dart.
Both read the same test vectors (tests/data/body_metrics_vectors.json), so
the PDF and the app compute the same numbers:

- BMI = weight / (height in m)², with the visit's own height, else the
  latest height measured at an earlier visit, else the patient record's
  height (patients.height_cm). Never stored.
- The waist-to-hip ratio = waist / hip, both from the same visit.
- A measurement's change since the previous and since the first visit,
  over the visits that have that measurement (visits without it are
  skipped).

Visits are ordered by measured_on, then created_at, then id (several
entries may share a date; a fake or an older database may return them in
any order, so callers sort here).

Keys: a typed column ("weight_kg", ...), "bmi", "whr", or "custom:<field
id>" for a custom field's value (custom_values).
"""

from __future__ import annotations

import math
from collections.abc import Iterable, Sequence

# The WHO adult cut-offs, open at the top (25.0 is already overweight): the
# app's NutritionMath.bmiBand names.
BMI_BANDS: tuple[tuple[float, str], ...] = (
    (18.5, "underweight"),
    (25.0, "normal"),
    (30.0, "overweight"),
    (35.0, "obese1"),
    (40.0, "obese2"),
)
BMI_TOP_BAND = "obese3"

CUSTOM_PREFIX = "custom:"


def number(value) -> float | None:
    """[value] as a finite float, or None (a missing value, text, NaN, a
    bool, which JSON would otherwise read as 0 or 1)."""
    if value is None or isinstance(value, bool):
        return None
    try:
        n = float(value)
    except (TypeError, ValueError):
        return None
    return n if math.isfinite(n) else None


def bmi(weight_kg, height_cm) -> float | None:
    """kg / m², or None without a positive weight and height. Computed as
    the app computes it (metres first), so both give the same double."""
    w, h = number(weight_kg), number(height_cm)
    if w is None or h is None or w <= 0 or h <= 0:
        return None
    metres = h / 100
    return w / (metres * metres)


def bmi_band(value) -> str | None:
    """The WHO band of a BMI (BMI_BANDS names), or None without one."""
    n = number(value)
    if n is None:
        return None
    for limit, band in BMI_BANDS:
        if n < limit:
            return band
    return BMI_TOP_BAND


def whr(waist_cm, hip_cm) -> float | None:
    """Waist / hip, or None without a positive waist and hip."""
    w, h = number(waist_cm), number(hip_cm)
    if w is None or h is None or w <= 0 or h <= 0:
        return None
    return w / h


def _sort_key(visit: dict) -> tuple[str, str, str]:
    return (str(visit.get("measured_on") or ""), str(visit.get("created_at") or ""), str(visit.get("id") or ""))


def sort_visits(visits: Iterable[dict]) -> list[dict]:
    """[visits], oldest first: by measured_on, created_at, then id."""
    return sorted((v for v in visits if isinstance(v, dict)), key=_sort_key)


def custom_value(visit: dict, field_id: str) -> float | None:
    values = visit.get("custom_values")
    return number(values.get(field_id)) if isinstance(values, dict) else None


def _height_sources(visits: Sequence[dict]) -> list[int | None]:
    """For each visit (sorted), the index of the visit whose height its BMI
    uses: its own, else the latest earlier one with a height; None when no
    visit up to it has one (the record's height is used then)."""
    sources: list[int | None] = []
    last = None
    for i, visit in enumerate(visits):
        if number(visit.get("height_cm")) is not None:
            last = i
        sources.append(last)
    return sources


def bmi_series(visits: Sequence[dict], patient_height_cm=None) -> list[float | None]:
    """The BMI at each of [visits] (sorted), None where it has no weight or
    no height can be found."""
    out = []
    for visit, source in zip(visits, _height_sources(visits), strict=True):
        height = visits[source].get("height_cm") if source is not None else patient_height_cm
        out.append(bmi(visit.get("weight_kg"), height))
    return out


def whr_series(visits: Sequence[dict]) -> list[float | None]:
    return [whr(v.get("waist_cm"), v.get("hip_cm")) for v in visits]


def series(visits: Sequence[dict], key: str, patient_height_cm=None) -> list[float | None]:
    """[key]'s value at each of [visits] (sorted)."""
    if key == "bmi":
        return bmi_series(visits, patient_height_cm)
    if key == "whr":
        return whr_series(visits)
    if key.startswith(CUSTOM_PREFIX):
        field_id = key[len(CUSTOM_PREFIX) :]
        return [custom_value(v, field_id) for v in visits]
    return [number(v.get(key)) for v in visits]


def changes(values: Sequence[float | None]) -> dict | None:
    """The latest, previous and first of [values] (one per visit, sorted;
    None where the visit lacks it) and the changes since the previous and
    the first, over the visits that have a value; previous and first are
    None when only one visit has it (as the app's MetricChange). None when
    none has one. The index fields point into [values]."""
    present = [(i, v) for i, v in enumerate(values) if v is not None]
    if not present:
        return None
    (last_i, latest) = present[-1]
    # With one value there is nothing before it: no previous, no first.
    previous_i, previous = present[-2] if len(present) > 1 else (None, None)
    first_i, first = present[0] if len(present) > 1 else (None, None)
    return {
        "latest": latest,
        "latest_index": last_i,
        "previous": previous,
        "previous_index": previous_i,
        "first": first,
        "first_index": first_i,
        "since_previous": latest - previous if previous is not None else None,
        "since_first": latest - first if first is not None else None,
        "count": len(present),
    }


def latest(visits: Sequence[dict], key: str) -> tuple[float, str | None] | None:
    """[key]'s latest value in [visits] (sorted) and its date, or None (the
    calculator's weight and height: each its own latest value)."""
    found = changes(series(visits, key))
    if found is None:
        return None
    return found["latest"], visits[found["latest_index"]].get("measured_on")


def custom_keys(visits: Iterable[dict]) -> list[str]:
    """Every custom field id that has a value in [visits], as a key, in a
    stable order."""
    ids = set()
    for v in visits:
        values = v.get("custom_values")
        if isinstance(values, dict):
            ids.update(k for k, n in values.items() if number(n) is not None)
    return [CUSTOM_PREFIX + i for i in sorted(ids)]


def summary_rows(visits: Iterable[dict], keys: Iterable[str], patient_height_cm=None, last: int = 6) -> list[dict]:
    """The visits a summary of [keys] needs, sorted: the [last] visits, and
    for every key its first, previous and latest visit with a value (plus
    the visits whose height those BMIs use). A summary computed from them
    equals one computed from every visit, and stays small whatever the
    history's length."""
    ordered = sort_visits(visits)
    keep = set(range(max(len(ordered) - last, 0), len(ordered)))
    for key in keys:
        found = changes(series(ordered, key, patient_height_cm))
        if found:
            keep.update(
                i for i in (found["first_index"], found["previous_index"], found["latest_index"]) if i is not None
            )
    sources = _height_sources(ordered)
    keep.update({sources[i] for i in keep} - {None})
    return [ordered[i] for i in sorted(keep)]
