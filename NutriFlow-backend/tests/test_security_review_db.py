"""Fixes from the security review, each with the attack it stops."""

import pathlib
import uuid

import pytest

psycopg = pytest.importorskip("psycopg", reason="database tests need psycopg and a local Postgres")

import db

pytestmark = pytest.mark.database

ADMIN, A, B = (str(uuid.uuid4()) for _ in range(3))
SCHEMA = pathlib.Path(__file__).resolve().parents[2] / "supabase" / "schema.sql"


@pytest.fixture(scope="module")
def url():
    return db.fresh_db(accounts=((ADMIN, "admin"), (A, "dietitian"), (B, "dietitian")))


@pytest.fixture(scope="module")
def a_rows(url):
    with db.as_user(url, A, commit=True) as c:
        ids = {
            "recipe": c.execute(
                "insert into recipes (name, meal_type) values ('سر أ', 'lunch') returning id"
            ).fetchone()[0],
            "drink": c.execute("insert into helper_drinks (name) values ('مشروب أ') returning id").fetchone()[0],
            "supplement": c.execute("insert into supplements (name) values ('مكمل أ') returning id").fetchone()[0],
            "list": c.execute(
                "insert into food_lists (list_type, category, item) values ('allowed', 'ت', 'أ') returning id"
            ).fetchone()[0],
            "food": c.execute("insert into exchange_foods (name) values ('صنف خاص أ') returning id").fetchone()[0],
        }
    return ids


@pytest.fixture(scope="module")
def b_plan(url):
    with db.as_user(url, B, commit=True) as c:
        plan = c.execute("insert into plans (patient_name, dietitian_name) values ('ب', 'د') returning id").fetchone()[
            0
        ]
        day = c.execute("insert into plan_days (plan_id, day_number) values (%s, 1) returning id", (plan,)).fetchone()[
            0
        ]
    return plan, day


@pytest.mark.parametrize(
    "sql,key",
    [
        ("insert into plan_meals (plan_day_id, meal_type, recipe_id) values (%(day)s, 'lunch', %(id)s)", "recipe"),
        ("insert into plan_drinks (plan_id, drink_id) values (%(plan)s, %(id)s)", "drink"),
        ("insert into plan_supplements (plan_id, supplement_id) values (%(plan)s, %(id)s)", "supplement"),
        ("insert into plan_food_lists (plan_id, food_list_id) values (%(plan)s, %(id)s)", "list"),
    ],
)
def test_a_plan_cannot_point_at_another_dietitians_rows(url, a_rows, b_plan, sql, key):
    plan, day = b_plan
    with db.as_user(url, B) as c, pytest.raises(psycopg.errors.InsufficientPrivilege):
        c.execute(sql, {"plan": plan, "day": day, "id": a_rows[key]})


def test_a_food_item_does_not_keep_a_link_to_another_dietitians_private_food(url, a_rows, b_plan):
    # The item is its own snapshot, so it is stored (copy-day and Undo
    # re-insert items whose food has since been unshared), but the link to
    # a food B cannot see is not (20261117100000_food_plan_snapshots.sql).
    _plan, day = b_plan
    with db.as_user(url, B) as c:
        link = c.execute(
            "insert into meal_food_items (plan_day_id, meal_type, food_id, name) values (%s, 'lunch', %s, 'x')"
            " returning food_id",
            (day, a_rows["food"]),
        ).fetchone()[0]
    assert link is None


def test_own_and_public_rows_still_attach(url, b_plan):
    _plan, day = b_plan
    with db.as_user(url, B, commit=True) as c:
        r = c.execute("insert into recipes (name, meal_type) values ('وصفتي', 'lunch') returning id").fetchone()[0]
        c.execute("insert into plan_meals (plan_day_id, meal_type, recipe_id) values (%s, 'lunch', %s)", (day, r))
    with db.as_user(url, A, commit=True) as c:
        pub = c.execute(
            "insert into exchange_foods (name, visibility) values ('عام أ', 'public') returning id"
        ).fetchone()[0]
    with db.as_user(url, B) as c:
        c.execute(
            "insert into meal_food_items (plan_day_id, meal_type, food_id, name) values (%s, 'lunch', %s, 'عام أ')",
            (day, pub),
        )


def test_anon_cannot_probe_other_accounts(url):
    for fn, arg in (("has_active_subscription", A), ("is_admin_account", ADMIN)):
        with db.as_user(url, None) as c, pytest.raises(psycopg.errors.InsufficientPrivilege):
            c.execute(f"select public.{fn}(%s)", (arg,))
    with db.as_user(url, A) as c:  # policies still use them as a signed-in caller
        assert c.execute("select count(*) from exchange_foods").fetchone()[0] >= 0


def test_a_dietitian_cannot_probe_another_dietitians_subscription(url):
    # Owner ids come back with every public food (search_foods): whether a
    # named competitor's subscription runs is not theirs to learn.
    with db.as_user(url, A) as c, pytest.raises(psycopg.errors.InsufficientPrivilege):
        c.execute("select public.has_active_subscription(%s)", (B,))
    # The definer functions that use it still answer about the caller.
    with db.as_user(url, A) as c:
        assert c.execute("select public.is_active_dietitian()").fetchone()[0] in (True, False)
        assert c.execute("select public.my_status()").fetchone()[0] is not None
        c.execute("select public.check_request()")


