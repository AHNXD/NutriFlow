"""Builds every NutriFlow logo file from the hand-written marks below.

The marks are written by hand (see MARKS). The wordmarks are the app's own
display face, Alexandria at weight 600, turned into outlines here so the
files render the same everywhere without the font installed. Colours are
read from the single colour source, nutri_flow/tool/palette_seeds.json,
through the app palette's own generator (nutri_flow/tool/gen_ink_palettes.py
`derive()`), so every file uses exactly the palette slots' values; nothing
else.

    # any virtualenv, nothing system-wide
    pip install fonttools uharfbuzz cairosvg pillow
    # cairosvg needs libcairo (Homebrew: DYLD_FALLBACK_LIBRARY_PATH=/opt/homebrew/lib)
    python brand/tools/build_brand.py            # SVGs + PNG exports + app icons
    python brand/tools/build_brand.py --chosen closing-ring   # switch concept

Writes:
    brand/logo/            the chosen concept: mark, wordmarks, lockups
    brand/png/             PNG exports of the chosen concept
    brand/icon/            app-icon sources (SVG) of the chosen concept
    brand/concepts/<id>/   every concept, same file set, plus preview.png
    nutri_flow/lib/theme/brand_art.dart  the SVG sources the app draws
    nutri_flow/assets/icon/    the PNGs flutter_launcher_icons reads
    nutri_flow/android/app/src/main/res/drawable-*/splash_logo.png
    nutri_flow/ios/Runner/Assets.xcassets/LaunchImage.imageset/*.png
    NutriFlow-backend/app/templates/brand_mark.html (PDF cover mark, footer lockup)
    the platform colours: Android values*/colors.xml + splash_colors.xml,
    the iOS LaunchBackground colour set and LaunchScreen.storyboard, the
    flutter_launcher_icons colours in pubspec.yaml, web/manifest.json
"""

from __future__ import annotations

import argparse
import io
import math
import re
import sys
from pathlib import Path

import uharfbuzz as hb
from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.pens.transformPen import TransformPen

ROOT = Path(__file__).resolve().parents[2]
BRAND = ROOT / "brand"
APP = ROOT / "nutri_flow"
FONT = APP / "assets" / "fonts" / "Alexandria-Variable.ttf"

NAME_EN = "NutriFlow"
NAME_AR = "نيوتري فلو"
WEIGHT = 600

# ---- colours: the palette's own values -----------------------------------
# The single source is nutri_flow/tool/palette_seeds.json; the generator's
# derive() turns it into the light and dark palettes the app and the PDF
# use, and the logo takes its colours from the same slots.
sys.path.insert(0, str(APP / "tool"))
import gen_ink_palettes as _palette  # noqa: E402

_LIGHT, _DARK = _palette.derive(_palette.SEEDS)
COMPANION = _LIGHT["companion"]  # Forest; light `primary`, the brand tile
GREEN = _LIGHT["accent"]  # the brand green; dark `primary`, the dot
INK = _LIGHT["ink"]  # light text, the mono logo
PAPER_INK = _DARK["ink"]  # light text on dark
WHITE = _LIGHT["onCompanion"]  # on the companion; mono-reverse
PAPER = _LIGHT["canvas"]  # light canvas
NIGHT = _DARK["canvas"]  # dark canvas
DANGER = _LIGHT["danger"]  # the misuse sheet's strike-through
assert _palette.SEEDS["green"] == GREEN and _palette.SEEDS["companion"] == COMPANION

# role -> colour, per variant. `main` carries the shape; `second` the one
# accent element; `text` the wordmark.
VARIANTS = {
    # The green is 1.7:1 on the light canvas: on light grounds the whole
    # mark, dot included, is the companion (the app's light `primary`); the
    # green appears where the app uses it, on dark grounds and on the
    # companion tile.
    "light": dict(main=COMPANION, second=COMPANION, text=INK),
    "dark": dict(main=PAPER_INK, second=GREEN, text=PAPER_INK),
    "mono": dict(main=INK, second=INK, text=INK),
    "mono-reverse": dict(main=WHITE, second=WHITE, text=WHITE),
}
TILE = dict(bg=COMPANION, main=WHITE, second=GREEN)
# For the app: the colours are filled in at run time from the palette slots
# with the same values (lib/theme/brand.dart).
TEMPLATE = dict(bg="{bg}", main="{main}", second="{second}", text="{text}")

# ---- the marks, by hand, on a 48 x 48 grid -------------------------------
# Every stroke is at least 6 units (3 px at 24 px) so the mark survives the
# smallest size; every gap at least 3 units.


