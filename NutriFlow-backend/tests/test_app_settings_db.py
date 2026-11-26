"""App settings (migration 20261120120000_app_settings): one row, read and
updated by the admin only, read by the PDF service (service role), each
field checked, every change audited with a before/after diff."""

import contextlib
import uuid

import pytest

psycopg = pytest.importorskip("psycopg", reason="database tests need psycopg and a local Postgres")

import db

pytestmark = pytest.mark.database

ADMIN = str(uuid.uuid4())
DIET = str(uuid.uuid4())
LAPSED = str(uuid.uuid4())

COLUMNS = "support_phone, support_email, support_website"


@pytest.fixture(scope="module")
def url():
    u = db.fresh_db(accounts=((ADMIN, "admin"), (DIET, "dietitian")))
    with db.admin(u) as conn:
        db.make_account(conn, LAPSED, subscribed=False)
    return u


@contextlib.contextmanager
def as_service(url):
    """The PDF service: the service_role key (bypasses RLS)."""
    with psycopg.connect(url) as conn, conn.transaction(force_rollback=True):
        conn.execute("set local role service_role")
        yield conn


def _settings(url):
    with db.admin(url) as conn:
        return conn.execute(f"select {COLUMNS} from app_settings").fetchall()


# ----------------------------------------------------------------- one row


def test_the_row_is_seeded_empty():
    u = db.fresh_db()
    assert _settings(u) == [(None, None, None)]


def test_a_second_row_is_refused(url):
    with db.admin(url) as conn:
        with pytest.raises(psycopg.errors.CheckViolation):
            conn.execute("insert into app_settings (id) values (false)")
        with pytest.raises(psycopg.errors.UniqueViolation):
            conn.execute("insert into app_settings (id) values (true)")
        with pytest.raises(psycopg.errors.NotNullViolation):
            conn.execute("insert into app_settings (id) values (null)")
    assert len(_settings(url)) == 1


# --------------------------------------------------------------- the admin


def test_the_admin_reads_and_updates(url):
    with db.as_user(url, ADMIN) as c:
        assert c.execute(f"select {COLUMNS} from app_settings").fetchall() == [(None, None, None)]
        row = c.execute(
            "update app_settings set support_phone = %s, support_email = %s, support_website = %s"
            f" where id returning {COLUMNS}, updated_by::text",
            ("+966 11 234 5678", "help@nutriflow.test", "https://nutriflow.test/help"),
        ).fetchone()
    assert row == ("+966 11 234 5678", "help@nutriflow.test", "https://nutriflow.test/help", ADMIN)


def test_updated_by_is_always_the_caller(url):
    with db.as_user(url, ADMIN) as c:
        forged = str(uuid.uuid4())
        got = c.execute("update app_settings set updated_by = %s returning updated_by::text", (forged,)).fetchone()
    assert got == (ADMIN,)


def test_clearing_a_field_stores_null(url):
    with db.as_user(url, ADMIN) as c:
        c.execute("update app_settings set support_phone = '+966 5'")
        row = c.execute(f"update app_settings set support_phone = null returning {COLUMNS}").fetchone()
    assert row == (None, None, None)


def test_the_admin_cannot_insert_or_delete(url):
    with db.as_user(url, ADMIN) as c, pytest.raises(psycopg.errors.InsufficientPrivilege):
        c.execute("insert into app_settings (id) values (true) on conflict do nothing")
    with db.as_user(url, ADMIN) as c, pytest.raises(psycopg.errors.InsufficientPrivilege):
        c.execute("delete from app_settings")
    assert len(_settings(url)) == 1


# ----------------------------------------------------- everybody else


@pytest.mark.parametrize("who", ["DIET", "LAPSED"])
def test_a_dietitian_reads_nothing_and_cannot_write(url, who):
    me = {"DIET": DIET, "LAPSED": LAPSED}[who]
    before = _settings(url)
    with db.as_user(url, me) as c:
        assert c.execute("select count(*) from app_settings").fetchone()[0] == 0
        assert c.execute("update app_settings set support_phone = '+1 555 0100'").rowcount == 0
    with db.as_user(url, me) as c, pytest.raises(psycopg.errors.InsufficientPrivilege):
        c.execute("insert into app_settings (id) values (true) on conflict do nothing")
    with db.as_user(url, me) as c, pytest.raises(psycopg.errors.InsufficientPrivilege):
        c.execute("delete from app_settings")
    assert _settings(url) == before


