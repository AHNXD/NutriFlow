"""A throwaway Postgres for the schema and RLS tests.

Uses NUTRIFLOW_TEST_DATABASE_URL when set (a local/dev server only), else
an embedded server from `pgserver` in a temp directory. Each `fresh_db()`
creates a new database, applies the Supabase stub, `supabase/schema.sql`
and then `supabase/migrations/*.sql` in name order.
"""

from __future__ import annotations

import contextlib
import os
import tempfile
import uuid
from pathlib import Path

REPO = Path(__file__).resolve().parents[2]
SCHEMA = REPO / "supabase" / "schema.sql"
MIGRATIONS = sorted((REPO / "supabase" / "migrations").glob("*.sql"))
STUB = Path(__file__).with_name("supabase_stub.sql")

_server = None


def available() -> str | None:
    """Why the database tests cannot run, or None if they can."""
    try:
        import psycopg  # noqa: F401
    except ImportError:
        return "psycopg is not installed"
    if os.environ.get("NUTRIFLOW_TEST_DATABASE_URL"):
        return None
    try:
        import pgserver  # noqa: F401
    except ImportError:
        return "no local Postgres: install pgserver or set NUTRIFLOW_TEST_DATABASE_URL"
    return None


def _admin_url() -> str:
    global _server
    url = os.environ.get("NUTRIFLOW_TEST_DATABASE_URL")
    if url:
        return url
    import pgserver

    if _server is None:
        _server = pgserver.get_server(tempfile.mkdtemp(prefix="nutriflow-pg-"), cleanup_mode="delete")
    return _server.get_uri()


def _with_db(url: str, name: str) -> str:
    """The same server URL with a different database (path) — the query
    string (e.g. a unix-socket `host=`) is kept as is."""
    from urllib.parse import urlsplit, urlunsplit

    parts = urlsplit(url)
    return urlunsplit(parts._replace(path="/" + name))


def fresh_db(before_migrations: str = "", accounts: tuple = (), *, seed_before: str = "", seed: str = "") -> str:
    """A new database with the schema applied. SQL in `before_migrations`
    runs after schema.sql and before the migrations (legacy rows).
    `seed` runs just before the migration file named `seed_before` (rows
    as an older database held them, using tables earlier migrations made).
    `accounts` is (id, role) pairs created afterwards as active accounts
    (password already changed)."""
    if seed_before and seed_before not in {m.name for m in MIGRATIONS}:
        raise ValueError(f"no migration named {seed_before}")
    import psycopg

    admin = _admin_url()
    name = "t_" + uuid.uuid4().hex[:12]
    with psycopg.connect(admin, autocommit=True) as conn:
        conn.execute(f'create database "{name}"')
    url = _with_db(admin, name)
    schema = SCHEMA.read_text()
    with psycopg.connect(url, autocommit=True) as conn:
        conn.execute(STUB.read_text())
        # What Supabase grants the API roles: default privileges, applied
        # as objects are created — so a migration's own REVOKE sticks.
        conn.execute(
            "alter default privileges in schema public grant all on tables to anon, authenticated, service_role;"
            "alter default privileges in schema public grant all on sequences to anon, authenticated, service_role;"
            "alter default privileges in schema public grant execute on functions to anon, authenticated, service_role;"
        )
        # Supabase ships pgcrypto; a bare embedded server may not. The
        # schema only needs gen_random_uuid(), built in since Postgres 13,
        # so the extension line is dropped only where it cannot load.
        try:
            conn.execute("create extension if not exists pgcrypto")
        except psycopg.errors.FeatureNotSupported:
            schema = schema.replace("create extension if not exists pgcrypto;", "")
        conn.execute(schema)
        if before_migrations:
            conn.execute(before_migrations)
        for m in MIGRATIONS:
            if seed and m.name == seed_before:
                conn.execute(seed)
            conn.execute(m.read_text())

        for uid, role in accounts:
            make_account(conn, uid, role)
    return url


def make_account(
    conn,
    uid: str,
    role: str = "dietitian",
    *,
    must_change: bool = False,
    disabled: bool = False,
    subscribed: bool = True,
    full_name: str | None = None,
    email: str | None = None,
):
    """Creates an auth user and its accounts row (as the service would)."""
    email = email or f"{uid[:8]}@test.local"
    conn.execute("insert into auth.users (id, email) values (%s, %s)", (uid, email))
    conn.execute(
        "insert into accounts (id, email, full_name, role, must_change_password, disabled)"
        " values (%s, %s, %s, %s, %s, %s)",
        (uid, email, full_name or f"user {uid[:4]}", role, must_change, disabled),
    )
    # Step 3 adds subscriptions; give dietitians an active one when the
    # table exists so ownership tests are about ownership.
    has_subs = conn.execute("select to_regclass('public.subscriptions') is not null").fetchone()[0]
    if has_subs and role == "dietitian" and subscribed:
        give_subscription(conn, uid)


def give_subscription(conn, uid: str, days: int = 30, starts_days_ago: int = 1):
    pkg = conn.execute(
        "insert into packages (name, duration_days, price) values ('test', %s, 0) returning id", (days,)
    ).fetchone()[0]
    conn.execute(
        "insert into subscriptions (dietitian_id, package_id, starts_at, ends_at, status)"
        " values (%s, %s, now() - make_interval(days => %s), now() - make_interval(days => %s) + make_interval(days => %s), 'active')",
        (uid, pkg, starts_days_ago, starts_days_ago, days),
    )


@contextlib.contextmanager
def as_user(url: str, user: str | None, *, commit: bool = False):
    """A transaction running as PostgREST would for this caller: role
    `authenticated` with the JWT sub set, or `anon` when user is None.
    Rolled back at the end unless `commit`."""
    import psycopg

    with psycopg.connect(url) as conn, conn.transaction(force_rollback=not commit):
        role = "anon" if user is None else "authenticated"
        conn.execute(f"set local role {role}")
        conn.execute("select set_config('request.jwt.claim.sub', %s, true)", (user or "",))
        yield conn


def admin(url: str):
    import psycopg

    return psycopg.connect(url, autocommit=True)
