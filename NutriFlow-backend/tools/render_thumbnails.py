"""Renders the app's PDF design thumbnails from the real templates.

For every design in app/layouts.py and every colour the app offers
(app/themes.py OFFERED_THEMES; Fresh Ink once, in the brand colours, which
are the only ones it prints in), the sample plan (tools/sample_context.py)
is rendered through the real renderer (app.pdf_renderer.render_plan_pdf),
and its cover and first day page are put side by side on white, cover on
the right as in the Arabic document, into one small WebP:

    nutri_flow/assets/pdf_thumbnails/<layout>-<theme>.webp
    nutri_flow/assets/pdf_thumbnails/manifest.json

The manifest records a hash of every input (the templates, themes.py,
layouts.py, pdf_palettes.py, pdf_renderer.py, fetch_policy.py, the bundled
fonts, the sample plan, the rasterizer, this tool, and the pinned
WeasyPrint, pypdfium2 and Pillow versions). tests/test_pdf_thumbnails.py recomputes it and fails while
the images are stale, so they cannot drift from what the service prints.
Run this after changing any of those, and commit the images:

    DYLD_FALLBACK_LIBRARY_PATH=/opt/homebrew/lib .venv/bin/python tools/render_thumbnails.py

Needs the dev requirements (pypdfium2 rasterizes the PDF).
"""

from __future__ import annotations

import argparse
import hashlib
import io
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
TOOLS = Path(__file__).resolve().parent
sys.path.insert(0, str(ROOT))
sys.path.insert(0, str(TOOLS))

from app.layouts import LAYOUTS
from app.pdf_palettes import PALETTE
from app.themes import OFFERED_THEMES

# Bump when this tool's output changes for the same inputs (size, layout,
# encoding): the test then asks for a re-run. 2: twice the size (item 6).
TOOL_VERSION = 2

OUT_DIR = ROOT.parent / "nutri_flow" / "assets" / "pdf_thumbnails"
MANIFEST = OUT_DIR / "manifest.json"
APP = ROOT / "app"

# The design that prints in the brand colours only.
FIXED_LAYOUT = "fresh_ink"
FIXED_THEME = "nutriflow"

# One page in the thumbnail: A4's 210 x 297 at this width; two pages and
# the gap between them make 720 x 492 px, twice the size the export
# sheet's cards are laid out at (360 x 246), so a phone's 2x and 3x
# screens never scale a picture up. The Flutter app keeps the same
# ratio (PdfThumbnails.width / height).
PAGE_W = 348
PAGE_H = round(PAGE_W * 297 / 210)
GAP = 24
WIDTH = 2 * PAGE_W + GAP
HEIGHT = PAGE_H
# Rendered at this many times the final size, then scaled down: sharper
# text strokes and rules than rendering small.
OVERSAMPLE = 3
WEBP_QUALITY = 82
MAX_BYTES = 45 * 1024


def input_files() -> list[Path]:
    """Every file the thumbnails depend on, in a stable order."""

    def tree(folder: Path) -> list[Path]:
        return sorted(
            p for p in folder.rglob("*") if p.is_file() and not p.name.startswith(".") and "__pycache__" not in p.parts
        )

    return [
        *tree(APP / "templates"),
        APP / "themes.py",
        APP / "layouts.py",
        APP / "pdf_palettes.py",
        APP / "pdf_renderer.py",
        # The page geometry every template is laid out on.
        APP / "pdf_tokens.py",
        # What the renderer may load (the sample's data: images pass it).
        APP / "fetch_policy.py",
        *tree(APP / "fonts"),
        TOOLS / "sample_context.py",
        # The rasterizing and compositing, and this tool itself.
        TOOLS / "rasterize.py",
        TOOLS / "render_thumbnails.py",
    ]


# The packages whose version changes the pixels: the PDF engine, the
# rasterizer, and the imaging library that scales and encodes.
RENDER_PACKAGES = ("weasyprint", "pypdfium2", "pillow")
REQUIREMENTS = (ROOT / "requirements.txt", ROOT / "requirements-dev.txt")


