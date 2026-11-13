"""Who may export a plan.

The PDF service reads with the service-role key, which bypasses row-level
security, so it must not trust a plan id on its own once plans have
owners (migration 20261114100000_plan_ownership). When the caller sends
their Supabase access token, the plan is looked up *as that caller* —
anon key plus their bearer token — so the same RLS policies that guard the
app decide: no row, no PDF.

Callers without a token are allowed only while PDF_REQUIRE_AUTH is off,
which keeps today's sign-in-less app working; turn it on once the app
signs users in.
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
