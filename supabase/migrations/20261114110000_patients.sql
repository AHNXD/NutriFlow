-- ============================================================================
-- Patient records. Additive: plans keep `patient_name` (still written and
-- printed); `patient_id` links a plan to its patient.
-- ============================================================================

create table if not exists patients (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid default auth.uid(),
  full_name text not null check (length(btrim(full_name)) between 1 and 120),
  sex text check (sex in ('male', 'female')),
  birth_date date check (birth_date >= date '1900-01-01'),
  height_cm numeric(5, 1) check (height_cm between 40 and 260),
  goal text check (goal in ('lose', 'maintain', 'gain', 'other')),
  phone text check (length(phone) <= 40),
  notes text check (length(notes) <= 4000),
  created_at timestamptz default now(),
  updated_at timestamptz default now()
);
create index if not exists idx_patients_owner on patients (owner_id);
create index if not exists idx_patients_name on patients (lower(full_name));
drop trigger if exists trg_patients_updated_at on patients;
create trigger trg_patients_updated_at before update on patients
  for each row execute function set_updated_at();

alter table patients enable row level security;
drop policy if exists "patients_owner" on patients;
create policy "patients_owner" on patients
  for all using (public.owns(owner_id)) with check (public.owns(owner_id));

-- Does the caller own this patient? (Runs under the caller's own RLS.)
create or replace function public.owns_patient(pid uuid) returns boolean
language sql stable as $$
  select exists (select 1 from patients x where x.id = pid and public.owns(x.owner_id))
$$;

alter table plans add column if not exists patient_id uuid
  references patients (id) on delete set null;
create index if not exists idx_plans_patient on plans (patient_id);

-- A plan may only point at a patient its caller owns.
drop policy if exists "plans_owner" on plans;
create policy "plans_owner" on plans
  for all using (public.owns(owner_id))
  with check (public.owns(owner_id) and (patient_id is null or public.owns_patient(patient_id)));

-- Backfill: one patient per distinct plan name per owner (trimmed,
-- case-folded — not spelling-folded, so two different people are never
-- merged), named as on that owner's newest plan; then link the plans.
-- Idempotent: linked plans are skipped on a re-run.
with names as (
  select distinct on (owner_id, lower(btrim(patient_name)))
    owner_id, lower(btrim(patient_name)) as k, btrim(patient_name) as full_name
  from plans
  where patient_id is null and btrim(patient_name) <> ''
  order by owner_id, lower(btrim(patient_name)), created_at desc nulls last
), made as (
  insert into patients (owner_id, full_name)
  select owner_id, full_name from names
  returning id, owner_id, lower(btrim(full_name)) as k
)
update plans p set patient_id = made.id
from made
where p.patient_id is null
  and p.owner_id is not distinct from made.owner_id
  and lower(btrim(p.patient_name)) = made.k;
