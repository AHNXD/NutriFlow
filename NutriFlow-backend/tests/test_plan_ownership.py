"""A caller reaches a plan and everything in it only when they own it;
existing owner-less data stays reachable by the sign-in-less app."""

import uuid

import pytest

psycopg = pytest.importorskip("psycopg", reason="database tests need psycopg and a local Postgres")

import db

pytestmark = pytest.mark.database

A = str(uuid.uuid4())
B = str(uuid.uuid4())

LEGACY = """
insert into plans (id, patient_name, dietitian_name)
values ('00000000-0000-0000-0000-00000000000a', 'سارة', 'د. لينا');
insert into plan_days (plan_id, day_number)
values ('00000000-0000-0000-0000-00000000000a', 1);
"""


@pytest.fixture(scope="module")
def url():
    return db.fresh_db(before_migrations=LEGACY, accounts=((A, "dietitian"), (B, "dietitian")))


def _plan(conn) -> str:
    return conn.execute(
        "insert into plans (patient_name, dietitian_name) values ('مريض', 'أخصائي') returning id"
    ).fetchone()[0]


def test_owner_less_rows_are_unreachable_until_assigned(url):
    for who in (None, A, B):
        with db.as_user(url, who) as conn:
            assert (
                conn.execute("select count(*) from plans where id = '00000000-0000-0000-0000-00000000000a'").fetchone()[
                    0
                ]
                == 0
            )


def test_owner_is_the_caller_by_default(url):
    with db.as_user(url, A) as conn:
        pid = _plan(conn)
        assert str(conn.execute("select owner_id from plans where id = %s", (pid,)).fetchone()[0]) == A


def test_other_users_and_anon_cannot_see_a_users_plan(url):
    with db.admin(url) as conn:
        pid = conn.execute(
            "insert into plans (patient_name, dietitian_name, owner_id) values ('خاص', 'أ', %s) returning id",
            (A,),
        ).fetchone()[0]
        day = conn.execute(
            "insert into plan_days (plan_id, day_number) values (%s, 1) returning id", (pid,)
        ).fetchone()[0]
        conn.execute("insert into plan_meals (plan_day_id, meal_type, custom_name) values (%s, 'lunch', 'x')", (day,))
    for other in (B, None):
        with db.as_user(url, other) as c:
            assert c.execute("select count(*) from plans where id = %s", (pid,)).fetchone()[0] == 0
            assert c.execute("select count(*) from plan_days where plan_id = %s", (pid,)).fetchone()[0] == 0
            assert c.execute("select count(*) from plan_meals where plan_day_id = %s", (day,)).fetchone()[0] == 0
            assert c.execute("update plans set patient_name = 'x' where id = %s", (pid,)).rowcount == 0
    with db.as_user(url, A) as c:
        assert c.execute("select count(*) from plan_meals where plan_day_id = %s", (day,)).fetchone()[0] == 1


def test_cannot_write_into_another_users_plan(url):
    with db.admin(url) as conn:
        pid = conn.execute(
            "insert into plans (patient_name, dietitian_name, owner_id) values ('خاص', 'أ', %s) returning id",
            (A,),
        ).fetchone()[0]
    with db.as_user(url, B) as c, pytest.raises(psycopg.errors.InsufficientPrivilege):
        c.execute("insert into plan_days (plan_id, day_number) values (%s, 2)", (pid,))


def test_cannot_claim_someone_elses_ownership(url):
    with db.as_user(url, None) as c, pytest.raises(psycopg.errors.InsufficientPrivilege):
        c.execute("insert into plans (patient_name, dietitian_name, owner_id) values ('x', 'y', %s)", (A,))
