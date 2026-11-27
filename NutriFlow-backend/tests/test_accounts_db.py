"""Accounts and roles: every row scoped to its owner, admins kept out of
patient data, and the request gate's clear errors."""

import json
import uuid

import pytest

psycopg = pytest.importorskip("psycopg", reason="database tests need psycopg and a local Postgres")

import db

pytestmark = pytest.mark.database

ADMIN = str(uuid.uuid4())
A = str(uuid.uuid4())
B = str(uuid.uuid4())

LEGACY = """
insert into exchange_foods (name, exchanges) values ('خبز قديم', '[]');
insert into plans (patient_name, dietitian_name) values ('قديم', 'د');
insert into recipes (name, meal_type) values ('وصفة قديمة', 'lunch');
insert into dietitian_profile (name) values ('العيادة');
"""

# One row per owned table, created as A, then probed as B.
OWNED = {
    "patients": "insert into patients (full_name) values ('م') returning id",
    "plans": "insert into plans (patient_name, dietitian_name) values ('م', 'د') returning id",
    "recipes": "insert into recipes (name, meal_type) values ('و', 'lunch') returning id",
    "helper_drinks": "insert into helper_drinks (name) values ('م') returning id",
    "supplements": "insert into supplements (name) values ('م') returning id",
    "tips": "insert into tips (text) values ('ن') returning id",
    "motivational_messages": "insert into motivational_messages (text) values ('ر') returning id",
    "food_lists": "insert into food_lists (list_type, category, item) values ('allowed', 'ت', 'ص') returning id",
    "exchange_foods": "insert into exchange_foods (name) values ('صنف خاص') returning id",
    # The dietitian's custom measurement fields (20261120140000).
    "measurement_fields": "insert into measurement_fields (label, unit) values ('قوة القبضة', 'كغ') returning id",
}


@pytest.fixture(scope="module")
def url():
    return db.fresh_db(
        before_migrations=LEGACY,
        accounts=((ADMIN, "admin"), (A, "dietitian"), (B, "dietitian")),
    )


@pytest.fixture(scope="module")
def a_rows(url):
    """Rows owned by A (committed), keyed by table."""
    import psycopg as pg

    ids = {}
    with pg.connect(url) as conn:
        conn.execute("set role authenticated")
        conn.execute("select set_config('request.jwt.claim.sub', %s, false)", (A,))
        for table, sql in OWNED.items():
            ids[table] = conn.execute(sql).fetchone()[0]
        plan = ids["plans"]
        ids["plan_days"] = conn.execute(
            "insert into plan_days (plan_id, day_number) values (%s, 1) returning id", (plan,)
        ).fetchone()[0]
        ids["plan_meals"] = conn.execute(
            "insert into plan_meals (plan_day_id, meal_type, custom_name) values (%s, 'lunch', 'x') returning id",
            (ids["plan_days"],),
        ).fetchone()[0]
        # Measurements are reached through the patient (no owner column of
        # their own); this one holds a value of A's custom field too.
        ids["patient_measurements"] = conn.execute(
            "insert into patient_measurements (patient_id, weight_kg, custom_values)"
            " values (%s, 70, jsonb_build_object(%s::text, 24.5)) returning id",
            (ids["patients"], ids["measurement_fields"]),
        ).fetchone()[0]
        conn.commit()
    # The clinic profile is the admin's to write (20261120100000).
    with db.admin(url) as conn:
        ids["dietitian_profile"] = conn.execute(
            "insert into dietitian_profile (name, owner_id) values ('عيادة أ', %s) returning id", (A,)
        ).fetchone()[0]
    return ids


def test_owner_reaches_their_own_rows(url, a_rows):
    with db.as_user(url, A) as c:
        for table, rid in a_rows.items():
            assert c.execute(f"select count(*) from {table} where id = %s", (rid,)).fetchone()[0] == 1, table


@pytest.mark.parametrize("who", ["B", "ADMIN", "anon"])
def test_nobody_else_reaches_them_even_by_id(url, a_rows, who):
    caller = {"B": B, "ADMIN": ADMIN, "anon": None}[who]
    for table, rid in a_rows.items():
        if who == "ADMIN" and table == "exchange_foods":
            continue  # admins moderate every food (step 4)
        if who == "ADMIN" and table == "dietitian_profile":
            continue  # admins manage every clinic profile (20261120100000)
        with db.as_user(url, caller) as c:
            assert c.execute(f"select count(*) from {table} where id = %s", (rid,)).fetchone()[0] == 0, table
            assert c.execute(f"update {table} set id = id where id = %s", (rid,)).rowcount == 0, table
            assert c.execute(f"delete from {table} where id = %s", (rid,)).rowcount == 0, table


def test_cannot_create_rows_for_someone_else(url, a_rows):
    with db.as_user(url, B) as c, pytest.raises(psycopg.errors.InsufficientPrivilege):
        c.execute("insert into patients (full_name, owner_id) values ('x', %s)", (A,))
    with db.as_user(url, B) as c, pytest.raises(psycopg.errors.InsufficientPrivilege):
        c.execute("insert into plan_days (plan_id, day_number) values (%s, 9)", (a_rows["plans"],))
    with db.as_user(url, B) as c, pytest.raises(psycopg.errors.InsufficientPrivilege):
        c.execute("insert into patient_measurements (patient_id, weight_kg) values (%s, 60)", (a_rows["patients"],))
    with db.as_user(url, B) as c, pytest.raises(psycopg.errors.InsufficientPrivilege):
        c.execute("insert into measurement_fields (label, owner_id) values ('x', %s)", (A,))
    # Nor put a value in A's field from an entry of B's own patient.
    with db.admin(url) as conn:
        b_patient = conn.execute(
            "insert into patients (full_name, owner_id) values ('ب', %s) returning id", (B,)
        ).fetchone()[0]
    with db.as_user(url, B) as c, pytest.raises(psycopg.errors.CheckViolation):
        c.execute(
            "insert into patient_measurements (patient_id, custom_values) values (%s, jsonb_build_object(%s::text, 1))",
            (b_patient, a_rows["measurement_fields"]),
        )


