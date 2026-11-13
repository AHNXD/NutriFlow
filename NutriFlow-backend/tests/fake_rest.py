"""An in-memory stand-in for app.supabase_rest, answering the PostgREST
calls plan_repository makes (eq./in. filters only)."""

from __future__ import annotations

from app import supabase_rest


class FakeRest:
    def __init__(self, tables: dict[str, list[dict]], missing: tuple[str, ...] = ()):
        self.tables = tables
        self.missing = set(missing)
        self.calls: list[tuple[str, dict]] = []

    async def select(self, path: str, params: dict) -> list[dict]:
        self.calls.append((path, params))
        if path in self.missing:
            raise supabase_rest.SupabaseRestError(404, f"relation {path} does not exist")
        rows = list(self.tables.get(path, []))
        for key, cond in params.items():
            if key in ("select", "order", "limit"):
                continue
            op, _, value = cond.partition(".")
            if op == "eq":
                rows = [r for r in rows if str(r.get(key)) == value]
            elif op == "in":
                wanted = set(value.strip("()").split(","))
                rows = [r for r in rows if str(r.get(key)) in wanted]
        return rows

    async def select_one(self, path: str, params: dict) -> dict | None:
        rows = await self.select(path, params)
        return rows[0] if rows else None

    def install(self, monkeypatch):
        from app import plan_repository

        monkeypatch.setattr(plan_repository.db, "select", self.select)
        monkeypatch.setattr(plan_repository.db, "select_one", self.select_one)
        return self