def _ring_arc(cx: float, cy: float, r: float, a0: float, a1: float) -> str:
    """An arc from angle a0 to a1 in degrees, clockwise from 12 o'clock."""

    def pt(a: float) -> tuple[float, float]:
        t = math.radians(a - 90)
        return cx + r * math.cos(t), cy + r * math.sin(t)

    (x0, y0), (x1, y1) = pt(a0), pt(a1)
    large = 1 if (a1 - a0) % 360 > 180 else 0
    return f"M{x0:.2f} {y0:.2f}A{r} {r} 0 {large} 1 {x1:.2f} {y1:.2f}"


def _closing_ring() -> str:
    # A ring that is not quite closed; the accent dot sits in the opening,
    # completing it. The opening faces the upper right so it never reads as
    # a power symbol.
    r, w = 15.5, 7
    gap_mid, gap = 45, 84
    d = _ring_arc(24, 24, r, gap_mid + gap / 2, gap_mid - gap / 2 + 360)
    t = math.radians(gap_mid - 90)
    cx, cy = 24 + r * math.cos(t), 24 + r * math.sin(t)
    return (
        f'<path d="{d}" fill="none" stroke="{{main}}" stroke-width="{w}" stroke-linecap="round"/>'
        f'<circle cx="{cx:.2f}" cy="{cy:.2f}" r="3.9" fill="{{second}}"/>'
    )


MARKS = {
    # A. The Arabic letter nun (ن), first letter of نيوتري: a cup with its
    # diamond-shaped dot (the calligrapher's nuqta). Read as an object it is
    # a bowl with a portion above it.
    "nun": (
        # Arms 8 units (4 px at 24 px) on whole-pixel edges; the bottom of
        # the cup is 9.5, a little heavier, the way a pen writes a nun.
        '<path d="M4 20C4 33.5 12.5 44.5 24 44.5S44 33.5 44 20A4 4 0 0 0 36 20'
        'C36 29.5 30.8 35 24 35S12 29.5 12 20A4 4 0 0 0 4 20Z" fill="{main}"/>'
        # The dot: a diamond 16 units across, corners on the pixel grid.
        '<path d="M23.1 4.9Q24 4 24.9 4.9L31.1 11.1Q32 12 31.1 12.9L24.9 19.1'
        'Q24 20 23.1 19.1L16.9 12.9Q16 12 16.9 11.1Z" fill="{second}"/>'
    ),
    # B. One unbroken wave that writes a lowercase "nu", the first letters
    # of NutriFlow and of نيوتري. The last upstroke, in the accent, rises
    # past the others: the flow going somewhere.
    "wave": (
        '<path d="M10.5 38V19.5A6.75 6.75 0 0 1 24 19.5V28.5A6.75 6.75 0 0 0 37.5 28.5" '
        'fill="none" stroke="{main}" stroke-width="7" stroke-linecap="round"/>'
        '<path d="M34 28.5V13A3.5 3.5 0 0 1 41 13V28.5Z" fill="{second}"/>'
    ),
    # C. A ring one dot short of closed: a day's target, the figure every
    # plan in the app is built around, about to be met.
    "closing-ring": _closing_ring(),
}

CONCEPT_NAMES = {
    "nun": "Nun (ن) bowl",
    "wave": "Wave (nu)",
    "closing-ring": "Closing ring",
}

# ---- wordmark outlines ----------------------------------------------------


class _Face:
    def __init__(self) -> None:
        blob = hb.Blob.from_file_path(str(FONT))
        self.face = hb.Face(blob)
        self.font = hb.Font(self.face)
        self.font.set_variations({"wght": WEIGHT})
        self.upem = self.face.upem

    def run(self, text: str, size: float, x: float, baseline: float, tracking: float = 0):
        """Outlines `text` at `size` units per em, starting at x on the
        baseline. Returns (path d, width)."""
        buf = hb.Buffer()
        buf.add_str(text)
        buf.guess_segment_properties()
        hb.shape(self.font, buf, {"kern": True, "liga": True})
        k = size / self.upem
        pen = SVGPathPen(None, ntos=lambda v: f"{v:.2f}".rstrip("0").rstrip("."))
        pen_x = 0.0
        n = len(buf.glyph_infos)
        for i, (info, pos) in enumerate(zip(buf.glyph_infos, buf.glyph_positions, strict=True)):
            tp = TransformPen(
                pen,
                (k, 0, 0, -k, x + (pen_x + pos.x_offset) * k, baseline - pos.y_offset * k),
            )
            self.font.draw_glyph_with_pen(info.codepoint, tp)
            pen_x += pos.x_advance
            if i < n - 1:
                pen_x += tracking / k if k else 0
        return pen.getCommands(), pen_x * k

    def width(self, text: str, size: float, tracking: float = 0) -> float:
        return self.run(text, size, 0, 0, tracking)[1]

    def ink_box(self, text: str, size: float):
        """(top, bottom) of the drawn glyphs relative to the baseline (y down)."""
        buf = hb.Buffer()
        buf.add_str(text)
        buf.guess_segment_properties()
        hb.shape(self.font, buf, {})
        k = size / self.upem
        top, bottom = 0.0, 0.0
        for info, pos in zip(buf.glyph_infos, buf.glyph_positions, strict=True):
            e = self.font.get_glyph_extents(info.codepoint)
            if e is None:
                continue
            gy0 = -(e.y_bearing + pos.y_offset) * k
            gy1 = -(e.y_bearing + e.height + pos.y_offset) * k
            top = min(top, gy0)
            bottom = max(bottom, gy1)
        return top, bottom


