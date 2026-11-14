"""The caller's own account: changing the temporary password.

Setting the password and clearing `must_change_password` happen here,
together, so the flag cannot be cleared without the password changing.
"""

from fastapi import APIRouter, Depends, HTTPException
from pydantic import BaseModel, Field

from .. import gotrue
from .. import supabase_rest as db
from ..accounts import Account, current_account
from ..ratelimit import RateLimiter

router = APIRouter(prefix="/account")
password_limiter = RateLimiter(limit=5, window_s=15 * 60)


class PasswordChange(BaseModel):
    # bcrypt reads at most 72 bytes; Arabic letters are 2 bytes in UTF-8.
    new_password: str = Field(min_length=10, max_length=72)


def check_strength(pw: str) -> None:
    if len(pw.encode()) > 72:
        raise HTTPException(422, {"code": "password_too_long", "message": "كلمة المرور أطول من المسموح"})
    if pw.isdigit() or len(set(pw)) < 5:
        raise HTTPException(422, {"code": "password_weak", "message": "كلمة المرور ضعيفة"})


@router.post("/password")
async def change_password(body: PasswordChange, account: Account = Depends(current_account)) -> dict:
    password_limiter.hit(account.id)
    check_strength(body.new_password)
    await gotrue.admin_update_user(account.id, password=body.new_password)
    await db.update("accounts", {"id": f"eq.{account.id}"}, {"must_change_password": False})
    return {"ok": True}
