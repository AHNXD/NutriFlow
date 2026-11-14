"""Clinic contact columns validate their input."""

import pytest

psycopg = pytest.importorskip("psycopg", reason="database tests need psycopg and a local Postgres")

import db  # noqa: E402

pytestmark = pytest.mark.database


def test_contact_columns_and_validation():
    import uuid

    a = str(uuid.uuid4())
    url = db.fresh_db(accounts=((a, "dietitian"),))
    with db.as_user(url, a) as c:
        c.execute(
            "insert into dietitian_profile (name, phone, email, address) values ('ع', '+966 1', 'a@b.co', 'الرياض')"
        )
        with pytest.raises(psycopg.errors.CheckViolation), c.transaction():
            c.execute("update dietitian_profile set email = 'not-an-email'")
