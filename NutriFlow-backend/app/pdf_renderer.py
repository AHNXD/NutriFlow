import base64
import binascii
import io
import math
import re
from datetime import date
from functools import lru_cache
from pathlib import Path

from jinja2 import Environment, FileSystemLoader
from markupsafe import Markup, escape
from PIL import Image, ImageDraw, UnidentifiedImageError
from weasyprint import HTML

from . import measurement_summary, pdf_tokens
from .fetch_policy import SafeURLFetcher
from .layouts import get_layout
from .logo_image import transparent_logo_uri
from .pdf_palettes import PALETTE
from .themes import get_theme

TEMPLATES_DIR = Path(__file__).parent / "templates"

# Arabic-Indic (U+0660-0669) and extended Arabic-Indic (U+06F0-06F9)
# digits, and the Arabic decimal and thousands separators, as the Western
# digits and signs the printed plan uses for every number it formats
# itself (quantities, macros, day and page numbers). Free text a dietitian
# typed with an Arabic keyboard ("١٥ دقيقة") would otherwise mix the two
# systems on one line.
_DIGITS = str.maketrans(
    {
        **{chr(0x0660 + i): str(i) for i in range(10)},
        **{chr(0x06F0 + i): str(i) for i in range(10)},
        "\u066b": ".",
        "\u066c": ",",
    }
)


# A number and the word after it ("15 دقيقة", "200 درجة"): one unit, which
# a wrapped line keeps together.
_NUMBER_WORD = re.compile(r"(?<=\d) (?=[^\s\d])")


def western_digits(value):
    """[value] with Western digits, for every value a template prints (the
    environment's finalize): a str is translated and each number tied to
    the word after it (a non-breaking space); Markup (already built, maybe
    holding markup) is translated only and stays safe; anything else
    passes through."""
    if isinstance(value, Markup):
        return Markup(str(value).translate(_DIGITS))
    if isinstance(value, str):
        return _NUMBER_WORD.sub("\u00a0", value.translate(_DIGITS))
    return value


_env = Environment(loader=FileSystemLoader(str(TEMPLATES_DIR)), autoescape=True, finalize=western_digits)

# U+2066 LEFT-TO-RIGHT ISOLATE ... U+2069 POP DIRECTIONAL ISOLATE: a phone
# number, email or link printed in the Arabic (RTL) document keeps its own
# order, so "+966 ..." does not print as "... 966+". U+2068 FIRST STRONG
# ISOLATE for a value that may be either script (an address). The app does
# the same (nutri_flow/lib/core/text/format.dart, Format.ltr).
_LTR_START, _FSI_START, _ISOLATE_END = "\u2066", "\u2068", "\u2069"


def _ltr(text: str) -> str:
    return f"{_LTR_START}{text}{_ISOLATE_END}"


def _fsi(text: str) -> str:
    return f"{_FSI_START}{text}{_ISOLATE_END}"


# The page geometry from the one margin token (app/pdf_tokens.py), for
# page_geometry.css and the page kit's macros (partials/page_kit.html).
_env.globals["nf"] = pdf_tokens.geometry()
_env.globals["nf_fit"] = pdf_tokens.fit
_env.filters["ltr"] = _ltr
# A value in either script (a custom measurement's unit: "كغ" or "mmol/L").
_env.filters["fsi"] = _fsi

_NBSP = "\u00a0"


def nf_join(items, sep: str = "·") -> Markup:
    """[items] in one line, separated by [sep], which a wrapped line keeps
    at the start of the next item ("· ثوم مهروس") rather than leaving at
    the end of the line before it (the space after it does not break)."""
    return Markup(f" {escape(sep)}{_NBSP}").join(escape(western_digits(i)) for i in items if i)


_env.filters["nf_join"] = nf_join

# The noun a count takes in Arabic: 1 the singular, 2 the dual, 3 to 10 the
# plural, 11 and up (and 0) the singular again (accusative where it shows).
_NOUNS: dict[str, tuple[str, str, str, str]] = {
    "day": ("يوم", "يومان", "أيام", "يومًا"),
    "meal": ("وجبة", "وجبتان", "وجبات", "وجبة"),
    "supplement": ("مكمّل", "مكمّلان", "مكمّلات", "مكمّلًا"),
    "drink": ("مشروب", "مشروبان", "مشروبات", "مشروبًا"),
    "hour": ("ساعة", "ساعتان", "ساعات", "ساعة"),
    "portion": ("حصة", "حصتان", "حصص", "حصة"),
    "visit": ("زيارة", "زيارتان", "زيارات", "زيارة"),
}


def ar_noun(count, noun: str) -> str:
    """The form of [noun] (a _NOUNS key) that follows the number [count]:
    "3 أيام", "11 يومًا". A fraction takes the singular ("0.5 حصة")."""
    one, two, few, many = _NOUNS[noun]
    n = _num(count)
    if n is None or n != int(n):
        return one
    n = int(n)
    if n == 1:
        return one
    if n == 2:
        return two
    if 3 <= n <= 10 or n == 0:
        return few
    return many


def ar_count(count, noun: str) -> str:
    """[count] and its noun as one phrase: "3 أيام", "يومان" (the dual
    carries the number itself), "1 وجبة", "0.5 حصة"."""
    n = _num(count)
    word = ar_noun(count, noun)
    if n is not None and n == 2:
        return word
    txt = _count_txt(n) if n is not None else str(count)
    return f"{txt}{_NBSP}{word}"


_env.filters["ar_noun"] = ar_noun
_env.filters["ar_count"] = ar_count

# Arabic label + short badge glyph per meal slot. Lives here rather than in
# a template because five layouts render meals and none of them should have
# to repeat the mapping.
MEAL_META: dict[str, tuple[str, str]] = {
    "breakfast": ("فطور", "ف"),
    "lunch": ("غداء", "غ"),
    "dinner": ("عشاء", "ع"),
    "salad": ("سلطة", "س"),
    "snack": ("سناك", "س"),
}

# The six exchange groups, in the order the app lists them, with the label
# a printed plan uses. The values are the app's ExchangeGroup.value (and
# meal_food_items.exchange_group); the labels equal the app's Arabic
# coreExchangeGroup* strings (nutri_flow/lib/l10n/app_ar.arb), which
# tests/test_plan_style_pdf.py checks.
GROUP_META: dict[str, str] = {
    "milk": "حليب",
    "vegetable": "خضار",
    "fruit": "فواكه",
    "starch": "نشويات",
    "meat": "بروتين",
    "fat": "دهون",
}

