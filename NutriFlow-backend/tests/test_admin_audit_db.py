"""The audit trail (migration 20261119210000_admin_audit): subscriptions
and package changes recorded by the database itself, readable by admins
only, written by nobody else but the service, never changed afterwards."""

import json
import uuid

import pytest

psycopg = pytest.importorskip("psycopg", reason="database tests need psycopg and a local Postgres")

import db

pytestmark = pytest.mark.database

ADMIN = str(uuid.uuid4())
DIET = str(uuid.uuid4())


@pytest.fixture(scope="module")
def url():
    return db.fresh_db(accounts=((ADMIN, "admin"), (DIET, "dietitian")))


def _rows(url, action):
    with db.admin(url) as conn:
        return conn.execute(
            "select actor::text, target::text, detail from admin_audit where action = %s order by at", (action,)
        ).fetchall()


def test_activating_a_subscription_is_recorded(url):
    with db.as_user(url, ADMIN, commit=True) as c:
        pkg = c.execute(
            "insert into packages (name, duration_days, price) values ('شهري', 30, 25) returning id"
        ).fetchone()[0]
        sub = c.execute("select (activate_subscription(%s, %s)).id", (DIET, pkg)).fetchone()[0]
    rows = [r for r in _rows(url, "subscription_activated") if r[2].get("subscription_id") == str(sub)]
    assert len(rows) == 1
    actor, target, detail = rows[0]
    assert (actor, target) == (ADMIN, DIET)
    assert detail["package_id"] == str(pkg) and detail["package_name"] == "شهري"
    assert detail["ends_at"] and float(detail["price"]) == 25


def test_package_changes_are_recorded(url):
    with db.as_user(url, ADMIN, commit=True) as c:
        pkg = str(
            c.execute(
                "insert into packages (name, duration_days, price) values ('سنوي', 365, 200) returning id"
            ).fetchone()[0]
        )
        c.execute("update packages set price = 180, active = false where id = %s", (pkg,))
        c.execute("update packages set name = name where id = %s", (pkg,))  # no change: no row
        c.execute("select delete_package(%s)", (pkg,))
    created = [r for r in _rows(url, "package_created") if r[1] == pkg]
    updated = [r for r in _rows(url, "package_updated") if r[1] == pkg]
    deleted = [r for r in _rows(url, "package_deleted") if r[1] == pkg]
    assert len(created) == len(updated) == len(deleted) == 1
    assert created[0][0] == ADMIN and created[0][2]["name"] == "سنوي"
    assert updated[0][2] == {
        "before": {"price": 200, "active": True},
        "after": {"price": 180, "active": False},
    }
    assert deleted[0][2]["name"] == "سنوي"


def test_a_cancelled_subscription_is_recorded(url):
    with db.admin(url) as conn:
        sub = conn.execute("select id from subscriptions where dietitian_id = %s limit 1", (DIET,)).fetchone()[0]
        conn.execute("update subscriptions set status = 'cancelled' where id = %s", (sub,))
    rows = [r for r in _rows(url, "subscription_updated") if r[2]["subscription_id"] == str(sub)]
    assert len(rows) == 1 and rows[0][2]["after"]["status"] == "cancelled"


def test_only_admins_read_the_trail(url):
    with db.as_user(url, ADMIN) as c:
        assert c.execute("select count(*) from admin_audit").fetchone()[0] > 0
    with db.as_user(url, DIET) as c:
        assert c.execute("select count(*) from admin_audit").fetchone()[0] == 0
    with db.as_user(url, None) as c, pytest.raises(psycopg.errors.InsufficientPrivilege):
        c.execute("select count(*) from admin_audit")


@pytest.mark.parametrize("user", [ADMIN, DIET])
@pytest.mark.parametrize(
    "sql",
    [
        "insert into admin_audit (actor, action) values (auth.uid(), 'dietitian_enabled')",
        "update admin_audit set actor = null",
        "delete from admin_audit",
    ],
)
def test_signed_in_users_cannot_write_or_rewrite_it(url, user, sql):
    with db.as_user(url, user) as c, pytest.raises(psycopg.errors.InsufficientPrivilege):
        c.execute(sql)


def test_the_service_appends_and_cannot_rewrite(url):
    with psycopg.connect(url) as conn:
        conn.execute("set role service_role")
        conn.execute("insert into admin_audit (actor, action, target) values (%s, 'password_reset', %s)", (ADMIN, DIET))
        conn.commit()
        for sql in ("update admin_audit set actor = null", "delete from admin_audit"):
            conn.execute("set role service_role")
            with pytest.raises(psycopg.errors.InsufficientPrivilege):
                conn.execute(sql)
            conn.rollback()
    assert _rows(url, "password_reset")


@pytest.mark.parametrize("key", ["password", "temporary_password", "access_token", "refresh_token"])
def test_no_password_or_token_in_detail(url, key):
    with psycopg.connect(url) as conn:
        conn.execute("set role service_role")
        with pytest.raises(psycopg.errors.CheckViolation):
            conn.execute(
                "insert into admin_audit (actor, action, detail) values (%s, 'password_reset', %s)",
                (ADMIN, json.dumps({key: "x"})),
            )


def test_unknown_actions_are_refused(url):
    with psycopg.connect(url) as conn:
        conn.execute("set role service_role")
        with pytest.raises(psycopg.errors.CheckViolation):
            conn.execute("insert into admin_audit (action) values ('anything')")