def render_pins() -> list[str]:
    """The pinned versions of [RENDER_PACKAGES] ("pillow==13.0.0"), sorted.

    Only these pins are hashed, not the whole requirements files: a new
    linter or test runner does not change a thumbnail.
    """
    pins = []
    for path in REQUIREMENTS:
        for line in path.read_text().splitlines():
            spec = line.split("#", 1)[0].strip().lower()
            name = re.split(r"[\[=<>~!; ]", spec, maxsplit=1)[0]
            if name in RENDER_PACKAGES:
                pins.append(spec)
    return sorted(pins)


def inputs_sha256() -> str:
    """One hash over the inputs' paths and contents, and the render pins."""
    digest = hashlib.sha256()
    for path in input_files():
        digest.update(path.relative_to(ROOT).as_posix().encode())
        digest.update(b"\0")
        digest.update(hashlib.sha256(path.read_bytes()).digest())
    for pin in render_pins():
        digest.update(pin.encode())
        digest.update(b"\0")
    return digest.hexdigest()


def pairs() -> list[tuple[str, str]]:
    """(layout, theme) for every thumbnail, in the app's order."""
    out = []
    for layout in LAYOUTS:
        themes = [FIXED_THEME] if layout == FIXED_LAYOUT else OFFERED_THEMES
        out += [(layout, theme) for theme in themes]
    return out


def file_name(layout: str, theme: str) -> str:
    return f"{layout}-{theme}.webp"


def render(layout: str, theme: str) -> bytes:
    """The thumbnail of one design in one colour, as WebP bytes."""
    import pypdfium2 as pdfium
    from PIL import Image, ImageDraw
    from rasterize import page_image
    from sample_context import sample_context

    from app.pdf_renderer import render_plan_pdf

    big_w, big_h = PAGE_W * OVERSAMPLE, PAGE_H * OVERSAMPLE
    pdf = pdfium.PdfDocument(render_plan_pdf(sample_context(layout, theme)))
    try:
        # Page 1 is the cover, page 2 the first day (every design starts
        # the days on a new sheet).
        cover, day = page_image(pdf, 0, big_w), page_image(pdf, 1, big_w)
    finally:
        pdf.close()

    sheet = Image.new("RGB", (WIDTH * OVERSAMPLE, HEIGHT * OVERSAMPLE), (255, 255, 255))
    # The Arabic document reads right to left: the cover on the right.
    sheet.paste(day.resize((big_w, big_h), Image.LANCZOS), (0, 0))
    sheet.paste(cover.resize((big_w, big_h), Image.LANCZOS), (big_w + GAP * OVERSAMPLE, 0))
    out = sheet.resize((WIDTH, HEIGHT), Image.LANCZOS)
    # A hairline round each page, so a white page reads as a sheet.
    draw = ImageDraw.Draw(out)
    for x in (0, PAGE_W + GAP):
        draw.rectangle((x, 0, x + PAGE_W - 1, PAGE_H - 1), outline=PALETTE["hairline"])

    buffer = io.BytesIO()
    out.save(buffer, format="WEBP", quality=WEBP_QUALITY, method=6)
    return buffer.getvalue()


def manifest() -> dict:
    return {
        "inputs_sha256": inputs_sha256(),
        "tool_version": TOOL_VERSION,
        "entries": [{"layout": layout, "theme": theme, "file": file_name(layout, theme)} for layout, theme in pairs()],
    }


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("--out", type=Path, default=OUT_DIR, help="write here instead (a dry run)")
    args = parser.parse_args()

    args.out.mkdir(parents=True, exist_ok=True)
    data = manifest()
    wanted = {e["file"] for e in data["entries"]}
    # Thumbnails of designs or colours no longer offered go.
    for old in args.out.glob("*.webp"):
        if old.name not in wanted:
            old.unlink()
    for entry in data["entries"]:
        image = render(entry["layout"], entry["theme"])
        if len(image) > MAX_BYTES:
            raise SystemExit(f"{entry['file']} is {len(image)} bytes, over {MAX_BYTES}")
        (args.out / entry["file"]).write_bytes(image)
        print(f"{entry['file']}  {len(image) // 1024} KB")
    (args.out / MANIFEST.name).write_text(json.dumps(data, indent=2) + "\n")
    print(f"{len(data['entries'])} thumbnails in {args.out}")


if __name__ == "__main__":
    main()
