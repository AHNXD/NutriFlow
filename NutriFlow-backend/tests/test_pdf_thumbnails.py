"""The app's PDF design thumbnails (nutri_flow/assets/pdf_thumbnails/,
written by tools/render_thumbnails.py) match the templates: the manifest's
input hash is the current one, and there is exactly one thumbnail per
design and offered colour (Fresh Ink once, in the brand colours)."""

import io
import json
import sys
from pathlib import Path

from PIL import Image

TOOLS = Path(__file__).resolve().parents[1] / "tools"
sys.path.insert(0, str(TOOLS))

import render_thumbnails as tool

from app.layouts import LAYOUTS
from app.themes import DEFAULT_THEME, OFFERED_THEMES

STALE = (
    "the PDF design thumbnails are stale: run tools/render_thumbnails.py and commit nutri_flow/assets/pdf_thumbnails/"
)


def manifest() -> dict:
    return json.loads(tool.MANIFEST.read_text())


def test_the_thumbnails_are_up_to_date():
    data = manifest()
    assert data["inputs_sha256"] == tool.inputs_sha256(), STALE
    assert data["tool_version"] == tool.TOOL_VERSION, STALE


def test_the_hash_covers_every_input():
    files = {p.relative_to(tool.ROOT).as_posix() for p in tool.input_files()}
    for name in ("themes.py", "layouts.py", "pdf_palettes.py", "pdf_renderer.py", "pdf_tokens.py"):
        assert f"app/{name}" in files
    assert "tools/sample_context.py" in files
    assert "app/fetch_policy.py" in files
    assert {"tools/rasterize.py", "tools/render_thumbnails.py"} <= files
    assert "app/templates/base.html" in files and "app/templates/shared.css" in files
    for layout in LAYOUTS:
        for part in ("cover.html", "day.html", "notes.html", "styles.css"):
            assert f"app/templates/layouts/{layout}/{part}" in files
    assert any(f.startswith("app/fonts/") and f.endswith(".ttf") for f in files)


def test_one_thumbnail_per_design_and_offered_colour():
    expected = [("fresh_ink", DEFAULT_THEME)] + [
        (layout, theme) for layout in LAYOUTS if layout != "fresh_ink" for theme in OFFERED_THEMES
    ]
    entries = manifest()["entries"]
    assert sorted((e["layout"], e["theme"]) for e in entries) == sorted(expected), STALE
    assert [(e["layout"], e["theme"]) for e in entries] == tool.pairs()
    assert all(e["file"] == f"{e['layout']}-{e['theme']}.webp" for e in entries)
    assert set(entries[0]) == {"layout", "theme", "file"}


def test_the_folder_holds_exactly_the_listed_images_each_small_and_valid():
    files = {e["file"] for e in manifest()["entries"]}
    on_disk = {p.name for p in tool.OUT_DIR.iterdir() if not p.name.startswith(".")}
    assert on_disk == files | {"manifest.json"}, STALE
    for name in files:
        data = (tool.OUT_DIR / name).read_bytes()
        assert data[:4] == b"RIFF" and data[8:12] == b"WEBP", name
        assert len(data) <= tool.MAX_BYTES, name
        assert Image.open(io.BytesIO(data)).size == (tool.WIDTH, tool.HEIGHT), name


def test_the_thumbnails_are_twice_the_cards_size_and_the_app_knows_it():
    """720 x 492: two A4 pages and a gap at twice the 360 x 246 the export
    sheet lays a card out at, so a 2x or 3x phone screen never scales one
    up; the app's card takes its ratio from the same numbers."""
    assert (tool.WIDTH, tool.HEIGHT) == (720, 492)
    assert tool.PAGE_H == tool.HEIGHT == round(tool.PAGE_W * 297 / 210)
    dart = (tool.ROOT.parent / "nutri_flow" / "lib" / "features" / "pdf_preview" / "pdf_thumbnails.dart").read_text()
    assert f"static const width = {tool.WIDTH};" in dart
    assert f"static const height = {tool.HEIGHT};" in dart


def test_the_hash_covers_the_render_packages_pins():
    pins = tool.render_pins()
    assert sorted(p.split("==")[0] for p in pins) == sorted(tool.RENDER_PACKAGES)
    assert all("==" in p for p in pins), pins


def test_a_new_render_package_version_makes_the_thumbnails_stale(monkeypatch):
    before = tool.inputs_sha256()
    pins = tool.render_pins()
    monkeypatch.setattr(tool, "render_pins", lambda: [*pins[:-1], pins[-1] + ".post1"])
    assert tool.inputs_sha256() != before
