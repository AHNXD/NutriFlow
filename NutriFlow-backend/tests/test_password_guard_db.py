"""Passwords change through the service only (migration
20261119200000_password_guard): Supabase Auth writes auth.users as
`supabase_auth_admin` both for the admin API the service calls and for a
signed-in user's own PUT /auth/v1/user, so only a fresh ticket issued by
the service lets a new hash in."""

import uuid

import pytest

psycopg = pytest.importorskip("psycopg", reason="database tests need psycopg and a local Postgres")

import db

pytestmark = pytest.mark.database

# Hashes as Auth (Go bcrypt, default cost 10) writes them.
OLD = "$2a$10$" + "o" * 53
NEW = "$2a$10$" + "n" * 53


@pytest.fixture(scope="module")
def url():
    return db.fresh_db()


def _store(url, uid, value):
    """Puts a hash in place as the test's setup (with a ticket, as the
    guard wants), leaving no ticket behind."""
    with db.admin(url) as conn:
        conn.execute(
            "insert into password_change_tickets values (%s, now() + interval '1 minute')"
            " on conflict (user_id) do nothing",
            (uid,),
        )
        conn.execute("update auth.users set encrypted_password = %s where id = %s", (value, uid))
        conn.execute("delete from password_change_tickets where user_id = %s", (uid,))


@pytest.fixture
def user(url):
    uid = str(uuid.uuid4())
    with db.admin(url) as conn:
        db.make_account(conn, uid)
    _store(url, uid, OLD)
    return uid


def _hash(url, uid):
    with db.admin(url) as conn:
        return conn.execute("select encrypted_password from auth.users where id = %s", (uid,)).fetchone()[0]


def _tickets(url, uid):
    with db.admin(url) as conn:
        return conn.execute("select count(*) from password_change_tickets where user_id = %s", (uid,)).fetchone()[0]


def _as_auth(url, sql, args):
    """One statement as Supabase Auth runs it: its own role, its own
    search_path, committed on success."""
    with psycopg.connect(url) as conn:
        conn.execute("set role supabase_auth_admin")
        conn.execute("set search_path = auth")
        conn.execute(sql, args)
        conn.commit()


def _service(url, fn, uid):
    """An RPC as the service (service role through PostgREST)."""
    with psycopg.connect(url) as conn:
        conn.execute("set role service_role")
        conn.execute(f"select public.{fn}(%s)", (uid,))
        conn.commit()


def _set_password(url, uid, value=NEW):
    _as_auth(url, "update users set encrypted_password = %s where id = %s", (value, uid))


def test_a_change_without_a_ticket_is_refused(url, user):
    # What PUT /auth/v1/user with a (stolen) access token comes down to.
    with pytest.raises(psycopg.errors.InsufficientPrivilege):
        _set_password(url, user)
    assert _hash(url, user) == OLD


def test_a_fresh_ticket_lets_one_change_through_and_is_used_up(url, user):
    _service(url, "allow_password_change", user)
    _set_password(url, user)
    assert _hash(url, user) == NEW
    assert _tickets(url, user) == 0
    # The same ticket does not work twice.
    with pytest.raises(psycopg.errors.InsufficientPrivilege):
        _set_password(url, user, OLD)
    assert _hash(url, user) == NEW


def test_an_expired_ticket_is_refused(url, user):
    _service(url, "allow_password_change", user)
    with db.admin(url) as conn:
        conn.execute(
            "update password_change_tickets set expires_at = clock_timestamp() - interval '1 second'"
            " where user_id = %s",
            (user,),
        )
    with pytest.raises(psycopg.errors.InsufficientPrivilege):
        _set_password(url, user)
    assert _hash(url, user) == OLD


def test_a_ticket_is_for_one_user_only(url, user):
    other = str(uuid.uuid4())
    with db.admin(url) as conn:
        db.make_account(conn, other)
    _service(url, "allow_password_change", other)
    with pytest.raises(psycopg.errors.InsufficientPrivilege):
        _set_password(url, user)
    assert _hash(url, user) == OLD


def test_a_withdrawn_ticket_is_gone(url, user):
    _service(url, "allow_password_change", user)
    _service(url, "cancel_password_change", user)
    with pytest.raises(psycopg.errors.InsufficientPrivilege):
        _set_password(url, user)


def test_a_first_password_for_a_user_without_one_needs_a_ticket_too(url):
    uid = str(uuid.uuid4())
    with db.admin(url) as conn:
        db.make_account(conn, uid)
    with pytest.raises(psycopg.errors.InsufficientPrivilege):
        _set_password(url, uid)


def test_auth_flows_that_keep_the_password_still_work(url, user):
    # Sign-in, email confirmation, a full-row write that repeats the hash.
    _as_auth(url, "update users set last_sign_in_at = now(), email_confirmed_at = now() where id = %s", (user,))
    _as_auth(url, "update users set encrypted_password = encrypted_password, email = email where id = %s", (user,))
    # Removing a password (Auth's soft delete) lets nobody in.
    _as_auth(url, "update users set encrypted_password = '' where id = %s", (user,))
    assert _hash(url, user) == ""


@pytest.mark.parametrize(
    "stored,rehashed",
    [
        ("$2a$12$" + "h" * 53, NEW),  # a cost Auth upgrades at sign-in
        (OLD, '{"key_id":"k1","alg":"aes-gcm-hkdf","nonce":"n","data":"d"}'),  # hash encryption at rest
    ],
)
def test_auth_re_hashing_at_sign_in_does_not_fail_the_sign_in(url, user, stored, rehashed):
    _store(url, user, stored)
    _set_password(url, user, rehashed)  # no ticket: no error ...
    assert _hash(url, user) == stored  # ... and the stored (working) hash stays


def test_only_the_service_issues_tickets(url, user):
    for role in ("anon", "authenticated"):
        with psycopg.connect(url) as conn:
            conn.execute(f"set role {role}")
            conn.execute("select set_config('request.jwt.claim.sub', %s, false)", (user,))
            with pytest.raises(psycopg.errors.InsufficientPrivilege):
                conn.execute("select public.allow_password_change(%s)", (user,))
        with psycopg.connect(url) as conn:
            conn.execute(f"set role {role}")
            with pytest.raises(psycopg.errors.InsufficientPrivilege):
                conn.execute("select * from password_change_tickets")
            conn.rollback()
            conn.execute(f"set role {role}")
            with pytest.raises(psycopg.errors.InsufficientPrivilege):
                conn.execute("insert into password_change_tickets values (%s, now() + interval '1 day')", (user,))
    assert _tickets(url, user) == 0


def test_creating_a_user_with_a_password_needs_no_ticket(url):
    # POST /admin/users (the admin create) and sign-up are INSERTs.
    uid = str(uuid.uuid4())
    _as_auth(url, "insert into users (id, email, encrypted_password) values (%s, 'n@x.io', %s)", (uid, NEW))
    assert _hash(url, uid) == NEW
