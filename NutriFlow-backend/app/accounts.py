"""Who is calling: the caller's Supabase token, checked with Supabase Auth,
then their `accounts` row (role, disabled, must_change_password)."""

from __future__ import annotations

from dataclasses import dataclass

from fastapi import Depends, Header, HTTPException

from . import gotrue
from . import supabase_rest as db
from .access import bearer_token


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


def _error(status: int, code: str, message: str) -> HTTPException:
    return HTTPException(status_code=status, detail={"code": code, "message": message})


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
    row = await db.select_one("accounts", {"id": f"eq.{user['id']}", "select": "*"})
    if row is None:
        raise _error(403, "no_account", "هذا المستخدم ليس له حساب في التطبيق")
    account = Account(
        id=row["id"],
        email=row["email"],
        full_name=row["full_name"],
        role=row["role"],
        disabled=row["disabled"],
        must_change_password=row["must_change_password"],
    )
    if account.disabled:
        raise _error(403, "account_disabled", "هذا الحساب موقوف. تواصل مع المسؤول")
    return account


async def require_admin(account: Account = Depends(current_account)) -> Account:
    if not account.is_admin:
        raise _error(403, "admin_only", "هذه العملية للمسؤول فقط")
    if account.must_change_password:
        raise _error(403, "password_change_required", "غيّر كلمة المرور المؤقتة أولًا")
    return account
