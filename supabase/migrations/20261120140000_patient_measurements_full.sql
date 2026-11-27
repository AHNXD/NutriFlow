-- ============================================================================
-- Full patient measurements (post-release 1, item 7).
--
--   * patient_measurements gets every common measurement as its own
--     nullable typed column (basic, circumferences, body composition, blood
--     pressure, resting heart rate), plus custom_values: the values of the
--     dietitian's own custom fields, keyed by measurement_fields.id. Every
--     field is optional; an entry needs at least one measured value (a
--     typed column or a custom value): notes alone are not a measurement.
--   * Each typed column has a named range check,
--     patient_measurements_<column>_range (`<column> between <min> and
--     <max>`). The app's one catalog of measurements
--     (nutri_flow/lib/core/models/measurement_kind.dart) holds the same
--     ranges, and a Flutter test parses this file to keep them equal.
--     Blood pressure: both values or neither, systolic above diastolic.
--   * BMI and the waist-to-hip ratio are calculated where they are shown
--     (app/body_metrics.py, lib/core/nutrition/body_metrics.dart), never
--     stored.
--   * Entries can be edited (updated_at) and deleted, under the existing
--     owner policy (FOR ALL: select, insert, update, delete), and a patient
--     holds at most 1000 of them.
--   * measurement_fields: each dietitian's custom field definitions (label,
--     unit, decimals, an optional range, an order). Archived, never
--     deleted, so a past value keeps its label; at most 40 active ones per
--     dietitian (archived ones do not count; 200 in all as a backstop); a
--     label is unique (trimmed, case-folded) among the active ones.
--   * plans.pdf_measurements: the per-plan option to print a measurements
--     summary in the PDF. Off for every plan, existing ones included.
--
-- Lossless: existing measurements keep every value; the three ranges they
-- already had are the same, now under named checks.
-- ============================================================================

-- ---- 1. The new columns -----------------------------------------------------
alter table public.patient_measurements
  add column if not exists height_cm numeric(5, 1),
  add column if not exists target_weight_kg numeric(5, 1),
  add column if not exists hip_cm numeric(5, 1),
  add column if not exists neck_cm numeric(5, 1),
  add column if not exists chest_cm numeric(5, 1),
  add column if not exists arm_cm numeric(5, 1),
  add column if not exists thigh_cm numeric(5, 1),
  add column if not exists calf_cm numeric(5, 1),
  add column if not exists fat_mass_kg numeric(5, 1),
  add column if not exists muscle_mass_kg numeric(5, 1),
  add column if not exists body_water_pct numeric(4, 1),
  add column if not exists bone_mass_kg numeric(4, 1),
  add column if not exists visceral_fat_level smallint,
  add column if not exists bmr_kcal smallint,
  add column if not exists systolic_mmhg smallint,
  add column if not exists diastolic_mmhg smallint,
  add column if not exists resting_hr_bpm smallint,
  add column if not exists custom_values jsonb not null default '{}'::jsonb,
  add column if not exists updated_at timestamptz;

-- An existing entry was last changed when it was made.
update public.patient_measurements
  set updated_at = coalesce(created_at, now())
  where updated_at is null;
alter table public.patient_measurements
  alter column updated_at set default now(),
  alter column updated_at set not null;

drop trigger if exists trg_patient_measurements_updated_at on public.patient_measurements;
create trigger trg_patient_measurements_updated_at before update on public.patient_measurements
  for each row execute function set_updated_at();

-- ---- 2. Ranges ----------------------------------------------------------------
-- The table's first migration gave weight, waist and body fat unnamed
-- checks; the same ranges move to the named ones.
alter table public.patient_measurements
  drop constraint if exists patient_measurements_weight_kg_check,
  drop constraint if exists patient_measurements_waist_cm_check,
  drop constraint if exists patient_measurements_body_fat_pct_check;

do $$
declare
  r record;
  con text;
