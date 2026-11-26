import math
import re
from datetime import date
from pathlib import Path

from jinja2 import Environment, FileSystemLoader
from weasyprint import HTML

from .fetch_policy import SafeURLFetcher
from .layouts import get_layout
from .logo_image import transparent_logo_uri
from .pdf_palettes import PALETTE
from .themes import get_theme

TEMPLATES_DIR = Path(__file__).parent / "templates"

_env = Environment(loader=FileSystemLoader(str(TEMPLATES_DIR)), autoescape=True)

# Arabic label + short badge glyph per meal slot. Lives here rather than in
# a template because five layouts render meals and none of them should have
# to repeat the mapping.
MEAL_META: dict[str, tuple[str, str]] = {
    "breakfast": ("فطور", "ف"),
    "lunch": ("غداء", "غ"),
    "dinner": ("عشاء", "ع"),
    "salad": ("سلطة", "سل"),
    "snack": ("سناك", "سن"),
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


def _ingredient_line(ing: dict) -> str:
    item = (ing.get("item") or "").strip()
    amount = ing.get("amount")
    if amount in (None, ""):
        return item
    unit = (ing.get("unit") or "").strip()
    return f"{item} — {amount} {unit}".strip()


def _steps(raw) -> list[str]:
    return [str(s).strip() for s in (raw or []) if str(s).strip()]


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
        line = f"{portions_txt} حصة {GROUP_META[group]}"
    elif measure and not group:
        line = f"{portions_txt} × {measure}"
    else:
        line = f"{portions_txt} حصة"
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
    if group:
        amount = f"{portions_txt} حصة"
        what = name or GROUP_META[group]
        detail = GROUP_META[group] if name else None
    else:
        amount = f"{portions_txt} × {measure}" if measure else f"{portions_txt} حصة"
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
                items.append(_dish_item(row))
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
                # A sum only says something new when the block has more than
                # one portion, or a food whose groups its line does not name.
                "show_exchanges": len(portions) > 1 or any(not p["is_group"] for p in portions),
            }
        )
    return views, _exchange_list(day_totals)


def _style(plan: dict) -> str:
    """The plan's style; a missing or unknown value prints as recipes."""
    style = plan.get("plan_style")
    return style if style in PLAN_STYLES else DEFAULT_PLAN_STYLE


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
        for m in sorted(
            (m for m in meals if m.get("day_meal_id") == b["id"]),
            key=lambda m: m.get("sort_order") or 0,
        ):
            views.append({**_meal_view(m), "label": label, "badge": badge})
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


# U+2066 LEFT-TO-RIGHT ISOLATE ... U+2069 POP DIRECTIONAL ISOLATE: a phone
# number, email or link printed in the Arabic (RTL) footer keeps its own
# order, so "+966 ..." does not print as "... 966+". The app does the same
# (nutri_flow/lib/core/text/format.dart, Format.ltr).
_LTR_START, _LTR_END = "\u2066", "\u2069"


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


def _ltr(text: str) -> str:
    return f"{_LTR_START}{text}{_LTR_END}"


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
    return {**_FOOTER_COLOURS, "phone": _ltr(phone), "more": [_ltr(v) for v in (email, website) if v]}


# The footer's measured height decides how much room the content pages
# keep for it. shared.css: the bottom-left box is 100mm wide with 12mm of
# padding (88mm for the footer); the lockup row is 6.4mm with the brand's
# 1.6mm clear space above and below; content pages keep a 14mm bottom
# margin, and the page number and the clinic footer boxes reach 4mm above
# it (margin-top: -4mm).
_FOOTER_WIDTH_MM = 88
_FOOTER_ROW_MM = 9.6
_CONTENT_MARGIN_MM = 14
_MARGIN_BOX_REACH_MM = 4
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
    hide the last lines of a full page): the margin grows by the difference
    and the page number and clinic footer boxes keep their place. None (the
    shared.css geometry) for every footer that fits the row."""
    more = " · ".join(app_footer.get("more") or [])
    if len(more) <= _FOOTER_SHORT_CHARS:
        return None
    # In 0.1mm steps, rounded up; layout noise (9.6000001) is no growth.
    extra = math.ceil(round(_footer_height_mm(app_footer) - _FOOTER_ROW_MM, 2) * 10) / 10
    if extra <= 0:
        return None
    return {
        "margin_mm": round(_CONTENT_MARGIN_MM + extra, 1),
        "box_offset_mm": round(extra - _MARGIN_BOX_REACH_MM, 1),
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

    return {
        **context,
        "plan": _printed_plan(dietitian, plan),
        "dietitian": dietitian,
        "layout": get_layout(plan.get("pdf_layout")),
        # How a day is laid out: "recipes" (meal cards, as before styles),
        # "portions" (each meal as portion lines, an exchange sum per meal
        # and the day's totals) or "mixed" (cards and lines in the meal's
        # order, and the day's totals). Every layout prints all three.
        "plan_style": style,
        "theme": get_theme(plan.get("theme")),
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
        "page_footer_css": _css_string(" · ".join(v for v in [clinic, *contact] if v)),
        # The app's own footer on every page: lockup + support contact.
        "app_footer": app_footer,
        "app_footer_room": _footer_room(app_footer),
        "patient_view": _patient_view(context.get("patient")),
        "needs": _needs(plan),
        # The dietitian's mark, stamped faintly over the content pages as a
        # record of who produced the plan. Opt-out per plan: a logo whose
        # colours fight a particular design can be left on the cover only.
        # Absent logo => nothing to stamp, whatever the flag says.
        "watermark": watermark,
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