# plans.plan_style (migration 20261120110000). "recipes" is the default and
# prints exactly as plans did before styles existed.
PLAN_STYLES = ("recipes", "portions", "mixed")
DEFAULT_PLAN_STYLE = "recipes"


def _ingredients(raw) -> list[dict]:
    """The ingredient objects in a stored list. A legacy or hand-edited row
    (a plain string, a number, a non-list) reads as no ingredient rather
    than failing the export, as the app's Ingredient.listFromJson does."""
    if not isinstance(raw, list):
        return []
    return [ing for ing in raw if isinstance(ing, dict) and ing]


# An ingredient line this short ("عصير ليمون — 1 ملعقة صغيرة") is one
# unbreakable run: a line of ingredients (a sub-recipe's, an inline list)
# wraps between items only, never inside a two-word name. A longer one
# wraps between the words of its name (it would not fit a narrow column).
_TIED_LINE_CHARS = 30


def _ingredient_line(ing: dict) -> str:
    """ "item — amount unit". The quantity is one unbreakable run tied to the
    item's last word by the dash (non-breaking spaces), so a wrapped line
    never ends on a bare dash or splits a quantity from its unit; a short
    line is tied whole (_TIED_LINE_CHARS)."""
    item = " ".join((ing.get("item") or "").split())
    amount = ing.get("amount")
    unit = _NBSP.join((ing.get("unit") or "").split())
    quantity = "" if amount in (None, "") else (f"{amount}{_NBSP}{unit}" if unit else f"{amount}")
    line = f"{item}{_NBSP}—{_NBSP}{quantity}" if item and quantity else item or quantity
    return line.replace(" ", _NBSP) if len(line) <= _TIED_LINE_CHARS else line


# A step's last word stays with the one before it, so a wrapped step never
# leaves a single word alone on its last line ("يتجانس.").
_LAST_SPACE = re.compile(r" (?=\S{1,12}$)")


def _steps(raw) -> list[str]:
    steps = [" ".join(str(s).split()) for s in (raw or [])]
    return [_LAST_SPACE.sub(_NBSP, s) if s.count(" ") >= 3 else s for s in steps if s]


def _ingredient_view(ing: dict) -> dict:
    """One ingredient line, plus the sub-recipe it may carry.

    An ingredient can be a preparation in its own right — the mayonnaise in
    a shawarma — in which case the app stores its ingredients and method
    under a `sub` key (see models/ingredient.dart). Only one level deep, so
    a template never has to recurse.
    """
    sub = ing.get("sub")
    sub = sub if isinstance(sub, dict) else {}
    sub_ingredients = [_ingredient_line(i) for i in _ingredients(sub.get("ingredients"))]
    sub_steps = _steps(sub.get("steps"))

    return {
        "line": _ingredient_line(ing),
        # The sub-recipe's heading: the ingredient it makes.
        "item": (ing.get("item") or "").strip(),
        "sub_ingredients": sub_ingredients,
        "sub_steps": sub_steps,
        "has_sub": bool(sub_ingredients or sub_steps),
    }


def _meal_view(meal: dict) -> dict:
    """Flattens one plan_meal (which may draw its name/ingredients either
    from a linked bank recipe or from per-plan overrides) into the handful
    of plain fields a template actually paints."""
    recipe = meal.get("recipe") or {}
    label, badge = MEAL_META.get(meal.get("meal_type"), (meal.get("meal_type") or "وجبة", "•"))

    # `custom_ingredients` being an explicit empty list means "this meal has
    # no ingredient list", which is different from it being absent (fall
    # back to the recipe's). Only `None` triggers the fallback. Same rule
    # for `custom_steps`.
    ingredients = meal.get("custom_ingredients")
    if ingredients is None:
        ingredients = recipe.get("ingredients") or []

    steps = meal.get("custom_steps")
    if steps is None:
        steps = recipe.get("steps") or []

    return {
        "label": label,
        "badge": badge,
        "name": meal.get("custom_name") or recipe.get("name") or "—",
        "ingredients": [_ingredient_view(ing) for ing in _ingredients(ingredients)],
        "steps": _steps(steps),
        # A hand-entered meal carries its own photo; a bank meal shows the
        # recipe's.
        "image_url": meal.get("custom_image_url") or recipe.get("image_url"),
        "tip": recipe.get("tip"),
    }


def _group(item: dict) -> str | None:
    """The food group of a group portion ("2 starch exchanges", no specific
    food), or None for a food. An unknown value reads as a food."""
    group = item.get("exchange_group")
    return group if group in GROUP_META else None


def _name(item: dict) -> str:
    """A portion's printed name: the food's, else its group's label."""
    name = (item.get("name") or "").strip()
    if name:
        return name
    group = _group(item)
    return GROUP_META[group] if group else "—"


def _note(item: dict) -> str | None:
    note = item.get("note")
    if not isinstance(note, str):
        return None
    return note.strip() or None


def _num(value) -> float | None:
    try:
        n = float(value)
    except (TypeError, ValueError):
        return None
    return n if math.isfinite(n) else None


def _count_txt(n: float) -> str:
    """0.5 → "0.5", 2.0 → "2", 1.333… → "1.33"."""
    return f"{round(n, 2):g}"


def _food_view(item: dict, label: str, badge: str) -> dict:
    """A bank food in a meal, from the plan's own snapshot of it. A group
    portion prints its group as the name ("نشويات", "2 حصة")."""
    portions = item.get("portions") or 1
    portions_txt = f"{portions:g}"
    measure = (item.get("household_measure") or "").strip()
    group = _group(item)
    if group and (item.get("name") or "").strip():
        line = f"{ar_count(portions, 'portion')} {GROUP_META[group]}"
    elif measure and not group:
        line = f"{portions_txt} × {measure}"
    else:
        line = ar_count(portions, "portion")
    if item.get("kcal") is not None:
        line += f" · {round(item['kcal'])} سعرة"
    lines = [line]
    note = _note(item)
    if note:
        lines.append(note)
    return {
        "label": label,
        "badge": badge,
        "name": _name(item),
        "ingredients": [{"line": t, "sub_ingredients": [], "sub_steps": [], "has_sub": False} for t in lines],
        "steps": [],
        "image_url": None,
        "tip": None,
    }


