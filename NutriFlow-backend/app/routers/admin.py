"""Admin account actions that need the service-role key (Supabase Auth's
admin API): create a dietitian, disable / enable, reset the password.

Every route requires a signed-in admin (require_admin). The target must be
a dietitian account: admins are not managed here. Temporary passwords are
returned once, in the response body (Cache-Control: no-store), and never
logged.
"""

from __future__ import annotations

import contextlib
import re
import secrets
import string
import uuid

from fastapi import APIRouter, Depends, HTTPException
from pydantic import BaseModel, Field, field_validator

from .. import gotrue
from .. import supabase_rest as db
from ..accounts import Account, require_admin
from ..errors import api_error, database_error
from ..ratelimit import RateLimiter

router = APIRouter(prefix="/admin")
admin_limiter = RateLimiter(limit=30, window_s=60)

EMAIL = re.compile(r"^[^@\s]+@[^@\s]+\.[^@\s]+$")
# Digits in any script (Arabic-Indic too), spaces and the usual separators.
PHONE = re.compile(r"^[\d\s+\-().]{3,40}$")
_CONTROL = re.compile(r"[\x00-\x1f\x7f]")
# No look-alikes (0/O, 1/l/I), so a password read aloud or copied by hand
# survives.
_ALPHABET = "".join(c for c in string.ascii_letters + string.digits if c not in "0O1lI")
# Supabase Auth bans users by duration; ~100 years is "until enabled".
_BAN = "876000h"


def temporary_password(length: int = 14) -> str:
    while True:
        pw = "".join(secrets.choice(_ALPHABET) for _ in range(length))
        if any(c.isdigit() for c in pw) and any(c.isalpha() for c in pw) and len(set(pw)) >= 8:
            return pw


def _error(status: int, code: str, message: str) -> HTTPException:
    return api_error(status, code, message)


class NewDietitian(BaseModel):
    email: str = Field(max_length=254)
    full_name: str = Field(min_length=1, max_length=120)
    phone: str | None = Field(default=None, max_length=40)

    @field_validator("email")
    @classmethod
    def _email(cls, v: str) -> str:
        v = v.strip().lower()
        if not EMAIL.match(v):
            raise ValueError("not an email address")
        return v

    @field_validator("full_name")
    @classmethod
    def _name(cls, v: str) -> str:
        v = v.strip()
        if not v or _CONTROL.search(v):
            raise ValueError("empty or contains control characters")
        return v

    @field_validator("phone")
    @classmethod
    def _phone(cls, v: str | None) -> str | None:
        v = (v or "").strip()
        if not v:
            return None
        if not PHONE.match(v) or sum(c.isdigit() for c in v) < 3:
            raise ValueError("not a phone number")
        return v


PUBLIC_FIELDS = "id,email,full_name,phone,role,disabled,must_change_password,created_at"


async def _db(call):
    """Awaits a database call; a failure answers 502/503, never a 500."""
    try:
        return await call
    except db.SupabaseRestError as e:
        raise database_error(e) from None


async def _dietitian(account_id: str) -> str:
    """The canonical id of a dietitian account, or 404."""
    try:
        canonical = str(uuid.UUID(account_id))
    except ValueError:
        raise _error(404, "not_found", "الحساب غير موجود") from None
    row = await _db(db.select_one("accounts", {"id": f"eq.{canonical}", "select": PUBLIC_FIELDS}))
    if row is None or row.get("role") != "dietitian":
        raise _error(404, "not_found", "الحساب غير موجود")
    return canonical


def _auth_failed(e: gotrue.AuthError) -> HTTPException:
    if e.status == 409:
        return _error(409, "email_taken", "هذا البريد مسجّل لحساب آخر")
    return _error(502, "auth_unavailable", "خدمة الحسابات غير متاحة")


@router.post("/dietitians", status_code=201)
async def create_dietitian(body: NewDietitian, admin: Account = Depends(require_admin)) -> dict:
    admin_limiter.hit(admin.id)
    if await _db(db.select_one("accounts", {"email": f"eq.{body.email}", "select": "id"})):
        raise _error(409, "email_taken", "هذا البريد مسجّل لحساب آخر")
    password = temporary_password()
    try:
        user = await gotrue.admin_create_user(body.email, password)
    except gotrue.AuthError as e:
        raise _auth_failed(e) from None
    try:
        row = await db.insert(
            "accounts",
            {
                "id": user["id"],
                "email": body.email,
                "full_name": body.full_name,
                "phone": body.phone,
                "role": "dietitian",
                "must_change_password": True,
                "created_by": admin.id,
            },
        )
    except db.SupabaseRestError:
        # No half-made accounts: a sign-in user without an accounts row.
        with contextlib.suppress(gotrue.AuthError):
            await gotrue.admin_delete_user(user["id"])
        raise _error(502, "create_failed", "تعذّر إنشاء الحساب") from None
    return {"account": {k: row.get(k) for k in PUBLIC_FIELDS.split(",")}, "temporary_password": password}


@router.post("/dietitians/{account_id}/disable")
async def disable_dietitian(account_id: str, admin: Account = Depends(require_admin)) -> dict:
    admin_limiter.hit(admin.id)
    account_id = await _dietitian(account_id)
    # The flag first: the request gate refuses the account from the next
    # call on. The ban then stops its refresh token, ending its sessions.
    await _db(db.update("accounts", {"id": f"eq.{account_id}"}, {"disabled": True}))
    try:
        await gotrue.admin_update_user(account_id, ban_duration=_BAN)
    except gotrue.AuthError as e:
        raise _auth_failed(e) from None
    await _db(db.rpc("revoke_user_sessions", {"uid": account_id}))
    return {"ok": True}


@router.post("/dietitians/{account_id}/enable")
async def enable_dietitian(account_id: str, admin: Account = Depends(require_admin)) -> dict:
    admin_limiter.hit(admin.id)
    account_id = await _dietitian(account_id)
    try:
        await gotrue.admin_update_user(account_id, ban_duration="none")
    except gotrue.AuthError as e:
        raise _auth_failed(e) from None
    await _db(db.update("accounts", {"id": f"eq.{account_id}"}, {"disabled": False}))
    return {"ok": True}


@router.post("/dietitians/{account_id}/reset-password")
async def reset_password(account_id: str, admin: Account = Depends(require_admin)) -> dict:
    admin_limiter.hit(admin.id)
    account_id = await _dietitian(account_id)
    password = temporary_password()
    try:
        await gotrue.admin_update_user(account_id, password=password)
    except gotrue.AuthError as e:
        raise _auth_failed(e) from None
    await _db(db.update("accounts", {"id": f"eq.{account_id}"}, {"must_change_password": True}))
    # Sessions opened with the old password end now.
    await _db(db.rpc("revoke_user_sessions", {"uid": account_id}))
    return {"temporary_password": password}
