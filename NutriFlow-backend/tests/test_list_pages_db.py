"""Server-side pages for the lists that grow without bound (plans,
patients), the search folding they share with the app, the indexes lists
and cascading deletes need, and the set-based dietitian standing."""

import uuid
from datetime import UTC, date, datetime, timedelta

import pytest

psycopg = pytest.importorskip("psycopg", reason="database tests need psycopg and a local Postgres")

import db

pytestmark = pytest.mark.database

ADMIN, A, B, LAPSED = (str(uuid.uuid4()) for _ in range(4))
# A plan written before the length rule: still readable afterwards.
LEGACY = "insert into plans (patient_name, dietitian_name, duration_days) values ('قديم', 'د', 60);"


@pytest.fixture(scope="module")
def url():
    u = db.fresh_db(before_migrations=LEGACY, accounts=((ADMIN, "admin"),))
    with db.admin(u) as conn:
        db.make_account(conn, A, full_name="أحمد")
        db.make_account(conn, B, full_name="بسمة")
        db.make_account(conn, LAPSED, subscribed=False)
    return u


def add_patient(conn, owner, name, goal=None, created_days_ago=100):
    return str(
        conn.execute(
            "insert into patients (owner_id, full_name, goal, created_at)"
            " values (%s, %s, %s, now() - make_interval(days => %s)) returning id",
            (owner, name, goal, created_days_ago),
        ).fetchone()[0]
    )


def add_plan(conn, owner, name, patient=None, days=7, created_at=None):
    return str(
        conn.execute(
            "insert into plans (owner_id, patient_name, dietitian_name, duration_days, patient_id, created_at)"
            " values (%s, %s, 'د', %s, %s, %s) returning id",
            (owner, name, days, patient, created_at or datetime.now(UTC)),
        ).fetchone()[0]
    )


def plans_page(url, who, query="", patient=None, page=0, size=50):
    with db.as_user(url, who) as c:
        return c.execute(
            "select (plan).id::text, (plan).patient_name, total from public.list_plans(%s, %s, %s, %s)",
            (query, patient, page, size),
        ).fetchall()


def patients_page(url, who, *, query="", goal=None, running=False, newest=False, offset=0, page=0, size=50):
    with db.as_user(url, who) as c:
        return c.execute(
            "select (patient).full_name, plan_count, total_days, last_plan_at, running_until, total"
            " from public.list_patients(%s, %s, %s, %s, %s, %s, %s)",
            (query, goal, running, newest, offset, page, size),
        ).fetchall()


# ------------------------------------------------------------- folding

FOLDS = [
    ("أحمد", "احمد"),
    ("إيمان", "ايمان"),
    ("آمنة", "امنه"),
    ("مُحَمَّد", "محمد"),
    ("سلمى", "سلمي"),
    ("مؤمن", "مومن"),
    ("هيئة", "هييه"),
    ("عـــلي", "علي"),
    ("  نور    الهدى ", "نور الهدي"),
    ("Sara ALI", "sara ali"),
    ("٠٧٧٠", "٠٧٧٠"),
    (None, ""),
]


@pytest.mark.parametrize("text,folded", FOLDS)
def test_fold_matches_the_app(url, text, folded):
    with db.admin(url) as conn:
        assert conn.execute("select public.fold_ar(%s)", (text,)).fetchone()[0] == folded


# --------------------------------------------------------------- plans


@pytest.fixture(scope="module")
def plans(url):
    now = datetime.now(UTC)
    with db.admin(url) as conn:
        sara = add_patient(conn, A, "سارة علي")
        ids = [
            add_plan(conn, A, "سارة علي", sara, created_at=now - timedelta(days=30)),
            add_plan(conn, A, "مؤمن", created_at=now - timedelta(days=20)),
            add_plan(conn, A, "سارة علي", sara, created_at=now - timedelta(days=10)),
            add_plan(conn, A, "100% خالد", created_at=now - timedelta(days=5)),
        ]
        add_plan(conn, B, "سارة", created_at=now)
    return {"sara": sara, "ids": ids}


def test_a_dietitian_pages_only_their_own_plans_newest_first(url, plans):
    rows = plans_page(url, A)
    assert [r[0] for r in rows] == list(reversed(plans["ids"]))
    assert {r[2] for r in rows} == {4}
    assert all(r[1] != "سارة" for r in rows)  # B's plan


def test_plans_page_through_and_past_the_end(url, plans):
    first = plans_page(url, A, page=0, size=3)
    second = plans_page(url, A, page=1, size=3)
    assert len(first) == 3 and len(second) == 1
    assert {r[0] for r in first + second} == set(plans["ids"])
    assert plans_page(url, A, page=5, size=3) == []


