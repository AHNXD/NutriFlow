-- ============================================================================
-- Accounts and roles. Identity is Supabase Auth (bcrypt, short-lived JWT +
-- rotating refresh tokens, revocable sessions, built-in sign-in rate
-- limits). This adds who each user is in the app and scopes every row.
--
-- After this migration only signed-in accounts reach data:
--   * a dietitian reaches only rows they own (owner_id = auth.uid());
--   * an admin reaches accounts, packages, subscriptions and the food bank
--     moderation — never patients or plans;
--   * a user with no accounts row (a sign-up that slipped through) and the
--     anon key reach nothing.
-- Existing owner-less rows are kept but unreachable until
-- assign_existing_data(<dietitian id>) runs (see docs/accounts-plan.md).
-- ============================================================================

create table if not exists accounts (
  id uuid primary key references auth.users (id) on delete cascade,
  email text not null check (length(email) between 3 and 254),
  full_name text not null check (length(btrim(full_name)) between 1 and 120),
  phone text check (length(phone) <= 40),
  role text not null check (role in ('admin', 'dietitian')),
  disabled boolean not null default false,
  must_change_password boolean not null default true,
  created_by uuid references accounts (id) on delete set null,
  created_at timestamptz default now(),
  updated_at timestamptz default now()
);
create unique index if not exists idx_accounts_email on accounts (lower(email));
drop trigger if exists trg_accounts_updated_at on accounts;
create trigger trg_accounts_updated_at before update on accounts
  for each row execute function set_updated_at();


-- ---------------------------------------------------------------- helpers
-- SECURITY DEFINER so they can read `accounts` from inside other policies
-- without recursing through its RLS. search_path pinned.

create or replace function public.account_role() returns text
language sql stable security definer set search_path = public as $$
  select role from accounts where id = auth.uid() and not disabled
$$;

create or replace function public.is_admin() returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce(public.account_role() = 'admin', false)
$$;

-- Is this account an admin? (Answers only that, so callers who cannot
-- read other accounts can still recognise the shared bank's owner.)
create or replace function public.is_admin_account(uid uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from accounts where id = uid and role = 'admin')
$$;

-- A dietitian who may use the app right now. Step 3 adds the
-- subscription check here.
create or replace function public.is_active_dietitian() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from accounts
    where id = auth.uid() and role = 'dietitian' and not disabled and not must_change_password
  )
$$;

-- Ownership is strict from now on: the caller, as an active dietitian.
create or replace function public.owns(owner uuid) returns boolean
language sql stable as $$
  select owner = auth.uid() and public.is_active_dietitian()
$$;

alter table accounts enable row level security;
-- Rows are written by the service (FastAPI admin routes, the CLI) only.
drop policy if exists "accounts_read" on accounts;
create policy "accounts_read" on accounts for select
  using (id = auth.uid() or public.is_admin());

-- owns_plan / owns_plan_day / owns_patient (earlier migrations) all go
-- through owns(), so plans, their children, patients and measurements are
-- now strictly owner-scoped too.

-- ------------------------------------------------- owners on every table
alter table plans
  drop constraint if exists plans_owner_fk,
  add constraint plans_owner_fk foreign key (owner_id) references accounts (id);
alter table patients
  drop constraint if exists patients_owner_fk,
  add constraint patients_owner_fk foreign key (owner_id) references accounts (id);

do $$
declare t text;
begin
  foreach t in array array[
    'exchange_foods', 'recipes', 'helper_drinks', 'supplements', 'tips',
    'motivational_messages', 'food_lists', 'dietitian_profile'
  ] loop
    execute format(
      'alter table %I add column if not exists owner_id uuid default auth.uid() references accounts (id);', t
    );
    execute format('create index if not exists idx_%s_owner on %I (owner_id);', t, t);
    execute format('drop policy if exists "allow_all_v1" on %I;', t);
  end loop;
end $$;

-- Libraries and the clinic profile: the owner only.
do $$
declare t text;
begin
  foreach t in array array[
    'recipes', 'helper_drinks', 'supplements', 'tips', 'motivational_messages',
    'food_lists', 'dietitian_profile'
  ] loop
    execute format('drop policy if exists "%s_owner" on %I;', t, t);
    execute format(
      'create policy "%s_owner" on %I for all using (public.owns(owner_id)) with check (public.owns(owner_id));',
      t, t
    );
  end loop;
end $$;

-- One clinic profile per account.
create unique index if not exists idx_dietitian_profile_owner_unique on dietitian_profile (owner_id);

-- Food bank: own foods, plus foods owned by an admin (the shared bank).
-- Admins moderate every food. Step 5 replaces this with visibility.
drop policy if exists "exchange_foods_read" on exchange_foods;
create policy "exchange_foods_read" on exchange_foods for select using (
  public.is_admin()
  or public.owns(owner_id)
  or (public.is_active_dietitian() and public.is_admin_account(owner_id))
);
drop policy if exists "exchange_foods_write" on exchange_foods;
create policy "exchange_foods_write" on exchange_foods for all
  using (public.is_admin() or public.owns(owner_id))
  with check (public.is_admin() or public.owns(owner_id));