begin
  for r in
    select * from (values
      ('weight_kg', '1', '500'),
      ('height_cm', '40', '260'),
      ('target_weight_kg', '1', '500'),
      ('waist_cm', '20', '300'),
      ('hip_cm', '30', '300'),
      ('neck_cm', '15', '80'),
      ('chest_cm', '30', '250'),
      ('arm_cm', '8', '80'),
      ('thigh_cm', '15', '150'),
      ('calf_cm', '10', '80'),
      ('body_fat_pct', '1', '80'),
      ('fat_mass_kg', '0.5', '300'),
      ('muscle_mass_kg', '1', '200'),
      ('body_water_pct', '20', '85'),
      ('bone_mass_kg', '0.2', '10'),
      ('visceral_fat_level', '1', '59'),
      ('bmr_kcal', '300', '5000'),
      ('systolic_mmhg', '50', '260'),
      ('diastolic_mmhg', '30', '160'),
      ('resting_hr_bpm', '25', '250')
    ) as v(col, lo, hi)
  loop
    con := 'patient_measurements_' || r.col || '_range';
    execute format('alter table public.patient_measurements drop constraint if exists %I', con);
    execute format(
      'alter table public.patient_measurements add constraint %I check (%I between %s and %s)',
      con, r.col, r.lo, r.hi);
  end loop;
end $$;

-- Blood pressure is one reading: both values or neither, systolic above
-- diastolic.
alter table public.patient_measurements
  drop constraint if exists patient_measurements_blood_pressure_pair;
alter table public.patient_measurements
  add constraint patient_measurements_blood_pressure_pair check (
    (systolic_mmhg is null) = (diastolic_mmhg is null)
    and (systolic_mmhg is null or systolic_mmhg > diastolic_mmhg)
  );

alter table public.patient_measurements
  drop constraint if exists patient_measurements_custom_values_object;
alter table public.patient_measurements
  add constraint patient_measurements_custom_values_object check (jsonb_typeof(custom_values) = 'object');

-- An entry records at least one measured value: a typed column or a custom
-- value. Notes alone are not a measurement.
alter table public.patient_measurements
  drop constraint if exists patient_measurements_has_value;
alter table public.patient_measurements
  add constraint patient_measurements_has_value check (
    weight_kg is not null or height_cm is not null or target_weight_kg is not null
    or waist_cm is not null or hip_cm is not null or neck_cm is not null
    or chest_cm is not null or arm_cm is not null or thigh_cm is not null
    or calf_cm is not null or body_fat_pct is not null or fat_mass_kg is not null
    or muscle_mass_kg is not null or body_water_pct is not null or bone_mass_kg is not null
    or visceral_fat_level is not null or bmr_kcal is not null
    or systolic_mmhg is not null or diastolic_mmhg is not null or resting_hr_bpm is not null
    or custom_values <> '{}'::jsonb
  );

-- ---- 3. Entries per patient ----------------------------------------------------
drop trigger if exists trg_patient_measurements_cap on public.patient_measurements;
create trigger trg_patient_measurements_cap
  after insert or update of patient_id on public.patient_measurements
  for each row execute function public.cap_rows_per_parent('patient_id', '1000');

