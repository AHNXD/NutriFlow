"""Measurements: validation and reach through the patient's owner, the full
set of measurements (migration 20261120140000): named ranges, blood
pressure, the has-value rule, edits, the per-patient cap, the dietitian's
custom fields and their values, and the plan's PDF option."""

import json
import re
import uuid

import pytest

psycopg = pytest.importorskip("psycopg", reason="database tests need psycopg and a local Postgres")

import db

from app import measurement_summary as ms

pytestmark = pytest.mark.database

A = str(uuid.uuid4())
B = str(uuid.uuid4())

MIGRATION = "20261120140000_patient_measurements_full.sql"
LEGACY_PATIENT = str(uuid.uuid4())
LEGACY_ENTRY = str(uuid.uuid4())
LEGACY_PLAN = str(uuid.uuid4())

# Rows as the database held them before the migration: an entry with the
# three first measurements and notes, and a plan.
SEED = f"""
insert into patients (id, full_name) values ('{LEGACY_PATIENT}', 'قديم');
insert into patient_measurements (id, patient_id, measured_on, weight_kg, waist_cm, body_fat_pct, notes, created_at)
  values ('{LEGACY_ENTRY}', '{LEGACY_PATIENT}', '2026-10-01', 88.4, 101.5, 33.2, 'قبل الإفطار', '2026-10-01T08:00:00Z');
insert into plans (id, patient_name, dietitian_name) values ('{LEGACY_PLAN}', 'قديم', 'د');
"""


@pytest.fixture(scope="module")
def url():
    return db.fresh_db(accounts=((A, "dietitian"), (B, "dietitian")), seed_before=MIGRATION, seed=SEED)


def _patient(url, owner):
    with db.admin(url) as conn:
        return conn.execute(
            "insert into patients (full_name, owner_id) values ('م', %s) returning id", (owner,)
        ).fetchone()[0]


def _field(url, owner, label=None, **values):
    cols = {"label": label or f"حقل {uuid.uuid4().hex[:6]}", "owner_id": owner, **values}
    names = ", ".join(cols)
    marks = ", ".join(["%s"] * len(cols))
    with db.admin(url) as conn:
        return str(
            conn.execute(
                f"insert into measurement_fields ({names}) values ({marks}) returning id", list(cols.values())
            ).fetchone()[0]
        )


def _insert(c, pid, **values):
    values = {k: json.dumps(v) if k == "custom_values" else v for k, v in values.items()}
    names = ", ".join(["patient_id", *values])
    marks = ", ".join(["%s"] * (len(values) + 1))
    return c.execute(
        f"insert into patient_measurements ({names}) values ({marks}) returning id", [pid, *values.values()]
    ).fetchone()[0]


def test_owner_records_and_reads_measurements(url):
    pid = _patient(url, A)
    with db.as_user(url, A) as c:
        c.execute(
            "insert into patient_measurements (patient_id, measured_on, weight_kg) values (%s, '2026-11-01', 82.5)",
            (pid,),
        )
        c.execute(
            "insert into patient_measurements (patient_id, measured_on, weight_kg, waist_cm) values (%s, '2026-11-08', 81.0, 90)",
            (pid,),
        )
        rows = c.execute(
            "select weight_kg from patient_measurements where patient_id = %s order by measured_on", (pid,)
        ).fetchall()
        assert [float(r[0]) for r in rows] == [82.5, 81.0]


def test_others_cannot_read_or_write_them(url):
    pid = _patient(url, A)
    with db.admin(url) as conn:
        conn.execute("insert into patient_measurements (patient_id, weight_kg) values (%s, 70)", (pid,))
    for other in (B, None):
        with db.as_user(url, other) as c:
            assert (
                c.execute("select count(*) from patient_measurements where patient_id = %s", (pid,)).fetchone()[0] == 0
            )
        with db.as_user(url, other) as c, pytest.raises(psycopg.errors.InsufficientPrivilege):
            c.execute("insert into patient_measurements (patient_id, weight_kg) values (%s, 60)", (pid,))


