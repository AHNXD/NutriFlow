"""Plan style and group portions (migration 20261120110000_plan_style):
existing plans get the style their content already has, and every item
row is kept (only a mixed block's portions move after its dishes, so it
reads as it did); a chosen style survives re-running the migration; a
portion can be a food group with no specific food."""

import uuid

import pytest

psycopg = pytest.importorskip("psycopg", reason="database tests need psycopg and a local Postgres")

import db

pytestmark = pytest.mark.database

MIGRATION = "20261120110000_plan_style.sql"
A = str(uuid.uuid4())
DISHES, FOODS, BOTH, EMPTY, OVERSIZED, SAME_BLOCK = (str(uuid.uuid4()) for _ in range(6))
OLD_EDIT = "2026-01-02 03:04:05+00"
# Written before the length rules (20261119110000_input_limits), which kept
# it as NOT VALID: an UPDATE of this row would fail those checks.
LEGACY = (
    "insert into plans (id, patient_name, dietitian_name, duration_days, general_notes)"
    f" values ('{OVERSIZED}', 'قديم', 'د', 60, repeat('x', 5000));"
)


def _plan(plan: str, name: str | None, dishes: bool, foods: bool) -> str:
    day = str(uuid.uuid4())
    sql = [
        f"insert into plans (id, patient_name, dietitian_name) values ('{plan}', '{name}', 'د');" if name else "",
        f"insert into plan_days (id, plan_id, day_number) values ('{day}', '{plan}', 1);",
    ]
    if dishes:
        sql.append(
            f"insert into plan_meals (plan_day_id, meal_type, custom_name) values ('{day}', 'breakfast', 'بيض');"
        )
    if foods:
        sql.append(
            "insert into meal_food_items (plan_day_id, meal_type, name, portions, exchanges, kcal)"
            f" values ('{day}', 'lunch', 'خبز', 2, '[{{\"group\":\"starch\",\"count\":2}}]', 160);"
        )
    if not name:
        return "\n".join(sql)  # an older row: an UPDATE would trip the length rules
    # An old last-edit time, so the migration's own effect on it shows.
    sql += [
        "alter table plans disable trigger trg_plans_updated_at;",
        f"update plans set updated_at = '{OLD_EDIT}' where id = '{plan}';",
        "alter table plans enable trigger trg_plans_updated_at;",
    ]
    return "\n".join(sql)


def _same_block() -> str:
    """A plan written before the shared order: breakfast holds dishes 0 and
    1 and foods 0 and 1 (each kind numbered on its own; the block listed
    its dishes, then its foods), one of them older than the measure's size
    rule; lunch holds only foods; dinner a dish 0 and a food 1 already
    after it."""
    day = str(uuid.uuid4())

    def dish(meal, name, order):
        return (
            "insert into plan_meals (plan_day_id, meal_type, custom_name, sort_order)"
            f" values ('{day}', '{meal}', '{name}', {order});"
        )

    def food(meal, name, order, measure="'رغيف'"):
        return (
            "insert into meal_food_items (plan_day_id, meal_type, name, household_measure, portions, sort_order)"
            f" values ('{day}', '{meal}', '{name}', {measure}, 1, {order});"
        )

    return "\n".join(
        [
            f"insert into plans (id, patient_name, dietitian_name) values ('{SAME_BLOCK}', 'قديم', 'د');",
            f"insert into plan_days (id, plan_id, day_number) values ('{day}', '{SAME_BLOCK}', 1);",
            dish("breakfast", "D0", 0),
            dish("breakfast", "D1", 1),
            food("breakfast", "F0", 0),
            "alter table meal_food_items drop constraint meal_food_items_household_measure_size;",
            food("breakfast", "F1", 1, measure="repeat('m', 300)"),
            "alter table meal_food_items add constraint meal_food_items_household_measure_size"
            " check (length(household_measure) <= 200) not valid;",
            food("lunch", "L0", 0),
            food("lunch", "L1", 1),
            dish("dinner", "N0", 0),
            food("dinner", "N1", 1),
        ]
    )


SEED = "\n".join(
    [
        _plan(DISHES, "أطباق", dishes=True, foods=False),
        _plan(FOODS, "حصص", dishes=False, foods=True),
        _plan(BOTH, "مختلط", dishes=True, foods=True),
        _plan(EMPTY, "فارغ", dishes=False, foods=False),
        _plan(OVERSIZED, None, dishes=False, foods=True),
        _same_block(),
    ]
)


@pytest.fixture(scope="module")
def url():
    return db.fresh_db(before_migrations=LEGACY, accounts=((A, "dietitian"),), seed_before=MIGRATION, seed=SEED)