def test_plan_search_is_arabic_insensitive_and_literal(url, plans):
    assert [r[1] for r in plans_page(url, A, query="ساره")] == ["سارة علي", "سارة علي"]
    assert {r[2] for r in plans_page(url, A, query="سَارة")} == {2}
    assert [r[1] for r in plans_page(url, A, query="مومن")] == ["مؤمن"]
    # A % in the query is a character, not a wildcard.
    assert [r[1] for r in plans_page(url, A, query="100%")] == ["100% خالد"]
    assert plans_page(url, A, query="%%") == []


def test_plans_of_one_patient(url, plans):
    rows = plans_page(url, A, patient=plans["sara"])
    assert [r[0] for r in rows] == [plans["ids"][2], plans["ids"][0]]
    # Another dietitian's patient id gives nothing.
    assert plans_page(url, B, patient=plans["sara"]) == []


def test_the_page_size_is_capped_in_sql(url):
    owner = str(uuid.uuid4())
    with db.admin(url) as conn:
        db.make_account(conn, owner)
        conn.execute(
            "insert into plans (owner_id, patient_name, dietitian_name)"
            " select %s, 'م ' || g, 'د' from generate_series(1, 130) g",
            (owner,),
        )
    rows = plans_page(url, owner, size=10_000)
    assert len(rows) == 100 and rows[0][2] == 130
    assert len(plans_page(url, owner, size=0)) == 1
    assert len(plans_page(url, owner, page=-3, size=None)) == 50


def test_the_whole_plan_row_comes_back(url, plans):
    with db.as_user(url, A) as c:
        row = c.execute("select to_jsonb(plan) from public.list_plans('', null, 0, 1)").fetchone()[0]
    for column in (
        "id",
        "patient_name",
        "duration_days",
        "theme",
        "pdf_layout",
        "patient_id",
        "target_kcal",
        "plan_style",
    ):
        assert column in row


@pytest.mark.parametrize("who", [ADMIN, LAPSED])
def test_lists_are_for_active_dietitians_only(url, who):
    for fn in ("list_plans()", "list_patients()"):
        with pytest.raises(psycopg.errors.InsufficientPrivilege), db.as_user(url, who) as c:
            c.execute(f"select * from public.{fn}")


def test_anon_cannot_call_the_lists(url):
    for fn in ("list_plans()", "list_patients()"):
        with pytest.raises(psycopg.errors.InsufficientPrivilege), db.as_user(url, None) as c:
            c.execute(f"select * from public.{fn}")


def test_plan_length_is_bounded_for_new_rows_only(url):
    with db.admin(url) as conn:
        assert conn.execute("select count(*) from plans where duration_days = 60").fetchone()[0] == 1
    for bad in (0, 32):
        with pytest.raises(psycopg.errors.CheckViolation), db.as_user(url, A) as c:
            c.execute("insert into plans (patient_name, dietitian_name, duration_days) values ('x', 'د', %s)", (bad,))
    with db.as_user(url, A) as c:
        c.execute("insert into plans (patient_name, dietitian_name, duration_days) values ('x', 'د', 31)")


# ------------------------------------------------------------- patients


@pytest.fixture(scope="module")
def patients(url):
    owner = str(uuid.uuid4())
    now = datetime.now(UTC)
    with db.admin(url) as conn:
        db.make_account(conn, owner)
        running = add_patient(conn, owner, "باسم", "lose", created_days_ago=50)
        done = add_patient(conn, owner, "أمل", "gain", created_days_ago=60)
        add_patient(conn, owner, "تامر", None, created_days_ago=1)
        # Running: made 2 days ago for 7 days. Finished: 40 days ago, 30 days.
        add_plan(conn, owner, "باسم", running, days=7, created_at=now - timedelta(days=2))
        add_plan(conn, owner, "باسم", running, days=14, created_at=now - timedelta(days=60))
        add_plan(conn, owner, "أمل", done, days=30, created_at=now - timedelta(days=40))
        # Someone else's plan pointing nowhere near: ignored.
        add_patient(conn, B, "باسم")
    return owner


def test_patients_come_with_their_plan_summary(url, patients):
    rows = {r[0]: r for r in patients_page(url, patients)}
    assert set(rows) == {"باسم", "أمل", "تامر"}
    _name, count, days, _last_at, until, total = rows["باسم"]
    assert (count, days, total) == (2, 21, 3)
    assert until == (datetime.now(UTC) - timedelta(days=2)).date() + timedelta(days=6)
    assert rows["تامر"][1:5] == (0, 0, None, None)


def test_patients_sort_by_name_or_by_newest_activity(url, patients):
    # By folded name: أمل sorts as امل, before ب.
    assert [r[0] for r in patients_page(url, patients)] == ["أمل", "باسم", "تامر"]
    # Newest: a plan two days ago, a patient added yesterday, a plan 40 days ago.
    assert [r[0] for r in patients_page(url, patients, newest=True)] == ["تامر", "باسم", "أمل"]