-- ------------------------------------------------------------ storage
-- Public read stays (PDFs embed these images by URL). Writes only by an
-- active account, and only under a folder named after its own id.
drop policy if exists "recipe_images_write_v1" on storage.objects;
drop policy if exists "recipe_images_write_own" on storage.objects;
create policy "recipe_images_write_own" on storage.objects for all
  using (bucket_id = 'recipe-images' and (storage.foldername(name))[1] = auth.uid()::text
         and (public.is_active_dietitian() or public.is_admin()))
  with check (bucket_id = 'recipe-images' and (storage.foldername(name))[1] = auth.uid()::text
              and (public.is_active_dietitian() or public.is_admin()));

drop policy if exists "dietitian_logo_write_v1" on storage.objects;
drop policy if exists "dietitian_logo_write_own" on storage.objects;
create policy "dietitian_logo_write_own" on storage.objects for all
  using (bucket_id = 'dietitian-logo' and (storage.foldername(name))[1] = auth.uid()::text
         and public.is_active_dietitian())
  with check (bucket_id = 'dietitian-logo' and (storage.foldername(name))[1] = auth.uid()::text
              and public.is_active_dietitian());

-- ------------------------------------------------- the request gate
-- PostgREST runs this before every API request (db-pre-request). It turns
-- "your rows are invisible" into a clear error the app can act on.
-- Raising SQLSTATE 'PGRST' sets the HTTP status from `detail`.
create or replace function public.raise_api_error(code text, message text, status int)
returns void language plpgsql as $$
begin
  raise sqlstate 'PGRST' using
    message = json_build_object('code', code, 'message', message)::text,
    detail = json_build_object('status', status, 'headers', json_build_object())::text;
end $$;

create or replace function public.check_request() returns void
language plpgsql stable security definer set search_path = public as $$
declare
  acc accounts%rowtype;
  path text := coalesce(current_setting('request.path', true), '');
begin
  if auth.uid() is null then
    return; -- anon: RLS lets it reach nothing
  end if;
  select * into acc from accounts where id = auth.uid();
  if not found then
    perform public.raise_api_error('no_account', 'هذا المستخدم ليس له حساب في التطبيق.', 403);
  end if;
  if acc.disabled then
    perform public.raise_api_error('account_disabled', 'هذا الحساب موقوف. تواصل مع المسؤول.', 403);
  end if;
  if acc.must_change_password and path not in ('/accounts', '/rpc/my_status') then
    perform public.raise_api_error('password_change_required', 'غيّر كلمة المرور المؤقتة أولًا.', 403);
  end if;
end $$;

grant execute on function public.check_request() to anon, authenticated;
alter role authenticator set pgrst.db_pre_request = 'public.check_request';
notify pgrst, 'reload config';

-- ------------------------------------------ assigning existing data
-- Run once, as the service role, after the first admin and the first
-- dietitian exist:  select assign_existing_data('<dietitian id>');
-- Owner-less foods become the admin's (the shared bank); every other
-- owner-less row becomes the dietitian's. Idempotent.
create or replace function public.assign_existing_data(dietitian uuid) returns json
language plpgsql security definer set search_path = public as $$
declare
  admin_id uuid;
  counts json;
  n_plans int; n_patients int; n_foods int; n_lib int := 0; n int; t text;
begin
  if not exists (select 1 from accounts where id = dietitian and role = 'dietitian' and not disabled) then
    raise exception 'assign_existing_data: % is not an active dietitian account', dietitian;
  end if;
  select id into admin_id from accounts where role = 'admin' and not disabled order by created_at limit 1;
  if admin_id is null then
    raise exception 'assign_existing_data: create the first admin first';
  end if;

  update exchange_foods set owner_id = admin_id where owner_id is null;
  get diagnostics n_foods = row_count;
  update plans set owner_id = dietitian where owner_id is null;
  get diagnostics n_plans = row_count;
  update patients set owner_id = dietitian where owner_id is null;
  get diagnostics n_patients = row_count;
  foreach t in array array['recipes', 'helper_drinks', 'supplements', 'tips', 'motivational_messages', 'food_lists'] loop
    execute format('update %I set owner_id = $1 where owner_id is null', t) using dietitian;
    get diagnostics n = row_count;
    n_lib := n_lib + n;
  end loop;
  -- The old single clinic profile: only if this dietitian has none yet.
  update dietitian_profile set owner_id = dietitian
  where owner_id is null
    and id = (select id from dietitian_profile where owner_id is null order by created_at limit 1)
    and not exists (select 1 from dietitian_profile where owner_id = dietitian);

  counts := json_build_object(
    'plans', n_plans, 'patients', n_patients, 'foods_to_admin', n_foods, 'library_rows', n_lib
  );
  return counts;
end $$;

revoke all on function public.assign_existing_data(uuid) from public, anon, authenticated;
grant execute on function public.assign_existing_data(uuid) to service_role;
