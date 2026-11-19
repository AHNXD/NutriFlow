"""The clinic profile is the admin's (migration 20261120100000): a
dietitian reads it but cannot change it, even by a hand-written request;
the admin edits every field and its images, audited; the name printed on
plans follows the profile; accounts cannot be written by the API roles."""

import contextlib
import uuid

import pytest

psycopg = pytest.importorskip("psycopg", reason="database tests need psycopg and a local Postgres")

import db

pytestmark = pytest.mark.database

ADMIN = str(uuid.uuid4())
DIET = str(uuid.uuid4())  # has a profile
BARE = str(uuid.uuid4())  # has none
OTHER = str(uuid.uuid4())

LOGO = f"https://x.supabase.co/storage/v1/object/public/dietitian-logo/{DIET}/logo.png?v=1"
PHOTO = f"https://x.supabase.co/storage/v1/object/public/dietitian-logo/{DIET}/photo.png?v=1"


@pytest.fixture(scope="module")
def url():
    url = db.fresh_db(accounts=((ADMIN, "admin"), (DIET, "dietitian"), (BARE, "dietitian"), (OTHER, "dietitian")))
    with db.admin(url) as conn:
        conn.execute(
            "insert into dietitian_profile (owner_id, name, clinic_name, logo_url, photo_url, phone, email, address)"
            " values (%s, 'د. سارة', 'عيادة النور', %s, %s, '+966 1', 'clinic@test.local', 'الرياض')",
            (DIET, LOGO, PHOTO),
        )
    return url


@contextlib.contextmanager
def as_service(url):
    """The PDF service / FastAPI: the service_role key (bypasses RLS)."""
    with psycopg.connect(url) as conn, conn.transaction(force_rollback=True):
        conn.execute("set local role service_role")
        yield conn


def _profile(url, owner):
    with db.admin(url) as conn:
        row = conn.execute(
            "select name, clinic_name, logo_url, photo_url, phone, email, address"
            " from dietitian_profile where owner_id = %s",
            (owner,),
        ).fetchone()
    return row


# ------------------------------------------------------------ the dietitian

MANAGED = {
    "name": "اسم آخر",
    "clinic_name": "عيادة أخرى",
    "logo_url": f"https://x.supabase.co/storage/v1/object/public/dietitian-logo/{DIET}/logo.png?v=2",
    "photo_url": f"https://x.supabase.co/storage/v1/object/public/dietitian-logo/{DIET}/photo.png?v=2",
    "phone": "+966 2",
    "email": "other@test.local",
    "address": "جدة",
    "owner_id": OTHER,
}


@pytest.mark.parametrize("column", sorted(MANAGED))
def test_a_dietitian_cannot_change_any_managed_column(url, column):
    before = _profile(url, DIET)
    with db.as_user(url, DIET) as c, pytest.raises(psycopg.errors.InsufficientPrivilege):
        c.execute(f"update dietitian_profile set {column} = %s", (MANAGED[column],))
    assert _profile(url, DIET) == before


@pytest.mark.parametrize("value", [None, ""])
def test_clearing_a_field_is_a_change_too(url, value):
    with db.as_user(url, DIET) as c, pytest.raises(psycopg.errors.InsufficientPrivilege):
        c.execute("update dietitian_profile set phone = %s", (value,))


def test_columns_beyond_the_list_are_guarded_too(url):
    with db.as_user(url, DIET) as c, pytest.raises(psycopg.errors.InsufficientPrivilege):
        c.execute("update dietitian_profile set created_at = now() - interval '1 day'")


def test_a_dietitian_cannot_insert_or_delete_a_profile(url):
    with db.as_user(url, BARE) as c, pytest.raises(psycopg.errors.InsufficientPrivilege):
        c.execute("insert into dietitian_profile (name) values ('عيادتي')")
    with db.as_user(url, DIET) as c, pytest.raises(psycopg.errors.InsufficientPrivilege):
        c.execute("delete from dietitian_profile")
    assert _profile(url, BARE) is None
    assert _profile(url, DIET) is not None


def test_a_no_op_or_updated_at_only_update_is_allowed(url):
    with db.as_user(url, DIET) as c:
        assert c.execute("update dietitian_profile set name = name, phone = phone").rowcount == 1
        assert c.execute("update dietitian_profile set updated_at = now()").rowcount == 1


def test_a_dietitian_reads_their_own_row_only(url):
    with db.as_user(url, DIET) as c:
        rows = c.execute("select owner_id::text, name, clinic_name, photo_url from dietitian_profile").fetchall()
    assert rows == [(DIET, "د. سارة", "عيادة النور", PHOTO)]
    with db.as_user(url, OTHER) as c:
        assert c.execute("select count(*) from dietitian_profile").fetchone()[0] == 0


