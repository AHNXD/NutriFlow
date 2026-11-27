"""Dev-only: one deterministic sample plan for rendering PDFs offline.

The data graph `app.pdf_renderer.render_plan_pdf` takes, as
`app.plan_repository.get_plan_pdf_context` would build it: a patient with
macro targets, three days of realistic Arabic meals in blocks, drinks,
supplements, allowed and forbidden foods, a clinic profile and the app's
support contact.

Images are drawn here in memory and embedded as `data:` URIs: the PDF fetch
policy (app/fetch_policy.py) refuses local files outside app/ and any
address but the project's storage, so a `file://` photo or logo would just
be left out. Everything is the same on every run (no randomness without a
fixed seed, no clock in the data), so renders are comparable.

Used by tools/render_thumbnails.py (the app's design thumbnails),
tools/preview_pdf.py (whole sample documents) and tools/make_pdf_samples.py
(the committed review samples in docs/pdf-samples/, whose cases need the
keyword-only options of `sample_context`: logo shapes, long names, no
photos, photos of varied shapes, extra days, no support contact). The
defaults are what the thumbnails show. Its source is one of the thumbnail
inputs (tests/test_pdf_thumbnails.py): change it, then run
tools/render_thumbnails.py.
"""

from __future__ import annotations

import base64
import copy
import io
import math
import random
from functools import cache
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

# ------------------------------------------------------------------ images

# Photos are drawn at twice their size and scaled down, which anti-aliases
# every edge.
_PHOTO_W, _PHOTO_H = 480, 360
_SS = 2


def _shade(rgb: tuple[int, int, int], f: float) -> tuple[int, int, int]:
    """[rgb] lightened (f > 0) or darkened (f < 0) by |f| (0-1)."""
    if f >= 0:
        return tuple(round(c + (255 - c) * f) for c in rgb)
    return tuple(round(c * (1 + f)) for c in rgb)


def _ellipse(draw: ImageDraw.ImageDraw, cx: float, cy: float, rx: float, ry: float, fill) -> None:
    draw.ellipse((cx - rx, cy - ry, cx + rx, cy + ry), fill=fill)


def _scatter(draw, rng, box, colours, count, size):
    """[count] small rounded pieces (rice, herbs, seeds) inside [box]."""
    x0, y0, x1, y1 = box
    for _ in range(count):
        cx, cy = rng.uniform(x0, x1), rng.uniform(y0, y1)
        r = size * rng.uniform(0.6, 1.2)
        _ellipse(draw, cx, cy, r, r * rng.uniform(0.5, 1.0), rng.choice(colours))


# What each photo shows: a table colour and a few food shapes on a plate
# (or in a bowl), top-down, the way a recipe photo is usually framed.
_TABLES = {
    "omelette": (222, 204, 178),
    "oats": (214, 222, 214),
    "chicken": (196, 168, 132),
    "fish": (210, 214, 204),
    "lentils": (180, 140, 104),
    "apple": (232, 222, 206),
    "yogurt": (204, 214, 196),
    "beans": (190, 160, 124),
}


