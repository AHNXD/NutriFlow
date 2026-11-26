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

Used by tools/render_thumbnails.py (the app's design thumbnails) and
tools/preview_pdf.py (whole sample documents). Its source is one of the
thumbnail inputs (tests/test_pdf_thumbnails.py): change it, then run
tools/render_thumbnails.py.
"""

from __future__ import annotations

import base64
import copy
import io
import math
import random
from functools import cache

from PIL import Image, ImageDraw, ImageFilter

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


@cache
def photo(name: str) -> str:
    """A JPEG data: URI of a top-down sample food photo."""
    w, h = _PHOTO_W * _SS, _PHOTO_H * _SS
    table = _TABLES[name]
    img = Image.new("RGB", (w, h), table)
    draw = ImageDraw.Draw(img, "RGBA")
    rng = random.Random(name)
    # A linen or wood grain: faint horizontal bands.
    for y in range(0, h, 6 * _SS):
        draw.rectangle((0, y, w, y + 3 * _SS), fill=(*_shade(table, rng.uniform(-0.05, 0.05)), 90))
    _draw_food(name, draw, rng, w, h)
    # A napkin corner in the frame, as food photos usually have.
    draw.polygon([(0, h * 0.72), (w * 0.2, h), (0, h)], fill=(250, 248, 240, 230))
    img = img.filter(ImageFilter.GaussianBlur(0.6 * _SS)).resize((_PHOTO_W, _PHOTO_H), Image.LANCZOS)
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


def _dish(entry, block_id: str, day_id: str, meal_type: str, order: int, n: int) -> dict:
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
            "custom_image_url": photo(entry["custom_photo"]),
            "custom_ingredients": copy.deepcopy(entry["custom_ingredients"]),
            "recipe": None,
        }
    r = RECIPES[entry]
    recipe = {k: copy.deepcopy(v) for k, v in r.items() if k != "photo"}
    recipe["image_url"] = photo(r["photo"]) if r["photo"] else None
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


def _day(number: int, motivation: str | None, blocks: list, style: str) -> dict:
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
                day["meals"].append(_dish(entry, block_id, day_id, meal_type, order, len(day["meals"])))
                order += 1
        if style != "recipes":
            # A mixed plan keeps a portion block only for the first meal of
            # the day, so it shows both kinds side by side.
            portions = PORTIONS.get(meal_type, []) if style == "portions" or position == 0 else []
            for p in portions:
                day["foods"].append(_portion(p, block_id, day_id, meal_type, order, len(day["foods"])))
                order += 1
    return day


def sample_context(
    layout_id: str = "fresh_ink",
    theme_id: str = "nutriflow",
    *,
    style: str = "recipes",
    edge_cases: bool = False,
    watermark: bool = True,
    with_logo: bool = True,
    closing: str | None = None,
) -> dict:
    """A fresh copy of the sample plan in [layout_id] and [theme_id].

    [style] is the plan style (recipes, portions or mixed). [edge_cases]
    adds a day with a single meal and a day too long for one sheet (the
    page-break regression case), for whole-document previews.
    """
    days = [_day(i + 1, motivation, blocks, style) for i, (motivation, blocks) in enumerate(DAYS)]
    if edge_cases:
        days.append(_day(len(days) + 1, None, [("breakfast", ["omelette"])], style))
        crowded = [(t, d) for _, blocks in DAYS for t, d in blocks]
        days.append(_day(len(days) + 1, "يوم مزدحم لاختبار انكسار الصفحات.", crowded, style))

    def items(table: dict) -> list[dict]:
        return [{"category": cat, "item": item} for cat, names in table.items() for item in names]

    return {
        "plan": {
            "id": "sample-plan",
            "patient_name": "نورة عبدالله الحربي",
            "dietitian_name": DIETITIAN["name"],
            "duration_days": 7,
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
            "created_at": "2026-11-20T09:00:00+00:00",
        },
        "dietitian": {**DIETITIAN, "logo_url": logo() if with_logo else None},
        "patient": dict(PATIENT),
        "app_settings": dict(APP_SETTINGS),
        "days": days,
        "drinks": copy.deepcopy(DRINKS),
        "supplements": copy.deepcopy(SUPPLEMENTS),
        "allowed_foods": items(ALLOWED),
        "forbidden_foods": items(FORBIDDEN),
    }
