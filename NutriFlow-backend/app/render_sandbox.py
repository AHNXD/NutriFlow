"""Renders a PDF in a child process that is killed when it runs too long.

WeasyPrint cannot be interrupted from another thread: a document that
takes minutes to lay out (or an image that stalls a decoder) would hold a
worker thread, its memory and a CPU until it finished, and a few of them
would stall the shared service for everyone. In a process of its own a
render can be stopped outright, and a crash or an out-of-memory kill
takes only that process with it.

`forkserver` where the platform has it: each render forks from a small,
single-threaded server process, never from the threaded web process, and
imports the renderer after the fork (~0.2 s). Nothing native is preloaded
into the server: forking after Pango/CoreText are loaded crashes the
child on macOS. `spawn` elsewhere.

At most `pdf_max_concurrent_renders` renders run at once; a render that
cannot get a slot within `pdf_render_queue_seconds` is refused (Busy).
"""

from __future__ import annotations

import contextlib
import logging
import multiprocessing
import threading

from .config import get_settings

logger = logging.getLogger(__name__)

# A PDF larger than this is not a plan; the child's answer is cut there.
MAX_PDF_BYTES = 64 * 1024 * 1024

_OK, _FAILED = b"\x00", b"\x01"

if "forkserver" in multiprocessing.get_all_start_methods():
    _mp = multiprocessing.get_context("forkserver")
    _mp.set_forkserver_preload([])
else:  # pragma: no cover - Windows
    _mp = multiprocessing.get_context("spawn")

_slots_lock = threading.Lock()
_slots: tuple[int, threading.BoundedSemaphore] | None = None


class RenderTimeout(Exception):
    """The render ran past its time and was stopped."""


class RenderFailed(Exception):
    """The render raised, or its process died."""


class Busy(Exception):
    """Every render slot stayed taken for the whole wait."""


def _render_plan(context: dict) -> bytes:
    from .pdf_renderer import render_plan_pdf

    return render_plan_pdf(context)


def _child(conn, target, context) -> None:
    try:
        pdf = target(context)
        conn.send_bytes(_OK + pdf)
    except BaseException:
        # The child's own log line (stderr, like the service's); the parent
        # sees only that it failed.
        logging.getLogger(__name__).exception("PDF render failed in the render process")
        with contextlib.suppress(OSError):
            conn.send_bytes(_FAILED)
    finally:
        conn.close()


def _slot() -> threading.BoundedSemaphore:
    global _slots
    n = get_settings().pdf_max_concurrent_renders
    with _slots_lock:
        if _slots is None or _slots[0] != n:
            _slots = (n, threading.BoundedSemaphore(n))
        return _slots[1]


def run_isolated(target, context: dict, timeout: float) -> bytes:
    """Runs target(context) -> bytes in a child process; kills it after
    [timeout] seconds. [target] must be importable by name (a module-level
    function), since the child imports it afresh."""
    receiver, sender = _mp.Pipe(duplex=False)
    process = _mp.Process(target=_child, args=(sender, target, context), daemon=True)
    try:
        process.start()
        sender.close()
        if not receiver.poll(timeout):
            raise RenderTimeout()
        try:
            answer = receiver.recv_bytes(maxlength=MAX_PDF_BYTES + 1)
        except EOFError:
            raise RenderFailed("the render process ended without an answer") from None
        except OSError:
            raise RenderFailed("the render's answer was too large") from None
    finally:
        receiver.close()
        if process.is_alive():
            process.kill()
        process.join(5)
    if answer[:1] != _OK:
        raise RenderFailed("the render raised")
    return answer[1:]


def render_plan_pdf(context: dict, target=_render_plan) -> bytes:
    """The plan's PDF, rendered in a child process under the service's
    time limit, in one of the shared render slots. Blocking: call it from
    a worker thread."""
    settings = get_settings()
    slot = _slot()
    if not slot.acquire(timeout=settings.pdf_render_queue_seconds):
        raise Busy()
    try:
        return run_isolated(target, context, settings.pdf_render_timeout_seconds)
    finally:
        slot.release()