def test_validation(url):
    pid = _patient(url, A)
    with db.as_user(url, A) as c:
        for bad in (
            "insert into patient_measurements (patient_id) values (%s)",  # nothing recorded
            "insert into patient_measurements (patient_id, weight_kg) values (%s, 0)",
            "insert into patient_measurements (patient_id, body_fat_pct) values (%s, 95)",
        ):
            with pytest.raises(psycopg.errors.CheckViolation), c.transaction():
                c.execute(bad, (pid,))


def test_deleting_a_patient_deletes_their_measurements(url):
    pid = _patient(url, A)
    with db.admin(url) as conn:
        conn.execute("insert into patient_measurements (patient_id, weight_kg) values (%s, 70)", (pid,))
        conn.execute("delete from patients where id = %s", (pid,))
        assert (
            conn.execute("select count(*) from patient_measurements where patient_id = %s", (pid,)).fetchone()[0] == 0
        )


# ------------------------------------------------------------ the ranges


def _named_ranges(url) -> dict[str, tuple[float, float]]:
    with db.admin(url) as conn:
        rows = conn.execute(
            "select conname, pg_get_constraintdef(oid) from pg_constraint"
            " where conrelid = 'public.patient_measurements'::regclass and conname like 'patient_measurements_%%_range'"
        ).fetchall()
    out = {}
    for name, definition in rows:
        col = name[len("patient_measurements_") : -len("_range")]
        bounds = re.findall(r"(?:>=|<=)\s*\(?'?(-?[\d.]+)'?\)?(?:::numeric)?", definition)
        assert len(bounds) == 2, definition
        out[col] = (float(bounds[0]), float(bounds[1]))
    return out


def test_every_typed_column_has_its_named_range_and_the_pdf_catalog_matches(url):
    """One named check per column (patient_measurements_<column>_range);
    the PDF's catalog (app/measurement_summary.py) holds the same ranges,
    as the app's catalog does (its test parses the migration)."""
    ranges = _named_ranges(url)
    assert ranges == {m.key: (float(m.min), float(m.max)) for m in ms.MEASUREMENTS if not m.calculated}
    assert set(ranges) == set(ms.COLUMNS)
    # The first migration's unnamed checks are gone (one rule per column).
    with db.admin(url) as conn:
        names = {
            r[0]
            for r in conn.execute(
                "select conname from pg_constraint where conrelid = 'public.patient_measurements'::regclass"
                " and contype = 'c'"
            ).fetchall()
        }
    assert not {f"patient_measurements_{col}_check" for col in ms.COLUMNS} & names, names


SMALLINT = {"visceral_fat_level", "bmr_kcal", "systolic_mmhg", "diastolic_mmhg", "resting_hr_bpm"}
# A valid partner for each blood pressure value at its bounds.
PARTNER = {"systolic_mmhg": ("diastolic_mmhg", 30), "diastolic_mmhg": ("systolic_mmhg", 260)}


@pytest.mark.parametrize("m", [m for m in ms.MEASUREMENTS if not m.calculated], ids=lambda m: m.key)
def test_each_range_holds_at_its_bounds_and_refuses_past_them(url, m):
    pid = _patient(url, A)
    step = 1 if m.key in SMALLINT else 0.1
    lo, hi = m.min, m.max
    if m.key == "systolic_mmhg":
        cases_ok = [(lo, ("diastolic_mmhg", 30)), (hi, ("diastolic_mmhg", 30))]
        cases_bad = [(lo - step, ("diastolic_mmhg", 30)), (hi + step, ("diastolic_mmhg", 30))]
    elif m.key == "diastolic_mmhg":
        cases_ok = [(lo, ("systolic_mmhg", 50)), (hi, ("systolic_mmhg", 260))]
        cases_bad = [(lo - step, ("systolic_mmhg", 50)), (hi + step, ("systolic_mmhg", 260))]
    else:
        cases_ok = [(lo, None), (hi, None)]
        cases_bad = [(lo - step, None), (hi + step, None)]
    with db.as_user(url, A) as c:
        for value, partner in cases_ok:
            extra = {partner[0]: partner[1]} if partner else {}
            _insert(c, pid, **{m.key: value}, **extra)
        for value, partner in cases_bad:
            extra = {partner[0]: partner[1]} if partner else {}
            with pytest.raises(psycopg.errors.CheckViolation) as e, c.transaction():
                _insert(c, pid, **{m.key: round(value, 1)}, **extra)
            assert e.value.diag.constraint_name == f"patient_measurements_{m.key}_range"