def test_a_lapsed_dietitian_still_reads_their_row(url):
    lapsed = str(uuid.uuid4())
    with db.admin(url) as conn:
        db.make_account(conn, lapsed, subscribed=False)
        conn.execute("insert into dietitian_profile (owner_id, name) values (%s, 'عيادة منتهية')", (lapsed,))
    with db.as_user(url, lapsed) as c:
        assert c.execute("select name from dietitian_profile").fetchall() == [("عيادة منتهية",)]
        with pytest.raises(psycopg.errors.InsufficientPrivilege):
            c.execute("update dietitian_profile set name = 'x'")


# ----------------------------------------------------------------- the admin


def test_the_admin_updates_every_field(url):
    with db.as_user(url, ADMIN) as c:
        for column, value in MANAGED.items():
            if column == "owner_id":
                continue
            assert (
                c.execute(f"update dietitian_profile set {column} = %s where owner_id = %s", (value, DIET)).rowcount
                == 1
            ), column
        row = c.execute(
            "select name, clinic_name, logo_url, photo_url, phone, email, address"
            " from dietitian_profile where owner_id = %s",
            (DIET,),
        ).fetchone()
    assert row == tuple(
        MANAGED[k] for k in ("name", "clinic_name", "logo_url", "photo_url", "phone", "email", "address")
    )


def test_the_admin_upserts_a_profile_for_a_dietitian_with_none(url):
    upsert = (
        "insert into dietitian_profile (owner_id, name, clinic_name) values (%s, %s, %s)"
        " on conflict (owner_id) do update set name = excluded.name, clinic_name = excluded.clinic_name"
    )
    fresh = str(uuid.uuid4())
    with db.admin(url) as conn:
        db.make_account(conn, fresh)
    with db.as_user(url, ADMIN, commit=True) as c:
        c.execute(upsert, (fresh, "د. ليلى", "عيادة الشفاء"))
        c.execute(upsert, (fresh, "د. ليلى أحمد", "عيادة الشفاء"))
    assert _profile(url, fresh)[:2] == ("د. ليلى أحمد", "عيادة الشفاء")
    with db.as_user(url, fresh) as c:
        assert c.execute("select name from dietitian_profile").fetchall() == [("د. ليلى أحمد",)]


@pytest.mark.parametrize("owner", ["admin", "unknown", "none"])
def test_the_admin_attaches_a_profile_to_a_dietitian_account_only(url, owner):
    target = {"admin": ADMIN, "unknown": str(uuid.uuid4()), "none": None}[owner]
    with db.as_user(url, ADMIN) as c, pytest.raises(psycopg.errors.InsufficientPrivilege):
        c.execute("insert into dietitian_profile (owner_id, name) values (%s, 'x')", (target,))
    with db.as_user(url, ADMIN) as c, pytest.raises(psycopg.errors.InsufficientPrivilege):
        c.execute("update dietitian_profile set owner_id = %s where owner_id = %s", (target, DIET))


@pytest.mark.parametrize(
    "bad",
    [
        "https://evil.example/me.png",
        "https://x.supabase.co/storage/v1/object/public/../../sign/x",
        "file:///etc/passwd",
    ],
)
def test_a_bad_photo_link_is_refused(url, bad):
    with db.as_user(url, ADMIN) as c, pytest.raises(psycopg.errors.CheckViolation):
        c.execute("update dietitian_profile set photo_url = %s where owner_id = %s", (bad, DIET))


def test_the_clinic_name_is_bounded(url):
    with db.as_user(url, ADMIN) as c, pytest.raises(psycopg.errors.CheckViolation):
        c.execute("update dietitian_profile set clinic_name = %s where owner_id = %s", ("y" * 201, DIET))


def test_the_service_bypasses_the_guard(url):
    with as_service(url) as c:
        assert c.execute("update dietitian_profile set name = 'خدمة' where owner_id = %s", (DIET,)).rowcount == 1
        c.execute("insert into dietitian_profile (owner_id, name) values (%s, 'خدمة')", (OTHER,))
        assert c.execute("delete from dietitian_profile where owner_id = %s", (OTHER,)).rowcount == 1


# -------------------------------------------------------------------- audit


