"""Food and library rows as plans use them: a plan keeps what it was
written with, whatever happens to the bank row it came from."""

import uuid

import pytest

psycopg = pytest.importorskip("psycopg", reason="database tests need psycopg and a local Postgres")

import db

pytestmark = pytest.mark.database

ADMIN, A, B = (str(uuid.uuid4()) for _ in range(3))
STORAGE = "https://x.supabase.co/storage/v1/object/public/recipe-images/a/r.jpg"


@pytest.fixture(scope="module")
def url():
    return db.fresh_db(accounts=((ADMIN, "admin"), (A, "dietitian"), (B, "dietitian")))


def new_day(url, who):
    with db.as_user(url, who, commit=True) as c:
        plan = c.execute("insert into plans (patient_name, dietitian_name) values ('م', 'د') returning id").fetchone()[
            0
        ]
        day = c.execute("insert into plan_days (plan_id, day_number) values (%s, 1) returning id", (plan,)).fetchone()[
            0
        ]
    return plan, day


def public_food(url, who, name):
    with db.as_user(url, who, commit=True) as c:
        return c.execute(
            "insert into exchange_foods (name, visibility, exchanges)"
            ' values (%s, \'public\', \'[{"group":"starch","count":1}]\') returning id',
            (name,),
        ).fetchone()[0]


ITEM = (
    "insert into meal_food_items (plan_day_id, meal_type, food_id, name, portions, exchanges)"
    ' values (%s, \'lunch\', %s, %s, 1, \'[{"group":"starch","count":1}]\') returning id, food_id'
)


# ---- meal_food_items: a snapshot outlives its food's visibility ----------


@pytest.mark.parametrize("withdraw", ["private", "hidden"])
def test_a_copied_or_restored_item_survives_its_food_being_withdrawn(url, withdraw):
    food = public_food(url, A, f"خبز {withdraw}")
    _plan, day = new_day(url, B)
    with db.as_user(url, B, commit=True) as c:
        item, _ = c.execute(ITEM, (day, food, "خبز عربي")).fetchone()
    if withdraw == "private":
        with db.as_user(url, A, commit=True) as c:
            c.execute("update exchange_foods set visibility = 'private' where id = %s", (food,))
    else:
        with db.as_user(url, ADMIN, commit=True) as c:
            c.execute("update exchange_foods set hidden = true where id = %s", (food,))

    # Copy-day and Undo re-insert the snapshot with its link.
    with db.as_user(url, B) as c:
        _copy, link = c.execute(ITEM, (day, food, "خبز عربي")).fetchone()
        # The row is kept; the link to a food B can no longer see is not.
        assert link is None
    # Editing the existing item (reorder, portions) still works.
    with db.as_user(url, B) as c:
        assert c.execute("update meal_food_items set sort_order = 5 where id = %s", (item,)).rowcount == 1
        assert c.execute("update meal_food_items set portions = 2 where id = %s", (item,)).rowcount == 1


def test_a_new_link_to_a_food_the_caller_cannot_see_is_not_kept(url):
    with db.as_user(url, A, commit=True) as c:
        secret = c.execute("insert into exchange_foods (name) values ('سر') returning id").fetchone()[0]
    _plan, day = new_day(url, B)
    with db.as_user(url, B, commit=True) as c:
        item, link = c.execute(ITEM, (day, None, "صنف")).fetchone()
        assert link is None
        c.execute("update meal_food_items set food_id = %s where id = %s", (secret, item))
        assert c.execute("select food_id from meal_food_items where id = %s", (item,)).fetchone()[0] is None
        own = c.execute("insert into exchange_foods (name) values ('لي') returning id").fetchone()[0]
        c.execute("update meal_food_items set food_id = %s where id = %s", (own, item))
        assert c.execute("select food_id from meal_food_items where id = %s", (item,)).fetchone()[0] == own


# ---- recipes: deleting one leaves the plans that used it whole -----------


