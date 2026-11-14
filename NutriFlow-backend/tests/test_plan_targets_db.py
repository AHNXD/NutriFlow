"""Backfill of plan targets from the calculator text in plan notes."""

import pytest

psycopg = pytest.importorskip("psycopg", reason="database tests need psycopg and a local Postgres")

import db  # noqa: E402

pytestmark = pytest.mark.database

NOTES = "السعرات المستهدفة: 1850 سعرة يوميًا\nبروتين 120 غ · كارب 190 غ · دهون 60 غ"


def test_backfill_reads_the_notes():
    url = db.fresh_db(
        before_migrations=f"""
        insert into plans (patient_name, dietitian_name, general_notes) values
          ('a', 'd', '{NOTES}'),
          ('b', 'd', 'السعرات المستهدفة: 99999 سعرة'),
          ('c', 'd', 'ملاحظة يدوية');
        """
    )
    with db.admin(url) as conn:
        rows = {
            r[0]: r[1:]
            for r in conn.execute(
                "select patient_name, target_kcal, target_protein_g, target_carb_g, target_fat_g from plans"
            ).fetchall()
        }
    assert rows["a"] == (1850, 120, 190, 60)
    assert rows["b"] == (None, None, None, None)  # out of range stays empty
    assert rows["c"] == (None, None, None, None)


def test_out_of_range_targets_are_rejected():
    import uuid

    a = str(uuid.uuid4())
    url = db.fresh_db(accounts=((a, "dietitian"),))
    with db.as_user(url, a) as conn, pytest.raises(psycopg.errors.CheckViolation):
        conn.execute("insert into plans (patient_name, dietitian_name, target_kcal) values ('x', 'y', 100)")
