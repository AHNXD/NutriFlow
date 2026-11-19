"""Audit findings M2 (unbounded input), M3 (bucket limits) and M4 (the
image link rule), in the database: each test is the attack, refused."""

import threading
import time
import uuid

import pytest

psycopg = pytest.importorskip("psycopg", reason="database tests need psycopg and a local Postgres")

import db

pytestmark = pytest.mark.database

A, B = str(uuid.uuid4()), str(uuid.uuid4())
TOO_BIG = "x" * (20 * 1024 * 1024)  # the auditor's 20 MB


@pytest.fixture(scope="module")
def url():
    return db.fresh_db(accounts=((A, "dietitian"), (B, "dietitian")))


@pytest.fixture
def day(url):
    """A fresh plan and day of A's, committed."""
    with db.as_user(url, A, commit=True) as c:
        plan = c.execute("insert into plans (patient_name, dietitian_name) values ('p', 'd') returning id").fetchone()[
            0
        ]
        day = c.execute("insert into plan_days (plan_id, day_number) values (%s, 1) returning id", (plan,)).fetchone()[
            0
        ]
    return plan, day


def refused(url, sql, params=(), user=A, code="23514"):
    with pytest.raises(psycopg.Error) as e, db.as_user(url, user) as c:
        c.execute(sql, params)
    assert e.value.sqlstate == code, e.value
    return e.value


def accepted(url, sql, params=(), user=A):
    with db.as_user(url, user) as c:
        return c.execute(sql, params)


# ------------------------------------------------------------ M2: lengths


def test_a_20_mb_note_or_meal_name_is_refused(url, day):
    plan, d = day
    refused(url, "update plans set general_notes = %s where id = %s", (TOO_BIG, plan))
    refused(
        url,
        "insert into plans (patient_name, dietitian_name, general_notes) values ('p', 'd', %s)",
        (TOO_BIG,),
    )
    refused(url, "insert into plan_meals (plan_day_id, meal_type, custom_name) values (%s, 'lunch', %s)", (d, TOO_BIG))


@pytest.mark.parametrize(
    "sql",
    [
        "insert into tips (text) values (%s)",
        "insert into food_lists (item, list_type, category) values (%s, 'allowed', 'c')",
        "insert into recipes (name, meal_type) values (%s, 'lunch')",
        "insert into helper_drinks (name) values (%s)",
        "insert into supplements (name) values (%s)",
        "insert into motivational_messages (text) values (%s)",
    ],
)
def test_a_megabyte_in_a_library_row_is_refused(url, sql):
    refused(url, sql, ("y" * 1_000_000,))


def test_the_dietitian_profile_name_is_bounded(url):
    # The clinic profile is the admin's to write (20261120100000); the
    # bound holds for whoever writes it.
    with pytest.raises(psycopg.errors.CheckViolation), db.admin(url) as c:
        c.execute("insert into dietitian_profile (name, owner_id) values (%s, %s)", ("y" * 1_000_000, A))


def test_json_and_array_columns_are_bounded(url, day):
    _, d = day
    huge_json = '[{"item": "' + "i" * 40_000 + '"}]'
    refused(url, "insert into recipes (name, meal_type, ingredients) values ('r', 'lunch', %s::jsonb)", (huge_json,))
    refused(
        url,
        "insert into plan_meals (plan_day_id, meal_type, custom_ingredients) values (%s, 'lunch', %s::jsonb)",
        (d, huge_json),
    )
    refused(url, "insert into recipes (name, meal_type, steps) values ('r', 'lunch', %s)", (["s" * 1000] * 40,))
    refused(url, "insert into helper_drinks (name, ingredients) values ('d', %s::jsonb)", (huge_json,))


def test_ordinary_values_still_fit(url, day):
    plan, _ = day
    note = "ملاحظة " * 500  # 3500 characters
    accepted(url, "update plans set general_notes = %s, fasting_notes = %s where id = %s", (note, note, plan))
    accepted(
        url,
        "insert into recipes (name, meal_type, ingredients, steps, tip) values (%s, 'lunch', %s::jsonb, %s, %s)",
        (
            "ش" * 200,
            '[{"item": "زبادي", "amount": "300", "unit": "غ", "sub": {"ingredients": [{"item": "بيض"}], "steps": ["اخفق"]}}]',
            ["خطوة"] * 30,
            note,
        ),
    )


def test_a_plan_has_at_most_31_days(url, day):
    plan, _ = day
    refused(url, "insert into plan_days (plan_id, day_number) values (%s, 32)", (plan,))
    refused(url, "insert into plan_days (plan_id, day_number) values (%s, 0)", (plan,))
    accepted(url, "insert into plan_days (plan_id, day_number) values (%s, 31)", (plan,))