# English cap height and Arabic body are matched by eye: the Arabic line is
# set larger so its letter bodies read at the English x-height-to-cap size.
EN_SIZE = 20.0
AR_SIZE = 20.0
EN_TRACK = -0.2  # -0.01 em, the typography rule's limit for display sizes


def svg_doc(w: float, h: float, body: str, title: str) -> str:
    return (
        f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {w:.2f} {h:.2f}" '
        f'width="{w:.2f}" height="{h:.2f}" role="img" aria-label="{title}">'
        f"<title>{title}</title>{body}</svg>\n"
    )


def mark_group(concept: str, colours: dict, x: float = 0, y: float = 0, scale: float = 1) -> str:
    inner = MARKS[concept].format(**colours)
    return f'<g transform="translate({x:.2f} {y:.2f}) scale({scale})">{inner}</g>'


class Builder:
    def __init__(self) -> None:
        self.f = _Face()

    def mark(self, concept: str, v: str) -> str:
        return svg_doc(48, 48, mark_group(concept, VARIANTS[v]), NAME_EN)

    def _en(self, x: float, baseline: float, colour: str, size: float = EN_SIZE):
        d, w = self.f.run(NAME_EN, size, x, baseline, EN_TRACK * size / EN_SIZE)
        return f'<path d="{d}" fill="{colour}"/>', w

    def _ar(self, x: float, baseline: float, colour: str, size: float = AR_SIZE):
        d, w = self.f.run(NAME_AR, size, x, baseline)
        return f'<path d="{d}" fill="{colour}"/>', w

    def wordmark_en(self, v: str) -> str:
        top, bottom = self.f.ink_box(NAME_EN, EN_SIZE)
        w = self.f.width(NAME_EN, EN_SIZE, EN_TRACK)
        p, _ = self._en(0, -top, VARIANTS[v]["text"])
        return svg_doc(w, bottom - top, p, NAME_EN)

    def wordmark_ar(self, v: str) -> str:
        top, bottom = self.f.ink_box(NAME_AR, AR_SIZE)
        w = self.f.width(NAME_AR, AR_SIZE)
        p, _ = self._ar(0, -top, VARIANTS[v]["text"])
        return svg_doc(w, bottom - top, p, NAME_AR)

    def _two_lines(self, colour: str, align: str, x: float, top_y: float, ar_first: bool = False):
        """The two names on two lines, English first unless ar_first.
        Returns (svg, width, height)."""
        et, eb = self.f.ink_box(NAME_EN, EN_SIZE)
        at, ab = self.f.ink_box(NAME_AR, AR_SIZE)
        ew = self.f.width(NAME_EN, EN_SIZE, EN_TRACK)
        aw = self.f.width(NAME_AR, AR_SIZE)
        w = max(ew, aw)
        gap = 5.0

        def start(lw: float) -> float:
            if align == "center":
                return x + (w - lw) / 2
            if align == "end":
                return x + w - lw
            return x

        if ar_first:
            ar_base = top_y - at
            en_base = ar_base + ab + gap - et
            bottom = en_base + eb
        else:
            en_base = top_y - et
            ar_base = en_base + eb + gap - at
            bottom = ar_base + ab
        p1, _ = self._en(start(ew), en_base, colour)
        p2, _ = self._ar(start(aw), ar_base, colour)
        return p1 + p2, w, bottom - top_y

    def wordmark(self, v: str) -> str:
        body, w, h = self._two_lines(VARIANTS[v]["text"], "center", 0, 0)
        return svg_doc(w, h, body, f"{NAME_EN} {NAME_AR}")

    def horizontal(self, concept: str, v: str) -> str:
        c = VARIANTS[v]
        mark = 48.0
        gap = 12.0  # = clear space unit x (a quarter of the mark)
        _, tw, th = self._two_lines(c["text"], "start", 0, 0)
        top = (mark - th) / 2
        body, tw, th = self._two_lines(c["text"], "start", mark + gap, top)
        return svg_doc(mark + gap + tw, mark, mark_group(concept, c) + body, f"{NAME_EN} {NAME_AR}")

    def horizontal_rtl(self, concept: str, v: str) -> str:
        """For Arabic layouts: the mark on the right, Arabic name first, both
        names aligned to the mark."""
        c = VARIANTS[v]
        mark = 48.0
        gap = 12.0
        _, tw, th = self._two_lines(c["text"], "end", 0, 0, ar_first=True)
        top = (mark - th) / 2
        body, tw, th = self._two_lines(c["text"], "end", 0, top, ar_first=True)
        g = mark_group(concept, c, tw + gap, 0)
        return svg_doc(mark + gap + tw, mark, body + g, f"{NAME_EN} {NAME_AR}")

    def stacked(self, concept: str, v: str) -> str:
        c = VARIANTS[v]
        mark = 56.0
        _, tw, th = self._two_lines(c["text"], "center", 0, 0)
        w = max(tw, mark)
        gap = 12.0
        body, _, th = self._two_lines(c["text"], "center", (w - tw) / 2, mark + gap)
        g = mark_group(concept, c, (w - mark) / 2, 0, mark / 48)
        return svg_doc(w, mark + gap + th, g + body, f"{NAME_EN} {NAME_AR}")

    # ---- app icon sources ----
    def icon_full(self, concept: str, rounded: bool = False) -> str:
        """1024 square, brand tile, no transparency (iOS, stores, legacy
        Android). The mark fills 56% of the tile."""
        s = 1024
        k = s * 0.56 / 48
        off = (s - 48 * k) / 2
        rx = ' rx="225"' if rounded else ""
        bg = f'<rect width="{s}" height="{s}"{rx} fill="{TILE["bg"]}"/>'
        return svg_doc(s, s, bg + mark_group(concept, TILE, off, off, k), NAME_EN)

    def icon_foreground(self, concept: str, mono: str | None = None) -> str:
        """Android adaptive foreground. flutter_launcher_icons insets the
        image by 16% a side, so the image spans the middle 68% of the
        108 dp layer (73.4 dp); the mark's 48-unit grid is drawn 52 dp wide
        there, which keeps the drawn mark (44 dp) inside the 66 dp safe
        circle."""
        s = 1024
        k = s * (52 / (108 * 0.68)) / 48
        off = (s - 48 * k) / 2
        cols = TILE if mono is None else dict(main=mono, second=mono)
        return svg_doc(s, s, mark_group(concept, cols, off, off, k), NAME_EN)


