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
        # Set by the first hit, on the same clock the hits use.
        self._last_sweep: float | None = None

    def hit(self, key: str, now: float | None = None) -> None:
        now = time.monotonic() if now is None else now
        self._sweep(now)
        q = self._hits[key]
        while q and now - q[0] > self.window:
            q.popleft()
        if len(q) >= self.limit:
            raise HTTPException(
                status_code=429,
                detail={"code": "rate_limited", "message": "محاولات كثيرة. انتظر قليلًا ثم أعد المحاولة"},
            )
        q.append(now)

    def _sweep(self, now: float) -> None:
        """Forgets callers with no hit inside the window, at most once a
        window. Keys are per caller (a hashed token for PDF exports, and
        tokens rotate hourly), so without this the table only grows."""
        if self._last_sweep is None:
            self._last_sweep = now
            return
        if now - self._last_sweep < self.window:
            return
        self._last_sweep = now
        for key in [k for k, q in self._hits.items() if not q or now - q[-1] > self.window]:
            del self._hits[key]

    def __len__(self) -> int:
        """Callers currently remembered."""
        return len(self._hits)

    def reset(self) -> None:
        self._hits.clear()
