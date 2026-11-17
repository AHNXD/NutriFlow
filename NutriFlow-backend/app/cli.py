"""Operator commands, run on the server against a dev/local project:

    ADMIN_EMAIL=... ADMIN_PASSWORD=... ADMIN_NAME=... python -m app.cli create-admin
    python -m app.cli assign-existing-data --dietitian-id <uuid>

Reads SUPABASE_URL / SUPABASE_SERVICE_ROLE_KEY like the service. Never
prints a password or key.
"""

from __future__ import annotations

import argparse
import asyncio
import os
import re
import sys
import uuid

from . import gotrue
from . import supabase_rest as db
from .config import get_settings

EMAIL = re.compile(r"^[^@\s]+@[^@\s]+\.[^@\s]+$")


class CliError(Exception):
    pass


def _env(name: str) -> str:
    value = os.environ.get(name, "").strip()
    if not value:
        raise CliError(f"{name} is not set")
    return value


async def create_admin() -> str:
    email = _env("ADMIN_EMAIL").lower()
    password = _env("ADMIN_PASSWORD")
    name = _env("ADMIN_NAME")
    if not EMAIL.match(email):
        raise CliError("ADMIN_EMAIL is not an email address")
    if not 12 <= len(password.encode()) <= 72:
        raise CliError("ADMIN_PASSWORD must be 12-72 bytes")
    existing = await db.select_one("accounts", {"email": f"eq.{email}", "select": "id,role"})
    if existing:
        raise CliError(f"an account with this email already exists (role {existing.get('role') or 'unknown'})")
    try:
        user = await gotrue.admin_create_user(email, password)
    except gotrue.AuthError as e:
        raise CliError("could not create the sign-in user" + (f": {e.detail}" if e.detail else "")) from None
    await db.insert(
        "accounts",
        {
            "id": user["id"],
            "email": email,
            "full_name": name,
            "role": "admin",
            # The operator chose this password; no forced change.
            "must_change_password": False,
        },
    )
    return user["id"]


async def assign_existing_data(dietitian_id: str) -> dict:
    try:
        uuid.UUID(dietitian_id)
    except ValueError:
        raise CliError("--dietitian-id is not a uuid") from None
    try:
        return await db.rpc("assign_existing_data", {"dietitian": dietitian_id})
    except db.SupabaseRestError as e:
        raise CliError(f"assign_existing_data failed ({e.status_code})") from None


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(prog="python -m app.cli")
    sub = parser.add_subparsers(dest="command", required=True)
    sub.add_parser("create-admin", help="create the first admin from ADMIN_EMAIL/ADMIN_PASSWORD/ADMIN_NAME")
    assign = sub.add_parser("assign-existing-data", help="give owner-less rows to their owners")
    assign.add_argument("--dietitian-id", required=True)
    args = parser.parse_args(argv)

    if not get_settings().is_configured:
        print("SUPABASE_URL and SUPABASE_SERVICE_ROLE_KEY must be set", file=sys.stderr)
        return 2
    try:
        if args.command == "create-admin":
            uid = asyncio.run(create_admin())
            print(f"admin created: {uid}")
        else:
            counts = asyncio.run(assign_existing_data(args.dietitian_id))
            if isinstance(counts, dict):
                print("assigned: " + ", ".join(f"{k}={v}" for k, v in counts.items()))
            else:
                print(f"assigned: {counts}")
    except CliError as e:
        print(f"error: {e}", file=sys.stderr)
        return 1
    except db.SupabaseRestError as e:
        print(f"error: the database refused or did not answer (status {e.status_code})", file=sys.stderr)
        return 1
    except gotrue.AuthError as e:
        print(f"error: Supabase Auth refused or did not answer (status {e.status})", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
