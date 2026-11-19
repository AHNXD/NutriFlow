"""Who is calling: the caller's Supabase token, checked with Supabase Auth,
then their `accounts` row (role, disabled, must_change_password).

Every refusal (401/403) is logged at warning level with its code and, once
known, the account id: never the token. `audit()` records account actions
in admin_audit (migration 20261119210000_admin_audit)."""

from __future__ import annotations

import logging
from dataclasses import dataclass

from fastapi import Depends, Header, HTTPException

from . import gotrue
from . import supabase_rest as db
from .access import bearer_token

logger = logging.getLogger(__name__)

# What audit() may record. Mirrors the CHECK on admin_audit.action.
AUDIT_ACTIONS = frozenset(
    {
        "dietitian_created",
        "dietitian_taken_over",
        "password_reset",
        "dietitian_disabled",
        "dietitian_enabled",
        "password_changed",
    }
)
# Never in an audit row's detail (the database refuses them too).
_SECRET_KEYS = (
    "password",
    "temporary_password",
    "new_password",
    "current_password",
    "token",
    "access_token",
    "refresh_token",
)


@dataclass(frozen=True)
class Account:
    id: str
    email: str
    full_name: str
    role: str
    disabled: bool
    must_change_password: bool

    @property
    def is_admin(self) -> bool:
        return self.role == "admin"


_ACCOUNT_FIELDS = "id,email,full_name,role,disabled,must_change_password"


def _account(row: dict) -> Account:
    """An accounts row as an Account. A row missing its role or flags is
    treated as the most restricted account (disabled, password change
    pending), never as a crash."""
    return Account(
        id=str(row.get("id") or ""),
        email=str(row.get("email") or ""),
        full_name=str(row.get("full_name") or ""),
        role=str(row.get("role") or ""),
        disabled=row.get("disabled") is not False,
        must_change_password=row.get("must_change_password") is not False,
    )


def _error(status: int, code: str, message: str, account_id: str | None = None) -> HTTPException:
    if status in (401, 403):
        logger.warning("access refused: %s %s (account %s)", status, code, account_id or "-")
    return HTTPException(status_code=status, detail={"code": code, "message": message})


def log_rate_limited(scope: str, account_id: str) -> None:
    """A 429 from one of the service's own limiters (no token, no body)."""
    logger.warning("access refused: 429 rate_limited on %s (account %s)", scope, account_id)


async def audit(actor: str, action: str, target: str | None, detail: dict | None = None) -> None:
    """Appends one row to admin_audit, after the action succeeded. [detail]
    holds ids and flags only: never a password or token. A failed write is
    logged (action and ids) and does not fail the request: the action
    itself already happened, and answering an error would invite a retry
    (another temporary password, say)."""
    if action not in AUDIT_ACTIONS:
        raise ValueError(f"unknown audit action {action}")
    detail = dict(detail or {})
    if any(k in detail for k in _SECRET_KEYS):
        raise ValueError("audit detail must not hold a password or token")
    try:
        await db.insert("admin_audit", {"actor": actor, "action": action, "target": target, "detail": detail})
    except db.SupabaseRestError as e:
        logger.error("audit: could not record %s on %s by %s (status %s)", action, target or "-", actor, e.status_code)


async def current_account(authorization: str | None = Header(default=None)) -> Account:
    token = bearer_token(authorization)
    if token is None:
        raise _error(401, "not_authenticated", "يلزم تسجيل الدخول")
    try:
        user = await gotrue.get_user(token)
    except gotrue.AuthError as e:
        if e.status == 401:
            raise _error(401, "not_authenticated", "انتهت الجلسة. سجّل الدخول من جديد") from None
        raise _error(502, "auth_unavailable", "خدمة الدخول غير متاحة") from None
    try:
        row = await db.select_one("accounts", {"id": f"eq.{user['id']}", "select": _ACCOUNT_FIELDS})
    except db.SupabaseRestError:
        raise _error(503, "accounts_unavailable", "تعذّر التحقق من الحساب. أعد المحاولة بعد قليل") from None
    if row is None:
        raise _error(403, "no_account", "هذا المستخدم ليس له حساب في التطبيق", user["id"])
    account = _account(row)
    if account.disabled:
        raise _error(403, "account_disabled", "هذا الحساب موقوف. تواصل مع المسؤول", account.id)
    return account


async def require_admin(account: Account = Depends(current_account)) -> Account:
    if not account.is_admin:
        raise _error(403, "admin_only", "هذه العملية للمسؤول فقط", account.id)
    if account.must_change_password:
        raise _error(403, "password_change_required", "غيّر كلمة المرور المؤقتة أولًا", account.id)
    return account
