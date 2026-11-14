"""Who may export a plan.

The PDF service reads with the service-role key, which bypasses row-level
security, so it must not trust a plan id on its own once plans have
owners (migration 20261114100000_plan_ownership). When the caller sends
their Supabase access token, the plan is looked up *as that caller* —
anon key plus their bearer token — so the same RLS policies that guard the
app decide: no row, no PDF.

A token is required (PDF_REQUIRE_AUTH, on by default). The request gate
in Postgres answers for disabled accounts and expired subscriptions; its
status and code are passed through.
"""

from __future__ import annotations

import httpx

from .config import get_settings


class AccessDenied(Exception):
    """The caller cannot see this plan (or it does not exist)."""


class NotAuthenticated(Exception):
    """A token is required and none (or an invalid one) was sent."""


class AccessCheckUnavailable(Exception):
    """The service is not configured to check tokens."""


class Refused(Exception):
    """The database's request gate refused the caller (disabled account,
    password change pending, subscription expired). Carries its answer."""

    def __init__(self, status: int, body: dict):
        super().__init__(f"refused {status}")
        self.status = status
        self.body = body


def bearer_token(authorization: str | None) -> str | None:
    if not authorization:
        return None
    scheme, _, token = authorization.partition(" ")
    return token.strip() if scheme.lower() == "bearer" and token.strip() else None


async def _visible_plan_ids(plan_id: str, token: str) -> list[str]:
    settings = get_settings()
    async with httpx.AsyncClient(
        base_url=f"{settings.supabase_url}/rest/v1",
        headers={"apikey": settings.supabase_anon_key, "Authorization": f"Bearer {token}"},
        timeout=10.0,
    ) as client:
        response = await client.get("/plans", params={"id": f"eq.{plan_id}", "select": "id"})
    if response.status_code == 401:
        raise NotAuthenticated()
    if response.status_code in (402, 403):
        try:
            body = response.json()
        except ValueError:
            body = {}
        raise Refused(response.status_code, {"code": body.get("code"), "message": body.get("message")})
    response.raise_for_status()
    return [row["id"] for row in response.json()]


async def check_plan_access(plan_id: str, authorization: str | None) -> None:
    settings = get_settings()
    token = bearer_token(authorization)
    if token is None:
        if settings.pdf_require_auth:
            raise NotAuthenticated()
        return
    if not settings.supabase_anon_key:
        raise AccessCheckUnavailable()
    if plan_id not in await _visible_plan_ids(plan_id, token):
        raise AccessDenied()
