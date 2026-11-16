"""Food bank visibility: public/private, search, save-to-my-bank, and the
plan's own snapshot of each food."""

import uuid

import pytest

psycopg = pytest.importorskip("psycopg", reason="database tests need psycopg and a local Postgres")

import db

pytestmark = pytest.mark.database

ADMIN, A, B = (str(uuid.uuid4()) for _ in range(3))
LEGACY = "insert into exchange_foods (name, exchanges) values ('خبز قديم', '[]');"


@pytest.fixture(scope="module")
def url():
    u = db.fresh_db(before_migrations=LEGACY, accounts=((ADMIN, "admin"),))
    with db.admin(u) as conn:
        db.make_account(conn, A, full_name="أحمد سالم")
        db.make_account(conn, B, full_name="بسمة نور")
    return u


def add_food(url, who, name, visibility=None):
    with db.as_user(url, who, commit=True) as c:
        if visibility:
            return str(
                c.execute(
                    'insert into exchange_foods (name, visibility, exchanges) values (%s, %s, \'[{"group":"starch","count":1}]\') returning id',
                    (name, visibility),
                ).fetchone()[0]
            )
        return str(c.execute("insert into exchange_foods (name) values (%s) returning id", (name,)).fetchone()[0])


def sees(url, who, fid):
    with db.as_user(url, who) as c:
        return c.execute("select count(*) from exchange_foods where id = %s", (fid,)).fetchone()[0] == 1


def search(url, who, scope="all", query="", by="food", page=0, size=50):
    with db.as_user(url, who) as c:
        cur = c.execute(
            "select name, owner_name, is_mine, saved_copy_id, total, visibility, hidden"
            " from public.search_foods(%s, %s, %s, %s, %s)",
            (scope, query, by, page, size),
        )
        return cur.fetchall()


def test_legacy_foods_are_public(url):
    with db.admin(url) as conn:
        assert conn.execute("select visibility from exchange_foods where name = 'خبز قديم'").fetchone()[0] == "public"


def test_new_foods_are_private_and_stay_with_their_owner(url):
    fid = add_food(url, A, "حمص خاص")
    assert sees(url, A, fid)
    for who in (B, ADMIN, None):
        assert not sees(url, who, fid)
    assert [r for r in search(url, B, "public") if r[0] == "حمص خاص"] == []
    assert [r for r in search(url, ADMIN, "public") if r[0] == "حمص خاص"] == []


def test_public_foods_show_their_owner_and_only_owner_or_admin_edit(url):
    fid = add_food(url, A, "فول مدمس", "public")
    assert sees(url, B, fid)
    row = next(r for r in search(url, B, "public") if r[0] == "فول مدمس")
    assert row[1] == "أحمد سالم" and row[2] is False
    with db.as_user(url, B) as c:
        assert c.execute("update exchange_foods set name = 'x' where id = %s", (fid,)).rowcount == 0
        assert c.execute("delete from exchange_foods where id = %s", (fid,)).rowcount == 0
    with db.as_user(url, ADMIN) as c:
        assert c.execute("update exchange_foods set notes = 'مراجع' where id = %s", (fid,)).rowcount == 1
    with db.as_user(url, ADMIN) as c:
        assert c.execute("delete from exchange_foods where id = %s", (fid,)).rowcount == 1


def test_only_the_owner_changes_visibility_and_nobody_changes_the_owner(url):
    fid = add_food(url, A, "عدس", "public")
    with db.as_user(url, ADMIN) as c, pytest.raises(psycopg.errors.InsufficientPrivilege):
        c.execute("update exchange_foods set visibility = 'private' where id = %s", (fid,))
    with db.as_user(url, A) as c, pytest.raises(psycopg.errors.InsufficientPrivilege):
        c.execute("update exchange_foods set owner_id = %s where id = %s", (B, fid))
    with db.as_user(url, ADMIN) as c, pytest.raises(psycopg.errors.InsufficientPrivilege):
        c.execute("update exchange_foods set owner_id = %s where id = %s", (ADMIN, fid))
    with db.as_user(url, A, commit=True) as c:
        assert c.execute("update exchange_foods set visibility = 'private' where id = %s", (fid,)).rowcount == 1
    assert not sees(url, B, fid) and not sees(url, ADMIN, fid)
    with db.as_user(url, B) as c, pytest.raises(psycopg.errors.InsufficientPrivilege):
        c.execute("insert into exchange_foods (name, owner_id) values ('x', %s)", (A,))


def test_admin_cannot_touch_private_foods(url):
    fid = add_food(url, A, "خاص جدًا")
    with db.as_user(url, ADMIN) as c:
        assert c.execute("update exchange_foods set name = 'x' where id = %s", (fid,)).rowcount == 0
        assert c.execute("delete from exchange_foods where id = %s", (fid,)).rowcount == 0


