"""Admins hide or delete shared foods; nobody else can."""

import uuid

import pytest

psycopg = pytest.importorskip("psycopg", reason="database tests need psycopg and a local Postgres")

import db  # noqa: E402

pytestmark = pytest.mark.database

ADMIN, A = str(uuid.uuid4()), str(uuid.uuid4())


@pytest.fixture(scope="module")
def url():
    return db.fresh_db(accounts=((ADMIN, "admin"), (A, "dietitian")))


def shared_food(url, name="خبز"):
    with db.admin(url) as conn:
        return conn.execute(
            "insert into exchange_foods (name, owner_id, visibility) values (%s, %s, 'public') returning id",
            (name, ADMIN),
        ).fetchone()[0]


def visible_to(url, who, fid):
    with db.as_user(url, who) as c:
        return c.execute("select count(*) from exchange_foods where id = %s", (fid,)).fetchone()[0] == 1


def test_admin_hides_a_shared_food(url):
    fid = shared_food(url)
    assert visible_to(url, A, fid)
    with db.as_user(url, ADMIN, commit=True) as c:
        row = c.execute(
            "update exchange_foods set hidden = true where id = %s returning hidden_at, hidden_by", (fid,)
        ).fetchone()
    assert row[0] is not None and str(row[1]) == ADMIN
    assert not visible_to(url, A, fid)
    assert visible_to(url, ADMIN, fid)
    with db.as_user(url, ADMIN, commit=True) as c:
        c.execute("update exchange_foods set hidden = false where id = %s", (fid,))
    assert visible_to(url, A, fid)


def test_an_owner_cannot_unhide_their_own_food(url):
    with db.as_user(url, A, commit=True) as c:
        fid = c.execute(
            "insert into exchange_foods (name, visibility) values ('صنفي', 'public') returning id"
        ).fetchone()[0]
    with db.as_user(url, ADMIN, commit=True) as c:
        c.execute("update exchange_foods set hidden = true where id = %s", (fid,))
    with db.as_user(url, A) as c, pytest.raises(psycopg.errors.InsufficientPrivilege):
        c.execute("update exchange_foods set hidden = false where id = %s", (fid,))
    with db.as_user(url, A) as c:  # but still edits the rest
        assert c.execute("update exchange_foods set name = 'صنفي ٢' where id = %s", (fid,)).rowcount == 1


def test_admin_deletes_any_food_dietitians_cannot_delete_shared(url):
    fid = shared_food(url, "حذف")
    with db.as_user(url, A) as c:
        assert c.execute("delete from exchange_foods where id = %s", (fid,)).rowcount == 0
    with db.as_user(url, ADMIN) as c:
        assert c.execute("delete from exchange_foods where id = %s", (fid,)).rowcount == 1
