"""Fetches one plan's full data graph from Supabase and shapes it into the
plain dict structure the Jinja2 templates render (see
templates/layouts/<design>/day.html etc.). Mirrors supabase/schema.sql's
tables — see that file for the source of truth on columns.
"""

from __future__ import annotations

from . import measurement_summary
from . import supabase_rest as db


class PlanNotFoundError(Exception):
    pass


async def get_plan_pdf_context(plan_id: str) -> dict:
    plan = await db.select_one("plans", {"id": f"eq.{plan_id}", "select": "*"})
    if plan is None:
        raise PlanNotFoundError(plan_id)

    days = await db.select(
        "plan_days",
        {"plan_id": f"eq.{plan_id}", "select": "*", "order": "day_number"},
    )

    if days:
        # One query for every day's meals (instead of one query per day —
        # this plan could have up to 31 days) — PostgREST's `in.()` filter
        # takes a comma-separated id list. Also embeds the linked bank
        # recipe (if any) directly in each meal row via the `recipe_id`
        # foreign key.
        day_ids = ",".join(str(day["id"]) for day in days)
        # Read page by page: across 31 days these child tables can pass
        # PostgREST's max-rows, which truncates silently. `id` last makes
        # the order total, so pages neither repeat nor skip rows.
        all_meals = await db.select_all(
            "plan_meals",
            {
                "plan_day_id": f"in.({day_ids})",
                "select": "*,recipe:recipes(*)",
                "order": "sort_order,id",
            },
        )
        meals_by_day: dict[str, list[dict]] = {day["id"]: [] for day in days}
        for meal in all_meals:
            meals_by_day.setdefault(meal.get("plan_day_id"), []).append(meal)
        for day in days:
            day["meals"] = meals_by_day[day["id"]]

        # The day's meal order and names, and the bank foods placed in its
        # meals. Optional: a database before those migrations prints as it
        # always did.
        blocks = await _optional_select(
            "day_meals", {"plan_day_id": f"in.({day_ids})", "select": "*", "order": "position,id"}
        )
        foods = await _optional_select(
            "meal_food_items", {"plan_day_id": f"in.({day_ids})", "select": "*", "order": "sort_order,id"}
        )
        if blocks is not None:
            for day in days:
                day["blocks"] = [b for b in blocks if b.get("plan_day_id") == day["id"]]
        for day in days:
            day["foods"] = [f for f in (foods or []) if f.get("plan_day_id") == day["id"]]

    # Everything below is read with the service-role key, which skips RLS:
    # keep only rows the plan's owner owns (a plan could otherwise point at
    # another dietitian's library row and print it).
    owner = plan.get("owner_id")

    def owned(row: dict | None) -> bool:
        return bool(row) and (owner is None or row.get("owner_id") in (None, owner))

    for day in days:
        for meal in day.get("meals") or []:
            if meal.get("recipe") and not owned(meal["recipe"]):
                meal["recipe"] = None

    drink_links = await db.select(
        "plan_drinks",
        {"plan_id": f"eq.{plan_id}", "select": "drink:helper_drinks(*)"},
    )
    drinks = [link["drink"] for link in drink_links if owned(link.get("drink"))]

    supplement_links = await db.select(
        "plan_supplements",
        {"plan_id": f"eq.{plan_id}", "select": "*,supplement:supplements(*)"},
    )
    for link in supplement_links:
        if link.get("supplement") and not owned(link["supplement"]):
            link["supplement"] = None

    # Allowed/forbidden items are picked per plan. The bank in `food_lists`
    # is shared, so before this every plan printed the identical pages; only
    # the ids joined through `plan_food_lists` belong to this one.
    #
    # There is deliberately no "show everything" fallback: an empty
    # selection means the dietitian did not want those pages, and
    # notes.html drops them entirely.
    try:
        chosen_rows = await db.select(
            "plan_food_lists",
            {"plan_id": f"eq.{plan_id}", "select": "food_list_id"},
        )
        chosen = {str(row["food_list_id"]) for row in chosen_rows if row.get("food_list_id")}
    except db.SupabaseRestError as e:
        # Deployment predating the table — same degradation as the profile
        # below: no lists rather than a failed export. An outage is not
        # that: it fails the export instead of printing a plan without them.
        if not e.is_client_error:
            raise
        chosen = set()

    if chosen:
        params = {
            "id": f"in.({','.join(sorted(chosen))})",
            "select": "*",
            "order": "list_type,category",
        }
        if owner:
            params["owner_id"] = f"eq.{owner}"
        food_lists = await db.select("food_lists", params)
        food_lists = [f for f in food_lists if f.get("id") in chosen and owned(f)]
    else:
        food_lists = []

    allowed = [f for f in food_lists if f.get("list_type") == "allowed"]
    forbidden = [f for f in food_lists if f.get("list_type") == "forbidden"]

    # Single-row table (spec follow-up: dietitian's own logo + name shown on
    # every exported plan). Deliberately swallow errors here, not just an
    # empty result: this table (and `plans.theme`) is new, and until the
    # updated schema.sql migration is applied to a given deployment the
    # table won't exist at all — that must degrade to "no branding" on the
    # PDF, not break every export with a 502.
    # Each dietitian has their own clinic profile (one per owner): the
    # plan's owner's, never "the first row". `*` carries every column the
    # admin manages (name, clinic_name, logo_url, photo_url and contact,
    # migration 20261120100000).
    try:
        profile_rows = (
            await db.select("dietitian_profile", {"owner_id": f"eq.{owner}", "select": "*", "limit": "1"})
            if owner
            else []
        )
        profile = profile_rows[0] if profile_rows else {}
    except db.SupabaseRestError as e:
        if not e.is_client_error:
            raise
        profile = {}

    # The plan's patient record (migration 20261114110000). Optional: a plan
    # may have none, and a deployment predating the table degrades to the
    # name on the plan, never to a failed export.
    patient = None
    if plan.get("patient_id"):
        try:
            patient = await db.select_one("patients", {"id": f"eq.{plan['patient_id']}", "select": "*"})
        except db.SupabaseRestError as e:
            if not e.is_client_error:
                raise
            patient = None

    # The record must be the plan owner's own: everything here is read
    # with the service role (no RLS), and the cover prints its facts.
    if patient is not None and not owned(patient):
        patient = None

    measurements = await _measurements(plan, patient, owner)

    # The app's support contact for the footer on every page (migration
    # 20261120120000, one row the admin manages). Optional like the profile:
    # a database without the table prints the logo and name only; an
    # outage or a 5xx fails the export.
    try:
        app_settings = (
            await db.select_one("app_settings", {"select": "support_phone,support_email,support_website", "limit": "1"})
            or {}
        )
    except db.SupabaseRestError as e:
        if not e.is_client_error:
            raise
        app_settings = {}

    # `plans.theme` (palette) and `plans.pdf_layout` (design) ride along in
    # the plan row; pdf_renderer resolves both into the objects the
    # templates use, so this layer stays a pure data fetch.
    return {
        "plan": plan,
        "patient": patient,
        "dietitian": profile,
        "days": days,
        "drinks": drinks,
        "supplements": supplement_links,
        "allowed_foods": allowed,
        "forbidden_foods": forbidden,
        "app_settings": app_settings,
        "measurements": measurements,
    }