def test_blood_pressure_is_one_reading(url):
    pid = _patient(url, A)
    with db.as_user(url, A) as c:
        _insert(c, pid, systolic_mmhg=120, diastolic_mmhg=80)
        for values in (
            {"systolic_mmhg": 120},
            {"diastolic_mmhg": 80},
            {"systolic_mmhg": 90, "diastolic_mmhg": 90},
            {"systolic_mmhg": 80, "diastolic_mmhg": 120},
        ):
            with pytest.raises(psycopg.errors.CheckViolation) as e, c.transaction():
                _insert(c, pid, weight_kg=70, **values)
            assert e.value.diag.constraint_name == "patient_measurements_blood_pressure_pair", values


def test_an_entry_needs_a_measured_value_notes_alone_are_not_one(url):
    pid = _patient(url, A)
    fid = _field(url, A)
    with db.as_user(url, A) as c:
        for values in ({}, {"notes": "بدون قياس"}, {"custom_values": {}}):
            with pytest.raises(psycopg.errors.CheckViolation) as e, c.transaction():
                _insert(c, pid, **values)
            assert e.value.diag.constraint_name == "patient_measurements_has_value"
        for col in ms.COLUMNS:
            if col in PARTNER:
                continue
            m = ms.BY_KEY[col]
            _insert(c, pid, **{col: m.min})
        _insert(c, pid, systolic_mmhg=120, diastolic_mmhg=80)
        _insert(c, pid, custom_values={fid: 3}, notes="قيمة خاصة فقط")


def test_the_owner_edits_and_deletes_an_entry_others_cannot(url):
    pid = _patient(url, A)
    with db.as_user(url, A, commit=True) as c:
        mid = _insert(c, pid, weight_kg=80, measured_on="2026-11-01")
    with db.admin(url) as conn:
        before = conn.execute("select updated_at from patient_measurements where id = %s", (mid,)).fetchone()[0]
    for other in (B, None):
        with db.as_user(url, other) as c:
            assert c.execute("update patient_measurements set weight_kg = 60 where id = %s", (mid,)).rowcount == 0
            assert c.execute("delete from patient_measurements where id = %s", (mid,)).rowcount == 0
    # Moving an entry to another dietitian's patient is refused.
    other_pid = _patient(url, B)
    with db.as_user(url, A) as c, pytest.raises(psycopg.errors.InsufficientPrivilege):
        c.execute("update patient_measurements set patient_id = %s where id = %s", (other_pid, mid))
    with db.as_user(url, A, commit=True) as c:
        n = c.execute(
            "update patient_measurements set weight_kg = 79.4, hip_cm = 110, measured_on = '2026-11-02',"
            " notes = 'بعد التعديل' where id = %s",
            (mid,),
        ).rowcount
        assert n == 1
    with db.admin(url) as conn:
        row = conn.execute(
            "select weight_kg, hip_cm, measured_on::text, notes, updated_at from patient_measurements where id = %s",
            (mid,),
        ).fetchone()
    assert (float(row[0]), float(row[1]), row[2], row[3]) == (79.4, 110.0, "2026-11-02", "بعد التعديل")
    assert row[4] > before
    with db.as_user(url, A) as c, pytest.raises(psycopg.errors.CheckViolation), c.transaction():
        c.execute("update patient_measurements set weight_kg = 501 where id = %s", (mid,))
    with db.as_user(url, A, commit=True) as c:
        assert c.execute("delete from patient_measurements where id = %s", (mid,)).rowcount == 1