def _exchanges(item: dict) -> dict[str, float]:
    """A portion's exchanges per group (already × portions, as stored). A
    group portion whose list is missing or empty counts as its group ×
    portions. Rows that are not {group, count} with a known group and a
    positive count are skipped."""
    totals: dict[str, float] = {}
    raw = item.get("exchanges")
    for a in raw if isinstance(raw, list) else []:
        if not isinstance(a, dict) or a.get("group") not in GROUP_META:
            continue
        n = _num(a.get("count"))
        if n is not None and n > 0:
            totals[a["group"]] = totals.get(a["group"], 0.0) + n
    group = _group(item)
    if not totals and group:
        n = _num(item.get("portions"))
        totals[group] = n if n is not None and n > 0 else 1.0
    return totals


def _exchange_list(totals: dict[str, float]) -> list[dict]:
    """Non-zero groups in GROUP_META order, ready to print."""
    return [
        {"group": g, "label": label, "count": totals[g], "count_txt": _count_txt(totals[g])}
        for g, label in GROUP_META.items()
        if totals.get(g, 0) > 0.0049
    ]


def _add(into: dict[str, float], more: dict[str, float]) -> None:
    for g, n in more.items():
        into[g] = into.get(g, 0.0) + n


def _portion_line(item: dict) -> dict:
    """One portion as a line: "2 حصة نشويات" for a group portion, "2 × نصف
    رغيف خبز عربي" for a food, with its kcal and, for a food, the exchanges
    it counts as."""
    portions = _num(item.get("portions"))
    portions_txt = _count_txt(portions if portions is not None and portions > 0 else 1.0)
    group = _group(item)
    name = (item.get("name") or "").strip()
    measure = (item.get("household_measure") or "").strip()
    count = portions if portions is not None and portions > 0 else 1.0
    if group:
        amount = ar_count(count, "portion")
        what = name or GROUP_META[group]
        detail = GROUP_META[group] if name else None
    else:
        amount = f"{portions_txt} × {measure}" if measure else ar_count(count, "portion")
        what = name or "—"
        exchanges = _exchange_list(_exchanges(item))
        detail = " · ".join(f"{e['count_txt']} {e['label']}" for e in exchanges) or None
    kcal = _num(item.get("kcal"))
    return {
        "kind": "portion",
        "amount": amount,
        "name": what,
        "text": f"{amount} {what}",
        "detail": detail,
        "note": _note(item),
        "kcal_txt": f"{round(kcal)} سعرة" if kcal is not None else None,
        "is_group": bool(group),
    }


def _dish_item(meal: dict) -> dict:
    view = _meal_view(meal)
    return {
        **view,
        "kind": "dish",
        # The compact form (a portions plan): the name, then the
        # ingredients on one line.
        "summary": " · ".join(i["line"] for i in view["ingredients"] if i["line"]),
    }


def _block_label(blocks: list[dict]) -> list[tuple[dict, str, str]]:
    """Each block with its printed label and badge (as _day_meal_views
    names them: a block's own title, else its type, numbered when the day
    has several of that type)."""
    totals: dict[str, int] = {}
    for b in blocks:
        totals[b.get("meal_type")] = totals.get(b.get("meal_type"), 0) + 1
    seen: dict[str, int] = {}
    out = []
    for b in blocks:
        kind = b.get("meal_type")
        seen[kind] = seen.get(kind, 0) + 1
        label, badge = MEAL_META.get(kind, (kind or "وجبة", "•"))
        if (b.get("title") or "").strip():
            label = b["title"].strip()
        elif totals[kind] > 1:
            label = f"{label} {seen[kind]}"
        out.append((b, label, badge))
    return out


def _merged(meals: list[dict], foods: list[dict]) -> list[tuple[str, dict]]:
    """A block's dishes and portions in one order: sort_order, then dishes
    before portions, then id (the app's mergeBlockItems). Blocks from
    before the shared order had each kind numbered from 0; migration
    20261120110000_plan_style moved such a block's portions after its
    dishes, so it prints as it always did."""
    rows = [("dish", m) for m in meals] + [("portion", f) for f in foods]
    return sorted(
        rows,
        key=lambda r: (_num(r[1].get("sort_order")) or 0, 0 if r[0] == "dish" else 1, str(r[1].get("id") or "")),
    )


def _block_views(day: dict) -> tuple[list[dict], list[dict]]:
    """For a portions or mixed plan: the day's non-empty blocks, each with
    its dishes and portions in one merged order and its exchange sum, and
    the day's exchange totals. Without blocks (an older database) the
    items are grouped by meal type."""
    meals = day.get("meals") or []
    foods = day.get("foods") or []
    blocks = day.get("blocks")
    if blocks is None:
        types = [*MEAL_META, *sorted({r.get("meal_type") or "" for r in meals + foods} - set(MEAL_META))]
        blocks = [{"id": t, "meal_type": t, "title": None} for t in types]
        key = "meal_type"
    else:
        key = "day_meal_id"

    day_totals: dict[str, float] = {}
    views = []
    for b, label, badge in _block_label(blocks):
        rows = _merged([m for m in meals if m.get(key) == b["id"]], [f for f in foods if f.get(key) == b["id"]])
        if not rows:
            continue
        sums: dict[str, float] = {}
        items = []
        for kind, row in rows:
            if kind == "dish":
                # A meal's further dish (the salad with the lunch) reads
                # "مع الغداء", as in a recipes day's cards.
                dishes = sum(1 for i in items if i["kind"] == "dish")
                items.append({**_dish_item(row), "with_label": _with_label(label) if dishes else None})
            else:
                items.append(_portion_line(row))
                _add(sums, _exchanges(row))
        _add(day_totals, sums)
        portions = [i for i in items if i["kind"] == "portion"]
        views.append(
            {
                "label": label,
                "badge": badge,
                "entries": items,
                "exchanges": _exchange_list(sums),
                # Every meal with portions shows its sum in its header, a
                # single group line's too (it repeats the line, but each
                # meal's header row reads the same way).
                "show_exchanges": bool(portions),
            }
        )
    return views, _exchange_list(day_totals)


