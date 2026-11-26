"""PDF style defaults (migration 20261120130000_pdf_style_defaults): a new
plan starts in Fresh Ink with the brand colours; plans saved before keep
the layout and colours they had, older ids included; a chosen style is
stored as sent."""

import uuid

import pytest

psycopg = pytest.importorskip("psycopg", reason="database tests need psycopg and a local Postgres")

import db

from app.layouts import LAYOUTS
from app.themes import DEFAULT_THEME, THEMES

pytestmark = pytest.mark.database

MIGRATION = "20261120130000_pdf_style_defaults.sql"
A = str(uuid.uuid4())
OLD_DEFAULTS, OLD_CHOSEN = str(uuid.uuid4()), str(uuid.uuid4())
OLD_EDIT = "2026-01-02 03:04:05+00"
# Plans as the database held them before this migration: one on the old
# defaults (emerald / aurora), one with a chosen pair.
SEED = "\n".join(
    [
        f"insert into plans (id, patient_name, dietitian_name) values ('{OLD_DEFAULTS}', 'قديم', 'د');",
        "insert into plans (id, patient_name, dietitian_name, theme, pdf_layout)"
        f" values ('{OLD_CHOSEN}', 'قديم', 'د', 'sand', 'noir');",
        "alter table plans disable trigger trg_plans_updated_at;",
        f"update plans set updated_at = '{OLD_EDIT}' where id in ('{OLD_DEFAULTS}', '{OLD_CHOSEN}');",
        "alter table plans enable trigger trg_plans_updated_at;",
    ]
)


@pytest.fixture(scope="module")
def url():
    return db.fresh_db(accounts=((A, "dietitian"),), seed_before=MIGRATION, seed=SEED)


def _style(conn, plan):
    return conn.execute(
        "select theme, pdf_layout, updated_at = %s::timestamptz from plans where id = %s", (OLD_EDIT, plan)
    ).fetchone()


def test_a_new_plan_starts_in_fresh_ink_with_the_brand_colours(url):
    with db.as_user(url, A) as c:
        got = c.execute(
            "insert into plans (patient_name, dietitian_name) values ('م', 'د') returning theme, pdf_layout"
        ).fetchone()
    assert got == ("nutriflow", "fresh_ink")
    # The defaults are ids the renderer knows.
    assert got[0] == DEFAULT_THEME and got[0] in THEMES
    assert got[1] in LAYOUTS


def test_a_chosen_style_is_stored_as_sent(url):
    with db.as_user(url, A) as c:
        got = c.execute(
            "insert into plans (patient_name, dietitian_name, theme, pdf_layout) values ('م', 'د', 'berry', 'bloom')"
            " returning theme, pdf_layout"
        ).fetchone()
    assert got == ("berry", "bloom")


def test_existing_plans_are_untouched(url):
    with db.admin(url) as conn:
        assert _style(conn, OLD_DEFAULTS) == ("emerald", "aurora", True)
        assert _style(conn, OLD_CHOSEN) == ("sand", "noir", True)


def test_the_old_ids_still_resolve():
    for old in ("emerald", "sand"):
        assert old in THEMES