def style(conn, plan):
    return conn.execute("select plan_style from plans where id = %s", (plan,)).fetchone()[0]


@pytest.mark.parametrize(
    ("plan", "expected"),
    [(DISHES, "recipes"), (FOODS, "portions"), (BOTH, "mixed"), (EMPTY, "recipes"), (OVERSIZED, "portions")],
)
def test_existing_plans_get_the_style_their_content_has(url, plan, expected):
    with db.admin(url) as conn:
        assert style(conn, plan) == expected


def test_the_backfill_is_not_an_edit_and_no_item_changes(url):
    with db.admin(url) as conn:
        stamps = conn.execute(
            "select distinct updated_at = %s::timestamptz from plans where id = any(%s)",
            (OLD_EDIT, [DISHES, FOODS, BOTH, EMPTY]),
        ).fetchall()
        assert stamps == [(True,)]
        food = conn.execute(
            "select f.name, f.portions, f.exchanges, f.kcal, f.exchange_group, f.note"
            " from meal_food_items f join plan_days d on d.id = f.plan_day_id where d.plan_id = %s",
            (FOODS,),
        ).fetchone()
        assert food == ("خبز", 2, [{"group": "starch", "count": 2}], 160, None, None)


def orders(conn, plan):
    """Each block's items as the app and the PDF list them (sort_order, a
    dish first on a tie), by name."""
    rows = conn.execute(
        "select b.meal_type, x.name, x.sort_order, x.kind from ("
        "  select m.day_meal_id, m.custom_name as name, m.sort_order, 0 as kind from plan_meals m"
        "  union all"
        "  select f.day_meal_id, f.name, f.sort_order, 1 from meal_food_items f"
        ") x join day_meals b on b.id = x.day_meal_id join plan_days d on d.id = b.plan_day_id"
        " where d.plan_id = %s order by b.meal_type, x.sort_order, x.kind, x.name",
        (plan,),
    ).fetchall()
    out: dict[str, list[tuple[str, int]]] = {}
    for meal, name, order, _kind in rows:
        out.setdefault(meal, []).append((name, order))
    return out


def test_a_mixed_block_reads_as_before_dishes_then_portions(url):
    with db.admin(url) as conn:
        assert style(conn, SAME_BLOCK) == "mixed"
        assert orders(conn, SAME_BLOCK) == {
            # The foods moved after the last dish (1): 0, 1 became 2, 3.
            "breakfast": [("D0", 0), ("D1", 1), ("F0", 2), ("F1", 3)],
            # Nothing to reorder: foods only, or already after the dish.
            "lunch": [("L0", 0), ("L1", 1)],
            "dinner": [("N0", 0), ("N1", 1)],
        }
        # The older oversized measure is kept, and its rule is back as it was.
        assert conn.execute("select length(household_measure) from meal_food_items where name = 'F1'").fetchone() == (
            300,
        )
        assert conn.execute(
            "select convalidated from pg_constraint where conname = 'meal_food_items_household_measure_size'"
        ).fetchone() == (False,)
        # Running the file again moves nothing further.
        conn.execute((db.REPO / "supabase" / "migrations" / MIGRATION).read_text())
        assert orders(conn, SAME_BLOCK)["breakfast"] == [("D0", 0), ("D1", 1), ("F0", 2), ("F1", 3)]


def test_an_older_row_over_a_later_limit_is_kept_and_the_limits_still_hold(url):
    with db.admin(url) as conn:
        assert conn.execute(
            "select duration_days, length(general_notes) from plans where id = %s", (OVERSIZED,)
        ).fetchone() == (60, 5000)
        lax = conn.execute(
            "select conname from pg_constraint where conrelid = 'public.plans'::regclass"
            " and contype = 'c' and not convalidated order by conname"
        ).fetchall()
        assert ("plans_duration_days_range",) in lax and ("plans_general_notes_size",) in lax
    with pytest.raises(psycopg.errors.CheckViolation), db.as_user(url, A) as c:
        c.execute("insert into plans (patient_name, dietitian_name, duration_days) values ('م', 'د', 60)")


def test_rerunning_the_migration_keeps_a_chosen_style(url):
    with db.admin(url) as conn:
        conn.execute("update plans set plan_style = 'portions' where id = %s", (DISHES,))
        conn.execute("update plans set plan_style = 'recipes' where id = %s", (BOTH,))
        conn.execute((db.REPO / "supabase" / "migrations" / MIGRATION).read_text())
        assert style(conn, DISHES) == "portions"
        assert style(conn, BOTH) == "recipes"
        assert style(conn, FOODS) == "portions"
        conn.execute("update plans set plan_style = 'recipes' where id = %s", (DISHES,))
        conn.execute("update plans set plan_style = 'mixed' where id = %s", (BOTH,))