def _style(plan: dict) -> str:
    """The plan's style; a missing or unknown value prints as recipes."""
    style = plan.get("plan_style")
    return style if style in PLAN_STYLES else DEFAULT_PLAN_STYLE


def _with_label(label: str) -> str:
    """The label of a meal's further dish: "مع الغداء" for "غداء", "مع
    الغداء 2" for "غداء 2", "مع " and its own title for a named meal."""
    for name, _ in MEAL_META.values():
        if label == name or label.startswith(name + " "):
            return f"مع ال{label}"
    return f"مع {label}"


def _day_meal_views(day: dict) -> list[dict]:
    """The day's meals in the dietitian's order, each under its block's name
    (a renamed snack prints its name; several snacks are numbered).

    Without blocks (an older database) meals print in the stored order
    under their type, as before. Empty blocks print nothing.
    """
    meals = day.get("meals") or []
    foods = day.get("foods") or []
    blocks = day.get("blocks")
    if blocks is None:
        return [_meal_view(m) for m in meals] + [
            _food_view(f, *MEAL_META.get(f.get("meal_type"), ("وجبة", "•"))) for f in foods
        ]

    totals: dict[str, int] = {}
    for b in blocks:
        totals[b["meal_type"]] = totals.get(b["meal_type"], 0) + 1
    seen: dict[str, int] = {}
    views: list[dict] = []
    for b in blocks:
        kind = b["meal_type"]
        seen[kind] = seen.get(kind, 0) + 1
        label, badge = MEAL_META.get(kind, (kind or "وجبة", "•"))
        if (b.get("title") or "").strip():
            label = b["title"].strip()
        elif totals[kind] > 1:
            label = f"{label} {seen[kind]}"
        for n, m in enumerate(
            sorted(
                (m for m in meals if m.get("day_meal_id") == b["id"]),
                key=lambda m: m.get("sort_order") or 0,
            )
        ):
            # A meal's second dish (a salad with the lunch) prints as part
            # of it, "مع الغداء", not as a second meal of the same name.
            # is_with: the layouts keep it on its meal's sheet.
            views.append(
                {**_meal_view(m), "label": label if n == 0 else _with_label(label), "badge": badge, "is_with": n > 0}
            )
        for f in (f for f in foods if f.get("day_meal_id") == b["id"]):
            views.append(_food_view(f, label, badge))
    return views


# Closing page copy used when a plan has no `closing_message` of its own.
# Deliberately not second-person: the patient may be a man or a woman, and
# Arabic marks gender on verbs (see the note at the top of shared.css).
DEFAULT_CLOSING_TEXT = "كل خطوة تقرّبك من هدفك"
DEFAULT_CLOSING_SUB = "الاستمرارية أهم من الكمال"


def _closing_view(plan: dict) -> dict:
    """The last page's message. The dietitian sets it per plan by picking a
    tip from the bank — its text is copied into `plans.closing_message`, the
    same snapshot approach as `plan_days.motivational_text`, so editing or
    deleting the tip later cannot rewrite a plan that was already issued.

    A chosen message stands alone: pairing someone's own words with an
    unrelated stock second line reads like a mistake.
    """
    chosen = (plan.get("closing_message") or "").strip()
    if chosen:
        return {"text": chosen, "sub": None}
    return {"text": DEFAULT_CLOSING_TEXT, "sub": DEFAULT_CLOSING_SUB}


_KCAL_RE = re.compile(r"السعرات المستهدفة:\s*(\d+)")


def _int(v) -> int | None:
    try:
        return int(v) if v is not None else None
    except (TypeError, ValueError):
        return None


def _targets_from_notes(notes: str | None) -> dict | None:
    """Fallback for databases without the target columns: the calculator's
    text in the plan notes ("السعرات المستهدفة: 1850 …" / "بروتين 120 غ ·
    كارب 190 غ · دهون 60 غ"), the same format migration
    20261114120000_plan_targets backfills from."""
    if not notes:
        return None
    kcal = _KCAL_RE.search(notes)
    if not kcal:
        return None

    def grams(name: str) -> int | None:
        m = re.search(name + r"\s+(\d+)\s*غ", notes)
        return int(m.group(1)) if m else None

    return {"kcal": int(kcal.group(1)), "protein": grams("بروتين"), "carb": grams("كارب"), "fat": grams("دهون")}


def _needs(plan: dict) -> dict | None:
    """The plan's daily targets: the target columns when set, else the
    notes text. The ring arcs are precomputed so the template only draws."""
    if plan.get("target_kcal") is not None:
        needs = {
            "kcal": _int(plan["target_kcal"]),
            "protein": _int(plan.get("target_protein_g")),
            "carb": _int(plan.get("target_carb_g")),
            "fat": _int(plan.get("target_fat_g")),
        }
    else:
        needs = _targets_from_notes(plan.get("general_notes"))
    if not needs:
        return None
    protein, carb, fat = needs["protein"], needs["carb"], needs["fat"]
    if None in (protein, carb, fat):
        needs["arcs"] = []
        return needs
    energy = [("protein", protein * 4), ("carb", carb * 4), ("fat", fat * 9)]
    total = sum(e for _, e in energy) or 1
    # SVG circle r=52 → circumference 326.73; each arc is a dash on it,
    # rotated to start where the previous one ended, with a small gap.
    circumference = 2 * math.pi * 52
    gap = 4.0
    offset = 0.0
    arcs = []
    for key, e in energy:
        length = circumference * e / total
        arcs.append(
            {
                "key": key,
                "dash": max(length - gap, 0.0),
                "rest": circumference - max(length - gap, 0.0),
                "offset": -offset,
            }
        )
        offset += length
    needs["arcs"] = arcs
    return needs


_GOALS = {"lose": "نزول الوزن", "maintain": "ثبات الوزن", "gain": "زيادة الوزن", "other": None}


def _patient_view(patient: dict | None, today: date | None = None) -> dict | None:
    """The cover's patient line: age, height and goal, from the record."""
    if not patient:
        return None
    today = today or date.today()
    age = None
    birth = patient.get("birth_date")
    if birth:
        b = date.fromisoformat(str(birth)[:10])
        age = today.year - b.year - ((today.month, today.day) < (b.month, b.day))
    height = patient.get("height_cm")
    facts = [
        f"{age} سنة" if age is not None else None,
        f"{float(height):g} سم" if height else None,
        _GOALS.get(patient.get("goal") or ""),
    ]
    return {"facts": [f for f in facts if f]}