def test_admin_owned_foods_are_the_shared_bank(url):
    with db.admin(url) as conn:
        fid = conn.execute(
            "insert into exchange_foods (name, owner_id, visibility) values ('صنف عام', %s, 'public') returning id",
            (ADMIN,),
        ).fetchone()[0]
    for who in (A, B):
        with db.as_user(url, who) as c:
            assert c.execute("select count(*) from exchange_foods where id = %s", (fid,)).fetchone()[0] == 1
            assert c.execute("update exchange_foods set name = 'x' where id = %s", (fid,)).rowcount == 0


def test_a_user_without_an_account_reaches_nothing(url):
    stranger = str(uuid.uuid4())
    with db.admin(url) as conn:
        conn.execute("insert into auth.users (id, email) values (%s, 'x@y.z')", (stranger,))
    with db.as_user(url, stranger) as c:
        for table in OWNED:
            assert c.execute(f"select count(*) from {table}").fetchone()[0] == 0, table


def test_accounts_rows(url):
    with db.as_user(url, A) as c:
        assert [str(r[0]) for r in c.execute("select id from accounts").fetchall()] == [A]
    with db.as_user(url, ADMIN) as c:
        assert c.execute("select count(*) from accounts").fetchone()[0] >= 3
    # Written by the service only: the API roles have no write grant
    # (20261120100000), so a crafted write is refused, not a silent no-op.
    for who in (A, ADMIN):
        with db.as_user(url, who) as c, pytest.raises(psycopg.errors.InsufficientPrivilege):
            c.execute("update accounts set role = 'admin' where id = %s", (A,))
    with db.admin(url) as conn:
        assert conn.execute("select role from accounts where id = %s", (A,)).fetchone()[0] == "dietitian"


def _gate(url, who, path):
    with db.as_user(url, who) as c:
        c.execute("select set_config('request.path', %s, true)", (path,))
        c.execute("select public.check_request()")


def test_gate_disabled_and_password_change(url):
    disabled, fresh = str(uuid.uuid4()), str(uuid.uuid4())
    with db.admin(url) as conn:
        db.make_account(conn, disabled, disabled=True)
        db.make_account(conn, fresh, must_change=True)

    with pytest.raises(psycopg.Error) as e:
        _gate(url, disabled, "/plans")
    assert e.value.sqlstate == "PGRST"
    assert json.loads(str(e.value.diag.message_primary))["code"] == "account_disabled"
    assert json.loads(e.value.diag.message_detail)["status"] == 403

    with pytest.raises(psycopg.Error) as e:
        _gate(url, fresh, "/plans")
    assert json.loads(str(e.value.diag.message_primary))["code"] == "password_change_required"
    _gate(url, fresh, "/accounts")  # may still read its own account
    _gate(url, A, "/plans")  # an active dietitian passes

    # And RLS agrees: neither reaches data directly.
    for who in (disabled, fresh):
        with db.as_user(url, who) as c:
            assert c.execute("select count(*) from plans").fetchone()[0] == 0
            with pytest.raises(psycopg.errors.InsufficientPrivilege):
                c.execute("insert into patients (full_name) values ('x')")


def test_storage_writes_only_under_own_folder(url):
    with db.as_user(url, A) as c:
        c.execute("insert into storage.objects (bucket_id, name) values ('recipe-images', %s)", (f"{A}/r1.jpg",))
    for name in (f"{B}/r1.jpg", "r1.jpg"):
        with db.as_user(url, A) as c, pytest.raises(psycopg.errors.InsufficientPrivilege):
            c.execute("insert into storage.objects (bucket_id, name) values ('recipe-images', %s)", (name,))


def test_assign_existing_data(url, a_rows):
    # Only the service role may run it.
    with db.as_user(url, A) as c, pytest.raises(psycopg.errors.InsufficientPrivilege):
        c.execute("select public.assign_existing_data(%s)", (A,))
    with db.admin(url) as conn:
        with pytest.raises(psycopg.errors.RaiseException):
            conn.execute("select public.assign_existing_data(%s)", (ADMIN,))  # not a dietitian
        counts = conn.execute("select public.assign_existing_data(%s)", (A,)).fetchone()[0]
        assert counts["plans"] == 1 and counts["foods_to_admin"] == 1 and counts["library_rows"] == 1
        again = conn.execute("select public.assign_existing_data(%s)", (A,)).fetchone()[0]
        assert again["plans"] == 0  # idempotent
        assert conn.execute("select owner_id from exchange_foods where name = 'خبز قديم'").fetchone()[0] == uuid.UUID(
            ADMIN
        )
    with db.as_user(url, A) as c:
        assert c.execute("select count(*) from plans where patient_name = 'قديم'").fetchone()[0] == 1
    with db.as_user(url, B) as c:
        assert c.execute("select count(*) from plans where patient_name = 'قديم'").fetchone()[0] == 0
