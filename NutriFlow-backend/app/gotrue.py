"""Supabase Auth (GoTrue) calls the service makes.

`get_user` validates a caller's access token (as the caller, anon key).
The admin calls use the service-role key and run server-side only.
Passwords and tokens are never logged.
"""

from __future__ import annotations

import httpx

from .config import get_settings


class AuthError(Exception):
    def __init__(self, status: int, detail: str = ""):
        super().__init__(f"auth error {status}")
        self.status = status
        self.detail = detail


def _base() -> str:
    return f"{get_settings().supabase_url}/auth/v1"


async def get_user(token: str) -> dict:
    """The user behind an access token; AuthError(401) if invalid/expired."""
    s = get_settings()
    async with httpx.AsyncClient(timeout=10.0) as client:
        r = await client.get(
            f"{_base()}/user",
            headers={"apikey": s.supabase_anon_key, "Authorization": f"Bearer {token}"},
        )
    if r.status_code in (401, 403):
        raise AuthError(401)
    if r.status_code >= 400:
        raise AuthError(502, "auth service error")
    return r.json()


def _admin_headers() -> dict:
    key = get_settings().supabase_service_role_key
    return {"apikey": key, "Authorization": f"Bearer {key}"}


async def admin_create_user(email: str, password: str) -> dict:
    async with httpx.AsyncClient(timeout=15.0) as client:
        r = await client.post(
            f"{_base()}/admin/users",
            headers=_admin_headers(),
            json={"email": email, "password": password, "email_confirm": True},
        )
    if r.status_code == 422 or (r.status_code == 400 and "already" in r.text.lower()):
        raise AuthError(409, "email already registered")
    if r.status_code >= 400:
        raise AuthError(502, "auth service error")
    return r.json()


async def admin_update_user(uid: str, **fields) -> dict:
    """e.g. password=..., ban_duration='876000h' (disable) / 'none' (enable)."""
    async with httpx.AsyncClient(timeout=15.0) as client:
        r = await client.put(f"{_base()}/admin/users/{uid}", headers=_admin_headers(), json=fields)
    if r.status_code >= 400:
        raise AuthError(502, "auth service error")
    return r.json()


async def admin_delete_user(uid: str) -> None:
    async with httpx.AsyncClient(timeout=15.0) as client:
        r = await client.delete(f"{_base()}/admin/users/{uid}", headers=_admin_headers())
    if r.status_code >= 400 and r.status_code != 404:
        raise AuthError(502, "auth service error")


def _anon_headers(token: str | None = None) -> dict:
    key = get_settings().supabase_anon_key
    return {"apikey": key, "Authorization": f"Bearer {token or key}"}


async def password_works(email: str, password: str) -> bool:
    """Whether [password] signs [email] in. A session it opens is closed at
    once. Subject to Supabase Auth's own sign-in rate limit."""
    async with httpx.AsyncClient(timeout=10.0) as client:
        r = await client.post(
            f"{_base()}/token",
            params={"grant_type": "password"},
            headers=_anon_headers(),
            json={"email": email, "password": password},
        )
        if r.status_code != 200:
            if r.status_code in (400, 401, 403, 422):
                return False
            raise AuthError(502, "auth service error")
        token = r.json().get("access_token")
        if token:
            await client.post(f"{_base()}/logout", params={"scope": "local"}, headers=_anon_headers(token))
        return True


async def logout_others(token: str) -> None:
    """Ends every session of the token's user except this one."""
    async with httpx.AsyncClient(timeout=10.0) as client:
        r = await client.post(f"{_base()}/logout", params={"scope": "others"}, headers=_anon_headers(token))
    if r.status_code >= 400:
        raise AuthError(502, "auth service error")