def write(path: Path, text: str) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text, encoding="utf-8")


def concept_files(b: Builder, concept: str) -> dict[str, str]:
    files: dict[str, str] = {}
    for v in VARIANTS:
        files[f"mark-{v}.svg"] = b.mark(concept, v)
        files[f"wordmark-{v}.svg"] = b.wordmark(v)
        files[f"wordmark-en-{v}.svg"] = b.wordmark_en(v)
        files[f"wordmark-ar-{v}.svg"] = b.wordmark_ar(v)
        files[f"lockup-horizontal-{v}.svg"] = b.horizontal(concept, v)
        files[f"lockup-horizontal-rtl-{v}.svg"] = b.horizontal_rtl(concept, v)
        files[f"lockup-stacked-{v}.svg"] = b.stacked(concept, v)
    files["app-icon.svg"] = b.icon_full(concept)
    files["app-icon-rounded.svg"] = b.icon_full(concept, rounded=True)
    files["adaptive-foreground.svg"] = b.icon_foreground(concept)
    files["adaptive-monochrome.svg"] = b.icon_foreground(concept, mono=WHITE)
    return files


# ---- rendering (cairosvg) -------------------------------------------------


def png(svg: str, width: int | None = None, height: int | None = None) -> bytes:
    import cairosvg

    return cairosvg.svg2png(bytestring=svg.encode(), output_width=width, output_height=height)


def on_background(svg: str, size: int, bg: str, pad: float = 0.0):
    from PIL import Image

    inner = round(size * (1 - 2 * pad))
    mark = Image.open(io.BytesIO(png(svg, inner, inner))).convert("RGBA")
    canvas = Image.new("RGBA", (size, size), bg)
    o = (size - inner) // 2
    canvas.alpha_composite(mark, (o, o))
    return canvas