def _prepare_logo(context: dict, plan: dict) -> tuple[dict, str | None]:
    """Returns (dietitian, watermark).

    The logo is background-stripped once and reused for both the cover
    badge and the watermark — a JPEG logo shows its baked-in black as a
    square behind the cover mark just as surely as it shows a grey box
    behind the page content.
    """
    dietitian = dict(context.get("dietitian") or {})
    logo_url = dietitian.get("logo_url")
    if not logo_url:
        return dietitian, None

    prepared = transparent_logo_uri(logo_url)
    dietitian["logo_url"] = prepared
    return dietitian, prepared if plan.get("logo_watermark", True) else None


_DATA_IMAGE = re.compile(r"^data:image/(png|jpeg|webp);base64,", re.IGNORECASE)


def _image_ratio(uri: str | None) -> float | None:
    """The aspect ratio (width / height) of a data: image, read from its
    header only, so the logo box can fit it exactly (pdf_tokens.fit). None
    for anything else (a URL the logo preparation fell back to): the box
    then fits it with max-width/max-height."""
    if not uri or not _DATA_IMAGE.match(uri):
        return None
    try:
        raw = base64.b64decode(uri.split(",", 1)[1], validate=False)
        with Image.open(io.BytesIO(raw), formats=("PNG", "JPEG", "WEBP")) as img:
            width, height = img.size
    except (binascii.Error, OSError, UnidentifiedImageError, ValueError):
        return None
    return width / height if width > 0 and height > 0 else None


_ELLIPSIS = "…"

# Name particles that belong to the word after them ("بن محمد", "آل
# سعود", "عبد الله"): a wrapped name never ends a line on one.
_PARTICLE = re.compile(r"(?<!\S)(بن|بنت|ابن|آل|أبو|أبي|أم|عبد|ذو) (?=\S)")


def keep_particles(name: str) -> str:
    """[name] with each particle tied to the next word (a non-breaking
    space), so a line breaks between whole name parts only."""
    return _PARTICLE.sub(lambda m: m.group(1) + _NBSP, name)


def header_name(name: str | None, limit: int = pdf_tokens.HEADER_NAME_CHARS) -> str:
    """The patient's name as the running header prints it: whole when it
    has at most [limit] characters (a long one on two lines: header_name_markup),
    else its first words that fit, then an ellipsis. Cut between words only
    (never inside an Arabic word, which would break its letters' joining);
    a first word longer than the limit is kept whole. Particles stay with
    the next word (keep_particles). The cover prints the full name."""
    name = " ".join((name or "").split())
    if len(name) > limit:
        words = name.split(" ")
        kept = words[0]
        for word in words[1:]:
            if len(kept) + 1 + len(word) + len(_ELLIPSIS) > limit:
                break
            kept = f"{kept} {word}"
        name = kept + _ELLIPSIS
    return keep_particles(name)


def balanced_lines(text: str) -> Markup:
    """[text] on two lines of about the same length, broken at the space
    that best balances them (a non-breaking space, as keep_particles puts
    after a particle, is never a break), so a wrapped name never leaves
    one word alone on its second line. One word: as it is."""
    words = text.split(" ")
    if len(words) < 2:
        return Markup("{}").format(text)
    best = min(range(1, len(words)), key=lambda i: abs(len(" ".join(words[:i])) - len(" ".join(words[i:]))))
    return Markup("{}<br>{}").format(" ".join(words[:best]), " ".join(words[best:]))


def header_name_markup(name: str | None) -> Markup:
    """header_name in its span: past pdf_tokens.HEADER_NAME_LINE_CHARS,
    nf-head-name--long (smaller, page_geometry.css) on two balanced lines
    (balanced_lines)."""
    text = western_digits(header_name(name))
    if len(text) > pdf_tokens.HEADER_NAME_LINE_CHARS:
        return Markup('<span class="nf-head-name nf-head-name--long">{}</span>').format(balanced_lines(text))
    return Markup('<span class="nf-head-name">{}</span>').format(text)


# The clinic's name standing in for a missing logo in the logo box
# (page_kit.logo_box): its size by length, a longer one shortened at a word.
_LOGO_NAME_CHARS = 48


def _logo_name(name: str) -> dict:
    name = " ".join(name.split())
    if len(name) > _LOGO_NAME_CHARS:
        words, kept = name.split(" "), ""
        for word in words:
            if len(kept) + len(word) + 2 > _LOGO_NAME_CHARS:
                break
            kept = f"{kept} {word}".strip()
        name = (kept or words[0]) + _ELLIPSIS
    size = "s" if len(name) <= 14 else "m" if len(name) <= 28 else "l"
    # Past one line's worth, two balanced lines (no word alone on the
    # second); a name longer than two lines hold wraps on as it must.
    lines = balanced_lines(name) if 14 < len(name) <= 2 * 24 else Markup("{}").format(name)
    return {"name": lines, "name_size": size}


@lru_cache(maxsize=16)
def _photo_placeholder(fill: str, ink: str) -> str:
    """A drawn plate, fork and knife in the photo box's 4:3, as a PNG data
    URI (the fetch policy takes JPEG, PNG and WebP only), for a meal without
    a photo in a plan with photos. Drawn at twice its size and scaled down,
    which smooths every edge."""

    def rgb(colour: str) -> tuple[int, int, int]:
        return tuple(int(colour[i : i + 2], 16) for i in (1, 3, 5))

    k = 2
    img = Image.new("RGB", (320 * k, 240 * k), rgb(fill))
    draw = ImageDraw.Draw(img)
    line = rgb(ink)
    for r, w in ((64, 5), (44, 2.5)):
        draw.ellipse(((160 - r) * k, (120 - r) * k, (160 + r) * k, (120 + r) * k), outline=line, width=round(w * k))
    w = 5 * k
    # The fork: three tines over a handle, left of the plate.
    for x in (62, 70, 78):
        draw.line((x * k, 74 * k, x * k, 98 * k), fill=line, width=round(3.5 * k))
    draw.rounded_rectangle((60 * k, 94 * k, 80 * k, 108 * k), radius=6 * k, fill=line)
    draw.line((70 * k, 104 * k, 70 * k, 168 * k), fill=line, width=w)
    # The knife, right of it: a blade and a handle.
    draw.polygon([(246 * k, 72 * k), (256 * k, 72 * k), (256 * k, 124 * k), (240 * k, 124 * k)], fill=line)
    draw.line((251 * k, 120 * k, 251 * k, 168 * k), fill=line, width=w)
    img = img.resize((320, 240), Image.LANCZOS).quantize(colors=32)
    buffer = io.BytesIO()
    img.save(buffer, format="PNG", optimize=True)
    return "data:image/png;base64," + base64.b64encode(buffer.getvalue()).decode("ascii")