def _draw_food(name: str, draw: ImageDraw.ImageDraw, rng: random.Random, w: int, h: int) -> None:
    cx, cy = w * 0.5, h * 0.52
    plate = min(w, h) * 0.46
    bowl = name in ("oats", "lentils", "yogurt", "beans")
    # Shadow, then the plate or bowl with a rim.
    _ellipse(draw, cx + plate * 0.05, cy + plate * 0.07, plate, plate, (0, 0, 0, 46))
    _ellipse(draw, cx, cy, plate, plate, (250, 250, 247, 255))
    _ellipse(draw, cx, cy, plate * 0.80, plate * 0.80, (240, 239, 234, 255) if not bowl else (226, 224, 218, 255))
    inner = plate * (0.72 if bowl else 0.78)

    if name == "omelette":
        _ellipse(draw, cx, cy, inner * 0.80, inner * 0.62, (240, 198, 88, 255))
        _ellipse(draw, cx - inner * 0.1, cy - inner * 0.08, inner * 0.55, inner * 0.40, (247, 214, 120, 255))
        _scatter(
            draw,
            rng,
            (cx - inner * 0.6, cy - inner * 0.4, cx + inner * 0.6, cy + inner * 0.4),
            [(58, 112, 52, 255), (82, 140, 64, 255)],
            26,
            inner * 0.07,
        )
        _scatter(
            draw,
            rng,
            (cx - inner * 0.5, cy - inner * 0.3, cx + inner * 0.5, cy + inner * 0.3),
            [(250, 248, 238, 255)],
            9,
            inner * 0.06,
        )
    elif name == "oats":
        _ellipse(draw, cx, cy, inner, inner, (226, 200, 160, 255))
        _scatter(
            draw,
            rng,
            (cx - inner * 0.7, cy - inner * 0.7, cx + inner * 0.7, cy + inner * 0.7),
            [(214, 186, 140, 255), (236, 214, 178, 255)],
            70,
            inner * 0.06,
        )
        for i in range(7):
            a = i / 7 * math.tau
            _ellipse(
                draw,
                cx + math.cos(a) * inner * 0.45,
                cy + math.sin(a) * inner * 0.45,
                inner * 0.11,
                inner * 0.11,
                (92, 52, 120, 255) if i % 2 else (180, 36, 64, 255),
            )
        _ellipse(draw, cx, cy, inner * 0.18, inner * 0.12, (238, 196, 90, 255))
    elif name == "chicken":
        # Rice, grilled chicken with grill marks, sauteed vegetables.
        _ellipse(draw, cx + inner * 0.32, cy - inner * 0.18, inner * 0.46, inner * 0.40, (246, 242, 230, 255))
        _scatter(
            draw,
            rng,
            (cx, cy - inner * 0.5, cx + inner * 0.7, cy + inner * 0.15),
            [(236, 230, 214, 255), (252, 250, 242, 255)],
            90,
            inner * 0.035,
        )
        draw.rounded_rectangle(
            (cx - inner * 0.72, cy - inner * 0.42, cx + inner * 0.05, cy + inner * 0.10),
            radius=inner * 0.18,
            fill=(196, 132, 70, 255),
        )
        for i in range(4):
            x = cx - inner * 0.60 + i * inner * 0.17
            draw.line(
                (x, cy - inner * 0.38, x + inner * 0.12, cy + inner * 0.06),
                fill=(120, 70, 34, 255),
                width=max(2, round(inner * 0.035)),
            )
        _scatter(
            draw,
            rng,
            (cx - inner * 0.55, cy + inner * 0.20, cx + inner * 0.55, cy + inner * 0.62),
            [(232, 120, 40, 255), (96, 156, 60, 255), (238, 196, 70, 255)],
            22,
            inner * 0.08,
        )
    elif name == "fish":
        draw.rounded_rectangle(
            (cx - inner * 0.70, cy - inner * 0.30, cx + inner * 0.25, cy + inner * 0.18),
            radius=inner * 0.2,
            fill=(236, 214, 182, 255),
        )
        draw.rounded_rectangle(
            (cx - inner * 0.64, cy - inner * 0.26, cx + inner * 0.18, cy - inner * 0.02),
            radius=inner * 0.12,
            fill=(214, 168, 110, 255),
        )
        for i in range(3):
            _ellipse(
                draw,
                cx + inner * 0.48,
                cy - inner * 0.35 + i * inner * 0.30,
                inner * 0.17,
                inner * 0.13,
                (226, 118, 48, 255),
            )
        _ellipse(draw, cx - inner * 0.15, cy + inner * 0.45, inner * 0.16, inner * 0.10, (246, 220, 70, 255))
        _scatter(
            draw,
            rng,
            (cx - inner * 0.6, cy + inner * 0.25, cx + inner * 0.2, cy + inner * 0.6),
            [(70, 130, 56, 255)],
            14,
            inner * 0.05,
        )
    elif name == "lentils":
        _ellipse(draw, cx, cy, inner, inner, (226, 140, 56, 255))
        _ellipse(draw, cx - inner * 0.15, cy - inner * 0.15, inner * 0.6, inner * 0.6, (234, 158, 74, 255))
        _scatter(
            draw,
            rng,
            (cx - inner * 0.3, cy - inner * 0.3, cx + inner * 0.3, cy + inner * 0.3),
            [(70, 124, 52, 255)],
            12,
            inner * 0.04,
        )
        draw.arc(
            (cx - inner * 0.35, cy - inner * 0.25, cx + inner * 0.35, cy + inner * 0.25),
            200,
            340,
            fill=(248, 236, 210, 255),
            width=max(2, round(inner * 0.05)),
        )
        # Toast beside the bowl.
        tx, ty = cx + plate * 0.92, cy + plate * 0.55
        draw.rounded_rectangle(
            (tx - plate * 0.30, ty - plate * 0.30, tx + plate * 0.30, ty + plate * 0.26),
            radius=plate * 0.08,
            fill=(176, 116, 58, 255),
        )
        draw.rounded_rectangle(
            (tx - plate * 0.25, ty - plate * 0.24, tx + plate * 0.25, ty + plate * 0.20),
            radius=plate * 0.06,
            fill=(214, 164, 104, 255),
        )
    elif name == "apple":
        for i in range(6):
            a = i / 6 * math.tau + 0.3
            x, y = cx + math.cos(a) * inner * 0.48, cy + math.sin(a) * inner * 0.48
            _ellipse(draw, x, y, inner * 0.26, inner * 0.17, (196, 40, 44, 255))
            _ellipse(draw, x, y, inner * 0.22, inner * 0.12, (250, 236, 200, 255))
        _ellipse(draw, cx, cy, inner * 0.24, inner * 0.24, (168, 112, 60, 255))
        _ellipse(draw, cx - inner * 0.05, cy - inner * 0.05, inner * 0.14, inner * 0.14, (190, 134, 78, 255))
    elif name == "yogurt":
        _ellipse(draw, cx, cy, inner, inner, (248, 248, 242, 255))
        _scatter(
            draw,
            rng,
            (cx - inner * 0.6, cy - inner * 0.6, cx + inner * 0.6, cy + inner * 0.6),
            [(126, 176, 96, 255), (170, 206, 140, 255)],
            30,
            inner * 0.07,
        )
        _scatter(
            draw,
            rng,
            (cx - inner * 0.3, cy - inner * 0.3, cx + inner * 0.3, cy + inner * 0.3),
            [(56, 120, 60, 255)],
            8,
            inner * 0.08,
        )
        _ellipse(draw, cx + inner * 0.1, cy - inner * 0.1, inner * 0.2, inner * 0.14, (214, 188, 60, 200))
    elif name == "beans":
        _ellipse(draw, cx, cy, inner, inner, (150, 96, 54, 255))
        _scatter(
            draw,
            rng,
            (cx - inner * 0.7, cy - inner * 0.7, cx + inner * 0.7, cy + inner * 0.7),
            [(122, 76, 40, 255), (170, 114, 66, 255)],
            70,
            inner * 0.07,
        )
        _ellipse(draw, cx, cy, inner * 0.38, inner * 0.30, (196, 170, 40, 230))
        _scatter(
            draw,
            rng,
            (cx - inner * 0.4, cy - inner * 0.4, cx + inner * 0.4, cy + inner * 0.4),
            [(200, 40, 40, 255), (70, 130, 56, 255)],
            12,
            inner * 0.05,
        )