def test_every_length_rule_is_validated_on_a_database_that_fits(url):
    with db.admin(url) as c:
        rows = c.execute(
            "select conrelid::regclass::text, conname, convalidated from pg_constraint where conname like '%\\_size'"
        ).fetchall()
    assert len(rows) >= 40
    assert [r for r in rows if not r[2]] == []


def test_an_older_longer_row_does_not_stop_the_migration():
    url = db.fresh_db(
        before_migrations="insert into plans (patient_name, dietitian_name, general_notes) values ('p', 'd', repeat('x', 5000));"
    )
    with db.admin(url) as c:
        validated = c.execute(
            "select convalidated from pg_constraint where conname = 'plans_general_notes_size'"
        ).fetchone()[0]
        others = c.execute(
            "select bool_and(convalidated) from pg_constraint where conname like '%\\_size' and conname <> 'plans_general_notes_size'"
        ).fetchone()[0]
    assert validated is False  # the old row stays readable...
    assert others is True
    with db.admin(url) as c, pytest.raises(psycopg.errors.CheckViolation):
        c.execute(
            "insert into plans (patient_name, dietitian_name, general_notes) values ('p', 'd', repeat('x', 5000))"
        )


# ------------------------------------------------------------ M2: row counts


def test_5000_meals_in_one_day_are_refused(url, day):
    _, d = day
    e = refused(
        url,
        "insert into plan_meals (plan_day_id, meal_type, custom_name) select %s, 'snack', 'm' || g from generate_series(1, 5000) g",
        (d,),
    )
    assert "40" in str(e)


def test_a_day_takes_40_dishes_and_not_one_more(url, day):
    _, d = day
    with db.as_user(url, A, commit=True) as c:
        c.execute(
            "insert into plan_meals (plan_day_id, meal_type, custom_name) select %s, 'lunch', 'm' || g from generate_series(1, 40) g",
            (d,),
        )
    refused(url, "insert into plan_meals (plan_day_id, meal_type, custom_name) values (%s, 'lunch', 'one more')", (d,))


def test_moving_a_dish_into_a_full_day_is_refused(url, day):
    plan, d = day
    with db.as_user(url, A, commit=True) as c:
        c.execute(
            "insert into plan_meals (plan_day_id, meal_type, custom_name) select %s, 'lunch', 'm' || g from generate_series(1, 40) g",
            (d,),
        )
        other = c.execute(
            "insert into plan_days (plan_id, day_number) values (%s, 2) returning id", (plan,)
        ).fetchone()[0]
        meal = c.execute(
            "insert into plan_meals (plan_day_id, meal_type, custom_name) values (%s, 'lunch', 'x') returning id",
            (other,),
        ).fetchone()[0]
    refused(url, "update plan_meals set plan_day_id = %s, day_meal_id = null where id = %s", (d, meal))


@pytest.mark.parametrize(
    "sql,limit",
    [
        (
            "insert into meal_food_items (plan_day_id, meal_type, name) select %(day)s, 'lunch', 'f' || g from generate_series(1, %(n)s) g",
            60,
        ),
        (
            "insert into day_meals (plan_day_id, meal_type, position) select %(day)s, 'snack', g from generate_series(1, %(n)s) g",
            40,
        ),
    ],
)
def test_foods_and_blocks_per_day_are_capped(url, day, sql, limit):
    _, d = day
    with db.as_user(url, A) as c:
        existing = c.execute("select count(*) from " + sql.split()[2] + " where plan_day_id = %s", (d,)).fetchone()[0]
    accepted(url, sql, {"day": d, "n": limit - existing})
    refused(url, sql, {"day": d, "n": limit - existing + 1})


def test_links_per_plan_are_capped(url, day):
    plan, _ = day
    with db.as_user(url, A, commit=True) as c:
        drinks = [
            r[0]
            for r in c.execute(
                "insert into helper_drinks (name) select 'd' || g from generate_series(1, 51) g returning id"
            ).fetchall()
        ]
    accepted(url, "insert into plan_drinks (plan_id, drink_id) select %s, unnest(%s::uuid[])", (plan, drinks[:50]))
    refused(url, "insert into plan_drinks (plan_id, drink_id) select %s, unnest(%s::uuid[])", (plan, drinks))