def test_search_scopes_owner_names_folding_paging(url):
    add_food(url, B, "إجاص", "public")
    add_food(url, B, "تفاحة خضراء", "public")
    mine = search(url, A, "mine")
    assert mine and all(r[2] for r in mine)
    public = search(url, A, "public")
    assert public and not any(r[2] for r in public)
    assert {r[0] for r in search(url, A, "all")} == {r[0] for r in mine} | {r[0] for r in public}
    # Arabic-insensitive: hamza forms and ta marbuta.
    assert [r[0] for r in search(url, A, "public", "اجاص")] == ["إجاص"]
    assert [r[0] for r in search(url, A, "public", "تفاحه")] == ["تفاحة خضراء"]
    # By the dietitian's name.
    by_owner = search(url, A, "public", "بسمه", "owner")
    assert {r[0] for r in by_owner} >= {"إجاص", "تفاحة خضراء"} and {r[1] for r in by_owner} == {"بسمة نور"}
    # LIKE wildcards are text.
    assert search(url, A, "all", "%") == []
    # Paging.
    page = search(url, A, "all", size=1)
    assert len(page) == 1 and page[0][4] > 1
    with db.as_user(url, A) as c, pytest.raises(psycopg.Error):
        c.execute("select * from public.search_foods('everyone', '', 'food', 0, 10)")


def test_hidden_foods_leave_search_except_for_admins(url):
    fid = add_food(url, B, "مخفي عام", "public")
    with db.as_user(url, ADMIN, commit=True) as c:
        c.execute("update exchange_foods set hidden = true where id = %s", (fid,))
    assert [r for r in search(url, A, "public", "مخفي")] == []
    assert [r[6] for r in search(url, ADMIN, "public", "مخفي")] == [True]
    assert [r[0] for r in search(url, B, "mine", "مخفي")] == ["مخفي عام"]


def test_save_to_my_bank(url):
    src = add_food(url, B, "زعتر", "public")
    with db.as_user(url, A, commit=True) as c:
        copy = c.execute("select public.save_food_to_my_bank(%s)", (src,)).fetchone()[0]
        again = c.execute("select public.save_food_to_my_bank(%s)", (src,)).fetchone()[0]
    assert copy == again
    with db.as_user(url, A) as c:
        row = c.execute(
            "select owner_id, visibility, source_food_id, name, exchanges from exchange_foods where id = %s", (copy,)
        ).fetchone()
    assert (str(row[0]), row[1], str(row[2]), row[3]) == (A, "private", src, "زعتر")
    assert row[4] == [{"group": "starch", "count": 1}]
    saved = next(iter(search(url, A, "public", "زعتر")))
    assert str(saved[3]) == str(copy)
    with db.as_user(url, A) as c:  # own food: itself
        mine = add_food(url, A, "لي")
        assert str(c.execute("select public.save_food_to_my_bank(%s)", (mine,)).fetchone()[0]) == mine
    # The copy outlives its source.
    with db.as_user(url, B, commit=True) as c:
        c.execute("delete from exchange_foods where id = %s", (src,))
    with db.as_user(url, A) as c:
        assert c.execute("select source_food_id from exchange_foods where id = %s", (copy,)).fetchone()[0] is None
    with db.as_user(url, A) as c, pytest.raises(psycopg.errors.InsufficientPrivilege):
        c.execute("update exchange_foods set source_food_id = %s where id = %s", (copy, copy))


def test_cannot_save_private_or_hidden_foods(url):
    private = add_food(url, B, "سر")
    hidden = add_food(url, B, "مخفي ٢", "public")
    with db.as_user(url, ADMIN, commit=True) as c:
        c.execute("update exchange_foods set hidden = true where id = %s", (hidden,))
    for fid in (private, hidden, str(uuid.uuid4())):
        with db.as_user(url, A) as c, pytest.raises(psycopg.Error):
            c.execute("select public.save_food_to_my_bank(%s)", (fid,))
    for who in (ADMIN, None):
        with db.as_user(url, who) as c, pytest.raises(psycopg.Error):
            c.execute("select public.save_food_to_my_bank(%s)", (private,))


def test_expired_dietitians_cannot_search_or_save(url):
    lapsed = str(uuid.uuid4())
    with db.admin(url) as conn:
        db.make_account(conn, lapsed, subscribed=False)
    with db.as_user(url, lapsed) as c, pytest.raises(psycopg.Error):
        c.execute("select * from public.search_foods()")


def test_plan_items_keep_their_own_snapshot(url):
    food = add_food(url, A, "شوفان", "public")
    with db.as_user(url, A, commit=True) as c:
        plan = c.execute("insert into plans (patient_name, dietitian_name) values ('م', 'د') returning id").fetchone()[
            0
        ]
        day = c.execute("insert into plan_days (plan_id, day_number) values (%s, 1) returning id", (plan,)).fetchone()[
            0
        ]
        item = c.execute(
            "insert into meal_food_items (plan_day_id, meal_type, food_id, name, household_measure, portions, exchanges, kcal)"
            " values (%s, 'breakfast', %s, 'شوفان', 'نصف كوب', 2, '[{\"group\":\"starch\",\"count\":2}]', 160) returning id",
            (day, food),
        ).fetchone()[0]
    with db.as_user(url, B) as c:
        assert c.execute("select count(*) from meal_food_items where id = %s", (item,)).fetchone()[0] == 0
    with db.as_user(url, B) as c, pytest.raises(psycopg.errors.InsufficientPrivilege):
        c.execute("insert into meal_food_items (plan_day_id, meal_type, name) values (%s, 'lunch', 'x')", (day,))
    with db.as_user(url, A, commit=True) as c:
        c.execute("update exchange_foods set name = 'شوفان معدّل' where id = %s", (food,))
        c.execute("delete from exchange_foods where id = %s", (food,))
    with db.as_user(url, A) as c:
        row = c.execute("select food_id, name, portions, kcal from meal_food_items where id = %s", (item,)).fetchone()
    assert row[0] is None and row[1] == "شوفان" and row[2] == 2 and row[3] == 160