-- ---- 4. Custom field definitions -----------------------------------------------
create table if not exists public.measurement_fields (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null default auth.uid() references public.accounts (id),
  label text not null,
  unit text not null default '',
  decimals smallint not null default 1,
  min_value numeric,
  max_value numeric,
  sort_order integer not null default 0,
  archived boolean not null default false,
  -- When the archived flag or the range last changed (set by the guard
  -- trigger, never by the caller): an entry written before it may be put
  -- back as it was (Undo of a delete), see check_measurement_custom_values.
  rules_changed_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint measurement_fields_label_size
    check (label = btrim(label) and length(label) between 1 and 40),
  constraint measurement_fields_unit_size
    check (unit = btrim(unit) and length(unit) <= 12),
  constraint measurement_fields_decimals_range check (decimals between 0 and 2),
  constraint measurement_fields_bounds check (
    (min_value is null or abs(min_value) <= 1000000000)
    and (max_value is null or abs(max_value) <= 1000000000)
    and (min_value is null or max_value is null or min_value < max_value)
  )
);
-- A re-run on a table made before rules_changed_at existed.
alter table public.measurement_fields add column if not exists rules_changed_at timestamptz;
create index if not exists idx_measurement_fields_owner on public.measurement_fields (owner_id, sort_order);
-- One active field per label and dietitian ("Grip" and " grip " are one).
-- An archived field may share a label with a new one.
create unique index if not exists measurement_fields_label_unique
  on public.measurement_fields (owner_id, lower(btrim(label))) where not archived;

drop trigger if exists trg_measurement_fields_updated_at on public.measurement_fields;
create trigger trg_measurement_fields_updated_at before update on public.measurement_fields
  for each row execute function set_updated_at();

-- At most 40 active fields per dietitian: an archived field does not
-- count, so archiving makes room for a new one. All the fields a
-- dietitian ever made (archived ones kept for history) are capped at 200.
create or replace function public.cap_active_measurement_fields() returns trigger
language plpgsql security definer set search_path = public, pg_temp as $$
declare
  n int;
begin
  if new.archived or new.owner_id is null then
    return null;
  end if;
  perform pg_advisory_xact_lock(hashtextextended('cap:measurement_fields:active:' || new.owner_id::text, 0));
  select count(*) into n from measurement_fields where owner_id = new.owner_id and not archived;
  if n > 40 then
    raise exception 'measurement_fields allows at most 40 active fields per owner' using errcode = '23514';
  end if;
  return null;
end $$;
revoke all on function public.cap_active_measurement_fields() from public, anon, authenticated;

drop trigger if exists trg_measurement_fields_active_cap on public.measurement_fields;
create trigger trg_measurement_fields_active_cap
  after insert or update of owner_id, archived on public.measurement_fields
  for each row execute function public.cap_active_measurement_fields();

drop trigger if exists trg_measurement_fields_cap on public.measurement_fields;
create trigger trg_measurement_fields_cap
  after insert or update of owner_id on public.measurement_fields
  for each row execute function public.cap_rows_per_parent('owner_id', '200');

-- A field keeps its owner, and is archived rather than deleted: past
-- entries keep printing its label. rules_changed_at is the database's:
-- none for a new field, now() whenever archived, min_value or max_value
-- changes. (Not SECURITY DEFINER: current_user is the caller's role. The
-- service may still delete, as an operator.)
create or replace function public.guard_measurement_field() returns trigger
language plpgsql set search_path = public, pg_temp as $$
begin
  if tg_op = 'DELETE' then
    if current_user in ('postgres', 'service_role', 'supabase_admin') then
      return old;
    end if;
    raise exception 'a measurement field is archived, never deleted' using errcode = '42501';
  end if;
  if tg_op = 'INSERT' then
    new.rules_changed_at := null;
    return new;
  end if;
  if new.owner_id is distinct from old.owner_id then
    raise exception 'a measurement field keeps its owner' using errcode = '42501';
  end if;
  if new.archived is distinct from old.archived
     or new.min_value is distinct from old.min_value
     or new.max_value is distinct from old.max_value then
    new.rules_changed_at := now();
  else
    new.rules_changed_at := old.rules_changed_at;
  end if;
  return new;
end $$;
revoke all on function public.guard_measurement_field() from public, anon, authenticated;

drop trigger if exists trg_measurement_fields_guard on public.measurement_fields;
create trigger trg_measurement_fields_guard before insert or update or delete on public.measurement_fields
  for each row execute function public.guard_measurement_field();

