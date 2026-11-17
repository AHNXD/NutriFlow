"""The in-process limiter: a brake per caller that does not grow forever."""

import pytest
from fastapi import HTTPException

from app.ratelimit import RateLimiter


def test_a_caller_past_the_limit_is_refused_until_the_window_passes():
    limiter = RateLimiter(limit=2, window_s=60)
    limiter.hit("a", now=0)
    limiter.hit("a", now=1)
    with pytest.raises(HTTPException) as e:
        limiter.hit("a", now=2)
    assert e.value.status_code == 429
    assert e.value.detail["code"] == "rate_limited"
    limiter.hit("a", now=62)  # the first two have aged out


def test_callers_gone_quiet_are_forgotten():
    # PDF exports are keyed by a hashed token, and tokens rotate hourly:
    # every caller ever seen used to stay in memory for the process's life.
    limiter = RateLimiter(limit=5, window_s=60)
    for i in range(1000):
        limiter.hit(f"token-{i}", now=100)
    assert len(limiter) == 1000
    limiter.hit("fresh", now=200)
    assert len(limiter) == 1


def test_a_caller_still_inside_the_window_is_remembered():
    limiter = RateLimiter(limit=2, window_s=60)
    limiter.hit("busy", now=100)
    limiter.hit("busy", now=150)
    limiter.hit("other", now=170)  # a sweep runs: 'busy' hit 20s ago
    limiter.hit("busy", now=171)  # 150 and 171 are inside the window
    with pytest.raises(HTTPException):
        limiter.hit("busy", now=172)
