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


def fresh_db(before_migrations: str = "") -> str:
    """A new database with the schema applied. SQL in `before_migrations`
    runs after schema.sql and before the migrations (legacy rows)."""
    import psycopg

    admin = _admin_url()
    name = "t_" + uuid.uuid4().hex[:12]
    with psycopg.connect(admin, autocommit=True) as conn:
        conn.execute(f'create database "{name}"')
    url = _with_db(admin, name)
    schema = SCHEMA.read_text()
    with psycopg.connect(url, autocommit=True) as conn:
        conn.execute(STUB.read_text())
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
            conn.execute(m.read_text())
        # What Supabase grants the API roles on public tables.
        conn.execute(
            "grant all on all tables in schema public to anon, authenticated, service_role;"
            "grant all on all sequences in schema public to anon, authenticated, service_role;"
            "grant execute on all functions in schema public to anon, authenticated, service_role;"
        )
    return url


@contextlib.contextmanager
def as_user(url: str, user: str | None):
    """A transaction running as PostgREST would for this caller: role
    `authenticated` with the JWT sub set, or `anon` when user is None.
    Rolled back at the end."""
    import psycopg

    with psycopg.connect(url) as conn:
        with conn.transaction(force_rollback=True):
            role = "anon" if user is None else "authenticated"
            conn.execute(f"set local role {role}")
            conn.execute("select set_config('request.jwt.claim.sub', %s, true)", (user or "",))
            yield conn


def admin(url: str):
    import psycopg

    return psycopg.connect(url, autocommit=True)