def test_two_sessions_cannot_both_add_the_last_allowed_dish(url, day):
    _, d = day
    with db.as_user(url, A, commit=True) as c:
        c.execute(
            "insert into plan_meals (plan_day_id, meal_type, custom_name) select %s, 'lunch', 'm' || g from generate_series(1, 39) g",
            (d,),
        )
    first = psycopg.connect(url)
    first.execute("set role authenticated")
    first.execute("select set_config('request.jwt.claim.sub', %s, false)", (A,))
    first.execute("insert into plan_meals (plan_day_id, meal_type, custom_name) values (%s, 'lunch', '40a')", (d,))
    outcome = {}

    def second():
        try:
            with db.as_user(url, A, commit=True) as c:
                c.execute(
                    "insert into plan_meals (plan_day_id, meal_type, custom_name) values (%s, 'lunch', '40b')", (d,)
                )
            outcome["ok"] = True
        except psycopg.Error as e:
            outcome["error"] = e.sqlstate

    t = threading.Thread(target=second)
    t.start()
    time.sleep(0.5)  # the second session now waits on the day's lock
    first.commit()
    first.close()
    t.join(10)
    assert outcome == {"error": "23514"}
    with db.admin(url) as c:
        assert c.execute("select count(*) from plan_meals where plan_day_id = %s", (d,)).fetchone()[0] == 40


def test_the_cap_function_is_not_callable(url):
    with db.admin(url) as c:
        grants = c.execute(
            "select has_function_privilege('authenticated', 'public.cap_rows_per_parent()', 'execute'),"
            " has_function_privilege('anon', 'public.cap_rows_per_parent()', 'execute')"
        ).fetchone()
    assert grants == (False, False)


# ------------------------------------------------------------ M3: buckets


def test_the_image_buckets_take_2_mb_images_only(url):
    with db.admin(url) as c:
        rows = c.execute(
            "select id, file_size_limit, allowed_mime_types from storage.buckets"
            " where id in ('recipe-images', 'dietitian-logo') order by id"
        ).fetchall()
    assert rows == [
        ("dietitian-logo", 2097152, ["image/jpeg", "image/png", "image/webp"]),
        ("recipe-images", 2097152, ["image/jpeg", "image/png", "image/webp"]),
    ]


# ------------------------------------------------------------ M4: link rule

GOOD = "https://proj.supabase.co/storage/v1/object/public/recipe-images/u/r.jpg"


@pytest.mark.parametrize(
    "link,ok",
    [
        (GOOD, True),
        (GOOD + "?t=1700000000", True),
        ("https://proj.supabase.co/storage/v1/object/public/dietitian-logo/u/logo.png", True),
        (None, True),
        ("https://proj.supabase.co/storage/v1/object/public/../../sign/x", False),
        ("https://proj.supabase.co/storage/v1/object/public/recipe-images/../../sign/x", False),
        ("https://proj.supabase.co/storage/v1/object/public/recipe-images/u/../../../auth/v1/settings", False),
        ("https://proj.supabase.co/storage/v1/object/public/recipe-images/./u/r.jpg", False),
        ("https://proj.supabase.co/storage/v1/object/public/recipe-images/u/..", False),
        ("https://proj.supabase.co/storage/v1/object/public/%2e%2e/%2e%2e/rest/v1/plans", False),
        ("https://proj.supabase.co/storage/v1/object/public/recipe-images/%2E%2E/x", False),
        ("https://proj.supabase.co/storage/v1/object/public/recipe-images/u%2fr.jpg", False),
        ("https://proj.supabase.co/storage/v1/object/public/recipe-images/%252e%252e/x", False),
        ("https://proj.supabase.co/storage/v1/object/public/recipe-images/u\\..\\r.jpg", False),
        ("https://proj.supabase.co/storage/v1/object/public/recipe-images//r.jpg", False),
        ("https://proj.supabase.co/storage/v1/object/public/recipe-images/u/r .jpg", False),
        ("https://proj.supabase.co/storage/v1/object/public/other-bucket/u/r.jpg", False),
        ("https://proj.supabase.co/storage/v1/object/public/recipe-images/u/r.jpg#x", False),
        ("https://proj.supabase.co/storage/v1/object/sign/recipe-images/u/r.jpg", False),
        ("http://proj.supabase.co/storage/v1/object/public/recipe-images/u/r.jpg", False),
    ],
)
def test_the_image_link_rule(url, link, ok):
    with db.admin(url) as c:
        assert c.execute("select public.is_storage_image_url(%s)", (link,)).fetchone()[0] is ok


def test_a_dot_segment_link_cannot_be_stored(url, day):
    _, d = day
    refused(
        url,
        "insert into plan_meals (plan_day_id, meal_type, custom_image_url) values (%s, 'lunch', %s)",
        (d, "https://proj.supabase.co/storage/v1/object/public/recipe-images/../../sign/x"),
    )
    refused(
        url,
        "insert into recipes (name, meal_type, image_url) values ('r', 'lunch', %s)",
        ("https://proj.supabase.co/storage/v1/object/public/%2e%2e/%2e%2e/rest/v1/plans",),
    )
    accepted(
        url, "insert into plan_meals (plan_day_id, meal_type, custom_image_url) values (%s, 'lunch', %s)", (d, GOOD)
    )