@pytest.mark.parametrize(
    "sql",
    [
        "select * from app_settings",
        "update app_settings set support_phone = '+1 555 0100'",
        "insert into app_settings (id) values (true) on conflict do nothing",
        "delete from app_settings",
    ],
)
def test_anon_reaches_nothing(url, sql):
    with db.as_user(url, None) as c, pytest.raises(psycopg.errors.InsufficientPrivilege):
        c.execute(sql)


def test_the_service_reads_it(url):
    with db.admin(url) as conn:
        conn.execute("update app_settings set support_phone = '+966 7'")
    try:
        with as_service(url) as c:
            assert c.execute(f"select {COLUMNS} from app_settings").fetchall() == [("+966 7", None, None)]
            # Read only: nothing in the service writes the settings.
            with pytest.raises(psycopg.errors.InsufficientPrivilege):
                c.execute("update app_settings set support_phone = null")
    finally:
        with db.admin(url) as conn:
            conn.execute("update app_settings set support_phone = null")


# -------------------------------------------------------------- the rules


@pytest.mark.parametrize(
    "column, value",
    [
        ("support_phone", "12"),
        ("support_phone", "1" * 41),
        ("support_phone", "+966 5x"),
        ("support_phone", "966\n55"),
        ("support_phone", ""),
        ("support_email", "no-at-sign"),
        ("support_email", "a b@c.d"),
        ("support_email", "a@b"),
        ("support_email", "x" * 110 + "@example.com"),
        ("support_email", ""),
        ("support_website", "nutriflow.test"),
        ("support_website", "ftp://nutriflow.test"),
        ("support_website", "javascript:alert(1)"),
        ("support_website", "https://a b.test"),
        ("support_website", "https://" + "x" * 113),
        ("support_website", ""),
    ],
)
def test_a_bad_value_is_refused(url, column, value):
    with db.as_user(url, ADMIN) as c, pytest.raises(psycopg.errors.CheckViolation):
        c.execute(f"update app_settings set {column} = %s", (value,))


@pytest.mark.parametrize(
    "column, value",
    [
        ("support_phone", "+966 (11) 234-5678"),
        ("support_phone", "123"),
        ("support_phone", "1" * 40),
        ("support_email", "x" * 108 + "@example.com"),
        ("support_website", "http://nutriflow.test"),
        ("support_website", "HTTPS://nutriflow.test/a?b=c"),
        ("support_website", "https://" + "x" * 112),
    ],
)
def test_ordinary_values_fit(url, column, value):
    with db.as_user(url, ADMIN) as c:
        assert c.execute(f"update app_settings set {column} = %s", (value,)).rowcount == 1


# -------------------------------------------------------------------- audit


def test_a_change_is_audited_with_a_diff(url):
    with db.as_user(url, ADMIN, commit=True) as c:
        c.execute("update app_settings set support_phone = '+966 1', support_website = 'https://a.test'")
        c.execute("update app_settings set support_phone = support_phone")  # no change: no row
        c.execute("update app_settings set support_phone = '+966 2', support_website = null")
    with db.admin(url) as conn:
        rows = conn.execute(
            "select actor::text, target, detail from admin_audit"
            " where action = 'app_settings_updated' and actor is not null order by at, id"
        ).fetchall()
        conn.execute("update app_settings set support_phone = null")  # an operator: no actor
        last = conn.execute(
            "select actor, detail from admin_audit where action = 'app_settings_updated'"
            " and detail -> 'support_phone' ->> 'before' = '+966 2' and actor is null"
        ).fetchall()
    assert len(rows) == 2
    assert {(a, t) for a, t, _ in rows} == {(ADMIN, None)}
    assert sorted((r[2] for r in rows), key=lambda d: d["support_phone"]["after"]) == [
        {
            "support_phone": {"before": None, "after": "+966 1"},
            "support_website": {"before": None, "after": "https://a.test"},
        },
        {
            "support_phone": {"before": "+966 1", "after": "+966 2"},
            "support_website": {"before": "https://a.test", "after": None},
        },
    ]
    assert last == [(None, {"support_phone": {"before": "+966 2", "after": None}})]


def test_the_admin_reads_the_audit_rows(url):
    with db.as_user(url, ADMIN) as c:
        c.execute("select count(*) from admin_audit where action = 'app_settings_updated'")
    with db.as_user(url, DIET) as c:
        n = c.execute("select count(*) from admin_audit where action = 'app_settings_updated'").fetchone()[0]
    assert n == 0