def _photo_slots(days: list[dict], placeholder: str) -> bool:
    """When any meal of the plan has a photo, a meal without one gets the
    placeholder plate in its photo box (and placeholder: True), so every
    meal keeps the same photo column. True when the plan has photos."""
    views = [v for day in days for v in day.get("meal_views") or []]
    views += [e for day in days for b in day.get("block_views") or [] for e in b["entries"] if e.get("kind") == "dish"]
    if not any(v.get("image_url") for v in views):
        return False
    for v in views:
        if not v.get("image_url"):
            v["image_url"], v["placeholder"] = placeholder, True
    return True


def _stamp_uri(uri: str | None) -> str | None:
    """The watermark: the prepared logo (a data: PNG/JPEG/WebP) in grey at
    WATERMARK_OPACITY, as a PNG data URI for the content pages' background
    (a page background takes no opacity). None for anything else."""
    if not uri or not _DATA_IMAGE.match(uri):
        return None
    try:
        raw = base64.b64decode(uri.split(",", 1)[1], validate=False)
        with Image.open(io.BytesIO(raw), formats=("PNG", "JPEG", "WEBP")) as img:
            img = img.convert("RGBA")
    except (binascii.Error, OSError, UnidentifiedImageError, ValueError):
        return None
    img.thumbnail((600, 600))
    alpha = img.getchannel("A").point(lambda a: round(a * pdf_tokens.WATERMARK_OPACITY))
    grey = img.convert("L")
    out = Image.merge("RGBA", (grey, grey, grey, alpha))
    buffer = io.BytesIO()
    out.save(buffer, format="PNG", optimize=True)
    return "data:image/png;base64," + base64.b64encode(buffer.getvalue()).decode("ascii")


def _blend(colour: str, amount: float, base: str = "#FFFFFF") -> str:
    """[colour] at [amount] (0..1) over [base], as #RRGGBB."""
    channels = (round(int(colour[i : i + 2], 16) * amount + int(base[i : i + 2], 16) * (1 - amount)) for i in (1, 3, 5))
    return "#" + "".join(f"{c:02X}" for c in channels)


def _luminance(colour: str) -> float:
    def channel(c: int) -> float:
        v = c / 255
        return v / 12.92 if v <= 0.03928 else ((v + 0.055) / 1.055) ** 2.4

    r, g, b = (int(colour[i : i + 2], 16) for i in (1, 3, 5))
    return 0.2126 * channel(r) + 0.7152 * channel(g) + 0.0722 * channel(b)


def _contrast(a: str, b: str) -> float:
    hi, lo = sorted((_luminance(a), _luminance(b)), reverse=True)
    return (hi + 0.05) / (lo + 0.05)


# The near-black of the dark designs (noir's --noir).
_NEAR_BLACK = "#151917"


def _accent_on_dark(colour: str, target: float = 7.0) -> str:
    """[colour] lifted toward white until small text in it reads on the
    near-black at [target]:1 (unchanged when it already does), so the
    accent stays the palette's own hue and every offered colour, the grey
    one too, reads on a dark band."""
    amount = 1.0
    lifted = colour
    while _contrast(lifted, _NEAR_BLACK) < target and amount > 0:
        amount = round(amount - 0.05, 2)
        lifted = _blend(colour, amount)
    return lifted


def _hairline(layout_id: str, theme: dict) -> str:
    """The photo border's hairline: the brand palette's on Fresh Ink (which
    keeps its fixed colours), else the theme's primary, faint on white."""
    if layout_id == "fresh_ink":
        return PALETTE["hairline"]
    return _blend(theme["primary"], 0.3)


def _css_string(text: str) -> str:
    """[text] as the inside of a double-quoted CSS string in a <style>
    block. That is raw text: an HTML entity would print literally, so it is
    escaped for CSS instead — quotes and backslashes, line breaks (a CSS
    string cannot span lines) and `<`, so `</style>` cannot end the block."""
    out = []
    for ch in text:
        if ch in '\\"':
            out.append("\\" + ch)
        elif ch == "<":
            out.append("\\3c ")
        elif ch in "\r\n\f":
            out.append(" ")
        else:
            out.append(ch)
    return "".join(out)


def _isolated_contact(dietitian: dict) -> list[str]:
    """The clinic's phone, email and address for a printed line, each
    isolated: the phone and email left to right, the phone's spaces
    non-breaking; the address in its own first script."""
    out = []
    for key in ("phone", "email", "address"):
        value = dietitian.get(key)
        if not isinstance(value, str) or not value.strip():
            continue
        value = value.strip()
        if key == "phone":
            out.append(_ltr(value.replace(" ", "\u00a0")))
        elif key == "email":
            out.append(_ltr(value))
        else:
            out.append(_fsi(value))
    return out


def _page_footer_css(clinic: str, contact: list[str]) -> str:
    """Fresh Ink's clinic footer as the inside of a CSS string: the clinic
    on the first line and the contact on a second ("\\A", printed with
    white-space: pre-line); either alone on one line."""
    lines = [_css_string(clinic)] if clinic else []
    if contact:
        lines.append(_css_string(f" ·{_NBSP}".join(contact)))
    return "\\A ".join(lines)


def _clinic_name(dietitian: dict, plan: dict) -> str:
    """The clinic as printed: profile.clinic_name, else profile.name, else
    plans.dietitian_name (blank values skipped)."""
    for value in (dietitian.get("clinic_name"), dietitian.get("name"), plan.get("dietitian_name")):
        if isinstance(value, str) and value.strip():
            return value.strip()
    return ""