def new_day(url):
    with db.as_user(url, A, commit=True) as c:
        plan = c.execute("insert into plans (patient_name, dietitian_name) values ('م', 'د') returning id").fetchone()[
            0
        ]
        day = c.execute("insert into plan_days (plan_id, day_number) values (%s, 1) returning id", (plan,)).fetchone()[
            0
        ]
    return plan, day


def test_a_new_plan_is_recipes_unless_it_says_otherwise(url):
    with db.as_user(url, A) as c:
        assert (
            c.execute(
                "insert into plans (patient_name, dietitian_name) values ('م', 'د') returning plan_style"
            ).fetchone()[0]
            == "recipes"
        )
        for chosen in ("portions", "mixed", "recipes"):
            got = c.execute(
                "insert into plans (patient_name, dietitian_name, plan_style) values ('م', 'د', %s)"
                " returning plan_style",
                (chosen,),
            ).fetchone()[0]
            assert got == chosen


@pytest.mark.parametrize("bad", ["exchange", "Portions", "", None])
def test_an_unknown_style_is_refused(url, bad):
    error = psycopg.errors.NotNullViolation if bad is None else psycopg.errors.CheckViolation
    with pytest.raises(error), db.as_user(url, A) as c:
        c.execute(
            "insert into plans (patient_name, dietitian_name, plan_style) values ('م', 'د', %s)",
            (bad,),
        )


GROUP_ROW = (
    "insert into meal_food_items (plan_day_id, meal_type, name, exchange_group, portions, exchanges, kcal, note)"
    " values (%s, 'breakfast', %s, %s, %s, %s::jsonb, %s, %s) returning id"
)


def test_a_group_portion_needs_no_food_or_name(url):
    _plan, day = new_day(url)
    with db.as_user(url, A) as c:
        c.execute(GROUP_ROW, (day, None, "starch", 2, '[{"group":"starch","count":2}]', 160, "خبز أو أرز"))
        row = c.execute(
            "select food_id, name, exchange_group, portions, note, day_meal_id is not null"
            " from meal_food_items where plan_day_id = %s",
            (day,),
        ).fetchone()
        assert row == (None, None, "starch", 2, "خبز أو أرز", True)
        # Editing its count afterwards (the app's tap-to-edit).
        assert (
            c.execute(
                'update meal_food_items set portions = 3, exchanges = \'[{"group":"starch","count":3}]\''
                " where plan_day_id = %s",
                (day,),
            ).rowcount
            == 1
        )


@pytest.mark.parametrize("group", ["milk", "vegetable", "fruit", "starch", "meat", "fat"])
def test_every_exchange_group_is_accepted(url, group):
    _plan, day = new_day(url)
    with db.as_user(url, A) as c:
        c.execute(GROUP_ROW, (day, None, group, 1, f'[{{"group":"{group}","count":1}}]', 0, None))


@pytest.mark.parametrize("bad", ["protein", "Starch", "", "carb"])
def test_an_unknown_group_is_refused(url, bad):
    _plan, day = new_day(url)
    with pytest.raises(psycopg.errors.CheckViolation), db.as_user(url, A) as c:
        c.execute(GROUP_ROW, (day, None, bad, 1, "[]", 0, None))


def test_a_row_with_neither_name_nor_group_is_refused(url):
    _plan, day = new_day(url)
    with pytest.raises(psycopg.errors.CheckViolation), db.as_user(url, A) as c:
        c.execute(GROUP_ROW, (day, None, None, 1, "[]", 0, None))
    # A food row without a group is what every row was before.
    with db.as_user(url, A) as c:
        c.execute(GROUP_ROW, (day, "خبز", None, 1, "[]", 80, None))
    # A blank name is still refused (the existing name rule).
    with pytest.raises(psycopg.errors.CheckViolation), db.as_user(url, A) as c:
        c.execute(GROUP_ROW, (day, "  ", "starch", 1, "[]", 80, None))


def test_the_note_is_bounded(url):
    _plan, day = new_day(url)
    with db.as_user(url, A) as c:
        c.execute(GROUP_ROW, (day, None, "fruit", 1, "[]", 60, "ت" * 200))
    with pytest.raises(psycopg.errors.CheckViolation), db.as_user(url, A) as c:
        c.execute(GROUP_ROW, (day, None, "fruit", 1, "[]", 60, "ت" * 201))