def test_patient_filters(url, patients):
    assert [r[0] for r in patients_page(url, patients, running=True)] == ["باسم"]
    assert [r[0] for r in patients_page(url, patients, goal="gain")] == ["أمل"]
    assert [r[0] for r in patients_page(url, patients, query="امل")] == ["أمل"]
    with pytest.raises(psycopg.errors.InvalidParameterValue), db.as_user(url, patients) as c:
        c.execute("select * from public.list_patients('', 'bogus')")


def test_running_is_judged_on_the_callers_clock(url):
    owner = str(uuid.uuid4())
    # A one-day plan made at 22:30 UTC yesterday: for UTC it ended
    # yesterday; at UTC+3 it was made today (01:30) and still runs.
    made = datetime.combine(date.today() - timedelta(days=1), datetime.min.time(), UTC) + timedelta(
        hours=22, minutes=30
    )
    if datetime.now(UTC).hour >= 21:  # past 21:00 UTC "today" is tomorrow at UTC+3
        pytest.skip("the scenario needs the UTC and UTC+3 dates to agree on today")
    with db.admin(url) as conn:
        db.make_account(conn, owner)
        p = add_patient(conn, owner, "ليلى")
        add_plan(conn, owner, "ليلى", p, days=1, created_at=made)
    assert patients_page(url, owner, running=True, offset=0) == []
    assert [r[0] for r in patients_page(url, owner, running=True, offset=180)] == ["ليلى"]


def test_patients_page_size_is_capped(url):
    owner = str(uuid.uuid4())
    with db.admin(url) as conn:
        db.make_account(conn, owner)
        conn.execute(
            "insert into patients (owner_id, full_name) select %s, 'م ' || g from generate_series(1, 120) g",
            (owner,),
        )
    rows = patients_page(url, owner, size=500)
    assert len(rows) == 100 and rows[0][5] == 120


# ------------------------------------------------------ standing, indexes


def test_dietitian_standing_answers_as_before(url):
    who = {k: str(uuid.uuid4()) for k in ("active", "expiring", "expired", "none", "disabled", "queued")}
    with db.admin(url) as conn:
        for k, uid in who.items():
            db.make_account(conn, uid, subscribed=False, disabled=(k == "disabled"), full_name=f"standing {k}")
        db.give_subscription(conn, who["active"], days=60)
        db.give_subscription(conn, who["expiring"], days=4)
        db.give_subscription(conn, who["expired"], days=5, starts_days_ago=20)
        db.give_subscription(conn, who["disabled"], days=60)
        # Paid for, but starting next week: not running yet.
        db.give_subscription(conn, who["queued"], days=30, starts_days_ago=-7)
    with db.as_user(url, ADMIN) as c:
        rows = c.execute(
            "select full_name, status, days_left from public.admin_dietitians('standing', null, 0, 50)"
        ).fetchall()
        overview = c.execute("select public.admin_overview()").fetchone()[0]
    got = {name.removeprefix("standing "): (status, days) for name, status, days in rows}
    assert {k: v[0] for k, v in got.items()} == {
        "active": "active",
        "expiring": "expiring",
        "expired": "expired",
        "none": "none",
        "disabled": "disabled",
        "queued": "expired",
    }
    assert got["none"][1] == 0 and got["expired"][1] == 0 and got["active"][1] >= 58
    assert overview["disabled"] >= 1 and overview["never"] >= 1


INDEXES = [
    "idx_plans_owner_created",
    "idx_plans_owner_patient",
    "idx_patients_owner_fold",
    "idx_exchange_foods_owner_fold",
    "idx_exchange_foods_public_fold",
    "idx_plan_meals_recipe",
    "idx_plan_drinks_drink",
    "idx_plan_supplements_supplement",
    "idx_plan_food_lists_item",
    "idx_meal_food_items_food",
    "idx_exchange_foods_source",
    "idx_subscriptions_package",
]


def test_list_and_foreign_key_indexes_exist(url):
    with db.admin(url) as conn:
        have = {r[0] for r in conn.execute("select indexname from pg_indexes where schemaname = 'public'")}
    assert set(INDEXES) <= have


@pytest.mark.parametrize("child", ["plan_meals", "meal_food_items", "day_meals"])
def test_the_foreign_keys_the_app_embeds_by_name_exist(url, child):
    """PlanRepository.fetchPlanDaysWithContent embeds a day's dishes, foods
    and blocks with PostgREST hints naming these constraints."""
    with db.admin(url) as conn:
        row = conn.execute(
            "select confrelid::regclass::text from pg_constraint where conname = %s and contype = 'f'",
            (f"{child}_plan_day_id_fkey",),
        ).fetchone()
    assert row == ("plan_days",)


def test_folded_name_order_can_use_the_index(url):
    with db.admin(url) as conn:
        conn.execute("set enable_seqscan = off")
        plan = "\n".join(
            r[0]
            for r in conn.execute(
                "explain select id from patients where owner_id = %s order by public.fold_ar(full_name), id limit 10",
                (A,),
            )
        )
    assert "idx_patients_owner_fold" in plan