def test_a_patient_holds_at_most_1000_entries(url):
    pid = _patient(url, A)
    with db.admin(url) as conn:
        conn.execute(
            "insert into patient_measurements (patient_id, weight_kg)"
            " select %s, 70 + (g %% 10) from generate_series(1, 1000) g",
            (pid,),
        )
    with db.as_user(url, A) as c, pytest.raises(psycopg.errors.CheckViolation):
        _insert(c, pid, weight_kg=70)


def test_existing_rows_keep_every_value(url):
    with db.admin(url) as conn:
        row = conn.execute(
            "select measured_on::text, weight_kg, waist_cm, body_fat_pct, notes, custom_values, updated_at = created_at,"
            " height_cm, hip_cm from patient_measurements where id = %s",
            (LEGACY_ENTRY,),
        ).fetchone()
        plan = conn.execute("select pdf_measurements from plans where id = %s", (LEGACY_PLAN,)).fetchone()[0]
    assert row[0] == "2026-10-01"
    assert (float(row[1]), float(row[2]), float(row[3])) == (88.4, 101.5, 33.2)
    assert row[4] == "قبل الإفطار" and row[5] == {} and row[6] is True
    assert row[7] is None and row[8] is None
    assert plan is False


def test_the_pdf_option_is_off_by_default(url):
    with db.as_user(url, A) as c:
        pid = c.execute("insert into plans (patient_name, dietitian_name) values ('م', 'د') returning id").fetchone()[0]
        assert c.execute("select pdf_measurements from plans where id = %s", (pid,)).fetchone()[0] is False
        c.execute("update plans set pdf_measurements = true where id = %s", (pid,))
        assert c.execute("select pdf_measurements from plans where id = %s", (pid,)).fetchone()[0] is True
        with pytest.raises(psycopg.errors.NotNullViolation), c.transaction():
            c.execute("update plans set pdf_measurements = null where id = %s", (pid,))


# ------------------------------------------------------- custom fields


def test_a_dietitian_manages_their_own_fields(url):
    with db.as_user(url, A, commit=True) as c:
        fid = c.execute(
            "insert into measurement_fields (label, unit, decimals, min_value, max_value, sort_order)"
            " values ('قوة القبضة', 'كغ', 1, 5, 90, 2) returning id"
        ).fetchone()[0]
        owner, archived = c.execute(
            "select owner_id, archived from measurement_fields where id = %s", (fid,)
        ).fetchone()
        assert str(owner) == A and archived is False
        assert (
            c.execute(
                "update measurement_fields set label = 'قوة اليد', unit = 'kg', decimals = 0, min_value = null,"
                " sort_order = 0 where id = %s",
                (fid,),
            ).rowcount
            == 1
        )
        assert c.execute("update measurement_fields set archived = true where id = %s", (fid,)).rowcount == 1
    for other in (B, None):
        with db.as_user(url, other) as c:
            assert c.execute("select count(*) from measurement_fields where id = %s", (fid,)).fetchone()[0] == 0
            assert c.execute("update measurement_fields set label = 'x' where id = %s", (fid,)).rowcount == 0
    with db.as_user(url, B) as c, pytest.raises(psycopg.errors.InsufficientPrivilege):
        c.execute("insert into measurement_fields (label, owner_id) values ('x', %s)", (A,))


def test_a_field_is_archived_never_deleted_and_keeps_its_owner(url):
    fid = _field(url, A)
    with db.as_user(url, A) as c, pytest.raises(psycopg.errors.InsufficientPrivilege) as e:
        c.execute("delete from measurement_fields where id = %s", (fid,))
    assert "archived" in str(e.value)
    with db.as_user(url, A) as c, pytest.raises(psycopg.errors.InsufficientPrivilege):
        c.execute("update measurement_fields set owner_id = %s where id = %s", (B, fid))
    # Not even the service moves a field to another dietitian.
    with db.admin(url) as conn, pytest.raises(psycopg.errors.InsufficientPrivilege) as e:
        conn.execute("update measurement_fields set owner_id = %s where id = %s", (B, fid))
    assert "keeps its owner" in str(e.value)