def test_an_admin_change_is_audited_with_a_diff(url):
    with db.as_user(url, ADMIN, commit=True) as c:
        before = c.execute("select name, phone from dietitian_profile where owner_id = %s", (DIET,)).fetchone()
        c.execute("update dietitian_profile set name = 'د. سارة علي', phone = '+966 9' where owner_id = %s", (DIET,))
        c.execute("update dietitian_profile set name = name where owner_id = %s", (DIET,))  # no change: no row
    with db.admin(url) as conn:
        rows = conn.execute(
            "select actor::text, target::text, detail from admin_audit"
            " where action = 'dietitian_profile_updated' and detail ? 'phone' and detail -> 'phone' ->> 'after' = '+966 9'"
        ).fetchall()
    assert len(rows) == 1
    actor, target, detail = rows[0]
    assert (actor, target) == (ADMIN, DIET)
    assert detail == {
        "name": {"before": before[0], "after": "د. سارة علي"},
        "phone": {"before": before[1], "after": "+966 9"},
    }


def test_creating_a_profile_is_audited(url):
    fresh = str(uuid.uuid4())
    with db.admin(url) as conn:
        db.make_account(conn, fresh)
    with db.as_user(url, ADMIN, commit=True) as c:
        c.execute("insert into dietitian_profile (owner_id, name) values (%s, 'د. هند')", (fresh,))
    with db.admin(url) as conn:
        rows = conn.execute(
            "select actor::text, detail from admin_audit where action = 'dietitian_profile_updated' and target = %s",
            (fresh,),
        ).fetchall()
    assert rows == [
        (ADMIN, {"name": {"before": None, "after": "د. هند"}, "owner_id": {"before": None, "after": fresh}})
    ]


# ------------------------------------------------------------------ storage


def _upload(c, name, bucket="dietitian-logo"):
    c.execute("insert into storage.objects (bucket_id, name) values (%s, %s)", (bucket, name))


def test_a_dietitian_cannot_write_the_logo_bucket(url):
    with db.as_user(url, DIET) as c, pytest.raises(psycopg.errors.InsufficientPrivilege):
        _upload(c, f"{DIET}/logo.png")
    with db.as_user(url, DIET) as c, pytest.raises(psycopg.errors.InsufficientPrivilege):
        _upload(c, f"{DIET}/photo.png")
    # Nor overwrite or remove what the admin uploaded.
    with db.admin(url) as conn:
        _upload(conn, f"{DIET}/logo.png")
    with db.as_user(url, DIET) as c:
        assert c.execute("update storage.objects set name = name where bucket_id = 'dietitian-logo'").rowcount == 0
        assert c.execute("delete from storage.objects where bucket_id = 'dietitian-logo'").rowcount == 0


def test_the_admin_writes_into_a_dietitians_folder(url):
    with db.as_user(url, ADMIN) as c:
        _upload(c, f"{DIET}/photo.png")
        _upload(c, f"{BARE}/logo.png")
        assert c.execute("update storage.objects set name = name where name = %s", (f"{DIET}/photo.png",)).rowcount == 1
        assert c.execute("delete from storage.objects where name = %s", (f"{BARE}/logo.png",)).rowcount == 1


@pytest.mark.parametrize("folder", ["admin", "unknown", "root"])
def test_the_admin_cannot_write_outside_a_dietitians_folder(url, folder):
    name = {"admin": f"{ADMIN}/logo.png", "unknown": f"{uuid.uuid4()}/logo.png", "root": "logo.png"}[folder]
    with db.as_user(url, ADMIN) as c, pytest.raises(psycopg.errors.InsufficientPrivilege):
        _upload(c, name)


# ----------------------------------------------- the name printed on plans


def _plan_name(c, plan):
    return c.execute("select dietitian_name from plans where id = %s", (plan,)).fetchone()[0]


def test_a_dietitians_plan_prints_the_profile_name(url):
    with db.as_user(url, DIET) as c:
        profile_name = c.execute("select name from dietitian_profile").fetchone()[0]
        plan = c.execute(
            "insert into plans (patient_name, dietitian_name) values ('م', 'شخص آخر') returning id"
        ).fetchone()[0]
        assert _plan_name(c, plan) == profile_name
        c.execute("update plans set dietitian_name = 'اسم مستعار' where id = %s", (plan,))
        assert _plan_name(c, plan) == profile_name


def test_without_a_profile_name_the_account_name_is_printed(url):
    with db.as_user(url, BARE) as c:
        plan = c.execute(
            "insert into plans (patient_name, dietitian_name) values ('م', 'أي اسم') returning id"
        ).fetchone()[0]
        assert _plan_name(c, plan) == f"user {BARE[:4]}"


def test_the_service_and_operators_keep_the_name_they_write(url):
    with as_service(url) as c:
        plan = c.execute(
            "insert into plans (patient_name, dietitian_name, owner_id) values ('م', 'اسم الخدمة', %s) returning id",
            (DIET,),
        ).fetchone()[0]
        assert _plan_name(c, plan) == "اسم الخدمة"
    with db.admin(url) as conn:
        plan = conn.execute(
            "insert into plans (patient_name, dietitian_name, owner_id) values ('م', 'اسم المشغل', %s) returning id",
            (DIET,),
        ).fetchone()[0]
        conn.execute("update plans set patient_name = 'م2' where id = %s", (plan,))
        assert _plan_name(conn, plan) == "اسم المشغل"