def test_deleting_a_recipe_keeps_its_content_in_the_plans_that_used_it(url):
    _plan, day = new_day(url, A)
    with db.as_user(url, A, commit=True) as c:
        recipe = c.execute(
            "insert into recipes (name, meal_type, ingredients, steps, image_url)"
            ' values (\'شوفان بالموز\', \'breakfast\', \'[{"item":"شوفان","amount":"40","unit":"غ"}]\','
            " '{اخلط,قدّم}', %s) returning id",
            (STORAGE,),
        ).fetchone()[0]
        linked = c.execute(
            "insert into plan_meals (plan_day_id, meal_type, recipe_id) values (%s, 'breakfast', %s) returning id",
            (day, recipe),
        ).fetchone()[0]
        adjusted = c.execute(
            "insert into plan_meals (plan_day_id, meal_type, recipe_id, custom_name, custom_ingredients)"
            " values (%s, 'lunch', %s, 'شوفان معدّل', '[]') returning id",
            (day, recipe),
        ).fetchone()[0]
    with db.as_user(url, A, commit=True) as c:
        assert c.execute("delete from recipes where id = %s", (recipe,)).rowcount == 1
    with db.as_user(url, A) as c:
        row = c.execute(
            "select recipe_id, custom_name, custom_ingredients, custom_steps, custom_image_url"
            " from plan_meals where id = %s",
            (linked,),
        ).fetchone()
        assert row == (None, "شوفان بالموز", [{"item": "شوفان", "amount": "40", "unit": "غ"}], ["اخلط", "قدّم"], STORAGE)
        # What the dietitian had already written for the meal stays theirs.
        row = c.execute(
            "select custom_name, custom_ingredients, custom_steps from plan_meals where id = %s", (adjusted,)
        ).fetchone()
        assert row == ("شوفان معدّل", [], ["اخلط", "قدّم"])


# ---- exchange_foods: a saved copy is not re-shared ------------------------


def test_a_saved_copy_cannot_be_made_public(url):
    src = public_food(url, A, "زعتر أ")
    with db.as_user(url, B, commit=True) as c:
        copy = c.execute("select public.save_food_to_my_bank(%s)", (src,)).fetchone()[0]
    with db.as_user(url, B) as c, pytest.raises(psycopg.errors.CheckViolation):
        c.execute("update exchange_foods set visibility = 'public' where id = %s", (copy,))
    # Its other fields are still B's to edit.
    with db.as_user(url, B) as c:
        assert c.execute("update exchange_foods set notes = 'لي' where id = %s", (copy,)).rowcount == 1
    # Once the source is gone the copy is B's own food and may be shared.
    with db.as_user(url, A, commit=True) as c:
        c.execute("delete from exchange_foods where id = %s", (src,))
    with db.as_user(url, B) as c:
        assert c.execute("update exchange_foods set visibility = 'public' where id = %s", (copy,)).rowcount == 1


# ---- exchange_foods: the bank accepts only what a plan can hold ----------


@pytest.mark.parametrize(
    "name,grams",
    [("خبز", -50), ("خبز", "NaN"), ("x" * 201, None), ("   ", None)],
)
def test_a_food_a_plan_would_refuse_is_refused_by_the_bank(url, name, grams):
    with db.as_user(url, A) as c, pytest.raises(psycopg.errors.CheckViolation):
        c.execute("insert into exchange_foods (name, grams) values (%s, %s::numeric)", (name, grams))


def test_foods_a_plan_accepts_still_save(url):
    with db.as_user(url, A) as c:
        c.execute("insert into exchange_foods (name, grams) values (%s, 30)", ("x" * 200,))
        c.execute("insert into exchange_foods (name, grams) values ('ماء', 0)")
        c.execute("insert into exchange_foods (name) values ('بلا وزن')")


# ---- search_foods: a group filters the whole bank, not a loaded page -----


def test_search_filters_by_exchange_group_on_the_server(url):
    owner = str(uuid.uuid4())
    with db.admin(url) as conn:
        db.make_account(conn, owner, full_name="مالك المجموعات")
    with db.as_user(url, owner, commit=True) as c:
        for i in range(5):
            c.execute(
                "insert into exchange_foods (name, visibility, exchanges)"
                ' values (%s, \'public\', \'[{"group":"starch","count":1}]\')',
                (f"أ نشوي {i}",),
            )
        c.execute(
            "insert into exchange_foods (name, visibility, exchanges)"
            ' values (\'ي زيت\', \'public\', \'[{"group":"fat","count":1},{"group":"starch","count":0.5}]\')'
        )
    with db.as_user(url, A) as c:
        rows = c.execute(
            "select name, total from public.search_foods(scope => 'public', query => '', by => 'owner',"
            " page => 0, page_size => 2, food_group => 'fat')"
        ).fetchall()
        assert rows == [("ي زيت", 1)]
        starch = c.execute(
            "select total from public.search_foods(scope => 'public', query => 'مالك المجموعات', by => 'owner',"
            " page => 0, page_size => 2, food_group => 'starch')"
        ).fetchall()
        assert [r[0] for r in starch] == [6, 6]
        # Without a group: everything, as before; an unknown group is refused.
        assert c.execute("select count(*) from public.search_foods('public', '', 'food', 0, 100)").fetchone()[0] >= 6
        with pytest.raises(psycopg.errors.InvalidParameterValue):
            c.execute("select * from public.search_foods(food_group => 'candy')")
