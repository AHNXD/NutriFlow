"""Patient records: backfill from plan names, validation, ownership."""

import uuid

import pytest

psycopg = pytest.importorskip("psycopg", reason="database tests need psycopg and a local Postgres")

import db  # noqa: E402

pytestmark = pytest.mark.database

A = str(uuid.uuid4())
B = str(uuid.uuid4())

LEGACY = """
insert into plans (patient_name, dietitian_name, created_at) values
  ('سارة أحمد', 'د', now() - interval '20 days'),
  ('  سارة أحمد ', 'د', now() - interval '2 days'),
  ('محمد خالد', 'د', now());
"""


@pytest.fixture(scope="module")
def url():
    return db.fresh_db(before_migrations=LEGACY, accounts=((A, "dietitian"), (B, "dietitian")))


def test_backfill_makes_one_patient_per_name_and_links_plans(url):
    with db.admin(url) as conn:
        patients = conn.execute("select full_name from patients order by full_name").fetchall()
        assert [p[0] for p in patients] == ["سارة أحمد", "محمد خالد"]
        assert conn.execute("select count(*) from plans where patient_id is null").fetchone()[0] == 0
        sara = conn.execute(
            "select count(distinct patient_id) from plans where btrim(patient_name) = 'سارة أحمد'"
        ).fetchone()[0]
        assert sara == 1


def test_backfilled_patients_are_unreachable_without_an_owner(url):
    for who in (None, A):
        with db.as_user(url, who) as conn:
            assert conn.execute(
                "select count(*) from patients where owner_id is null"
            ).fetchone()[0] == 0


def test_validation(url):
    with db.as_user(url, A) as conn:
        for bad in (
            "insert into patients (full_name) values ('   ')",
            "insert into patients (full_name, sex) values ('x', 'other')",
            "insert into patients (full_name, height_cm) values ('x', 900)",
            "insert into patients (full_name, goal) values ('x', 'bulk')",
        ):
            with pytest.raises(psycopg.errors.CheckViolation), conn.transaction():
                conn.execute(bad)


def test_users_reach_only_their_own_patients(url):
    with db.admin(url) as conn:
        pid = conn.execute(
            "insert into patients (full_name, owner_id) values ('مريض أ', %s) returning id", (A,)
        ).fetchone()[0]
    with db.as_user(url, B) as c:
        assert c.execute("select count(*) from patients where id = %s", (pid,)).fetchone()[0] == 0
    with db.as_user(url, None) as c:
        assert c.execute("select count(*) from patients where id = %s", (pid,)).fetchone()[0] == 0
    with db.as_user(url, A) as c:
        assert c.execute("select count(*) from patients where id = %s", (pid,)).fetchone()[0] == 1


def test_a_plan_cannot_point_at_someone_elses_patient(url):
    with db.admin(url) as conn:
        theirs = conn.execute(
            "insert into patients (full_name, owner_id) values ('مريض أ', %s) returning id", (A,)
        ).fetchone()[0]
    with db.as_user(url, B) as c, pytest.raises(psycopg.errors.InsufficientPrivilege):
        c.execute(
            "insert into plans (patient_name, dietitian_name, patient_id) values ('x', 'y', %s)",
            (theirs,),
        )
    with db.as_user(url, A) as c:
        c.execute(
            "insert into plans (patient_name, dietitian_name, patient_id) values ('x', 'y', %s)",
            (theirs,),
        )


def test_deleting_a_patient_keeps_their_plans(url):
    with db.admin(url) as conn:
        pid = conn.execute("insert into patients (full_name) values ('مؤقت') returning id").fetchone()[0]
        plan = conn.execute(
            "insert into plans (patient_name, dietitian_name, patient_id) values ('مؤقت', 'د', %s) returning id",
            (pid,),
        ).fetchone()[0]
        conn.execute("delete from patients where id = %s", (pid,))
        assert conn.execute("select patient_id from plans where id = %s", (plan,)).fetchone()[0] is None