def _printed_plan(dietitian: dict, plan: dict) -> dict:
    """The plan as printed: its dietitian_name is the profile's name when
    one is set. The database already writes it so on every new or edited
    plan (migration 20261120100000); this covers plans saved before, whose
    free-text name would otherwise outlive the admin-managed one."""
    name = dietitian.get("name")
    if isinstance(name, str) and name.strip():
        return {**plan, "dietitian_name": name.strip()}
    return plan


# The footer's lockup is the light variant (brand/logo/*-light.svg: Forest
# mark, ink wordmark) on a plain white backing.
_FOOTER_COLOURS = {
    "main": PALETTE["companion"],
    "second": PALETTE["companion"],
    "text": PALETTE["ink"],
    "muted": PALETTE["inkMuted"],
    "backing": PALETTE["onCompanion"],
}


def _setting(settings: dict, key: str) -> str | None:
    value = settings.get(key)
    return value.strip() if isinstance(value, str) and value.strip() else None


def _app_footer(settings: dict | None) -> dict:
    """The app footer printed on every page (partials/app_footer.html): the
    light lockup (Forest mark, ink wordmark) on a plain white backing, so it
    reads on any cover colour, and the support contact from app_settings:
    the number, then the email and the website (each when set) on a second
    line. With no number, the logo and name only (the owner's rule). The
    website prints without its scheme ("https://"), as links are printed."""
    settings = settings or {}
    phone = _setting(settings, "support_phone")
    if not phone:
        return {**_FOOTER_COLOURS, "phone": None, "more": []}
    email = _setting(settings, "support_email")
    website = _setting(settings, "support_website")
    if website:
        website = re.sub(r"^https?://", "", website, flags=re.IGNORECASE).rstrip("/") or None
    more = [v for v in (email, website) if v]
    return {
        **_FOOTER_COLOURS,
        "phone": _ltr(phone),
        "more": [_ltr(v) for v in more],
        # A short email and website (together at most _FOOTER_ROOMY_CHARS)
        # print larger (shared.css .nf-app-footer-more--roomy): they still
        # fit the contact column on one line.
        "roomy": len(" · ".join(more)) <= _FOOTER_ROOMY_CHARS,
    }


_FOOTER_ROOMY_CHARS = 40


# The footer's measured height decides how much room the content pages
# keep for it (page_geometry.css, from app/pdf_tokens.py): the bottom-left
# box is 100mm wide with the margin token as its padding on a cover (85mm
# for the footer); the lockup row is the footer row (6.4mm with the
# brand's 1.6mm clear space above and below), ending at the token; content
# pages keep the token, the row and a gap as their bottom margin.
_FOOTER_WIDTH_MM = 100 - pdf_tokens.PAGE_MARGIN_MM
_FOOTER_ROW_MM = pdf_tokens.FOOTER_ROW_MM
_CONTENT_MARGIN_MM = pdf_tokens.CONTENT_BOTTOM_MM
# A contact line this short fits beside the lockup whatever its characters
# (24 at 1em of 7.5px is 48mm, the contact column is ~59mm): not measured.
_FOOTER_SHORT_CHARS = 24
_PX_PER_MM = 96 / 25.4

# The footer alone, in flow at its box's width, between two anchors.
_FOOTER_PROBE = _env.from_string(
    '<html lang="ar" dir="rtl"><head><style>{% include "shared.css" %}</style>'
    "<style>.nf-app-footer { position: static; width: {{ width }}mm; }</style></head>"
    '<body><div id="nf-start"></div>{% include "partials/app_footer.html" %}'
    '<div id="nf-end"></div></body></html>'
)


def _footer_height_mm(app_footer: dict) -> float:
    """The app footer's height as WeasyPrint lays it out in its 88mm box: a
    long email or website (120 characters each, a database rule) wraps onto
    more lines than the lockup row has room for."""
    html = _FOOTER_PROBE.render(app_footer=app_footer, width=_FOOTER_WIDTH_MM)
    page = HTML(string=html, base_url=str(TEMPLATES_DIR), url_fetcher=SafeURLFetcher()).render().pages[0]
    return (page.anchors["nf-end"][1] - page.anchors["nf-start"][1]) / _PX_PER_MM


def _footer_room(app_footer: dict) -> dict | None:
    """The content pages' bottom margin when the footer is taller than the
    lockup row (margin boxes paint over the page, so a taller footer would
    hide the last lines of a full page): the margin grows by the difference,
    the page box shrinks by as much (its height must equal the page's),
    and the page number and clinic footer boxes stay in the footer row.
    None (page_geometry.css's geometry) for every footer that fits the row."""
    more = " · ".join(app_footer.get("more") or [])
    if len(more) <= _FOOTER_SHORT_CHARS:
        return None
    # In 0.1mm steps, rounded up; layout noise (9.6000001) is no growth.
    extra = math.ceil(round(_footer_height_mm(app_footer) - _FOOTER_ROW_MM, 2) * 10) / 10
    if extra <= 0:
        return None
    margin = round(_CONTENT_MARGIN_MM + extra, 1)
    return {
        "margin_mm": margin,
        # Above the row: the bottom margin less the token and the row.
        "box_offset_mm": round(margin - pdf_tokens.PAGE_MARGIN_MM - _FOOTER_ROW_MM, 1),
        "content_height_mm": round(pdf_tokens.A4_HEIGHT_MM - pdf_tokens.CONTENT_TOP_MM - margin, 1),
    }


