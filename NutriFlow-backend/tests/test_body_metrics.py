"""The calculated body measurements (app/body_metrics.py) against the test
vectors the app's lib/core/nutrition/body_metrics.dart reads too
(tests/data/body_metrics_vectors.json), so the PDF and the app give the
same BMI, waist-to-hip ratio and changes."""

import json
from pathlib import Path

import pytest

from app import body_metrics as bm
from app import measurement_summary as ms

VECTORS = json.loads((Path(__file__).parent / "data" / "body_metrics_vectors.json").read_text())


def _close(actual, expected, where):
    if expected is None:
        assert actual is None, where
    else:
        assert actual == pytest.approx(expected, abs=1e-9), where


@pytest.mark.parametrize("case", VECTORS["bmi"], ids=lambda c: f"{c['weight_kg']}kg-{c['height_cm']}cm")
def test_bmi(case):
    _close(bm.bmi(case["weight_kg"], case["height_cm"]), case["bmi"], case)


@pytest.mark.parametrize("case", VECTORS["bmi_bands"], ids=lambda c: str(c["bmi"]))
def test_bmi_bands(case):
    assert bm.bmi_band(case["bmi"]) == case["band"]


@pytest.mark.parametrize("case", VECTORS["whr"], ids=lambda c: f"{c['waist_cm']}-{c['hip_cm']}")
def test_waist_to_hip(case):
    _close(bm.whr(case["waist_cm"], case["hip_cm"]), case["whr"], case)


@pytest.mark.parametrize("case", VECTORS["fixed"], ids=lambda c: f"{c['value']}-{c['places']}")
def test_values_round_as_the_app_rounds_them(case):
    """The PDF prints what the app shows: a tie rounds away from zero
    (Dart's toStringAsFixed), not to even."""
    assert ms.fmt(case["value"], case["places"]).replace(ms.MINUS, "-") == case["text"]


@pytest.mark.parametrize("history", VECTORS["histories"], ids=lambda h: h["name"][:40])
def test_histories(history):
    visits = bm.sort_visits(history["visits"])
    expected = history["expected"]
    height = history["patient_height_cm"]
    assert [v["id"] for v in visits] == expected["order"]
    for key in ("bmi", "whr"):
        for i, (got, want) in enumerate(zip(bm.series(visits, key, height), expected[key], strict=True)):
            _close(got, want, (key, i))
    for key, want in expected["changes"].items():
        got = bm.changes(bm.series(visits, key, height))
        if want is None:
            assert got is None, key
            continue
        for part in ("latest", "previous", "first", "since_previous", "since_first"):
            _close(got[part], want[part], (key, part))
        for part in ("latest", "previous", "first"):
            index = got[f"{part}_index"]
            on = visits[index]["measured_on"] if index is not None else None
            assert on == want[f"{part}_on"], (key, part)
    for key, want in expected["latest"].items():
        got = bm.latest(visits, key)
        if want is None:
            assert got is None, key
        else:
            assert got[0] == pytest.approx(want["value"]) and got[1] == want["on"], key


def test_the_vectors_cover_every_rule():
    """Unsorted input, a same-day tie broken by created_at and by id, a
    missing created_at, the record height, an earlier visit's height, a
    later height not used before it, a single value (no previous, no
    first), a custom field, and a measurement never taken."""
    names = " ".join(h["name"] for h in VECTORS["histories"])
    assert "unsorted" in names and "created_at" in names and "later" in names
    changes = [c for h in VECTORS["histories"] for c in h["expected"]["changes"].items()]
    assert any(v is None for _, v in changes)
    assert any(v and v["previous"] is None for _, v in changes)
    assert any(k.startswith(bm.CUSTOM_PREFIX) and v for k, v in changes)


def test_values_that_are_not_numbers_count_as_missing():
    assert bm.number(True) is None and bm.number("x") is None and bm.number(float("nan")) is None
    assert bm.number("72.5") == 72.5
    visits = [{"id": "a", "measured_on": "2026-01-01", "custom_values": {"f": "x", "g": 3}}]
    assert bm.custom_keys(visits) == ["custom:g"]


def test_summary_rows_keep_what_the_summary_needs():
    """The last visits, every key's first, previous and latest visit, and
    the visits whose height those BMIs use; a summary over them equals one
    over the whole history."""
    visits = [{"id": f"{i:03d}", "measured_on": f"2025-{1 + i // 28:02d}-{1 + i % 28:02d}"} for i in range(60)]
    visits[0]["height_cm"] = 170
    visits[0]["neck_cm"] = 40
    visits[2]["neck_cm"] = 39
    for v in visits[1:]:
        v["weight_kg"] = 90 - int(v["id"]) / 10
    keys = ["weight_kg", "neck_cm", "bmi"]
    kept = bm.summary_rows(list(reversed(visits)), keys, None, last=6)
    ids = [v["id"] for v in kept]
    assert ids == sorted(ids)
    assert {"000", "001", "002"} <= set(ids)  # height and neck firsts, weight's first
    assert ids[-6:] == [f"{i:03d}" for i in range(54, 60)]
    assert len(kept) <= 6 + 3 * len(keys)
    for key in keys:
        full = bm.changes(bm.series(visits, key))
        trimmed = bm.changes(bm.series(kept, key))
        for part in ("latest", "previous", "first", "since_previous", "since_first"):
            assert full[part] == trimmed[part], (key, part)
