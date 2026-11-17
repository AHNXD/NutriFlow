"""Thin PostgREST client.

We talk to Supabase's auto-generated REST API directly over httpx instead of
pulling in the `supabase-py` package: this service only ever *reads* data to
render a PDF, so the extra weight of gotrue/realtime/storage3 clients isn't
worth it on a Render free-tier cold start (spec §6 explicitly allows either
`supabase-py` or "REST مباشر").

Every failure surfaces as SupabaseRestError: an HTTP error status, a
network failure or timeout (status 503) and an answer that is not the JSON
PostgREST promises (status 502). Callers never see an httpx exception.
"""

from __future__ import annotations

from collections.abc import Awaitable, Callable

import httpx

from .config import get_settings

UNAVAILABLE = 503
BAD_ANSWER = 502


class SupabaseRestError(RuntimeError):
    def __init__(self, status_code: int, detail: str):
        super().__init__(f"Supabase REST error {status_code}: {detail}")
        self.status_code = status_code
        self.detail = detail

    @property
    def is_client_error(self) -> bool:
        """PostgREST refused the request itself (a missing table or column,
        a bad filter): what an older database answers. Network failures and
        5xx are not."""
        return 400 <= self.status_code < 500


def _client() -> httpx.AsyncClient:
    settings = get_settings()
    key = settings.supabase_service_role_key
    return httpx.AsyncClient(
        base_url=f"{settings.supabase_url}/rest/v1",
        headers={
            "apikey": key,
            "Authorization": f"Bearer {key}",
        },
        timeout=20.0,
    )


async def _send(call: Callable[[httpx.AsyncClient], Awaitable[httpx.Response]]):
    try:
        async with _client() as client:
            response = await call(client)
    except httpx.HTTPError as e:
        raise SupabaseRestError(UNAVAILABLE, type(e).__name__) from None
    if response.status_code >= 400:
        raise SupabaseRestError(response.status_code, response.text)
    if not response.content:
        return None
    try:
        return response.json()
    except ValueError:
        raise SupabaseRestError(BAD_ANSWER, "response is not JSON") from None


def _rows(body) -> list[dict]:
    if not isinstance(body, list) or not all(isinstance(r, dict) for r in body):
        raise SupabaseRestError(BAD_ANSWER, "expected a list of rows")
    return body


async def select(path: str, params: dict) -> list[dict]:
    """GET a PostgREST resource. `params` uses PostgREST filter syntax,
    e.g. {"id": "eq.<uuid>", "select": "*,recipe:recipes(*)"}.
    """
    return _rows(await _send(lambda c: c.get(f"/{path}", params=params)))


async def select_all(path: str, params: dict, page_size: int = 1000) -> list[dict]:
    """Every matching row, read page by page. PostgREST cuts a top-level
    answer at its max-rows (1000 on Supabase) without an error, so a
    cross-day child table read in one request can lose rows silently.

    `params["order"]` must give a total order (end it on a unique column),
    or rows can repeat or go missing between pages. Pages stop at the first
    empty one: a short page does not mean the end when max-rows is lower
    than `page_size`.
    """
    rows: list[dict] = []
    while True:
        page = await select(path, {**params, "limit": str(page_size), "offset": str(len(rows))})
        if not page:
            return rows
        rows.extend(page)


async def select_one(path: str, params: dict) -> dict | None:
    rows = await select(path, params)
    return rows[0] if rows else None


async def insert(path: str, row: dict) -> dict:
    rows = _rows(await _send(lambda c: c.post(f"/{path}", json=row, headers={"Prefer": "return=representation"})))
    if not rows:
        raise SupabaseRestError(BAD_ANSWER, "insert returned no row")
    return rows[0]


async def update(path: str, params: dict, values: dict) -> list[dict]:
    return _rows(
        await _send(
            lambda c: c.patch(f"/{path}", params=params, json=values, headers={"Prefer": "return=representation"})
        )
    )


async def rpc(name: str, args: dict):
    return await _send(lambda c: c.post(f"/rpc/{name}", json=args))
