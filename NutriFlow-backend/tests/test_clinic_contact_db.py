"""Clinic contact columns validate their input."""

import pytest

psycopg = pytest.importorskip("psycopg", reason="database tests need psycopg and a local Postgres")

import db

pytestmark = pytest.mark.database


def test_contact_columns_and_validation():
    import uuid

    a = str(uuid.uuid4())
    url = db.fresh_db(accounts=((a, "dietitian"),))
    # The clinic profile is the admin's to write (20261120100000).
    with db.admin(url) as c:
        c.execute(
            "insert into dietitian_profile (name, phone, email, address, owner_id)"
            " values ('ع', '+966 1', 'a@b.co', 'الرياض', %s)",
            (a,),
        )
        with pytest.raises(psycopg.errors.CheckViolation), c.transaction():
            c.execute("update dietitian_profile set email = 'not-an-email'")