async def _measurements(plan: dict, patient: dict | None, owner) -> dict | None:
    """The patient's measurements for the PDF's summary (migration
    20261120140000), when the plan asks for one (plans.pdf_measurements):
    measurement_summary.pdf_context (the entries the summary needs, the
    owner's custom fields it prints, how many visits there are). None when
    the plan does not ask, has no patient, the patient is not the plan
    owner's, or there are no entries.

    Read with the service role (no RLS), after the route's access check:
    only the plan owner's own patient and fields. An older database
    without the table or the new columns prints no summary or what it
    has; an outage fails the export. pdf_context sorts the rows: the order
    PostgREST is asked for is not relied on."""
    if not plan.get("pdf_measurements") or not patient or not owner or patient.get("owner_id") != owner:
        return None
    pid = patient.get("id")
    rows = await _optional_select(
        "patient_measurements",
        {"patient_id": f"eq.{pid}", "select": "*", "order": "measured_on,created_at,id"},
    )
    rows = [r for r in rows or [] if isinstance(r, dict) and str(r.get("patient_id")) == str(pid)]
    if not rows:
        return None
    fields = await _optional_select(
        "measurement_fields", {"owner_id": f"eq.{owner}", "select": "*", "order": "sort_order,id"}
    )
    fields = [f for f in fields or [] if isinstance(f, dict) and f.get("owner_id") == owner]
    return measurement_summary.pdf_context(rows, fields, patient.get("height_cm"))


async def _optional_select(path: str, params: dict) -> list[dict] | None:
    """None when the table does not exist yet (an older database: PostgREST
    answers 4xx). An outage or a 5xx is raised, so a PDF is never printed
    silently missing the day's foods."""
    try:
        return await db.select_all(path, params)
    except db.SupabaseRestError as e:
        if not e.is_client_error:
            raise
        return None
