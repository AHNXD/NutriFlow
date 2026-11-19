"""Render stand-ins for tests/test_render_sandbox.py. Module-level so the
render child process can import them by name."""

import os
import time


def ok(context):
    return b"%PDF-1.7 " + context.get("tag", "").encode()


def hang(context):
    with open(context["pid_file"], "w") as f:
        f.write(str(os.getpid()))
    time.sleep(600)
    return b"never"


def crash(context):
    raise RuntimeError("WeasyPrint: /srv/app/templates/secret.html line 3")


def die(context):
    os._exit(3)


def slow(context):
    time.sleep(context.get("seconds", 1.0))
    return b"%PDF-1.7 slow"