def _grain(img: Image.Image, table: tuple[int, int, int], rng: random.Random) -> None:
    """A linen or wood grain over [img]: faint horizontal bands."""
    draw = ImageDraw.Draw(img, "RGBA")
    for y in range(0, img.height, 6 * _SS):
        draw.rectangle((0, y, img.width, y + 3 * _SS), fill=(*_shade(table, rng.uniform(-0.05, 0.05)), 90))


@cache
def photo(name: str, size: tuple[int, int] | None = None) -> str:
    """A JPEG data: URI of a top-down sample food photo, [size] pixels
    (width, height; 480 x 360 when omitted).

    The dish is composed in the 4:3 frame at the centre of any [size], the
    rest is more of the table, as a photographer frames a dish: the photo
    box's one crop rule (cover, centred) then shows every dish the same way
    whatever its photo's shape, which is what the samples check."""
    out_w, out_h = size or (_PHOTO_W, _PHOTO_H)
    w, h = out_w * _SS, out_h * _SS
    # The centred 4:3 frame the dish is drawn in.
    fw, fh = (w, round(w * 3 / 4)) if w * 3 <= h * 4 else (round(h * 4 / 3), h)
    table = _TABLES[name]
    img = Image.new("RGB", (w, h), table)
    _grain(img, table, random.Random(f"{name}/table"))
    frame = Image.new("RGB", (fw, fh), table)
    rng = random.Random(name)
    _grain(frame, table, rng)
    draw = ImageDraw.Draw(frame, "RGBA")
    _draw_food(name, draw, rng, fw, fh)
    # A napkin corner in the frame, as food photos usually have.
    draw.polygon([(0, fh * 0.72), (fw * 0.2, fh), (0, fh)], fill=(250, 248, 240, 230))
    img.paste(frame, ((w - fw) // 2, (h - fh) // 2))
    img = img.filter(ImageFilter.GaussianBlur(0.6 * _SS)).resize((out_w, out_h), Image.LANCZOS)
    buffer = io.BytesIO()
    img.save(buffer, format="JPEG", quality=80, optimize=True)
    return "data:image/jpeg;base64," + base64.b64encode(buffer.getvalue()).decode("ascii")


@cache
def logo() -> str:
    """A PNG data: URI of a square, transparent sample clinic logo: a
    leaf and a fruit in a ring. Invented for the sample; no real clinic's."""
    size = 512 * _SS
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)
    c = size / 2
    ring, leaf, fruit = (128, 62, 44, 255), (96, 128, 52, 255), (222, 132, 58, 255)
    _ellipse(draw, c, c, size * 0.48, size * 0.48, ring)
    _ellipse(draw, c, c, size * 0.42, size * 0.42, (255, 250, 242, 255))
    # The fruit, with a leaf rising from its stem.
    _ellipse(draw, c, c + size * 0.08, size * 0.20, size * 0.19, fruit)
    _ellipse(draw, c - size * 0.06, c + size * 0.03, size * 0.06, size * 0.05, (240, 176, 110, 255))
    draw.line((c, c - size * 0.10, c + size * 0.02, c - size * 0.16), fill=ring, width=size // 40)
    leaf_pts = [
        (c + size * 0.02, c - size * 0.13),
        (c + size * 0.10, c - size * 0.24),
        (c + size * 0.24, c - size * 0.25),
        (c + size * 0.18, c - size * 0.14),
    ]
    draw.polygon(leaf_pts, fill=leaf)
    img = img.resize((512, 512), Image.LANCZOS)
    buffer = io.BytesIO()
    img.save(buffer, format="PNG", optimize=True)
    return "data:image/png;base64," + base64.b64encode(buffer.getvalue()).decode("ascii")


# Logos of other shapes, for the review samples (tools/make_pdf_samples.py):
# a wide wordmark (4:1), a tall emblem (1:3), and a square mark on a flat,
# opaque white JPEG background, which the renderer must knock out
# (app/logo_image.py). Invented for the sample, like the ring logo; the
# Latin wordmark is drawn with the bundled Cairo font, so no system font
# is involved.
_FONT = Path(__file__).resolve().parents[1] / "app" / "fonts" / "Cairo-Variable.ttf"
_OLIVE, _CORAL, _CREAM = (88, 112, 44, 255), (214, 104, 70, 255), (255, 248, 236, 255)


def _mark(draw: ImageDraw.ImageDraw, cx: float, cy: float, r: float) -> None:
    """A leaf over a fruit in a filled disc: the sample clinics' mark."""
    _ellipse(draw, cx, cy, r, r, _OLIVE)
    _ellipse(draw, cx, cy + r * 0.18, r * 0.46, r * 0.44, _CORAL)
    draw.polygon(
        [
            (cx, cy - r * 0.18),
            (cx + r * 0.22, cy - r * 0.62),
            (cx + r * 0.52, cy - r * 0.58),
            (cx + r * 0.34, cy - r * 0.26),
        ],
        fill=_CREAM,
    )


def _fitted(text: str, width: float, max_size: float) -> ImageFont.FreeTypeFont:
    """The Cairo font at the largest size up to [max_size] at which [text]
    is [width] wide or narrower."""
    font = ImageFont.truetype(str(_FONT), round(max_size))
    scale = min(1.0, width / font.getlength(text))
    return ImageFont.truetype(str(_FONT), max(1, int(max_size * scale)))


def _data_uri(img: Image.Image, fmt: str) -> str:
    buffer = io.BytesIO()
    if fmt == "JPEG":
        img.convert("RGB").save(buffer, format="JPEG", quality=90)
    else:
        img.save(buffer, format="PNG", optimize=True)
    return f"data:image/{fmt.lower()};base64," + base64.b64encode(buffer.getvalue()).decode("ascii")


@cache
def shaped_logo(shape: str) -> str:
    """A data: URI of the sample clinic logo in [shape] ("ring": the square
    transparent logo() the thumbnails use; "wide", "tall", "square-flat")."""
    if shape == "ring":
        return logo()
    if shape == "wide":  # 1200 x 300: the mark, then a two-line wordmark
        w, h = 1200 * _SS, 300 * _SS
        img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        draw = ImageDraw.Draw(img)
        _mark(draw, h * 0.5, h * 0.5, h * 0.44)
        # The wordmark fills the rest of the width, as a real wide logo's
        # artwork does (no transparent padding at the end).
        left, room = h * 1.08, w - h * 1.08 - h * 0.04
        big = _fitted("OLIVA", room, h * 0.50)
        small = _fitted("NUTRITION & WELLNESS", room, h * 0.30)
        draw.text((left, h * 0.30), "OLIVA", font=big, fill=_OLIVE, anchor="lm")
        draw.text((left, h * 0.76), "NUTRITION & WELLNESS", font=small, fill=_CORAL, anchor="lm")
    elif shape == "tall":  # 300 x 900: the mark on a stem of leaves, a word below
        w, h = 300 * _SS, 900 * _SS
        img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        draw = ImageDraw.Draw(img)
        _mark(draw, w * 0.5, w * 0.5, w * 0.44)
        draw.rectangle((w * 0.47, w * 0.94, w * 0.53, h * 0.80), fill=_OLIVE)
        for i in range(4):
            y = w * 1.15 + i * w * 0.42
            side = 1 if i % 2 else -1
            draw.polygon(
                [(w * 0.5, y), (w * 0.5 + side * w * 0.36, y - w * 0.16), (w * 0.5 + side * w * 0.30, y + w * 0.06)],
                fill=_OLIVE,
            )
        word = ImageFont.truetype(str(_FONT), round(w * 0.22))
        draw.text((w * 0.5, h * 0.90), "OLIVA", font=word, fill=_CORAL, anchor="mm")
    elif shape == "square-flat":  # 600 x 600 JPEG: the mark on opaque white
        w = h = 600 * _SS
        img = Image.new("RGB", (w, h), (255, 255, 255))
        draw = ImageDraw.Draw(img)
        _mark(draw, w * 0.5, h * 0.42, w * 0.30)
        word = ImageFont.truetype(str(_FONT), round(w * 0.12))
        draw.text((w * 0.5, h * 0.86), "OLIVA", font=word, fill=_OLIVE, anchor="mm")
        return _data_uri(img.resize((w // _SS, h // _SS), Image.LANCZOS), "JPEG")
    else:
        raise ValueError(f"unknown logo shape {shape!r}")
    return _data_uri(img.resize((w // _SS, h // _SS), Image.LANCZOS), "PNG")


# -------------------------------------------------------------------- data


def _ing(item: str, amount=None, unit: str = "", sub: dict | None = None) -> dict:
    ing = {"item": item, "amount": amount, "unit": unit}
    if sub:
        ing["sub"] = sub
    return ing


# Bank recipes, as plan_meals.recipe carries them.
RECIPES: dict[str, dict] = {
    "omelette": {
        "name": "أومليت السبانخ بالجبن القريش",
        "photo": "omelette",
        "tip": "تكفي ملعقة صغيرة من زيت الزيتون مع مقلاة غير لاصقة.",
        "steps": [
            "يُسخَّن زيت الزيتون في مقلاة غير لاصقة على نار متوسطة.",
            "تُضاف السبانخ حتى تذبل، ثم يُضاف البيض المخفوق.",
            "يُوزَّع الجبن القريش على الوجه ويُطهى حتى يتماسك.",
        ],
        "ingredients": [
            _ing("بيض", 2, "حبة"),
            _ing("سبانخ طازجة", 50, "غرام"),
            _ing("جبن قريش", 30, "غرام"),
            _ing("زيت زيتون", 1, "ملعقة صغيرة"),
        ],
    },
    "chicken": {
        "name": "صدر دجاج مشوي مع أرز بسمتي وخضار سوتيه",
        "photo": "chicken",
        "tip": "نقع الأرز ٢٠ دقيقة قبل الطهي يقلّل وقت الطهي.",
        "steps": [
            "يُتبَّل صدر الدجاج بالليمون والثوم والبهارات ويُترك ١٥ دقيقة.",
            "يُشوى على شواية ساخنة ٦ دقائق لكل جهة.",
            "تُقلَّب الخضار سوتيه بقليل من الزيت وتُقدَّم مع الأرز.",
        ],
        "ingredients": [
            _ing("صدر دجاج", 150, "غرام"),
            _ing("أرز بسمتي مطبوخ", 100, "غرام"),
            _ing("كوسا وجزر", 100, "غرام"),
            # An ingredient that is a preparation in its own right.
            _ing(
                "صوص الزبادي بالثوم",
                2,
                "ملعقة",
                sub={
                    "ingredients": [
                        _ing("زبادي يوناني", 3, "ملاعق"),
                        _ing("ثوم مهروس", 1, "فص"),
                        _ing("عصير ليمون", 1, "ملعقة صغيرة"),
                    ],
                    "steps": ["يُخلط الزبادي مع الثوم والليمون حتى يتجانس.", "يُحفظ في الثلاجة حتى التقديم."],
                },
            ),
        ],
    },
    "lentils": {
        "name": "شوربة عدس مع توست أسمر",
        "photo": "lentils",
        "tip": "يُفضّل تناولها قبل النوم بساعتين على الأقل.",
        "steps": [
            "يُغسل العدس جيدًا ويُسلق مع البصل والجزر حتى ينضج.",
            "يُهرس ويُتبَّل بالكمون والليمون ويُقدَّم مع التوست.",
        ],
        "ingredients": [
            _ing("عدس أحمر", 60, "غرام"),
            _ing("بصل وجزر", 80, "غرام"),
            _ing("توست أسمر", 1, "شريحة"),
            _ing("كمون وليمون", None, ""),
        ],
    },
    "oats": {
        "name": "شوفان بالحليب والتوت وبذور الشيا",
        "photo": "oats",
        "tip": "يُحضَّر من الليلة السابقة ويُحفظ في الثلاجة.",
        "steps": ["يُخلط الشوفان مع الحليب وبذور الشيا.", "يُترك في الثلاجة ليلة كاملة ويُزيَّن بالتوت."],
        "ingredients": [
            _ing("شوفان", 40, "غرام"),
            _ing("حليب قليل الدسم", 200, "مل"),
            _ing("توت مشكّل", 70, "غرام"),
            _ing("بذور الشيا", 1, "ملعقة صغيرة"),
        ],
    },
    "fish": {
        "name": "فيليه سمك هامور مشوي مع بطاطا حلوة",
        "photo": "fish",
        "tip": "اعصر الليمون على السمك بعد الشوي لا قبله.",
        "steps": [
            "يُتبَّل السمك بالكمون والكزبرة والثوم.",
            "يُشوى في الفرن ١٢ دقيقة على حرارة ٢٠٠ درجة.",
            "تُشوى البطاطا الحلوة شرائح بجانبه.",
        ],
        "ingredients": [
            _ing("فيليه هامور", 160, "غرام"),
            _ing("بطاطا حلوة", 120, "غرام"),
            _ing("ليمون", 0.5, "حبة"),
            _ing("زيت زيتون", 1, "ملعقة صغيرة"),
        ],
    },
    "salad": {
        "name": "سلطة يونانية بجبن الفيتا",
        "photo": None,
        "tip": None,
        "ingredients": [
            _ing("خيار", 1, "حبة"),
            _ing("طماطم", 1, "حبة"),
            _ing("جبن فيتا", 20, "غرام"),
            _ing("زيتون أسود", 5, "حبات"),
        ],
    },
    "yogurt": {
        "name": "زبادي يوناني بالخيار والنعناع",
        "photo": "yogurt",
        "tip": None,
        "ingredients": [_ing("زبادي يوناني", 170, "غرام"), _ing("خيار مبشور", 0.5, "حبة"), _ing("نعناع", None, "")],
    },
    "beans": {
        "name": "فول مدمس بزيت الزيتون والكمون",
        "photo": "beans",
        "tip": "يُقدَّم مع خبز أسمر بدل الأبيض.",
        "steps": ["يُسخَّن الفول ويُهرس قليلًا.", "يُضاف الليمون والكمون وملعقة زيت الزيتون."],
        "ingredients": [
            _ing("فول مدمس", 150, "غرام"),
            _ing("خبز أسمر", 0.5, "رغيف"),
            _ing("زيت زيتون", 1, "ملعقة صغيرة"),
            _ing("طماطم وبقدونس", 50, "غرام"),
        ],
    },
}

# A hand-entered dish with its own photo (plan_meals.custom_image_url).
_APPLE = {
    "custom_name": "تفاحة مع ملعقة زبدة لوز",
    "custom_photo": "apple",
    "custom_ingredients": [_ing("تفاح", 1, "حبة"), _ing("زبدة لوز", 1, "ملعقة")],
}

# Each day: its motivational line and its blocks, each block a meal type
# with its dishes (bank recipes by key, or the hand-entered dish).
DAYS = [
    (
        "البداية دائمًا أصعب خطوة، وقد تمّت بالفعل.",
        [("breakfast", ["omelette"]), ("snack", [_APPLE]), ("lunch", ["chicken"]), ("dinner", ["lentils"])],
    ),
    (
        "الاستمرارية أهم من الكمال.",
        [("breakfast", ["oats"]), ("lunch", ["fish", "salad"]), ("dinner", ["yogurt"])],
    ),
    (
        "اشرب كوب ماء قبل كل وجبة.",
        [("breakfast", ["beans"]), ("snack", [_APPLE]), ("lunch", ["chicken"]), ("dinner", ["lentils"])],
    ),
]

# Portions (meal_food_items) for a portions or mixed plan, per meal type:
# group portions (exchange_group, no food) and bank foods.
PORTIONS: dict[str, list[dict]] = {
    "breakfast": [
        {"exchange_group": "starch", "portions": 2, "kcal": 160, "note": "خبز أسمر أو شوفان"},
        {
            "name": "بيض مسلوق",
            "household_measure": "حبة كبيرة",
            "portions": 2,
            "kcal": 150,
            "exchanges": [{"group": "meat", "count": 2}, {"group": "fat", "count": 1}],
        },
        {"exchange_group": "vegetable", "portions": 1, "kcal": 25},
    ],
    "snack": [{"exchange_group": "fruit", "portions": 1, "kcal": 60, "note": "تفاحة أو برتقالة"}],
    "lunch": [
        {"exchange_group": "meat", "portions": 4, "kcal": 220, "note": "دجاج أو سمك مشوي"},
        {"exchange_group": "starch", "portions": 2, "kcal": 160},
        {"exchange_group": "vegetable", "portions": 2, "kcal": 50},
        {"exchange_group": "fat", "portions": 1, "kcal": 45},
    ],
    "dinner": [
        {"exchange_group": "milk", "portions": 1, "kcal": 90, "note": "زبادي قليل الدسم"},
        {"exchange_group": "fruit", "portions": 1, "kcal": 60},
    ],
}

# No birth date: the printed age would change with the date of the render.
PATIENT = {"height_cm": 164, "goal": "lose"}

# The measurements a review sample prints in its summary (the
# `measurements` option; plans.pdf_measurements): eight weekly visits, the
# first with every measurement, later ones with fewer (so some latest
# values are older than the last visit), and the dietitian's custom
# fields, one with a 40-character label and one archived (its value stays
# in the history).
SAMPLE_OWNER = "00000000-0000-4000-8000-00000000d1e7"
GRIP_FIELD = "00000000-0000-4000-8000-0000000000f1"
LONG_FIELD = "00000000-0000-4000-8000-0000000000f2"
SLEEP_FIELD = "00000000-0000-4000-8000-0000000000f3"
ENERGY_FIELD = "00000000-0000-4000-8000-0000000000f4"
MEASUREMENT_FIELDS = (
    {"id": GRIP_FIELD, "owner_id": SAMPLE_OWNER, "label": "قوة القبضة", "unit": "كغ", "decimals": 1, "sort_order": 0},
    {
        "id": LONG_FIELD,
        "owner_id": SAMPLE_OWNER,
        "label": "قوة قبضة اليد اليمنى بجهاز القياس الرقمي",
        "unit": "كغ",
        "decimals": 1,
        "sort_order": 1,
    },
    {
        "id": SLEEP_FIELD,
        "owner_id": SAMPLE_OWNER,
        "label": "ساعات النوم",
        "unit": "ساعة",
        "decimals": 1,
        "sort_order": 2,
    },
    {
        "id": ENERGY_FIELD,
        "owner_id": SAMPLE_OWNER,
        "label": "مستوى الطاقة",
        "unit": "",
        "decimals": 0,
        "sort_order": 3,
        "archived": True,
    },
)


def _visit(n: int, on: str, **values) -> dict:
    custom = values.pop("custom", {})
    return {
        "id": f"00000000-0000-4000-8000-0000000001{n:02d}",
        "patient_id": "sample-patient",
        "measured_on": on,
        "created_at": f"{on}T08:30:00+00:00",
        "custom_values": custom,
        **values,
    }


MEASUREMENTS = (
    _visit(
        1,
        "2026-09-25",
        weight_kg=92.4,
        height_cm=164,
        target_weight_kg=75,
        waist_cm=104,
        hip_cm=118,
        neck_cm=38.5,
        chest_cm=108,
        arm_cm=34,
        thigh_cm=64,
        calf_cm=40.5,
        body_fat_pct=38.6,
        fat_mass_kg=35.7,
        muscle_mass_kg=31.2,
        body_water_pct=44.8,
        bone_mass_kg=2.6,
        visceral_fat_level=12,
        bmr_kcal=1640,
        systolic_mmhg=134,
        diastolic_mmhg=88,
        resting_hr_bpm=82,
        custom={GRIP_FIELD: 24.5, LONG_FIELD: 23.0, SLEEP_FIELD: 5.5, ENERGY_FIELD: 4},
    ),
    _visit(
        2, "2026-10-02", weight_kg=91.1, waist_cm=103, systolic_mmhg=130, diastolic_mmhg=86, custom={SLEEP_FIELD: 6}
    ),
    _visit(3, "2026-10-09", weight_kg=90.2, waist_cm=101.5, hip_cm=116, body_fat_pct=37.9, custom={ENERGY_FIELD: 6}),
    _visit(4, "2026-10-16", weight_kg=89.6, resting_hr_bpm=78, custom={SLEEP_FIELD: 6.5}),
    _visit(
        5,
        "2026-10-23",
        weight_kg=88.3,
        waist_cm=99,
        hip_cm=114.5,
        body_fat_pct=36.8,
        fat_mass_kg=32.5,
        muscle_mass_kg=31.5,
        body_water_pct=45.6,
        visceral_fat_level=11,
        bmr_kcal=1625,
        custom={GRIP_FIELD: 25.5, LONG_FIELD: 24.5},
    ),
    _visit(6, "2026-10-30", weight_kg=87.9, systolic_mmhg=126, diastolic_mmhg=82, custom={SLEEP_FIELD: 7}),
    _visit(
        7,
        "2026-11-06",
        weight_kg=86.7,
        waist_cm=97,
        hip_cm=113,
        neck_cm=37,
        arm_cm=33,
        thigh_cm=62,
        body_fat_pct=35.9,
        fat_mass_kg=31.1,
        muscle_mass_kg=31.8,
        resting_hr_bpm=74,
    ),
    _visit(
        8,
        "2026-11-13",
        weight_kg=85.8,
        waist_cm=95.5,
        body_fat_pct=35.2,
        systolic_mmhg=122,
        diastolic_mmhg=80,
        custom={GRIP_FIELD: 26.5, SLEEP_FIELD: 7.5},
    ),
)

DIETITIAN = {
    "name": "د. سارة العتيبي",
    "clinic_name": "عيادة سارة للتغذية العلاجية",
    "phone": "+966 50 123 4567",
    "email": "clinic@example.com",
    "address": "الرياض، حي النخيل",
}

APP_SETTINGS = {
    "support_phone": "+966 11 234 5678",
    "support_email": "help@example.com",
    "support_website": "https://example.com/help",
}

DRINKS = [
    {
        "name": "مشروب الزنجبيل والليمون",
        "timing": "قبل الفطور",
        "steps": ["يُبشر الزنجبيل ويُنقع في ماء دافئ ٥ دقائق.", "يُصفّى ويُضاف عصير الليمون قبل الشرب مباشرة."],
        "ingredients": [_ing("زنجبيل مبشور", 1, "ملعقة صغيرة"), _ing("ليمون", 0.5, "حبة"), _ing("ماء دافئ", 250, "مل")],
    },
    {
        "name": "شاي أخضر بالنعناع",
        "timing": "بعد الغداء",
        "ingredients": [_ing("شاي أخضر", 1, "كيس"), _ing("نعناع طازج", 4, "أوراق")],
    },
]

SUPPLEMENTS = [
    {"dose": "1000 وحدة", "timing": "بعد الفطور", "notes": "مع وجبة تحتوي دهون", "supplement": {"name": "فيتامين د"}},
    {
        "dose": None,
        "timing": None,
        "notes": None,
        "supplement": {
            "name": "أوميغا 3",
            "default_dose": "1000 ملغ",
            "default_timing": "بعد الغداء",
            "default_notes": "يُحفظ في الثلاجة",
        },
    },
    {"dose": "200 ملغ", "timing": "قبل النوم", "notes": "يساعد على الاسترخاء", "supplement": {"name": "مغنيسيوم"}},
]

ALLOWED = {
    "بروتينات": ["دجاج منزوع الجلد", "سمك", "بيض", "لحم بقري قليل الدهن", "تونة بالماء"],
    "نشويات": ["أرز بسمتي", "شوفان", "بطاطا حلوة", "خبز أسمر"],
    "خضار": ["خيار", "بروكلي", "سبانخ", "فلفل ألوان"],
    "دهون صحية": ["أفوكادو", "زيت زيتون", "لوز نيء"],
}
FORBIDDEN = {
    "سكريات": ["مشروبات غازية", "حلويات جاهزة", "عصائر معلّبة"],
    "مقليات": ["بطاطس مقلية", "وجبات سريعة"],
    "أخرى": ["صلصات جاهزة", "مايونيز"],
}

# The long names of the review samples: a patient name of 60+ characters in
# several words (the cover must wrap it on word boundaries, a running
# header may shorten it), and a long clinic and dietitian name. Invented.
LONG_PATIENT_NAME = "عبدالرحمن بن محمد بن عبدالعزيز بن سلطان آل عبداللطيف القحطاني الدوسري"
LONG_DIETITIAN_NAME = "د. سارة بنت عبدالله بن فهد العتيبي"
LONG_CLINIC_NAME = "مركز الدكتورة سارة بنت عبدالله العتيبي للتغذية العلاجية وإدارة الوزن وأمراض السكري"

# Photo sizes (width, height) for `photo_shapes`: landscape, wide, portrait,
# tall and square, so every layout's crop rule meets every shape.
PHOTO_SHAPES: dict[str, tuple[int, int]] = {
    "omelette": (480, 360),
    "chicken": (640, 360),
    "oats": (360, 480),
    "fish": (420, 420),
    "lentils": (300, 450),
    "apple": (360, 540),
    "yogurt": (400, 400),
    "beans": (560, 315),
}

# The crowded day: a real day's meals in their order (breakfast, a snack,
# lunch, a second snack, dinner, a late snack), each main meal with a
# second dish, so it runs over two sheets or more in every design.
CROWDED_DAY = [
    ("breakfast", ["omelette", "beans"]),
    ("snack", [_APPLE]),
    ("lunch", ["chicken", "salad"]),
    ("snack", ["yogurt"]),
    ("dinner", ["fish", "lentils"]),
    ("snack", ["oats"]),
]

# The extra days `extra_days` can append, by kind.
EXTRA_DAY_KINDS = ("single", "crowded", "portions")


def _dish(entry, block_id: str, day_id: str, meal_type: str, order: int, n: int, picture=photo) -> dict:
    """One plan_meals row; [picture] maps a photo name to its URL (None:
    the dish has no photo)."""
    base = {
        "id": f"{day_id}-m{n}",
        "plan_day_id": day_id,
        "day_meal_id": block_id,
        "meal_type": meal_type,
        "sort_order": order,
    }
    if isinstance(entry, dict):  # hand-entered
        return {
            **base,
            "custom_name": entry["custom_name"],
            "custom_image_url": picture(entry["custom_photo"]) if picture else None,
            "custom_ingredients": copy.deepcopy(entry["custom_ingredients"]),
            "recipe": None,
        }
    r = RECIPES[entry]
    recipe = {k: copy.deepcopy(v) for k, v in r.items() if k != "photo"}
    recipe["image_url"] = picture(r["photo"]) if r["photo"] and picture else None
    return {**base, "custom_name": None, "custom_ingredients": None, "recipe": recipe}


def _portion(p: dict, block_id: str, day_id: str, meal_type: str, order: int, n: int) -> dict:
    group = p.get("exchange_group")
    return {
        "id": f"{day_id}-f{n}",
        "plan_day_id": day_id,
        "day_meal_id": block_id,
        "meal_type": meal_type,
        "food_id": None if group else f"food-{n}",
        "name": p.get("name"),
        "exchange_group": group,
        "household_measure": p.get("household_measure"),
        "portions": p["portions"],
        "exchanges": p.get("exchanges") or [{"group": group, "count": p["portions"]}],
        "kcal": p["kcal"],
        "note": p.get("note"),
        "sort_order": order,
    }


def _day(number: int, motivation: str | None, blocks: list, style: str, picture=photo) -> dict:
    day_id = f"d{number}"
    day = {"id": day_id, "day_number": number, "motivational_text": motivation, "blocks": [], "meals": [], "foods": []}
    for position, (meal_type, dishes) in enumerate(blocks):
        block_id = f"{day_id}-b{position}"
        day["blocks"].append(
            {"id": block_id, "plan_day_id": day_id, "meal_type": meal_type, "title": None, "position": position}
        )
        order = 0
        if style != "portions":
            for entry in dishes:
                day["meals"].append(_dish(entry, block_id, day_id, meal_type, order, len(day["meals"]), picture))
                order += 1
        if style != "recipes":
            # A mixed plan keeps a portion block only for the first meal of
            # the day, so it shows both kinds side by side.
            portions = PORTIONS.get(meal_type, []) if style == "portions" or position == 0 else []
            for p in portions:
                day["foods"].append(_portion(p, block_id, day_id, meal_type, order, len(day["foods"])))
                order += 1
    return day


def _extra_day(kind: str, number: int, style: str, picture) -> dict:
    """An extra day of [kind] (EXTRA_DAY_KINDS): a day with a single meal,
    a day too long for one sheet (every block of the three days), or a day
    of portion lines only (every meal as portions, whatever the style)."""
    if kind == "single":
        return _day(number, None, [("breakfast", ["omelette"])], style, picture)
    if kind == "crowded":
        return _day(number, "يوم مزدحم لاختبار انكسار الصفحات.", CROWDED_DAY, style, picture)
    if kind == "portions":
        blocks = [("breakfast", []), ("snack", []), ("lunch", []), ("snack", []), ("dinner", [])]
        return _day(number, "يوم بالحصص فقط: اختر من كل مجموعة ما تحب.", blocks, "portions", picture)
    raise ValueError(f"unknown extra day {kind!r}")


def sample_context(
    layout_id: str = "fresh_ink",
    theme_id: str = "nutriflow",
    *,
    style: str = "recipes",
    edge_cases: bool = False,
    watermark: bool = True,
    with_logo: bool = True,
    closing: str | None = None,
    logo_shape: str = "ring",
    long_names: bool = False,
    photos: bool = True,
    photo_shapes: bool = False,
    days: int = 3,
    extra_days: tuple[str, ...] = (),
    support_contact: bool = True,
    measurements: bool = False,
) -> dict:
    """A fresh copy of the sample plan in [layout_id] and [theme_id].

    [style] is the plan style (recipes, portions or mixed). [edge_cases]
    adds a day with a single meal and a day too long for one sheet (the
    page-break regression case), for whole-document previews.

    The review samples (tools/make_pdf_samples.py) also use:
    - [logo_shape]: "ring" (the square transparent logo), "wide" (4:1),
      "tall" (1:3) or "square-flat" (opaque white JPEG background);
      ignored when [with_logo] is false.
    - [long_names]: LONG_PATIENT_NAME, LONG_CLINIC_NAME and
      LONG_DIETITIAN_NAME instead of the short ones.
    - [photos]: false leaves every dish without a photo.
    - [photo_shapes]: each photo in its PHOTO_SHAPES size instead of 4:3.
    - [days]: how many of the three standard days (1-3), then
      [extra_days]: kinds from EXTRA_DAY_KINDS, appended in order (after
      the [edge_cases] days).
    - [support_contact]: false leaves the app's support contact unset (the
      footer then prints the logo and name only).
    - [measurements]: the plan prints the measurements summary
      (plans.pdf_measurements) of MEASUREMENTS and MEASUREMENT_FIELDS, as
      the repository would hand them over.
    The defaults give the thumbnails' plan, unchanged.
    """
    if not photos:
        picture = None
    elif photo_shapes:

        def picture(name: str) -> str:
            return photo(name, PHOTO_SHAPES[name])
    else:
        picture = photo
    if not 1 <= days <= len(DAYS):
        raise ValueError(f"days must be 1-{len(DAYS)}")
    plan_days = [_day(i + 1, motivation, blocks, style, picture) for i, (motivation, blocks) in enumerate(DAYS[:days])]
    if edge_cases:
        plan_days.append(_extra_day("single", len(plan_days) + 1, style, picture))
        plan_days.append(_extra_day("crowded", len(plan_days) + 1, style, picture))
    for kind in extra_days:
        plan_days.append(_extra_day(kind, len(plan_days) + 1, style, picture))

    def items(table: dict) -> list[dict]:
        return [{"category": cat, "item": item} for cat, names in table.items() for item in names]

    dietitian = dict(DIETITIAN)
    if long_names:
        dietitian.update(name=LONG_DIETITIAN_NAME, clinic_name=LONG_CLINIC_NAME)
    settings = dict(APP_SETTINGS) if support_contact else dict.fromkeys(APP_SETTINGS)
    summary = None
    if measurements:
        from app.measurement_summary import pdf_context

        summary = pdf_context(
            copy.deepcopy(list(MEASUREMENTS)), copy.deepcopy(list(MEASUREMENT_FIELDS)), PATIENT["height_cm"]
        )

    return {
        "plan": {
            "id": "sample-plan",
            "patient_name": LONG_PATIENT_NAME if long_names else "نورة عبدالله الحربي",
            "dietitian_name": dietitian["name"],
            # The plan runs as many days as it prints.
            "duration_days": len(plan_days),
            "fasting_hours": 16,
            "fasting_notes": "يُسمح خلال فترة الصيام بالماء والقهوة والشاي بدون سكر أو حليب.",
            "general_notes": (
                "شرب ٢–٢.٥ لتر ماء يوميًا، والمشي ٣٠ دقيقة على الأقل ٥ أيام في الأسبوع. "
                "يُقاس الوزن مرة واحدة أسبوعيًا صباحًا على معدة فارغة، وتذبذب الوزن "
                "اليومي أمر طبيعي تمامًا."
            ),
            "target_kcal": 1650,
            "target_protein_g": 110,
            "target_carb_g": 170,
            "target_fat_g": 55,
            "theme": theme_id,
            "pdf_layout": layout_id,
            "plan_style": style,
            "closing_message": closing,
            "logo_watermark": watermark,
            "pdf_measurements": measurements,
            "created_at": "2026-11-20T09:00:00+00:00",
        },
        "dietitian": {**dietitian, "logo_url": shaped_logo(logo_shape) if with_logo else None},
        "patient": dict(PATIENT),
        "app_settings": settings,
        "days": plan_days,
        "drinks": copy.deepcopy(DRINKS),
        "supplements": copy.deepcopy(SUPPLEMENTS),
        "allowed_foods": items(ALLOWED),
        "forbidden_foods": items(FORBIDDEN),
        "measurements": summary,
    }
