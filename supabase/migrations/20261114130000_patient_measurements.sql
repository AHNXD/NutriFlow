-- ============================================================================
-- Measurements history per patient (weight, waist, body fat). Additive.
-- Reachable only through a patient the caller owns.
-- ============================================================================

create table if not exists patient_measurements (
  id uuid primary key default gen_random_uuid(),
  patient_id uuid not null references patients (id) on delete cascade,
  measured_on date not null default current_date,
  weight_kg numeric(5, 1) check (weight_kg between 1 and 500),
  waist_cm numeric(5, 1) check (waist_cm between 20 and 300),
  body_fat_pct numeric(4, 1) check (body_fat_pct between 1 and 80),
  notes text check (length(notes) <= 2000),
  created_at timestamptz default now(),
  -- A row must record something.
  constraint patient_measurements_has_value
    check (weight_kg is not null or waist_cm is not null or body_fat_pct is not null)
);
create index if not exists idx_patient_measurements_patient
  on patient_measurements (patient_id, measured_on);

alter table patient_measurements enable row level security;
drop policy if exists "patient_measurements_owner" on patient_measurements;
create policy "patient_measurements_owner" on patient_measurements
  for all using (public.owns_patient(patient_id)) with check (public.owns_patient(patient_id));
