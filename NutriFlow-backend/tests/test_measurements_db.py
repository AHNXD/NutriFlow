"""Measurements: validation and reach through the patient's owner."""

import uuid

import pytest

psycopg = pytest.importorskip("psycopg", reason="database tests need psycopg and a local Postgres")

import db  # noqa: E402

pytestmark = pytest.mark.database

A = str(uuid.uuid4())
B = str(uuid.uuid4())


@pytest.fixture(scope="module")
def url():
    return db.fresh_db(accounts=((A, "dietitian"), (B, "dietitian")))


def _patient(url, owner):
    with db.admin(url) as conn:
        return conn.execute(
            "insert into patients (full_name, owner_id) values ('م', %s) returning id", (owner,)
        ).fetchone()[0]


def test_owner_records_and_reads_measurements(url):
    pid = _patient(url, A)
    with db.as_user(url, A) as c:
        c.execute(
            "insert into patient_measurements (patient_id, measured_on, weight_kg) values (%s, '2026-11-01', 82.5)",
            (pid,),
        )
        c.execute(
            "insert into patient_measurements (patient_id, measured_on, weight_kg, waist_cm) values (%s, '2026-11-08', 81.0, 90)",
            (pid,),
        )
        rows = c.execute(
            "select weight_kg from patient_measurements where patient_id = %s order by measured_on", (pid,)
        ).fetchall()
        assert [float(r[0]) for r in rows] == [82.5, 81.0]


def test_others_cannot_read_or_write_them(url):
    pid = _patient(url, A)
    with db.admin(url) as conn:
        conn.execute("insert into patient_measurements (patient_id, weight_kg) values (%s, 70)", (pid,))
    for other in (B, None):
        with db.as_user(url, other) as c:
            assert c.execute(
                "select count(*) from patient_measurements where patient_id = %s", (pid,)
            ).fetchone()[0] == 0
        with db.as_user(url, other) as c, pytest.raises(psycopg.errors.InsufficientPrivilege):
            c.execute("insert into patient_measurements (patient_id, weight_kg) values (%s, 60)", (pid,))


def test_validation(url):
    pid = _patient(url, A)
    with db.as_user(url, A) as c:
        for bad in (
            "insert into patient_measurements (patient_id) values (%s)",  # nothing recorded
            "insert into patient_measurements (patient_id, weight_kg) values (%s, 0)",
            "insert into patient_measurements (patient_id, body_fat_pct) values (%s, 95)",
        ):
            with pytest.raises(psycopg.errors.CheckViolation), c.transaction():
                c.execute(bad, (pid,))


def test_deleting_a_patient_deletes_their_measurements(url):
    pid = _patient(url, A)
    with db.admin(url) as conn:
        conn.execute("insert into patient_measurements (patient_id, weight_kg) values (%s, 70)", (pid,))
        conn.execute("delete from patients where id = %s", (pid,))
        assert conn.execute(
            "select count(*) from patient_measurements where patient_id = %s", (pid,)
        ).fetchone()[0] == 0