@pytest.mark.parametrize(
    "values",
    [
        {"label": ""},
        {"label": " وزن"},
        {"label": "وزن "},
        {"label": "x" * 41},
        {"unit": "x" * 13},
        {"unit": " kg"},
        {"decimals": 3},
        {"decimals": -1},
        {"min_value": 10, "max_value": 10},
        {"min_value": 10, "max_value": 5},
    ],
    ids=lambda v: json.dumps(v, ensure_ascii=False)[:30],
)
def test_field_definitions_are_checked(url, values):
    row = {"label": "حقل صالح", **values}
    with db.as_user(url, A) as c, pytest.raises(psycopg.errors.CheckViolation):
        names = ", ".join(row)
        c.execute(
            f"insert into measurement_fields ({names}) values ({', '.join(['%s'] * len(row))})", list(row.values())
        )


def test_field_bounds_and_sizes_at_their_limits(url):
    with db.as_user(url, A) as c:
        c.execute(
            "insert into measurement_fields (label, unit, decimals, min_value, max_value) values (%s, %s, 2, -5, 5.5)",
            ("ل" * 40, "u" * 12),
        )
        c.execute("insert into measurement_fields (label, unit, decimals) values ('بلا وحدة', '', 0)")


def test_a_label_is_unique_among_the_active_fields(url):
    owner = str(uuid.uuid4())
    with db.admin(url) as conn:
        db.make_account(conn, owner)
    first = _field(url, owner, "Grip")
    with db.as_user(url, owner) as c, pytest.raises(psycopg.errors.UniqueViolation), c.transaction():
        c.execute("insert into measurement_fields (label) values ('grip')")
    # Another dietitian may use the same label.
    _field(url, B, "Grip")
    with db.as_user(url, owner, commit=True) as c:
        c.execute("update measurement_fields set archived = true where id = %s", (first,))
        c.execute("insert into measurement_fields (label) values ('grip')")
    # Bringing the archived one back would make two: refused.
    with db.as_user(url, owner) as c, pytest.raises(psycopg.errors.UniqueViolation):
        c.execute("update measurement_fields set archived = false where id = %s", (first,))


def test_a_dietitian_has_at_most_40_active_fields(url):
    owner = str(uuid.uuid4())
    with db.admin(url) as conn:
        db.make_account(conn, owner)
        conn.execute(
            "insert into measurement_fields (owner_id, label) select %s, 'حقل ' || g from generate_series(1, 40) g",
            (owner,),
        )
    with db.as_user(url, owner) as c, pytest.raises(psycopg.errors.CheckViolation) as e:
        c.execute("insert into measurement_fields (label) values ('الحادي والأربعون')")
    assert "40 active fields" in str(e.value)
    # Archiving makes room: archived fields do not count.
    with db.as_user(url, owner, commit=True) as c:
        c.execute("update measurement_fields set archived = true where label = 'حقل 1'")
        c.execute("insert into measurement_fields (label) values ('الحادي والأربعون')")
    # Bringing one back past 40 is refused the same way.
    with db.as_user(url, owner) as c, pytest.raises(psycopg.errors.CheckViolation) as e:
        c.execute("update measurement_fields set archived = false where label = 'حقل 1'")
    assert "40 active fields" in str(e.value)


def test_archived_fields_count_toward_a_backstop_of_200(url):
    owner = str(uuid.uuid4())
    with db.admin(url) as conn:
        db.make_account(conn, owner)
        conn.execute(
            "insert into measurement_fields (owner_id, label, archived)"
            " select %s, 'قديم ' || g, true from generate_series(1, 199) g",
            (owner,),
        )
    with db.as_user(url, owner, commit=True) as c:
        c.execute("insert into measurement_fields (label) values ('جديد')")
    with db.as_user(url, owner) as c, pytest.raises(psycopg.errors.CheckViolation) as e:
        c.execute("insert into measurement_fields (label) values ('آخر')")
    assert "at most 200 rows" in str(e.value)