def preview_sheet(files: dict[str, str], title: str) -> bytes:
    """The judge's sheet: the mark at 24/48/512 px, colour and one-colour,
    light and dark, plus the lockups and the app icon."""
    from PIL import Image, ImageDraw

    W = 1700
    sheet = Image.new("RGB", (W, 1500), "#FFFFFF")
    d = ImageDraw.Draw(sheet)
    d.text((30, 20), title, fill="#000000")
    # Row 1: 512 marks: light colour, dark colour, mono on light, reverse on dark.
    x = 30
    for name, bg in [
        ("mark-light.svg", PAPER),
        ("mark-dark.svg", NIGHT),
        ("mark-mono.svg", WHITE),
        ("mark-mono-reverse.svg", NIGHT),
    ]:
        tile = on_background(files[name], 400, bg, pad=0.0)
        sheet.paste(tile.convert("RGB"), (x, 50))
        x += 410
    # Row 2: 24 and 48 px at 1:1 and the same enlarged 4x (nearest) to
    # show the real pixels.
    y = 470
    x = 30
    for name, bg in [
        ("mark-light.svg", PAPER),
        ("mark-dark.svg", NIGHT),
        ("mark-mono.svg", WHITE),
        ("mark-mono-reverse.svg", NIGHT),
    ]:
        for size in (24, 48):
            cell = on_background(files[name], size + 16, bg, pad=8 / (size + 16))
            sheet.paste(cell.convert("RGB"), (x, y))
            big = cell.resize(((size + 16) * 4, (size + 16) * 4), Image.NEAREST)
            sheet.paste(big.convert("RGB"), (x, y + 80))
            x += (size + 16) * 4 + 20
        if x > W - 400:
            x = 30
            y += 360
    # Row 3: lockups.
    y = 1170
    for name, bg, xx in [
        ("lockup-horizontal-light.svg", PAPER, 30),
        ("lockup-horizontal-dark.svg", NIGHT, 600),
    ]:
        im = Image.open(io.BytesIO(png(files[name], height=110))).convert("RGBA")
        box = Image.new("RGBA", (im.width + 40, 150), bg)
        box.alpha_composite(im, (20, 20))
        sheet.paste(box.convert("RGB"), (xx, y))
    for name, bg, xx in [("lockup-stacked-light.svg", PAPER, 1150)]:
        im = Image.open(io.BytesIO(png(files[name], height=260))).convert("RGBA")
        box = Image.new("RGBA", (im.width + 40, 300), bg)
        box.alpha_composite(im, (20, 20))
        sheet.paste(box.convert("RGB"), (xx, 1170))
    icon = Image.open(io.BytesIO(png(files["app-icon-rounded.svg"], 140, 140))).convert("RGBA")
    sheet.paste(icon.convert("RGB"), (30, 1335), icon)
    for i, s in enumerate((24, 48)):
        small = Image.open(io.BytesIO(png(files["app-icon-rounded.svg"], s, s))).convert("RGBA")
        sheet.paste(small.convert("RGB"), (200 + i * 70, 1360), small)
    out = io.BytesIO()
    sheet.save(out, "PNG")
    return out.getvalue()


def judge_renders(b: Builder, out: Path) -> None:
    """Separate PNGs for an independent judge (not part of the repo)."""
    out.mkdir(parents=True, exist_ok=True)
    for concept in MARKS:
        files = concept_files(b, concept)
        (out / f"{concept}-sheet.png").write_bytes(preview_sheet(files, CONCEPT_NAMES[concept]))
        for size in (24, 48, 512):
            for v, bg in [("light", PAPER), ("dark", NIGHT), ("mono", WHITE), ("mono-reverse", NIGHT)]:
                im = on_background(files[f"mark-{v}.svg"], size, bg, pad=0.0)
                im.save(out / f"{concept}-mark-{v}-{size}.png")
        for v, bg in [("light", PAPER), ("dark", NIGHT)]:
            from PIL import Image

            im = Image.open(io.BytesIO(png(files[f"lockup-horizontal-{v}.svg"], height=96))).convert("RGBA")
            box = Image.new("RGBA", (im.width + 48, 144), bg)
            box.alpha_composite(im, (24, 24))
            box.save(out / f"{concept}-lockup-horizontal-{v}.png")


def _rgb255(h: str) -> tuple[int, int, int]:
    h = h.lstrip("#")
    return int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16)


