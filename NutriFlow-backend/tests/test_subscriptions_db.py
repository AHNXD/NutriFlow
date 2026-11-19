"""Packages and subscriptions: admin-only activation, renewal from the
current end, server-side enforcement when a subscription lapses, history."""

import json
import uuid

import pytest

psycopg = pytest.importorskip("psycopg", reason="database tests need psycopg and a local Postgres")

import db

pytestmark = pytest.mark.database

ADMIN = str(uuid.uuid4())
A = str(uuid.uuid4())  # subscribed (by the harness)
B = str(uuid.uuid4())  # subscribed
X = str(uuid.uuid4())  # never subscribed


@pytest.fixture(scope="module")
def url():
    u = db.fresh_db(accounts=((ADMIN, "admin"), (A, "dietitian"), (B, "dietitian")))
    with db.admin(u) as conn:
        conn.execute("update accounts set full_name = 'مسؤول', phone = '+961 1 000' where id = %s", (ADMIN,))
        db.make_account(conn, X, subscribed=False, full_name="سارة خوري", email="sara@clinic.io")
    return u


def package(url, days=30, active=True, name="شهري"):
    with db.as_user(url, ADMIN, commit=True) as c:
        return str(
            c.execute(
                "insert into packages (name, duration_days, price, active) values (%s, %s, 25, %s) returning id",
                (name, days, active),
            ).fetchone()[0]
        )


def activate(url, who, dietitian, pkg):
    with db.as_user(url, who, commit=True) as c:
        return c.execute(
            "select starts_at, ends_at, activated_by, package_name from public.activate_subscription(%s, %s)",
            (dietitian, pkg),
        ).fetchone()


def gate(url, who, path):
    with db.as_user(url, who) as c:
        c.execute("select set_config('request.path', %s, true)", (path,))
        c.execute("select public.check_request()")


def test_packages_are_read_by_all_written_by_admins(url):
    pkg = package(url)
    with db.as_user(url, A) as c:
        assert c.execute("select count(*) from packages where id = %s", (pkg,)).fetchone()[0] == 1
        with pytest.raises(psycopg.errors.InsufficientPrivilege):
            c.execute("insert into packages (name, duration_days) values ('x', 1)")
    with db.as_user(url, A) as c:
        assert c.execute("update packages set price = 0 where id = %s", (pkg,)).rowcount == 0
        assert c.execute("delete from packages where id = %s", (pkg,)).rowcount == 0
    with db.as_user(url, None) as c:
        assert c.execute("select count(*) from packages").fetchone()[0] == 0
    with db.as_user(url, ADMIN) as c:
        assert c.execute("update packages set price = 30 where id = %s", (pkg,)).rowcount == 1


def test_package_fields_are_validated(url):
    for bad in ("('', 30, 1, 'USD')", "('x', 0, 1, 'USD')", "('x', 30, -1, 'USD')", "('x', 30, 1, 'usd')"):
        with db.as_user(url, ADMIN) as c, pytest.raises(psycopg.errors.CheckViolation):
            c.execute(f"insert into packages (name, duration_days, price, currency) values {bad}")
    with db.as_user(url, ADMIN) as c:
        feats = c.execute("insert into packages (name, duration_days) values ('f', 7) returning features").fetchone()[0]
    assert feats == ["all"]


def test_only_an_admin_activates(url):
    pkg = package(url)
    for who in (A, X, None):
        with pytest.raises(psycopg.Error):
            activate(url, who, X, pkg)
    with db.as_user(url, A) as c, pytest.raises(psycopg.errors.InsufficientPrivilege):
        c.execute(
            "insert into subscriptions (dietitian_id, package_id, starts_at, ends_at) values (%s, %s, now(), now() + interval '1 day')",
            (A, pkg),
        )