def test_rules_changed_at_is_kept_by_the_database(url):
    owner = str(uuid.uuid4())
    with db.admin(url) as conn:
        db.make_account(conn, owner)
    with db.as_user(url, owner, commit=True) as c:
        fid = c.execute(
            "insert into measurement_fields (label, rules_changed_at) values ('قبضة', '2000-01-01') returning id"
        ).fetchone()[0]
        assert c.execute("select rules_changed_at from measurement_fields where id = %s", (fid,)).fetchone()[0] is None
        c.execute(
            "update measurement_fields set label = 'القبضة', rules_changed_at = '2000-01-01' where id = %s", (fid,)
        )
        assert c.execute("select rules_changed_at from measurement_fields where id = %s", (fid,)).fetchone()[0] is None
        c.execute("update measurement_fields set max_value = 50 where id = %s", (fid,))
        moved = c.execute("select rules_changed_at from measurement_fields where id = %s", (fid,)).fetchone()[0]
        assert moved is not None and moved.year > 2000
        c.execute("update measurement_fields set unit = 'كغ', rules_changed_at = null where id = %s", (fid,))
        assert c.execute("select rules_changed_at from measurement_fields where id = %s", (fid,)).fetchone()[0] == moved


# ------------------------------------------------------- custom values


def test_custom_values_are_numbers_in_the_owners_own_fields(url):
    pid = _patient(url, A)
    grip = _field(url, A, min_value=5, max_value=90)
    free = _field(url, A)
    foreign = _field(url, B)
    with db.as_user(url, A) as c:
        _insert(c, pid, custom_values={grip: 5, free: -12.75})
        _insert(c, pid, custom_values={grip: 90}, weight_kg=70)
        bad = (
            ({foreign: 3}, "unknown field"),  # another dietitian's field
            ({str(uuid.uuid4()): 3}, "unknown field"),  # no such field
            ({"grip": 3}, "unknown field"),  # not a field id
            ({grip: "30"}, "needs a number"),
            ({grip: None}, "needs a number"),
            ({grip: [30]}, "needs a number"),
            ({grip: 4.9}, "out of range"),
            ({grip: 90.1}, "out of range"),
            ({free: 1e12}, "out of range"),
        )
        for values, message in bad:
            with pytest.raises(psycopg.errors.CheckViolation) as e, c.transaction():
                _insert(c, pid, custom_values=values)
            assert message in str(e.value), values
        for raw in ("[]", '"x"', "3"):
            with pytest.raises(psycopg.errors.CheckViolation), c.transaction():
                c.execute(
                    "insert into patient_measurements (patient_id, weight_kg, custom_values) values (%s, 70, %s::jsonb)",
                    (pid, raw),
                )
    # The service is held to the same rules.
    with db.admin(url) as conn, pytest.raises(psycopg.errors.CheckViolation):
        conn.execute(
            "insert into patient_measurements (patient_id, custom_values) values (%s, %s::jsonb)",
            (pid, json.dumps({foreign: 3})),
        )


def test_at_most_40_custom_values_an_entry(url):
    pid = _patient(url, A)
    with db.as_user(url, A) as c, pytest.raises(psycopg.errors.CheckViolation) as e:
        _insert(c, pid, custom_values={str(uuid.uuid4()): 1 for _ in range(41)})
    assert "at most 40" in str(e.value)


