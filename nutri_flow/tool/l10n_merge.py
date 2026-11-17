"""Merge per-area ARB fragments into lib/l10n/app_{en,ar}.arb and regenerate.

Fragments: lib/l10n/parts/<area>.json, each
  {"keyName": {"en": "...", "ar": "...", "description": "...",
               "placeholders": {"n": {"type": "int"}}}, ...}

The base (keys already in app_en.arb/app_ar.arb before the pass) is kept in
lib/l10n/parts/_base.en.arb / _base.ar.arb on first run. Every run rebuilds
both ARB files from base + all fragments, so it is idempotent and safe to run
concurrently (an exclusive file lock serialises merge + gen-l10n).

Exit 1 with a message on: duplicate key across fragments with different
text, key missing en or ar, invalid key name, placeholder in text but not
declared.
"""

from __future__ import annotations

import fcntl
import json
import os
import re
import subprocess
import sys
from collections import OrderedDict
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
L10N = ROOT / "lib" / "l10n"
PARTS = L10N / "parts"
KEY = re.compile(r"^[a-z][A-Za-z0-9]*$")
PH = re.compile(r"\{([a-zA-Z][a-zA-Z0-9]*)[,}]")


def load(p: Path):
    return json.loads(p.read_text(), object_pairs_hook=OrderedDict)


def atomic_write(p: Path, text: str) -> None:
    tmp = p.with_suffix(p.suffix + ".tmp")
    tmp.write_text(text)
    os.replace(tmp, p)


def main() -> int:
    PARTS.mkdir(exist_ok=True)
    lock = open(PARTS / ".lock", "w")
    fcntl.flock(lock, fcntl.LOCK_EX)
    try:
        base_en_p, base_ar_p = PARTS / "_base.en.arb", PARTS / "_base.ar.arb"
        if not base_en_p.exists():
            atomic_write(base_en_p, (L10N / "app_en.arb").read_text())
            atomic_write(base_ar_p, (L10N / "app_ar.arb").read_text())
        en, ar = load(base_en_p), load(base_ar_p)
        owner = {k: "_base" for k in en if not k.startswith("@")}
        errors = []
        for part in sorted(PARTS.glob("*.json")):
            area = part.stem
            try:
                d = load(part)
            except json.JSONDecodeError as e:
                errors.append(f"{part.name}: invalid JSON: {e}")
                continue
            for k, v in d.items():
                if not KEY.match(k):
                    errors.append(f"{area}: bad key name {k!r}")
                    continue
                if not isinstance(v, dict) or "en" not in v or "ar" not in v:
                    errors.append(f"{area}: {k} needs both 'en' and 'ar'")
                    continue
                if k in owner:
                    if en.get(k) != v["en"] or ar.get(k) != v["ar"]:
                        errors.append(f"{area}: key {k} already defined by {owner[k]} with different text")
                    continue
                declared = set((v.get("placeholders") or {}).keys())
                for lang in ("en", "ar"):
                    # ICU select/plural bodies contain {…} too; only top-level names count.
                    used = {m for m in PH.findall(v[lang])}
                    missing = {u for u in used if u not in declared and u not in ("other", "one", "two", "few", "many", "zero")}
                    if missing:
                        errors.append(f"{area}: {k} ({lang}) uses undeclared placeholder(s) {sorted(missing)}")
                owner[k] = area
                en[k] = v["en"]
                ar[k] = v["ar"]
                meta = OrderedDict()
                if v.get("description"):
                    meta["description"] = v["description"]
                if v.get("placeholders"):
                    meta["placeholders"] = v["placeholders"]
                if meta:
                    en["@" + k] = meta
        if errors:
            print("\n".join(errors), file=sys.stderr)
            return 1
        atomic_write(L10N / "app_en.arb", json.dumps(en, ensure_ascii=False, indent=2) + "\n")
        atomic_write(L10N / "app_ar.arb", json.dumps(ar, ensure_ascii=False, indent=2) + "\n")
        r = subprocess.run(["flutter", "gen-l10n"], cwd=ROOT, capture_output=True, text=True)
        if r.returncode != 0:
            print(r.stdout[-3000:], r.stderr[-3000:], file=sys.stderr)
            return 1
        print(f"merged {sum(1 for k in en if not k.startswith('@'))} keys")
        return 0
    finally:
        fcntl.flock(lock, fcntl.LOCK_UN)


if __name__ == "__main__":
    sys.exit(main())