def test_activation_and_renewal(url):
    pkg = package(url, days=30)
    other = str(uuid.uuid4())
    with db.admin(url) as conn:
        db.make_account(conn, other, subscribed=False)
    with db.admin(url) as conn:
        now = conn.execute("select now()").fetchone()[0]
    s1 = activate(url, ADMIN, other, pkg)
    assert abs((s1[0] - now).total_seconds()) < 60  # starts now
    assert (s1[1] - s1[0]).days == 30
    assert str(s1[2]) == ADMIN and s1[3] == "شهري"
    s2 = activate(url, ADMIN, other, pkg)  # renew while running
    assert s2[0] == s1[1], "renewal starts at the current end"
    assert (s2[1] - s1[0]).days == 60


def test_renewal_after_expiry_starts_now(url):
    lapsed = str(uuid.uuid4())
    with db.admin(url) as conn:
        db.make_account(conn, lapsed, subscribed=False)
        db.give_subscription(conn, lapsed, days=10, starts_days_ago=20)  # ended 10 days ago
        now = conn.execute("select now()").fetchone()[0]
    s = activate(url, ADMIN, lapsed, package(url))
    assert abs((s[0] - now).total_seconds()) < 60


def test_inactive_packages_and_non_dietitians_are_refused(url):
    with pytest.raises(psycopg.Error):
        activate(url, ADMIN, X, package(url, active=False))
    with pytest.raises(psycopg.Error):
        activate(url, ADMIN, ADMIN, package(url))


def test_a_used_package_cannot_be_deleted(url):
    used, unused = package(url), package(url)
    lapsed = str(uuid.uuid4())
    with db.admin(url) as conn:
        db.make_account(conn, lapsed, subscribed=False)
    activate(url, ADMIN, lapsed, used)
    with db.as_user(url, ADMIN) as c, pytest.raises(psycopg.Error) as e:
        c.execute("select public.delete_package(%s)", (used,))
    assert "package_in_use" in str(e.value)
    with db.as_user(url, ADMIN) as c, pytest.raises(psycopg.errors.ForeignKeyViolation):
        c.execute("delete from packages where id = %s", (used,))
    with db.as_user(url, ADMIN) as c:
        c.execute("select public.delete_package(%s)", (unused,))
        assert c.execute("select count(*) from packages where id = %s", (unused,)).fetchone()[0] == 0
    with db.as_user(url, A) as c, pytest.raises(psycopg.Error):
        c.execute("select public.delete_package(%s)", (used,))


def test_without_a_subscription_data_is_refused_but_kept(url):
    lapsed = str(uuid.uuid4())
    with db.admin(url) as conn:
        db.make_account(conn, lapsed)  # subscribed
    with db.as_user(url, lapsed, commit=True) as c:
        plan = c.execute("insert into plans (patient_name, dietitian_name) values ('م', 'د') returning id").fetchone()[
            0
        ]
    with db.admin(url) as conn:  # the clinic profile is the admin's to write
        conn.execute("insert into dietitian_profile (name, owner_id) values ('عيادتي', %s)", (lapsed,))
    with db.admin(url) as conn:  # the subscription runs out
        conn.execute(
            "update subscriptions set ends_at = now() - interval '1 minute' where dietitian_id = %s", (lapsed,)
        )

    with pytest.raises(psycopg.Error) as e:
        gate(url, lapsed, "/plans")
    assert e.value.sqlstate == "PGRST"
    assert json.loads(str(e.value.diag.message_primary))["code"] == "subscription_expired"
    assert json.loads(e.value.diag.message_detail)["status"] == 402
    for path in ("/rpc/search_foods", "/patients", "/exchange_foods", "/rpc/apply_meal_order_to_all_days"):
        with pytest.raises(psycopg.Error):
            gate(url, lapsed, path)
    for path in ("/accounts", "/subscriptions", "/packages", "/dietitian_profile", "/rpc/my_status"):
        gate(url, lapsed, path)

    with db.as_user(url, lapsed) as c, pytest.raises(psycopg.errors.InsufficientPrivilege):
        c.execute("insert into plans (patient_name, dietitian_name) values ('x', 'y')")
    with db.as_user(url, lapsed) as c:  # RLS agrees
        assert c.execute("select count(*) from plans").fetchone()[0] == 0
        assert c.execute("select count(*) from dietitian_profile").fetchone()[0] == 1
        status = c.execute("select public.my_status()").fetchone()[0]
    assert status["active"] is False and status["days_left"] == 0
    assert status["admin_contact"] == {"name": "مسؤول", "email": f"{ADMIN[:8]}@test.local", "phone": "+961 1 000"}
    with db.admin(url) as conn:
        assert conn.execute("select count(*) from plans where id = %s", (plan,)).fetchone()[0] == 1

    activate(url, ADMIN, lapsed, package(url))  # renewed: back to work
    gate(url, lapsed, "/plans")
    with db.as_user(url, lapsed) as c:
        assert c.execute("select count(*) from plans").fetchone()[0] == 1


