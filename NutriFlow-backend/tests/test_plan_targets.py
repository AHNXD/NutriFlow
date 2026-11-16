"""Plan targets: columns preferred, notes as fallback, backfill in SQL."""

from app.pdf_renderer import _needs

NOTES = "السعرات المستهدفة: 1850 سعرة يوميًا\nبروتين 120 غ · كارب 190 غ · دهون 60 غ"


def test_columns_win_over_notes():
    plan = {
        "target_kcal": 2000,
        "target_protein_g": 150,
        "target_carb_g": 200,
        "target_fat_g": 67,
        "general_notes": NOTES,
    }
    n = _needs(plan)
    assert (n["kcal"], n["protein"], n["carb"], n["fat"]) == (2000, 150, 200, 67)
    assert len(n["arcs"]) == 3


def test_notes_are_the_fallback():
    n = _needs({"general_notes": NOTES})
    assert (n["kcal"], n["protein"], n["carb"], n["fat"]) == (1850, 120, 190, 60)


def test_no_targets_no_ring():
    assert _needs({"general_notes": "اشرب الماء"}) is None
    assert _needs({}) is None


def test_kcal_without_macros_draws_no_arcs():
    n = _needs({"target_kcal": 1800})
    assert n["kcal"] == 1800 and n["arcs"] == []
