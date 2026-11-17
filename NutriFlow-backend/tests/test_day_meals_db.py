"""Ordered meals per day: existing plans migrate without loss, any number
of snacks anywhere, one-call reorder, and "apply this order to all days"."""

import uuid

import pytest

psycopg = pytest.importorskip("psycopg", reason="database tests need psycopg and a local Postgres")

import db

pytestmark = pytest.mark.database

ADMIN, A, B = (str(uuid.uuid4()) for _ in range(3))
OLD_PLAN, OLD_DAY = str(uuid.uuid4()), str(uuid.uuid4())

LEGACY = f"""
insert into plans (id, patient_name, dietitian_name) values ('{OLD_PLAN}', 'قديم', 'د');
insert into plan_days (id, plan_id, day_number) values ('{OLD_DAY}', '{OLD_PLAN}', 1);
insert into plan_meals (plan_day_id, meal_type, custom_name, sort_order) values
  ('{OLD_DAY}', 'snack', 'تفاحة', 0),
  ('{OLD_DAY}', 'breakfast', 'بيض', 0),
  ('{OLD_DAY}', 'breakfast', 'خبز', 1),
  ('{OLD_DAY}', 'dinner', 'لبن', 0);
"""


@pytest.fixture(scope="module")
def url():
    return db.fresh_db(before_migrations=LEGACY, accounts=((ADMIN, "admin"), (A, "dietitian"), (B, "dietitian")))


def blocks(conn, day):
    return conn.execute(
        "select id, meal_type, title, position from day_meals where plan_day_id = %s order by position", (day,)
    ).fetchall()


def new_plan(url, days=2):
    with db.as_user(url, A, commit=True) as c:
        plan = c.execute("insert into plans (patient_name, dietitian_name) values ('م', 'د') returning id").fetchone()[
            0
        ]
        ids = [
            c.execute("insert into plan_days (plan_id, day_number) values (%s, %s) returning id", (plan, n)).fetchone()[
                0
            ]
            for n in range(1, days + 1)
        ]
    return plan, ids


def test_existing_days_keep_every_dish_in_the_old_order(url):
    with db.admin(url) as conn:
        b = blocks(conn, OLD_DAY)
        assert [r[1] for r in b] == ["breakfast", "lunch", "dinner", "salad", "snack"]
        assert [r[3] for r in b] == [0, 1, 2, 3, 4]
        by_block = conn.execute(
            "select b.meal_type, string_agg(m.custom_name, ',' order by m.sort_order)"
            " from plan_meals m join day_meals b on b.id = m.day_meal_id"
            " where m.plan_day_id = %s group by b.meal_type",
            (OLD_DAY,),
        ).fetchall()
        assert dict(by_block) == {"breakfast": "بيض,خبز", "dinner": "لبن", "snack": "تفاحة"}
        assert (
            conn.execute(
                "select count(*) from plan_meals where plan_day_id = %s and day_meal_id is null", (OLD_DAY,)
            ).fetchone()[0]
            == 0
        )


def test_new_days_start_with_the_default_meals(url):
    _, (d1, _) = new_plan(url)
    with db.as_user(url, A) as c:
        assert [r[1] for r in blocks(c, d1)] == ["breakfast", "lunch", "dinner", "salad", "snack"]


def test_rows_join_a_block_and_follow_its_type(url):
    _, (d1, d2) = new_plan(url)
    with db.as_user(url, A, commit=True) as c:
        b = {r[1]: r[0] for r in blocks(c, d1)}
        # Old clients: type only → the first block of that type.
        m1 = c.execute(
            "insert into plan_meals (plan_day_id, meal_type, custom_name) values (%s, 'lunch', 'رز') returning day_meal_id",
            (d1,),
        ).fetchone()[0]
        assert m1 == b["lunch"]
        # New clients: the block decides the type.
        mt = c.execute(
            "insert into plan_meals (plan_day_id, meal_type, day_meal_id, custom_name) values (%s, 'lunch', %s, 'جوز') returning meal_type",
            (d1, b["snack"]),
        ).fetchone()[0]
        assert mt == "snack"
        f = c.execute(
            "insert into meal_food_items (plan_day_id, meal_type, day_meal_id, name) values (%s, 'lunch', %s, 'تمر') returning meal_type",
            (d1, b["snack"]),
        ).fetchone()[0]
        assert f == "snack"
    with db.as_user(url, A) as c, pytest.raises(psycopg.Error):
        other = blocks(c, d2)[0][0]
        c.execute(
            "insert into plan_meals (plan_day_id, meal_type, day_meal_id, custom_name) values (%s, 'lunch', %s, 'x')",
            (d1, other),
        )


