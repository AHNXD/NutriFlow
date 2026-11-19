"""Supabase Auth (GoTrue) calls the service makes.

`get_user` validates a caller's access token (as the caller, anon key).
The admin calls use the service-role key and run server-side only.
Passwords and tokens are never logged.

Every failure surfaces as AuthError: 401 for a token Auth refuses, 409 for
an email already registered, 422 for a new user Auth refuses for another
reason (a password weaker than its rules), 429 when Auth's own sign-in rate limit
refuses a password check, 502 for everything else (Auth down, a timeout,
an answer that is not the JSON Auth promises).
"""

from __future__ import annotations

import contextlib

import httpx

from . import supabase_rest as db
from .config import get_settings


class AuthError(Exception):
    def __init__(self, status: int, detail: str = ""):
        super().__init__(f"auth error {status}")
        self.status = status
        self.detail = detail


def _base() -> str:
    return f"{get_settings().supabase_url}/auth/v1"


def _unavailable() -> AuthError:
    return AuthError(502, "auth service error")


def _user(r: httpx.Response) -> dict:
    """A user object with an id, or AuthError(502)."""
    try:
        body = r.json()
    except ValueError:
        raise _unavailable() from None
    if not isinstance(body, dict) or not isinstance(body.get("id"), str) or not body["id"]:
        raise _unavailable()
    return body


async def get_user(token: str) -> dict:
    """The user behind an access token; AuthError(401) if invalid/expired."""
    s = get_settings()
    try:
        async with httpx.AsyncClient(timeout=10.0) as client:
            r = await client.get(
                f"{_base()}/user",
                headers={"apikey": s.supabase_anon_key, "Authorization": f"Bearer {token}"},
            )
    except httpx.HTTPError:
        raise _unavailable() from None
    if r.status_code in (401, 403):
        raise AuthError(401)
    if r.status_code >= 400:
        raise _unavailable()
    return _user(r)


def _admin_headers() -> dict:
    key = get_settings().supabase_service_role_key
    return {"apikey": key, "Authorization": f"Bearer {key}"}


async def admin_create_user(email: str, password: str) -> dict:
    try:
        async with httpx.AsyncClient(timeout=15.0) as client:
            r = await client.post(
                f"{_base()}/admin/users",
                headers=_admin_headers(),
                json={"email": email, "password": password, "email_confirm": True},
            )
    except httpx.HTTPError:
        raise _unavailable() from None
    if r.status_code in (400, 422) and _email_registered(r):
        raise AuthError(409, "email already registered")
    if r.status_code == 422:
        # A weak password, an address Auth will not take: not "taken".
        raise AuthError(422, "refused by auth")
    if r.status_code >= 400:
        raise _unavailable()
    return _user(r)


def _email_registered(r: httpx.Response) -> bool:
    """Whether Auth refused a new user because the email is registered.
    Newer Auth says so in `error_code`; older versions only in words."""
    try:
        body = r.json()
    except ValueError:
        body = None
    code = body.get("error_code") if isinstance(body, dict) else None
    if isinstance(code, str):
        return code in ("email_exists", "user_already_exists")
    return "already" in r.text.lower()


async def admin_find_user_by_email(email: str) -> dict | None:
    """The Auth user registered with [email] (compared case-insensitively),
    or None. Auth's `filter` matches as a substring, so the pages are read
    until the exact address turns up."""
    wanted = email.strip().lower()
    per_page = 100
    try:
        async with httpx.AsyncClient(timeout=15.0) as client:
            for page in range(1, 51):
                r = await client.get(
                    f"{_base()}/admin/users",
                    headers=_admin_headers(),
                    params={"filter": wanted, "page": page, "per_page": per_page},
                )
                if r.status_code >= 400:
                    raise _unavailable()
                try:
                    body = r.json()
                except ValueError:
                    raise _unavailable() from None
                users = body.get("users") if isinstance(body, dict) else None
                if not isinstance(users, list):
                    raise _unavailable()
                for u in users:
                    if (
                        isinstance(u, dict)
                        and isinstance(u.get("id"), str)
                        and u["id"]
                        and str(u.get("email") or "").lower() == wanted
                    ):
                        return u
                if len(users) < per_page:
                    return None
    except httpx.HTTPError:
        raise _unavailable() from None
    return None


async def admin_update_user(uid: str, **fields) -> dict:
    """e.g. ban_duration='876000h' (disable) / 'none' (enable). A password
    goes through admin_set_password: without its ticket the database
    refuses the change."""
    try:
        async with httpx.AsyncClient(timeout=15.0) as client:
            r = await client.put(f"{_base()}/admin/users/{uid}", headers=_admin_headers(), json=fields)
    except httpx.HTTPError:
        raise _unavailable() from None
    if r.status_code >= 400:
        raise _unavailable()
    try:
        body = r.json()
    except ValueError:
        raise _unavailable() from None
    return body if isinstance(body, dict) else {}


async def admin_set_password(uid: str, password: str, **fields) -> dict:
    """Sets [uid]'s password through Auth's admin API (plus any other
    admin_update_user [fields], e.g. email_confirm=True).

    The database refuses a new password hash without a ticket (migration
    20261119200000_password_guard), so a signed-in user cannot set one
    straight at Auth's /user and skip this service's checks. The ticket is
    issued just before the call (valid 30 seconds, used up by the change)
    and withdrawn when Auth did not make the change.

    Raises SupabaseRestError when the ticket cannot be issued (Auth is not
    called then), AuthError when Auth refuses or fails."""
    await db.rpc("allow_password_change", {"uid": uid})
    try:
        return await admin_update_user(uid, password=password, **fields)
    except AuthError:
        # Should this fail too, the ticket expires on its own in 30 seconds.
        with contextlib.suppress(db.SupabaseRestError):
            await db.rpc("cancel_password_change", {"uid": uid})
        raise


async def admin_delete_user(uid: str) -> None:
    try:
        async with httpx.AsyncClient(timeout=15.0) as client:
            r = await client.delete(f"{_base()}/admin/users/{uid}", headers=_admin_headers())
    except httpx.HTTPError:
        raise _unavailable() from None
    if r.status_code >= 400 and r.status_code != 404:
        raise _unavailable()


def _anon_headers(token: str | None = None) -> dict:
    key = get_settings().supabase_anon_key
    return {"apikey": key, "Authorization": f"Bearer {token or key}"}


async def password_works(email: str, password: str) -> bool:
    """Whether [password] signs [email] in. A session it opens is closed at
    once. Subject to Supabase Auth's own sign-in rate limit."""
    try:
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
                if r.status_code == 429:
                    raise AuthError(429, "sign-in rate limit")
                raise _unavailable()
            try:
                body = r.json()
            except ValueError:
                body = {}
            token = body.get("access_token") if isinstance(body, dict) else None
            if token:
                await client.post(f"{_base()}/logout", params={"scope": "local"}, headers=_anon_headers(token))
            return True
    except httpx.HTTPError:
        raise _unavailable() from None