def test_an_archived_field_keeps_its_values_but_takes_no_new_one(url):
    pid = _patient(url, A)
    old = _field(url, A)
    other = _field(url, A)
    with db.as_user(url, A, commit=True) as c:
        mid = _insert(c, pid, custom_values={old: 7})
    with db.admin(url) as conn:
        conn.execute("update measurement_fields set archived = true where id = %s", (old,))
    with db.as_user(url, A) as c:
        # The entry keeps its value through other edits.
        c.execute("update patient_measurements set weight_kg = 71 where id = %s", (mid,))
        c.execute(
            "update patient_measurements set custom_values = custom_values || %s::jsonb where id = %s",
            (json.dumps({other: 2}), mid),
        )
        # A changed or a new value for the archived field is refused.
        with pytest.raises(psycopg.errors.CheckViolation) as e, c.transaction():
            c.execute(
                "update patient_measurements set custom_values = %s::jsonb where id = %s", (json.dumps({old: 8}), mid)
            )
        assert "archived" in str(e.value)
        with pytest.raises(psycopg.errors.CheckViolation), c.transaction():
            _insert(c, pid, custom_values={old: 7})
        # Removing it is fine.
        c.execute("update patient_measurements set custom_values = '{}'::jsonb, weight_kg = 70 where id = %s", (mid,))


def test_a_changed_range_does_not_void_a_stored_value(url):
    pid = _patient(url, A)
    fid = _field(url, A, min_value=0, max_value=100)
    with db.as_user(url, A, commit=True) as c:
        mid = _insert(c, pid, custom_values={fid: 80})
    with db.admin(url) as conn:
        conn.execute("update measurement_fields set max_value = 50 where id = %s", (fid,))
    with db.as_user(url, A) as c:
        c.execute("update patient_measurements set notes = 'ملاحظة' where id = %s", (mid,))
        with pytest.raises(psycopg.errors.CheckViolation), c.transaction():
            c.execute(
                "update patient_measurements set custom_values = %s::jsonb where id = %s", (json.dumps({fid: 81}), mid)
            )


def _row(c, mid) -> dict:
    cur = c.execute("select * from patient_measurements where id = %s", (mid,))
    names = [d.name for d in cur.description]
    return dict(zip(names, cur.fetchone(), strict=True))


def _restore(c, row: dict):
    """What the app's Undo sends (PatientMeasurement.toRestoreMap): the
    same id, created_at and values, as an insert."""
    keep = {k: v for k, v in row.items() if v is not None and k != "updated_at"}
    keep["custom_values"] = json.dumps(keep["custom_values"])
    names = ", ".join(keep)
    marks = ", ".join(["%s"] * len(keep))
    c.execute(f"insert into patient_measurements ({names}) values ({marks})", list(keep.values()))


@pytest.mark.parametrize(
    "change",
    [
        "archived = true",
        "max_value = 10",
        "min_value = 20",
    ],
)
def test_undo_puts_back_an_entry_whose_field_changed_since(url, change):
    pid = _patient(url, A)
    fid = _field(url, A, min_value=0, max_value=100)
    with db.as_user(url, A, commit=True) as c:
        mid = _insert(c, pid, weight_kg=70, custom_values={fid: 16})
        row = _row(c, mid)
    with db.as_user(url, A, commit=True) as c:
        c.execute(f"update measurement_fields set {change} where id = %s", (fid,))
        c.execute("delete from patient_measurements where id = %s", (mid,))
    with db.as_user(url, A, commit=True) as c:
        _restore(c, row)
        back = _row(c, mid)
    assert back["custom_values"] == {fid: 16}
    assert back["created_at"] == row["created_at"]
    # A new entry still may not take the value.
    with db.as_user(url, A) as c, pytest.raises(psycopg.errors.CheckViolation):
        _insert(c, pid, custom_values={fid: 16})


def test_a_put_back_entry_still_needs_the_owners_own_fields_and_numbers(url):
    pid = _patient(url, A)
    mine = _field(url, A)
    foreign = _field(url, B)
    with db.admin(url) as conn:
        conn.execute("update measurement_fields set archived = true where id in (%s, %s)", (mine, foreign))
    with db.as_user(url, A) as c:
        for values in ({foreign: 3}, {mine: "3"}, {mine: 2e9}):
            with pytest.raises(psycopg.errors.CheckViolation), c.transaction():
                c.execute(
                    "insert into patient_measurements (patient_id, created_at, custom_values)"
                    " values (%s, '2020-01-01', %s::jsonb)",
                    (pid, json.dumps(values)),
                )
