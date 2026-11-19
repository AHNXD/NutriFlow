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


def _food_view(item: dict, label: str, badge: str) -> dict:
    """A bank food in a meal, from the plan's own snapshot of it."""
    portions = item.get("portions") or 1
    portions_txt = f"{portions:g}"
    measure = (item.get("household_measure") or "").strip()
    line = f"{portions_txt} × {measure}" if measure else f"{portions_txt} حصة"
    if item.get("kcal") is not None:
        line += f" · {round(item['kcal'])} سعرة"
    return {
        "label": label,
        "badge": badge,
        "name": item.get("name") or "—",
        "ingredients": [{"line": line, "sub_ingredients": [], "sub_steps": [], "has_sub": False}],
        "steps": [],
        "image_url": None,
        "tip": None,
    }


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


def _build_view_model(context: dict) -> dict:
    """Adds the derived, template-facing values to the raw data graph coming
    from the repository: the resolved design and palette, the normalized
    meals, the closing message, and the cover's at-a-glance counts.

    Design and palette are two independent columns on the plan and both
    fall back to their defaults when absent — which is also what happens on
    a deployment whose `plans` table predates either column.
    """
    plan = context.get("plan") or {}
    days = context.get("days") or []
    for day in days:
        day["meal_views"] = _day_meal_views(day)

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

    return {
        **context,
        "plan": _printed_plan(dietitian, plan),
        "dietitian": dietitian,
        "layout": get_layout(plan.get("pdf_layout")),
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
        "patient_view": _patient_view(context.get("patient")),
        "needs": _needs(plan),
        # The dietitian's mark, stamped faintly over the content pages as a
        # record of who produced the plan. Opt-out per plan: a logo whose
        # colours fight a particular design can be left on the cover only.
        # Absent logo => nothing to stamp, whatever the flag says.
        "watermark": watermark,
        "stats": {
            "days": len(days),
            "meals": sum(len(day["meal_views"]) for day in days),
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