def misuse_sheet(concept: str) -> bytes:
    """Six ways not to use the mark, for brand-guide.md."""
    from PIL import Image, ImageDraw, ImageFilter, ImageFont

    light = VARIANTS["light"]
    m = MARKS[concept]
    cases = [
        ("Stretched", f'<g transform="translate(-4.5 6) scale(1.2 0.75)">{m.format(**light)}</g>'),
        ("Rotated", f'<g transform="rotate(-18 24 24)">{m.format(**light)}</g>'),
        ("Off-palette colours", m.format(main="#F2780C", second="#8E44AD")),
        ("Green dot on a light page", m.format(main=COMPANION, second=GREEN)),
        (
            "Outlined",
            m.format(main="none", second="none").replace("<path ", f'<path stroke="{COMPANION}" stroke-width="1.5" '),
        ),
        ("Effects (shadow, glow)", None),
    ]
    cell, pad = 300, 40
    sheet = Image.new("RGB", (cell * 3, (cell + 50) * 2), "#FFFFFF")
    draw = ImageDraw.Draw(sheet)
    font = ImageFont.load_default(size=20)
    for i, (label, body) in enumerate(cases):
        x, y = (i % 3) * cell, (i // 3) * (cell + 50)
        tile = Image.new("RGBA", (cell - 20, cell - 20), PAPER)
        inner = cell - 20 - 2 * pad
        if body is None:
            art = Image.open(io.BytesIO(png(svg_doc(48, 48, mark_group(concept, light), NAME_EN), inner, inner)))
            shadow = Image.new("RGBA", art.size, (0, 0, 0, 0))
            shadow.paste((*_rgb255(INK), 150), (0, 0), art.split()[3])
            shadow = shadow.filter(ImageFilter.GaussianBlur(6))
            tile.alpha_composite(shadow, (pad + 10, pad + 14))
            tile.alpha_composite(art.convert("RGBA"), (pad, pad))
        else:
            art = Image.open(io.BytesIO(png(svg_doc(48, 48, body, NAME_EN), inner, inner))).convert("RGBA")
            tile.alpha_composite(art, (pad, pad))
        d = ImageDraw.Draw(tile)
        d.line((14, 14, cell - 34, cell - 34), fill=DANGER, width=4)
        sheet.paste(tile.convert("RGB"), (x + 10, y + 10))
        draw.text((x + 14, y + cell + 6), "Don't: " + label, fill=INK, font=font)
    out = io.BytesIO()
    sheet.save(out, "PNG")
    return out.getvalue()


# ---- outputs for the app, the platforms and the PDF ----------------------


def write_app_assets(b: Builder, concept: str) -> None:
    from PIL import Image

    files = concept_files(b, concept)
    icon = APP / "assets" / "icon"
    icon.mkdir(parents=True, exist_ok=True)
    # No alpha: iOS rejects an app icon with an alpha channel.
    full = Image.open(io.BytesIO(png(files["app-icon.svg"], 1024, 1024))).convert("RGB")
    full.save(icon / "app_icon.png")
    Image.open(io.BytesIO(png(files["adaptive-foreground.svg"], 1024, 1024))).save(icon / "app_icon_foreground.png")
    Image.open(io.BytesIO(png(files["adaptive-monochrome.svg"], 1024, 1024))).save(icon / "app_icon_monochrome.png")
    # macOS: the rounded tile on the 824 px body of a 1024 canvas, the
    # system's icon grid (macOS does not mask icons).
    mac = Image.new("RGBA", (1024, 1024), (0, 0, 0, 0))
    body = Image.open(io.BytesIO(png(files["app-icon-rounded.svg"], 824, 824))).convert("RGBA")
    mac.alpha_composite(body, (100, 100))
    mac.save(icon / "app_icon_macos.png")

    # Launch screens: the rounded brand tile, 96 dp / pt.
    tile = files["app-icon-rounded.svg"]
    res = APP / "android" / "app" / "src" / "main" / "res"
    for density, k in [("mdpi", 1), ("hdpi", 1.5), ("xhdpi", 2), ("xxhdpi", 3), ("xxxhdpi", 4)]:
        p = res / f"drawable-{density}" / "splash_logo.png"
        p.parent.mkdir(parents=True, exist_ok=True)
        p.write_bytes(png(tile, int(96 * k), int(96 * k)))
    launch = APP / "ios" / "Runner" / "Assets.xcassets" / "LaunchImage.imageset"
    for suffix, k in [("", 1), ("@2x", 2), ("@3x", 3)]:
        (launch / f"LaunchImage{suffix}.png").write_bytes(png(tile, 96 * k, 96 * k))


def _dart_art(svg: str) -> str:
    # No <title>/label: the widget gives the logo its localized label, and
    # lib/ holds no hard-coded Arabic (test/policy/l10n_policy_test.dart).
    svg = re.sub(r"<title>.*?</title>", "", svg)
    svg = re.sub(r' role="img" aria-label="[^"]*"', "", svg)
    assert "'" not in svg and "$" not in svg and "\\" not in svg
    return svg.strip()


def _viewbox(svg: str) -> tuple[float, float]:
    m = re.search(r'viewBox="0 0 ([0-9.]+) ([0-9.]+)"', svg)
    assert m
    return float(m.group(1)), float(m.group(2))


def write_app_art(b: Builder, concept: str) -> None:
    """lib/theme/brand_art.dart: the logo as SVG source with colour
    placeholders, so the app draws it in its own palette's colours."""
    VARIANTS["template"] = {k: v for k, v in TEMPLATE.items() if k != "bg"}
    try:
        mark = _dart_art(b.mark(concept, "template"))
        ltr = _dart_art(b.horizontal(concept, "template"))
        rtl = _dart_art(b.horizontal_rtl(concept, "template"))
    finally:
        del VARIANTS["template"]
    s = 1024
    k = s * 0.56 / 48
    off = (s - 48 * k) / 2
    tile = _dart_art(
        svg_doc(
            s,
            s,
            f'<rect width="{s}" height="{s}" rx="225" fill="{{bg}}"/>'
            + mark_group(concept, {k2: v for k2, v in TEMPLATE.items() if k2 != "bg"}, off, off, k),
            NAME_EN,
        )
    )
    lw, lh = _viewbox(ltr)

    def lit(name: str, text: str) -> str:
        return f"  static const {name} =\n      '{text}';\n"

    out = (
        "// GENERATED by brand/tools/build_brand.py — do not edit by hand.\n"
        f"// Concept: {concept}. Colour placeholders: {{bg}}, {{main}}, {{second}},\n"
        "// {text}; lib/theme/brand.dart fills them from the palette.\n"
        "\n"
        "/// SVG sources of the NutriFlow logo.\n"
        "abstract final class BrandArt {\n"
        "  /// The mark alone, 48 x 48.\n" + lit("mark", mark) + "\n"
        "  /// Mark, then English over Arabic (left-to-right layouts).\n" + lit("lockup", ltr) + "\n"
        "  /// Arabic over English, then the mark on the right (right-to-left\n"
        "  /// layouts).\n" + lit("lockupRtl", rtl) + "\n"
        "  /// The app tile (the launch screen's image), 1024 x 1024.\n" + lit("tile", tile) + "\n"
        "  /// Width / height of [lockup] and [lockupRtl].\n"
        f"  static const double lockupAspect = {lw} / {lh};\n"
        "}\n"
    )
    write(APP / "lib" / "theme" / "brand_art.dart", out)


def write_pdf_mark(b: Builder, concept: str) -> None:
    """The PDF's brand macros, inline SVG whose colours come from the PDF
    palette (pdf_palettes.py, generated from the same seeds), so the PDF can
    never drift from the app:

    * brand_mark: the mark alone, for the cover when the dietitian has no
      logo of their own;
    * brand_lockup_rtl: the right-to-left lockup (the PDF is Arabic), for
      the app footer on every page. The name is the outlined wordmark: the
      brand guide forbids typing it in another face."""
    inner = MARKS[concept].format(main="{{ main }}", second="{{ second }}")
    VARIANTS["pdf"] = dict(main="{{ main }}", second="{{ second }}", text="{{ text }}")
    try:
        rtl = b.horizontal_rtl(concept, "pdf")
    finally:
        del VARIANTS["pdf"]
    w, h = _viewbox(rtl)
    body = re.sub(r"^<svg [^>]*>(<title>.*?</title>)?", "", rtl.strip())
    assert body.endswith("</svg>") and "<svg" not in body
    text = (
        "{# GENERATED by brand/tools/build_brand.py — do not edit by hand.\n"
        "   brand_mark: the NutriFlow mark for the PDF cover when the dietitian\n"
        "   has no logo of their own. brand_lockup_rtl: the right-to-left\n"
        "   lockup (outlined wordmark) for the app footer on every page; its\n"
        "   size is set in shared.css. #}\n"
        '{% macro brand_mark(main, second, size="100%") -%}\n'
        f'<svg class="nf-brand-mark" xmlns="http://www.w3.org/2000/svg" viewBox="0 0 48 48" '
        f'width="{{{{ size }}}}" height="{{{{ size }}}}" role="img" aria-label="{NAME_EN}">'
        f"{inner}</svg>\n"
        "{%- endmacro %}\n"
        "{% macro brand_lockup_rtl(main, second, text) -%}\n"
        f'<svg class="nf-brand-lockup" xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {w:g} {h:g}" '
        f'role="img" aria-label="{NAME_EN} {NAME_AR}">'
        f"{body}\n"
        "{%- endmacro %}\n"
    )
    write(ROOT / "NutriFlow-backend" / "app" / "templates" / "brand_mark.html", text)


def _sub(path: Path, pattern: str, repl: str, count: int = 1) -> None:
    """Replaces exactly `count` matches of `pattern` in `path`."""
    text = path.read_text(encoding="utf-8")
    new, n = re.subn(pattern, repl, text)
    if n != count:
        sys.exit(f"{path}: expected {count} match(es) of {pattern!r}, found {n}")
    path.write_text(new, encoding="utf-8")


def write_platform_colours() -> None:
    """The native launch screens, the adaptive icon background and the web
    manifest take the palette's values too (test/theme/brand_test.dart)."""
    res = APP / "android" / "app" / "src" / "main" / "res"
    _sub(res / "values" / "colors.xml", r'(name="ic_launcher_background">)#[0-9A-Fa-f]{6}', rf"\g<1>{COMPANION}")
    _sub(res / "values" / "splash_colors.xml", r'(name="splash_background">)#[0-9A-Fa-f]{6}', rf"\g<1>{PAPER}")
    _sub(res / "values-night" / "splash_colors.xml", r'(name="splash_background">)#[0-9A-Fa-f]{6}', rf"\g<1>{NIGHT}")

    def comps(h: str) -> str:
        r, g, b = _rgb255(h)
        return f'"alpha" : "1.000", "blue" : "0x{b:02X}", "green" : "0x{g:02X}", "red" : "0x{r:02X}"'

    colorset = APP / "ios" / "Runner" / "Assets.xcassets" / "LaunchBackground.colorset" / "Contents.json"
    text = colorset.read_text(encoding="utf-8")
    parts = re.split(r'("alpha" : "1\.000", "blue" : "0x[0-9A-F]{2}", "green" : "0x[0-9A-F]{2}", "red" : "0x[0-9A-F]{2}")', text)
    assert len(parts) == 5, "LaunchBackground: expected a light and a dark colour"
    parts[1], parts[3] = comps(PAPER), comps(NIGHT)
    colorset.write_text("".join(parts), encoding="utf-8")
    # The storyboard's copy of the light colour (Interface Builder's preview).
    r, g, b = (v / 255 for v in _rgb255(PAPER))
    _sub(
        APP / "ios" / "Runner" / "Base.lproj" / "LaunchScreen.storyboard",
        r'(<namedColor name="LaunchBackground">\s*<color )red="[0-9.]+" green="[0-9.]+" blue="[0-9.]+"',
        rf'\g<1>red="{r:.17g}" green="{g:.17g}" blue="{b:.17g}"',
    )
    pubspec = APP / "pubspec.yaml"
    _sub(pubspec, r'(adaptive_icon_background: )"#[0-9A-Fa-f]{6}"', rf'\g<1>"{COMPANION}"')
    _sub(pubspec, r'(\n    background_color: )"#[0-9A-Fa-f]{6}"', rf'\g<1>"{PAPER}"')
    _sub(pubspec, r'(\n    theme_color: )"#[0-9A-Fa-f]{6}"', rf'\g<1>"{COMPANION}"')
    manifest = APP / "web" / "manifest.json"
    _sub(manifest, r'("background_color": )"#[0-9A-Fa-f]{6}"', rf'\g<1>"{PAPER}"')
    _sub(manifest, r'("theme_color": )"#[0-9A-Fa-f]{6}"', rf'\g<1>"{COMPANION}"')


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--chosen", default="nun", choices=list(MARKS))
    ap.add_argument("--judge", type=Path, help="write judge renders here and stop")
    args = ap.parse_args()
    b = Builder()
    if args.judge:
        judge_renders(b, args.judge)
        return

    for concept in MARKS:
        files = concept_files(b, concept)
        if concept == args.chosen:
            for name, text in files.items():
                folder = "icon" if name.startswith(("app-icon", "adaptive")) else "logo"
                write(BRAND / folder / name, text)
        else:
            for name, text in files.items():
                write(BRAND / "concepts" / concept / name, text)
            (BRAND / "concepts" / concept / "preview.png").write_bytes(preview_sheet(files, CONCEPT_NAMES[concept]))
    # The chosen concept must not linger under concepts/.
    stale = BRAND / "concepts" / args.chosen
    if stale.exists():
        for p in stale.iterdir():
            p.unlink()
        stale.rmdir()

    files = concept_files(b, args.chosen)
    (BRAND / "preview.png").write_bytes(preview_sheet(files, CONCEPT_NAMES[args.chosen]))
    pngs = BRAND / "png"
    pngs.mkdir(exist_ok=True)
    for v in VARIANTS:
        (pngs / f"mark-{v}-512.png").write_bytes(png(files[f"mark-{v}.svg"], 512, 512))
        (pngs / f"lockup-horizontal-{v}.png").write_bytes(png(files[f"lockup-horizontal-{v}.svg"], height=192))
        (pngs / f"lockup-stacked-{v}.png").write_bytes(png(files[f"lockup-stacked-{v}.svg"], height=384))
    (pngs / "app-icon-1024.png").write_bytes(png(files["app-icon.svg"], 1024, 1024))
    (pngs / "misuse.png").write_bytes(misuse_sheet(args.chosen))

    write_app_assets(b, args.chosen)
    write_app_art(b, args.chosen)
    write_pdf_mark(b, args.chosen)
    write_platform_colours()
    print(f"built: chosen={args.chosen}", file=sys.stderr)


if __name__ == "__main__":
    main()
