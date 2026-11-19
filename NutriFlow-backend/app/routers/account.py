"""The caller's own account: changing the temporary password.

Setting the password and clearing `must_change_password` happen here,
together, so the flag cannot be cleared without the password changing.
Setting it ends every session of the account, the caller's too: the
client signs in again with the new password.

This is the only way a password changes: the database refuses a new hash
that Auth's own /user endpoint would set (migration
20261119200000_password_guard; see gotrue.admin_set_password).
"""

from fastapi import APIRouter, Depends, HTTPException
from pydantic import BaseModel, Field

from .. import gotrue
from .. import supabase_rest as db
from ..accounts import Account, audit, current_account, log_rate_limited
from ..errors import api_error, database_error
from ..ratelimit import RateLimiter

router = APIRouter(prefix="/account")
password_limiter = RateLimiter(limit=5, window_s=15 * 60)


class PasswordChange(BaseModel):
    # bcrypt reads at most 72 bytes; Arabic letters are 2 bytes in UTF-8.
    new_password: str = Field(min_length=10, max_length=72)
    # Required unless this is the forced change after a temporary password.
    current_password: str | None = Field(default=None, max_length=72)


def check_strength(pw: str) -> None:
    if len(pw.encode()) > 72:
        raise HTTPException(422, {"code": "password_too_long", "message": "كلمة المرور أطول من المسموح"})
    if pw.isdigit() or len(set(pw)) < 5:
        raise HTTPException(422, {"code": "password_weak", "message": "كلمة المرور ضعيفة"})


def _unavailable() -> HTTPException:
    return api_error(502, "auth_unavailable", "خدمة الحسابات غير متاحة")


@router.post("/password")
async def change_password(body: PasswordChange, account: Account = Depends(current_account)) -> dict:
    try:
        password_limiter.hit(account.id)
    except HTTPException:
        log_rate_limited("account/password", account.id)
        raise
    check_strength(body.new_password)
    try:
        # An ordinary change proves who is asking: a stolen access token
        # alone must not be enough to take the account over.
        if not account.must_change_password and (
            not body.current_password or not await gotrue.password_works(account.email, body.current_password)
        ):
            raise HTTPException(403, {"code": "current_password_wrong", "message": "كلمة المرور الحالية غير صحيحة"})
        # Not the temporary (or current) password again: whoever knew it —
        # the admin who issued it — must not still know the new one.
        if await gotrue.password_works(account.email, body.new_password):
            raise HTTPException(422, {"code": "password_unchanged", "message": "اختر كلمة مرور مختلفة عن الحالية"})
        # Supabase Auth ends every session of the user with this, the
        # caller's own included (and any opened with the temporary
        # password): the app signs in again with the new password.
        await gotrue.admin_set_password(account.id, body.new_password)
    except db.SupabaseRestError as e:
        # No ticket, so no change: the database refuses it without one.
        raise database_error(e) from None
    except gotrue.AuthError as e:
        if e.status == 429:
            # Supabase Auth's own sign-in limit, hit by the password checks.
            raise api_error(429, "rate_limited", "محاولات كثيرة. انتظر قليلًا ثم أعد المحاولة") from None
        raise _unavailable() from None
    # The password has changed whatever happens to the flag below.
    await audit(account.id, "password_changed", account.id, {"forced": account.must_change_password})
    try:
        await db.update("accounts", {"id": f"eq.{account.id}"}, {"must_change_password": False})
    except db.SupabaseRestError as e:
        raise database_error(e) from None
    return {"ok": True}
