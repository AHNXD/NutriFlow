"""A small in-process sliding-window limiter for the service's sensitive
routes (password change, admin account actions). Sign-in itself is
rate-limited by Supabase Auth. One process per instance, so this bounds
a single instance; it is a brake, not a quota."""

from __future__ import annotations

import time
from collections import defaultdict, deque

from fastapi import HTTPException


class RateLimiter:
    def __init__(self, limit: int, window_s: float):
        self.limit = limit
        self.window = window_s
        self._hits: dict[str, deque] = defaultdict(deque)

    def hit(self, key: str, now: float | None = None) -> None:
        now = time.monotonic() if now is None else now
        q = self._hits[key]
        while q and now - q[0] > self.window:
            q.popleft()
        if len(q) >= self.limit:
            raise HTTPException(
                status_code=429,
                detail={"code": "rate_limited", "message": "محاولات كثيرة. انتظر قليلًا ثم أعد المحاولة"},
            )
        q.append(now)

    def reset(self) -> None:
        self._hits.clear()