def test_food_moderation_and_source_fields_cannot_be_forged(url, a_rows):
    with db.as_user(url, B, commit=True) as c:
        row = c.execute(
            "insert into exchange_foods (name, source_food_id, hidden, hidden_by) values ('x', %s, true, %s)"
            " returning source_food_id, hidden, hidden_by",
            (a_rows["food"], ADMIN),
        ).fetchone()
        assert row == (None, False, None)
        fid = c.execute("insert into exchange_foods (name) values ('y') returning id").fetchone()[0]
    with db.as_user(url, B) as c, pytest.raises(psycopg.errors.InsufficientPrivilege):
        c.execute("update exchange_foods set hidden_by = %s where id = %s", (ADMIN, fid))
    # save_food_to_my_bank still records the source.
    with db.as_user(url, A, commit=True) as c:
        pub = c.execute(
            "insert into exchange_foods (name, visibility) values ('للحفظ', 'public') returning id"
        ).fetchone()[0]
    with db.as_user(url, B) as c:
        copy = c.execute("select public.save_food_to_my_bank(%s)", (pub,)).fetchone()[0]
        assert c.execute("select source_food_id from exchange_foods where id = %s", (copy,)).fetchone()[0] == pub


def test_security_definer_functions_pin_pg_temp_last(url):
    with db.admin(url) as conn:
        loose = conn.execute(
            "select p.proname from pg_proc p join pg_namespace n on n.oid = p.pronamespace"
            " where n.nspname = 'public' and p.prosecdef"
            " and not exists (select 1 from unnest(p.proconfig) c where c = 'search_path=public, pg_temp')"
        ).fetchall()
    assert loose == []


def test_admin_search_is_text_not_a_pattern(url):
    with db.as_user(url, ADMIN) as c:
        assert c.execute("select count(*) from public.admin_dietitians('%')").fetchone()[0] == 0


def test_revoke_user_sessions_is_service_role_only(url):
    with db.admin(url) as conn:
        conn.execute("insert into auth.sessions (user_id) values (%s)", (A,))
        conn.execute("insert into auth.refresh_tokens (user_id, token) values (%s, 't')", (A,))
    with db.as_user(url, ADMIN) as c, pytest.raises(psycopg.errors.InsufficientPrivilege):
        c.execute("select public.revoke_user_sessions(%s)", (A,))
    with db.admin(url) as conn:
        conn.execute("set role service_role")
        conn.execute("select public.revoke_user_sessions(%s)", (A,))
        conn.execute("reset role")
        assert conn.execute("select count(*) from auth.sessions where user_id = %s", (A,)).fetchone()[0] == 0
        assert conn.execute("select count(*) from auth.refresh_tokens where user_id = %s", (A,)).fetchone()[0] == 0


def test_no_bucket_wide_listing(url):
    with db.admin(url) as conn:
        conn.execute("insert into storage.objects (bucket_id, name) values ('recipe-images', %s)", (f"{A}/r.jpg",))
    for who in (None, B):
        with db.as_user(url, who) as c:
            assert (
                c.execute("select count(*) from storage.objects where bucket_id = 'recipe-images'").fetchone()[0] == 0
            )


def test_rerunning_schema_sql_does_not_reopen_anything(url):
    with db.as_user(url, A, commit=True) as c:
        c.execute("insert into plans (patient_name, dietitian_name) values ('خاص', 'د')")
    with db.admin(url) as conn:
        # The embedded Postgres has no pgcrypto (gen_random_uuid is built in).
        text = "\n".join(line for line in SCHEMA.read_text().splitlines() if "create extension" not in line.lower())
        conn.execute(text)
    with db.as_user(url, None) as c:
        assert c.execute("select count(*) from plans").fetchone()[0] == 0
        assert c.execute("select count(*) from storage.objects").fetchone()[0] == 0
    with db.as_user(url, B) as c:
        assert c.execute("select count(*) from plans where patient_name = 'خاص'").fetchone()[0] == 0


BAD_IMAGES = [
    "http://169.254.169.254/latest/meta-data/",
    "file:///etc/passwd",
    "https://internal.example/admin",
    "https://x.supabase.co/storage/v1/object/sign/recipe-images/a.jpg",
]
GOOD_IMAGE = "https://x.supabase.co/storage/v1/object/public/recipe-images/u/r.jpg?v=1"


@pytest.mark.parametrize("bad", BAD_IMAGES)
def test_image_links_must_be_public_storage_urls(url, b_plan, bad):
    _, day = b_plan
    for sql, args in (
        ("insert into recipes (name, meal_type, image_url) values ('x', 'lunch', %s)", (bad,)),
        (
            "insert into plan_meals (plan_day_id, meal_type, custom_name, custom_image_url) values (%s, 'lunch', 'x', %s)",
            (day, bad),
        ),
    ):
        with db.as_user(url, B) as c, pytest.raises(psycopg.errors.CheckViolation):
            c.execute(sql, args)
    # The clinic profile is the admin's to write (20261120100000).
    with db.as_user(url, ADMIN) as c, pytest.raises(psycopg.errors.CheckViolation):
        c.execute("insert into dietitian_profile (name, logo_url, owner_id) values ('x', %s, %s)", (bad, B))


def test_storage_image_links_are_accepted(url, b_plan):
    _, day = b_plan
    with db.as_user(url, B) as c:
        c.execute("insert into recipes (name, meal_type, image_url) values ('x', 'lunch', %s)", (GOOD_IMAGE,))
        c.execute(
            "insert into plan_meals (plan_day_id, meal_type, custom_name, custom_image_url) values (%s, 'lunch', 'x', %s)",
            (day, GOOD_IMAGE),
        )
