"""How much one plan may carry into a PDF render.

The database bounds what can be written (migration
20261119110000_input_limits: text lengths, rows per day and per plan);
rows written before those limits, or a database that has not had the
migration yet, are caught here, before anything is rendered. Render time
grows with the document, so a padded plan is refused, not rendered for
minutes.
"""

from __future__ import annotations

import json

# Mirrors the database's caps (same numbers, same rows).
MAX_DAYS = 31
MAX_DISHES_PER_DAY = 40  # plan_meals
MAX_FOODS_PER_DAY = 60  # meal_food_items
MAX_BLOCKS_PER_DAY = 40  # day_meals
MAX_DRINKS = 50  # plan_drinks
MAX_SUPPLEMENTS = 50  # plan_supplements
MAX_FOOD_LIST_ITEMS = 300  # plan_food_lists
# The measurements summary (plans.pdf_measurements): entries per patient
# and custom fields per dietitian (migration 20261120140000). The
# repository hands over far fewer entries (measurement_summary.pdf_context).
MAX_MEASUREMENT_ENTRIES = 1000  # patient_measurements
MAX_MEASUREMENT_FIELDS = 200  # measurement_fields (40 active, 200 with archived ones)
# Everything the templates get, as JSON. A month of full days with long
# recipes is well under 1 MB; the limits above allow a little more.
MAX_CONTEXT_BYTES = 3 * 1024 * 1024


def _count(value) -> int:
    return len(value) if isinstance(value, list) else 0


def too_large(context: dict) -> str | None:
    """Why [context] is too large to render, or None. The reason is for the
    log (counts only, no plan content)."""
    days = context.get("days") or []
    if _count(days) > MAX_DAYS:
        return f"{len(days)} days"
    for day in days:
        if not isinstance(day, dict):
            continue
        for key, limit in (("meals", MAX_DISHES_PER_DAY), ("foods", MAX_FOODS_PER_DAY), ("blocks", MAX_BLOCKS_PER_DAY)):
            n = _count(day.get(key))
            if n > limit:
                return f"{n} {key} in a day"
    for key, limit in (("drinks", MAX_DRINKS), ("supplements", MAX_SUPPLEMENTS)):
        n = _count(context.get(key))
        if n > limit:
            return f"{n} {key}"
    lists = _count(context.get("allowed_foods")) + _count(context.get("forbidden_foods"))
    if lists > MAX_FOOD_LIST_ITEMS:
        return f"{lists} food list items"
    measurements = context.get("measurements")
    if isinstance(measurements, dict):
        for key, limit in (("entries", MAX_MEASUREMENT_ENTRIES), ("fields", MAX_MEASUREMENT_FIELDS)):
            n = _count(measurements.get(key))
            if n > limit:
                return f"{n} measurement {key}"
    size = len(json.dumps(context, ensure_ascii=False, default=str).encode())
    if size > MAX_CONTEXT_BYTES:
        return f"{size} bytes of plan data"
    return None