alter table public.measurement_fields enable row level security;
drop policy if exists "measurement_fields_owner" on public.measurement_fields;
create policy "measurement_fields_owner" on public.measurement_fields
  for all using (public.owns(owner_id)) with check (public.owns(owner_id));

-- ---- 5. Custom values ----------------------------------------------------------
-- custom_values is {"<measurement_fields.id>": <number>, ...}: each key a
-- field of the patient's own dietitian, each value a number within the
-- field's range, at most 40 keys. A value already stored may stay as it is
-- when its field is archived (or its range changes), but no new or changed
-- value goes into an archived field. Only keys that are new or changed are
-- checked (all of them when the entry moves to another patient).
--
-- Undo of a delete puts the same row back with an INSERT carrying its
-- original created_at. A value whose field was archived or got a new
-- range after that time (rules_changed_at) was accepted when it was
-- written, so it is put back as it was: only the field's owner, the
-- number and the 1e9 bound are checked for it. (A caller could date a new
-- entry back to skip the archived and range rules on their own field; the
-- rules guard the dietitian's own data, not access, so this is accepted.)
--
-- SECURITY DEFINER so the lookups see the patient and the field whatever
-- the caller's RLS shows; the field must belong to the patient's owner.
create or replace function public.check_measurement_custom_values() returns trigger
language plpgsql security definer set search_path = public, pg_temp as $$
declare
  owner uuid;
  item record;
  f record;
  n numeric;
  recheck boolean := tg_op = 'INSERT' or new.patient_id is distinct from old.patient_id;
begin
  if new.custom_values is null or jsonb_typeof(new.custom_values) <> 'object'
     or new.custom_values = '{}'::jsonb then
    return new;  -- the table's checks answer for a null or a non-object
  end if;
  if (select count(*) from jsonb_object_keys(new.custom_values)) > 40 then
    raise exception 'custom_values: at most 40 custom values per entry' using errcode = '23514';
  end if;
  select p.owner_id into owner from patients p where p.id = new.patient_id;
  for item in select key, value from jsonb_each(new.custom_values) loop
    if not recheck and old.custom_values ? item.key
       and old.custom_values -> item.key = item.value then
      continue;  -- unchanged
    end if;
    if item.key !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then
      raise exception 'custom_values: unknown field %', left(item.key, 40) using errcode = '23514';
    end if;
    select mf.* into f from measurement_fields mf where mf.id = item.key::uuid and mf.owner_id = owner;
    if not found then
      raise exception 'custom_values: unknown field %', item.key using errcode = '23514';
    end if;
    if jsonb_typeof(item.value) <> 'number' then
      raise exception 'custom_values: field % needs a number', item.key using errcode = '23514';
    end if;
    n := (item.value #>> '{}')::numeric;
    if abs(n) > 1000000000 then
      raise exception 'custom_values: field % is out of range', item.key using errcode = '23514';
    end if;
    if tg_op = 'INSERT' and f.rules_changed_at is not null and new.created_at < f.rules_changed_at then
      continue;  -- an entry written before the field's rules changed, put back
    end if;
    if (f.min_value is not null and n < f.min_value)
       or (f.max_value is not null and n > f.max_value) then
      raise exception 'custom_values: field % is out of range', item.key using errcode = '23514';
    end if;
    if f.archived then
      raise exception 'custom_values: field % is archived', item.key using errcode = '23514';
    end if;
  end loop;
  return new;
end $$;
revoke all on function public.check_measurement_custom_values() from public, anon, authenticated;

drop trigger if exists trg_patient_measurements_custom_values on public.patient_measurements;
create trigger trg_patient_measurements_custom_values
  before insert or update on public.patient_measurements
  for each row execute function public.check_measurement_custom_values();

-- ---- 6. The PDF option -----------------------------------------------------------
-- Print a measurements summary after the cover (NutriFlow-backend). Saved
-- with the plan's other PDF choices; off unless the dietitian turns it on.
alter table public.plans add column if not exists pdf_measurements boolean not null default false;
