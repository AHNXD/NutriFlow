"""Audit finding M2 (render part): a PDF render runs in a child process
with a hard time limit, in a bounded number of slots, so a slow or stuck
document cannot hold the shared service."""

import os
import threading
import time

import pytest
import sandbox_targets

from app import render_sandbox
from app.config import Settings

BASE = {
    "plan": {"id": "p1", "patient_name": "سارة", "dietitian_name": "د", "pdf_layout": "fresh_ink", "duration_days": 1},
    "dietitian": {},
    "days": [],
    "drinks": [],
    "supplements": [],
    "allowed_foods": [],
    "forbidden_foods": [],
}


@pytest.fixture
def settings(monkeypatch):
    def use(**kw):
        s = Settings(**kw)
        monkeypatch.setattr(render_sandbox, "get_settings", lambda: s)
        return s

    return use


def _gone(pid: int, within: float = 5.0) -> bool:
    deadline = time.monotonic() + within
    while time.monotonic() < deadline:
        try:
            os.kill(pid, 0)
        except ProcessLookupError:
            return True
        time.sleep(0.05)
    return False


def test_a_render_returns_the_childs_bytes():
    assert render_sandbox.run_isolated(sandbox_targets.ok, {"tag": "x"}, timeout=30) == b"%PDF-1.7 x"


def test_a_stuck_render_is_stopped_and_its_process_killed(tmp_path):
    pid_file = tmp_path / "pid"
    start = time.monotonic()
    with pytest.raises(render_sandbox.RenderTimeout):
        render_sandbox.run_isolated(sandbox_targets.hang, {"pid_file": str(pid_file)}, timeout=1.5)
    assert time.monotonic() - start < 10
    assert _gone(int(pid_file.read_text()))


def test_a_render_that_raises_is_a_failure_without_its_text():
    with pytest.raises(render_sandbox.RenderFailed) as e:
        render_sandbox.run_isolated(sandbox_targets.crash, {}, timeout=30)
    assert "secret" not in str(e.value)


def test_a_render_process_that_dies_is_a_failure():
    with pytest.raises(render_sandbox.RenderFailed):
        render_sandbox.run_isolated(sandbox_targets.die, {}, timeout=30)


def test_the_real_renderer_runs_in_the_child():
    pdf = render_sandbox.run_isolated(render_sandbox._render_plan, BASE, timeout=120)
    assert pdf.startswith(b"%PDF-")


def test_the_service_timeout_setting_applies(settings, tmp_path):
    settings(pdf_render_timeout_seconds=1.0)
    with pytest.raises(render_sandbox.RenderTimeout):
        render_sandbox.render_plan_pdf({"pid_file": str(tmp_path / "pid")}, target=sandbox_targets.hang)


def test_renders_beyond_the_slots_wait_then_are_refused(settings):
    settings(pdf_max_concurrent_renders=1, pdf_render_queue_seconds=0.3)
    started = threading.Event()
    results = []

    def first():
        started.set()
        results.append(render_sandbox.render_plan_pdf({"seconds": 2.0}, target=sandbox_targets.slow))

    t = threading.Thread(target=first)
    t.start()
    started.wait(5)
    time.sleep(0.3)  # the first render holds the only slot
    with pytest.raises(render_sandbox.Busy):
        render_sandbox.render_plan_pdf({}, target=sandbox_targets.ok)
    t.join(30)
    assert results == [b"%PDF-1.7 slow"]
    # The slot is free again.
    assert render_sandbox.render_plan_pdf({"tag": "y"}, target=sandbox_targets.ok) == b"%PDF-1.7 y"
