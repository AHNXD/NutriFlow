"""An in-memory stand-in for app.supabase_rest, answering the PostgREST
calls plan_repository makes (eq./in. filters only).

`max_rows` mimics PostgREST's db-max-rows: an answer is cut to that many
rows, silently, as Supabase does (1000 by default)."""

from __future__ import annotations

from app import supabase_rest


class FakeRest:
    def __init__(self, tables: dict[str, list[dict]], missing: tuple[str, ...] = (), max_rows: int | None = None):
        self.tables = tables
        self.missing = set(missing)
        self.max_rows = max_rows
        self.calls: list[tuple[str, dict]] = []

    async def select(self, path: str, params: dict) -> list[dict]:
        self.calls.append((path, params))
        if path in self.missing:
            raise supabase_rest.SupabaseRestError(404, f"relation {path} does not exist")
        rows = list(self.tables.get(path, []))
        for key, cond in params.items():
            if key in ("select", "order", "limit", "offset"):
                continue
            op, _, value = cond.partition(".")
            if op == "eq":
                rows = [r for r in rows if str(r.get(key)) == value]
            elif op == "in":
                wanted = set(value.strip("()").split(","))
                rows = [r for r in rows if str(r.get(key)) in wanted]
        offset = int(params.get("offset", 0))
        rows = rows[offset:]
        if "limit" in params:
            rows = rows[: int(params["limit"])]
        if self.max_rows is not None:
            rows = rows[: self.max_rows]
        return rows

    async def select_one(self, path: str, params: dict) -> dict | None:
        rows = await self.select(path, params)
        return rows[0] if rows else None

    def install(self, monkeypatch):
        from app import plan_repository

        monkeypatch.setattr(plan_repository.db, "select", self.select)
        monkeypatch.setattr(plan_repository.db, "select_one", self.select_one)
        return self