def test_admins_are_not_subscription_gated(url):
    gate(url, ADMIN, "/packages")
    gate(url, ADMIN, "/rpc/admin_dietitians")
    with db.as_user(url, ADMIN) as c:
        assert c.execute("select public.my_status()").fetchone()[0]["active"] is True


def test_history_is_kept_and_private(url):
    pkg = package(url)
    activate(url, ADMIN, B, pkg)
    activate(url, ADMIN, B, pkg)
    with db.as_user(url, B) as c:
        mine = c.execute("select count(*), bool_and(dietitian_id = %s) from subscriptions", (B,)).fetchone()
    assert mine[0] >= 3 and mine[1]
    with db.as_user(url, A) as c:
        assert c.execute("select count(*) from subscriptions where dietitian_id = %s", (B,)).fetchone()[0] == 0
        assert c.execute("update subscriptions set ends_at = now() + interval '1 year'").rowcount == 0
        assert c.execute("delete from subscriptions").rowcount == 0
    with db.as_user(url, ADMIN) as c:
        assert c.execute("select count(*) from subscriptions where dietitian_id = %s", (B,)).fetchone()[0] >= 3
        assert c.execute("delete from subscriptions").rowcount == 0  # history is never deleted


def test_my_status_while_running(url):
    with db.as_user(url, A) as c:
        s = c.execute("select public.my_status()").fetchone()[0]
    assert s["active"] is True and s["role"] == "dietitian" and 28 <= s["days_left"] <= 30


def test_admin_dietitian_list_and_overview(url):
    expiring = str(uuid.uuid4())
    with db.admin(url) as conn:
        db.make_account(conn, expiring, subscribed=False, full_name="ريم")
        db.give_subscription(conn, expiring, days=5, starts_days_ago=1)  # 4 days left
    with db.as_user(url, ADMIN) as c:
        rows = c.execute("select full_name, status, days_left, total from public.admin_dietitians('سارة')").fetchall()
        assert [(r[0], r[1], r[2]) for r in rows] == [("سارة خوري", "none", 0)]
        rows = c.execute("select full_name, status, days_left from public.admin_dietitians('sara@')").fetchall()
        assert [r[0] for r in rows] == ["سارة خوري"]
        rows = c.execute("select full_name, status, days_left from public.admin_dietitians('ريم')").fetchall()
        assert rows[0][1] == "expiring" and rows[0][2] == 4
        only = c.execute("select count(*) from public.admin_dietitians('', 'expiring')").fetchone()[0]
        assert only >= 1
        page = c.execute("select count(*), max(total) from public.admin_dietitians('', null, 0, 2)").fetchone()
        assert page[0] == 2 and page[1] > 2
        overview = c.execute("select public.admin_overview()").fetchone()[0]
    assert overview["expiring"] >= 1 and overview["never"] >= 1 and overview["active"] >= 3
    for who in (A, None):
        with db.as_user(url, who) as c, pytest.raises(psycopg.Error):
            c.execute("select * from public.admin_dietitians()")
        with db.as_user(url, who) as c, pytest.raises(psycopg.Error):
            c.execute("select public.admin_overview()")
    with db.as_user(url, A) as c, pytest.raises(psycopg.Error):
        c.execute("select * from public.dietitian_standing()")
