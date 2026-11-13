"""Clinic contact columns validate their input."""

import pytest

psycopg = pytest.importorskip("psycopg", reason="database tests need psycopg and a local Postgres")

import db  # noqa: E402

pytestmark = pytest.mark.database


def test_contact_columns_and_validation():
    url = db.fresh_db()
    with db.as_user(url, None) as c:
        c.execute(
            "insert into dietitian_profile (name, phone, email, address) values ('ع', '+966 1', 'a@b.co', 'الرياض')"
        )
        with pytest.raises(psycopg.errors.CheckViolation), c.transaction():
            c.execute("insert into dietitian_profile (name, email) values ('ع', 'not-an-email')")