def test_any_number_of_snacks_anywhere_renamed_and_reordered(url):
    _, (d1, _) = new_plan(url)
    with db.as_user(url, A, commit=True) as c:
        s2 = c.execute(
            "insert into day_meals (plan_day_id, meal_type, title, position) values (%s, 'snack', 'سناك الصباح', 9) returning id",
            (d1,),
        ).fetchone()[0]
        s3 = c.execute(
            "insert into day_meals (plan_day_id, meal_type, position) values (%s, 'snack', 10) returning id", (d1,)
        ).fetchone()[0]
        ids = [r[0] for r in blocks(c, d1)]
        order = [ids[0], s2, ids[1], ids[2], s3, ids[3], ids[4]]
        c.execute("select public.set_day_meal_order(%s, %s)", (d1, order))
        c.execute("update day_meals set title = 'سناك المساء' where id = %s", (s3,))
    with db.as_user(url, A) as c:
        got = blocks(c, d1)
    assert [r[0] for r in got] == order
    assert [r[2] for r in got if r[1] == "snack"] == ["سناك الصباح", "سناك المساء", None]
    with db.as_user(url, A) as c, pytest.raises(psycopg.errors.CheckViolation):
        c.execute("update day_meals set title = '  ' where id = %s", (s2,))


def test_reorder_is_validated_and_owner_only(url):
    _, (d1, d2) = new_plan(url)
    with db.as_user(url, A) as c:
        ids = [r[0] for r in blocks(c, d1)]
        other = blocks(c, d2)[0][0]
    for bad in (ids[:-1], [*ids[:-1], other], [*ids[:-1], ids[0]]):
        with db.as_user(url, A) as c, pytest.raises(psycopg.Error):
            c.execute("select public.set_day_meal_order(%s, %s)", (d1, bad))
    for who in (B, ADMIN):
        with db.as_user(url, who) as c, pytest.raises(psycopg.Error):
            c.execute("select public.set_day_meal_order(%s, %s)", (d1, ids))
        with db.as_user(url, who) as c, pytest.raises(psycopg.Error):
            c.execute("select public.apply_meal_order_to_all_days(%s)", (d1,))
        with db.as_user(url, who) as c:
            assert c.execute("select count(*) from day_meals where plan_day_id = %s", (d1,)).fetchone()[0] == 0
            assert c.execute("delete from day_meals where plan_day_id = %s", (d1,)).rowcount == 0


def test_apply_this_order_to_all_days(url):
    _, (d1, d2, d3) = new_plan(url, days=3)
    with db.as_user(url, A, commit=True) as c:
        # Day 1: a named snack first, a second snack after lunch.
        b1 = {r[1]: r[0] for r in blocks(c, d1)}
        extra = c.execute(
            "insert into day_meals (plan_day_id, meal_type, title, position) values (%s, 'snack', 'سناك العصر', 9) returning id",
            (d1,),
        ).fetchone()[0]
        c.execute("update day_meals set title = 'سناك الصباح' where id = %s", (b1["snack"],))
        c.execute(
            "select public.set_day_meal_order(%s, %s)",
            (d1, [b1["snack"], b1["breakfast"], b1["lunch"], extra, b1["dinner"], b1["salad"]]),
        )
        # Day 3 has dishes, and an extra block day 1 does not.
        b3 = {r[1]: r[0] for r in blocks(c, d3)}
        c.execute("insert into plan_meals (plan_day_id, meal_type, custom_name) values (%s, 'dinner', 'شوربة')", (d3,))
        c.execute("insert into day_meals (plan_day_id, meal_type, position) values (%s, 'salad', 7)", (d3,))
        before = c.execute("select count(*) from plan_meals where plan_day_id = %s", (d3,)).fetchone()[0]
        assert c.execute("select public.apply_meal_order_to_all_days(%s)", (d1,)).fetchone()[0] == 2
    with db.as_user(url, A) as c:
        want = [
            ("snack", "سناك الصباح"),
            ("breakfast", None),
            ("lunch", None),
            ("snack", "سناك العصر"),
            ("dinner", None),
            ("salad", None),
        ]
        assert [(r[1], r[2]) for r in blocks(c, d2)] == want
        got3 = blocks(c, d3)
        assert [(r[1], r[2]) for r in got3][: len(want)] == want
        assert [r[1] for r in got3][len(want) :] == ["salad"]  # its extra block, after
        assert c.execute("select count(*) from plan_meals where plan_day_id = %s", (d3,)).fetchone()[0] == before
        assert (
            c.execute(
                "select b.meal_type from plan_meals m join day_meals b on b.id = m.day_meal_id where m.custom_name = 'شوربة'"
            ).fetchone()[0]
            == "dinner"
        )
        assert b3["dinner"] in [r[0] for r in got3]