def test_the_admin_never_reaches_plans(url):
    # Admins have no plan policy, so the name rule's admin bypass never
    # lets an admin print a name either.
    with db.as_user(url, ADMIN) as c, pytest.raises(psycopg.errors.InsufficientPrivilege):
        c.execute("insert into plans (patient_name, dietitian_name, owner_id) values ('م', 'x', %s)", (DIET,))


# ----------------------------------------------------------------- accounts


@pytest.mark.parametrize(
    "sql",
    [
        "update accounts set full_name = 'x' where id = '{me}'",
        "update accounts set role = 'admin' where id = '{me}'",
        "insert into accounts (id, email, full_name, role) values (gen_random_uuid(), 'a@b.c', 'x', 'admin')",
        "delete from accounts where id = '{me}'",
    ],
)
@pytest.mark.parametrize("who", ["DIET", "ADMIN", "anon"])
def test_accounts_are_not_writable_by_the_api_roles(url, sql, who):
    me = {"DIET": DIET, "ADMIN": ADMIN, "anon": None}[who]
    with db.as_user(url, me) as c, pytest.raises(psycopg.errors.InsufficientPrivilege):
        c.execute(sql.format(me=me or DIET))
    with db.as_user(url, me) as c:  # reading is unchanged
        c.execute("select count(*) from accounts")


# ------------------------------------------- review follow-ups (audit, links)


def test_deleting_a_profile_is_audited_under_its_dietitian(url):
    gone = str(uuid.uuid4())
    with db.admin(url) as conn:
        db.make_account(conn, gone)
    with db.as_user(url, ADMIN, commit=True) as c:
        c.execute("insert into dietitian_profile (owner_id, name, phone) values (%s, 'د. نور', '+966 5')", (gone,))
        assert c.execute("delete from dietitian_profile where owner_id = %s", (gone,)).rowcount == 1
    with db.admin(url) as conn:
        rows = conn.execute(
            "select actor::text, detail from admin_audit where action = 'dietitian_profile_updated' and target = %s"
            " order by at, (detail -> 'name' ->> 'after') nulls last",
            (gone,),
        ).fetchall()
    assert len(rows) == 2
    assert rows[1] == (
        ADMIN,
        {
            "name": {"before": "د. نور", "after": None},
            "phone": {"before": "+966 5", "after": None},
            "owner_id": {"before": gone, "after": None},
        },
    )


def test_not_even_the_admin_moves_a_profile_to_another_dietitian(url):
    with db.as_user(url, ADMIN) as c, pytest.raises(psycopg.errors.InsufficientPrivilege):
        c.execute("update dietitian_profile set owner_id = %s where owner_id = %s", (BARE, DIET))
    with as_service(url) as c:  # the service still may (assign_existing_data)
        assert c.execute("update dietitian_profile set owner_id = %s where owner_id = %s", (BARE, DIET)).rowcount == 1


@pytest.mark.parametrize("column", ["logo_url", "photo_url"])
def test_a_profile_image_must_be_in_the_logo_bucket(url, column):
    # recipe-images is written by every dietitian (their own folder): a
    # link there would let them swap the bytes behind it.
    mine = f"https://x.supabase.co/storage/v1/object/public/recipe-images/{DIET}/a.png"
    with db.as_user(url, ADMIN) as c, pytest.raises(psycopg.errors.CheckViolation):
        c.execute(f"update dietitian_profile set {column} = %s where owner_id = %s", (mine, DIET))
    with as_service(url) as c, pytest.raises(psycopg.errors.CheckViolation):
        c.execute(f"update dietitian_profile set {column} = %s where owner_id = %s", (mine, DIET))


def test_a_stored_recipe_images_link_is_cleared_and_a_logo_bucket_one_kept():
    stray = "https://x.supabase.co/storage/v1/object/public/recipe-images/someone/a.png"
    kept = "https://x.supabase.co/storage/v1/object/public/dietitian-logo/logo.jpg"
    u = db.fresh_db(
        before_migrations=(
            f"insert into dietitian_profile (name, logo_url) values ('stray', '{stray}');"
            f"insert into dietitian_profile (name, logo_url) values ('kept', '{kept}');"
        )
    )
    with db.admin(u) as conn:
        rows = dict(conn.execute("select name, logo_url from dietitian_profile").fetchall())
    assert rows == {"stray": None, "kept": kept}