def _build_view_model(context: dict) -> dict:
    """Adds the derived, template-facing values to the raw data graph coming
    from the repository: the resolved design and palette, the normalized
    meals, the closing message, and the cover's at-a-glance counts.

    Design and palette are two independent columns on the plan and both
    fall back to their defaults when absent — which is also what happens on
    a deployment whose `plans` table predates either column.
    """
    plan = context.get("plan") or {}
    style = _style(plan)
    days = context.get("days") or []
    for day in days:
        day["meal_views"] = _day_meal_views(day)
        if style != DEFAULT_PLAN_STYLE:
            day["block_views"], day["exchange_totals"] = _block_views(day)

    drinks = context.get("drinks") or []
    for drink in drinks:
        drink["ingredient_views"] = [_ingredient_view(ing) for ing in _ingredients(drink.get("ingredients"))]
        drink["step_views"] = _steps(drink.get("steps"))

    supplements = context.get("supplements") or []

    dietitian, watermark = _prepare_logo(context, plan)
    contact = [
        v.strip()
        for v in (dietitian.get("phone"), dietitian.get("email"), dietitian.get("address"))
        if isinstance(v, str) and v.strip()
    ]
    clinic = _clinic_name(dietitian, plan)
    app_footer = _app_footer(context.get("app_settings"))
    layout = get_layout(plan.get("pdf_layout"))
    theme = get_theme(plan.get("theme"))
    logo_ratio = _image_ratio(dietitian.get("logo_url"))
    hairline = _hairline(layout["id"], theme)
    if layout["id"] == "fresh_ink":
        plate = _photo_placeholder(PALETTE["canvas"], _blend(PALETTE["companion"], 0.3))
    else:
        plate = _photo_placeholder(_blend(theme["primary"], 0.06), _blend(theme["primary"], 0.32))
    has_photos = _photo_slots(days, plate)
    stamp_url = _stamp_uri(watermark)
    stamp_size = pdf_tokens.fit(logo_ratio, pdf_tokens.WATERMARK_BOX_MM) if stamp_url else None
    stamp = None
    if stamp_size:
        x, y = pdf_tokens.stamp_position(stamp_size)
        stamp = {"url": stamp_url, "w": stamp_size[0], "h": stamp_size[1], "x": x, "y": y}
    printed = _printed_plan(dietitian, plan)
    patient_name = " ".join((printed.get("patient_name") or "").split())

    return {
        **context,
        # The patient's name with its particles tied to the next word
        # (keep_particles), so the cover wraps it between name parts.
        "plan": {**printed, "patient_name": keep_particles(patient_name)} if patient_name else printed,
        "dietitian": dietitian,
        "layout": layout,
        # How a day is laid out: "recipes" (meal cards, as before styles),
        # "portions" (each meal as portion lines, an exchange sum per meal
        # and the day's totals) or "mixed" (cards and lines in the meal's
        # order, and the day's totals). Every layout prints all three.
        "plan_style": style,
        "theme": theme,
        "closing": _closing_view(plan),
        "pdf_palette": PALETTE,
        "contact": contact,
        # What the cover header and the footer print as the clinic: the
        # clinic name the admin set, else the dietitian's name, else the
        # plan's. The dietitian's own name (dietitian.name) stays the
        # "prepared by" signature.
        "clinic_name": clinic,
        # The content pages' footer (clinic · contact), escaped for the CSS
        # string it is printed in; templates output it with |safe.
        # Each contact value is isolated (a phone or email keeps its own
        # order in the RTL line; an address takes its own first script) and
        # a phone's spaces do not break, so a wrapping footer never splits
        # the number.
        # Two planned lines: the clinic, then its contact (the separator
        # kept with the value after it, so a wrapped line never ends on one).
        "page_footer_css": _page_footer_css(clinic, _isolated_contact(dietitian)),
        # The app's own footer on every page: lockup + support contact.
        "app_footer": app_footer,
        "app_footer_room": _footer_room(app_footer),
        "patient_view": _patient_view(context.get("patient")),
        # The measurements summary after the cover (plans.pdf_measurements;
        # app/measurement_summary.py), or None: off, no patient, no entry.
        "measurements_view": (
            measurement_summary.summary_view(context.get("measurements"), context.get("patient"))
            if plan.get("pdf_measurements")
            else None
        ),
        "needs": _needs(plan),
        # The dietitian's mark, faint and grey under the content pages as a
        # record of who produced the plan (page_geometry.css: its URL, its
        # fitted size and its place, centred on the sheet). Opt-out per
        # plan: a logo whose colours fight a particular design can be left
        # on the cover only. Absent logo => nothing to stamp, whatever the
        # flag says.
        "stamp": stamp,
        # The clinic logo for the shared logo box (partials/page_kit.html):
        # its URL and aspect ratio; without one, the clinic's name set in
        # the box (None at all: the NutriFlow mark).
        "nf_logo": {
            "url": dietitian.get("logo_url") or None,
            "ratio": logo_ratio,
            **(_logo_name(clinic) if clinic else {"name": None, "name_size": None}),
        },
        # The patient's name in the running header, in its span (whole; a
        # long one smaller on two lines; shortened only past
        # pdf_tokens.HEADER_NAME_CHARS); covers print plan.patient_name.
        "header_name": header_name_markup(plan.get("patient_name")),
        # The meal photo's hairline border colour (--nf-hairline).
        "nf_hairline": hairline,
        # The palette's light accent as text on a near-black band
        # (--accent-on-dark): noir's labels, at 7:1 or more.
        "accent_on_dark": _accent_on_dark(theme["secondary"]),
        # Whether any meal has a photo (then a meal without one shows the
        # placeholder plate in the same box).
        "has_photos": has_photos,
        "stats": {
            "days": len(days),
            # A recipes plan counts what it prints as cards; a portions or
            # mixed plan counts its meals (blocks), not its lines.
            "meals": sum(
                len(day["meal_views"]) if style == DEFAULT_PLAN_STYLE else len(day["block_views"]) for day in days
            ),
            "supplements": len(supplements),
            "drinks": len(drinks),
        },
    }


def render_plan_pdf(context: dict) -> bytes:
    """Renders the `plan.html` template tree (cover → one page per day →
    notes/instructions/closing pages) and rasterizes it to a single PDF.

    Which design gets rendered is decided by `plan.pdf_layout` — plan.html
    dispatches to templates/layouts/<id>/. The color palette is orthogonal
    and comes from `plan.theme` (see app/themes.py).

    `base_url` is set to the templates directory so the relative font path
    in shared.css (`../fonts/Cairo-Variable.ttf`) and any relative asset
    URLs resolve correctly and offline.

    Every resource goes through a fresh SafeURLFetcher (app/fetch_policy.py),
    which also counts what this one document downloads. The service runs
    this in a child process with a time limit (app/render_sandbox.py).
    """
    html = render_plan_html(context)
    return HTML(string=html, base_url=str(TEMPLATES_DIR), url_fetcher=SafeURLFetcher()).write_pdf()


def render_plan_html(context: dict) -> str:
    """The document as HTML, before WeasyPrint — what the tests inspect."""
    return _env.get_template("plan.html").render(**_build_view_model(context))