def test_deleting_a_block_takes_its_dishes(url):
    _, (d1, _) = new_plan(url)
    with db.as_user(url, A, commit=True) as c:
        b = {r[1]: r[0] for r in blocks(c, d1)}
        c.execute("insert into plan_meals (plan_day_id, meal_type, custom_name) values (%s, 'snack', 'x')", (d1,))
        c.execute("delete from day_meals where id = %s", (b["snack"],))
        assert c.execute("select count(*) from plan_meals where plan_day_id = %s", (d1,)).fetchone()[0] == 0


def test_changing_only_the_type_moves_the_dish(url):
    _, (d1, _) = new_plan(url)
    with db.as_user(url, A, commit=True) as c:
        b = {r[1]: r[0] for r in blocks(c, d1)}
        mid = c.execute(
            "insert into plan_meals (plan_day_id, meal_type, custom_name) values (%s, 'lunch', 'رز') returning id",
            (d1,),
        ).fetchone()[0]
        row = c.execute(
            "update plan_meals set meal_type = 'dinner' where id = %s returning meal_type, day_meal_id", (mid,)
        ).fetchone()
    assert row == ("dinner", b["dinner"])


def test_apply_order_ranks_each_day_once_before_moving_anything(url):
    """Day 2's snacks sit earlier than day 1's: each still lands once."""
    _, (d1, d2) = new_plan(url)
    with db.as_user(url, A, commit=True) as c:
        s1 = {r[1]: r[0] for r in blocks(c, d1)}
        pm = c.execute(
            "insert into day_meals (plan_day_id, meal_type, title, position) values (%s, 'snack', 'PM', 9) returning id",
            (d1,),
        ).fetchone()[0]
        c.execute("update day_meals set title = 'AM' where id = %s", (s1["snack"],))
        c.execute(
            "select public.set_day_meal_order(%s, %s)",
            (d1, [s1["breakfast"], s1["lunch"], s1["dinner"], s1["snack"], s1["salad"], pm]),
        )
        s2 = {r[1]: r[0] for r in blocks(c, d2)}
        y = c.execute(
            "insert into day_meals (plan_day_id, meal_type, title, position) values (%s, 'snack', 'Y', 9) returning id",
            (d2,),
        ).fetchone()[0]
        c.execute("update day_meals set title = 'X' where id = %s", (s2["snack"],))
        c.execute(
            "select public.set_day_meal_order(%s, %s)",
            (d2, [s2["breakfast"], s2["snack"], y, s2["lunch"], s2["dinner"], s2["salad"]]),
        )
        c.execute("select public.apply_meal_order_to_all_days(%s)", (d1,))
    with db.as_user(url, A) as c:
        got = blocks(c, d2)
    assert [(r[1], r[2]) for r in got] == [
        ("breakfast", None),
        ("lunch", None),
        ("dinner", None),
        ("snack", "AM"),
        ("salad", None),
        ("snack", "PM"),
    ]
    # The 1st snack (X) took the 1st slot, the 2nd (Y) the 2nd.
    assert [r[0] for r in got if r[1] == "snack"] == [s2["snack"], y]
    assert [r[3] for r in got] == list(range(6))
