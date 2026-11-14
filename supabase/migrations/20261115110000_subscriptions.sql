-- ============================================================================
-- Packages and subscriptions. A dietitian works only while a subscription
-- is running; otherwise every data request is refused with
-- `subscription_expired` (HTTP 402) — their data is kept, untouched.
-- Subscriptions are activated by an admin only (activate_subscription),
-- never deleted: the table is the full history.
-- ============================================================================

create table if not exists packages (
  id uuid primary key default gen_random_uuid(),
  name text not null check (length(btrim(name)) between 1 and 80),
  duration_days int not null check (duration_days between 1 and 3660),
  price numeric(10, 2) not null default 0 check (price >= 0),
  currency text not null default 'USD' check (currency ~ '^[A-Z]{3}$'),
  -- What the package unlocks. '["all"]' = everything; later packages may
  -- list feature keys instead.
  features jsonb not null default '["all"]'::jsonb check (jsonb_typeof(features) = 'array'),
  active boolean not null default true,
  created_at timestamptz default now(),
  updated_at timestamptz default now()
);
drop trigger if exists trg_packages_updated_at on packages;
create trigger trg_packages_updated_at before update on packages
  for each row execute function set_updated_at();

create table if not exists subscriptions (
  id uuid primary key default gen_random_uuid(),
  dietitian_id uuid not null references accounts (id) on delete cascade,
  -- A package that was ever used cannot be deleted (deactivate it).
  package_id uuid not null references packages (id) on delete restrict,
  starts_at timestamptz not null,
  ends_at timestamptz not null,
  status text not null default 'active' check (status in ('active', 'cancelled')),
  -- What was sold, as it was then (the package may change later).
  package_name text,
  price numeric(10, 2),
  currency text,
  activated_by uuid references accounts (id) on delete set null,
  created_at timestamptz default now(),
  check (ends_at > starts_at)
);
create index if not exists idx_subscriptions_dietitian on subscriptions (dietitian_id, ends_at desc);

-- ------------------------------------------------------------- helpers

create or replace function public.has_active_subscription(uid uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from subscriptions
    where dietitian_id = uid and status = 'active'
      and starts_at <= now() and ends_at > now()
  )
$$;

-- A dietitian account that may sign in and see its own account, status
-- and clinic profile (subscription or not).
create or replace function public.is_dietitian_in_good_standing() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from accounts
    where id = auth.uid() and role = 'dietitian' and not disabled and not must_change_password
  )
$$;

-- A dietitian who may use the app's data right now: in good standing
-- AND subscribed. owns() — and through it every owner policy — uses this.
create or replace function public.is_active_dietitian() returns boolean
language sql stable security definer set search_path = public as $$
  select public.is_dietitian_in_good_standing() and public.has_active_subscription(auth.uid())
$$;

-- The clinic profile stays reachable when the subscription has lapsed.
drop policy if exists "dietitian_profile_owner" on dietitian_profile;
create policy "dietitian_profile_owner" on dietitian_profile for all
  using (owner_id = auth.uid() and public.is_dietitian_in_good_standing())
  with check (owner_id = auth.uid() and public.is_dietitian_in_good_standing());

-- --------------------------------------------------------------- RLS

alter table packages enable row level security;
drop policy if exists "packages_read" on packages;
create policy "packages_read" on packages for select
  using (exists (select 1 from accounts where id = auth.uid() and not disabled));
drop policy if exists "packages_admin_write" on packages;
create policy "packages_admin_write" on packages for insert with check (public.is_admin());
drop policy if exists "packages_admin_update" on packages;
create policy "packages_admin_update" on packages for update
  using (public.is_admin()) with check (public.is_admin());
drop policy if exists "packages_admin_delete" on packages;
create policy "packages_admin_delete" on packages for delete using (public.is_admin());

alter table subscriptions enable row level security;
-- Read only: own history, or everything for an admin. Writes go through
-- activate_subscription() (admin, audited).
drop policy if exists "subscriptions_read" on subscriptions;
create policy "subscriptions_read" on subscriptions for select
  using (dietitian_id = auth.uid() or public.is_admin());

-- ----------------------------------------------------- the request gate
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
  if acc.role = 'dietitian'
     and not public.has_active_subscription(acc.id)
     and path not in ('/accounts', '/subscriptions', '/packages', '/dietitian_profile', '/rpc/my_status') then
    perform public.raise_api_error('subscription_expired', 'انتهى الاشتراك. تواصل مع المسؤول لتجديده.', 402);
  end if;
end $$;

-- ------------------------------------------------------------- RPCs

-- Activates or renews. Renewing a running subscription extends it from
-- its current end; otherwise it starts now. Admin only.
create or replace function public.activate_subscription(dietitian uuid, package uuid)
returns subscriptions
language plpgsql security definer set search_path = public as $$
declare
  pkg packages%rowtype;
  current_end timestamptz;
  start timestamptz;
  result subscriptions%rowtype;
begin
  if not public.is_admin() then
    raise exception 'admin only' using errcode = '42501';
  end if;
  if not exists (select 1 from accounts where id = dietitian and role = 'dietitian') then
    raise exception 'not a dietitian account' using errcode = '22023';
  end if;
  select * into pkg from packages where id = package;
  if not found or not pkg.active then
    raise exception 'package is not active' using errcode = '22023';
  end if;
  -- One activation at a time per dietitian, so two clicks cannot both
  -- extend from the same end.
  perform pg_advisory_xact_lock(hashtext('subscription:' || dietitian::text));
  select max(ends_at) into current_end from subscriptions
  where dietitian_id = dietitian and status = 'active' and ends_at > now();
  start := coalesce(current_end, now());
  insert into subscriptions (dietitian_id, package_id, starts_at, ends_at, status,
                             package_name, price, currency, activated_by)
  values (dietitian, pkg.id, start, start + make_interval(days => pkg.duration_days), 'active',
          pkg.name, pkg.price, pkg.currency, auth.uid())
  returning * into result;
  return result;
end $$;

-- Deletes a package nobody ever subscribed to; otherwise says so.
create or replace function public.delete_package(package uuid) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not public.is_admin() then
    raise exception 'admin only' using errcode = '42501';
  end if;
  if exists (select 1 from subscriptions where package_id = package) then
    raise exception 'package_in_use' using errcode = '23503',
      hint = 'Deactivate it instead: subscriptions refer to it.';
  end if;
  delete from packages where id = package;
end $$;

-- The caller's own standing: what the app needs to decide between the
-- app, a warning banner and the "subscription expired" screen, plus how
-- to reach the admin. Works when the subscription has lapsed.
create or replace function public.my_status() returns json
language plpgsql stable security definer set search_path = public as $$
declare
  acc accounts%rowtype;
  cur subscriptions%rowtype;
  last subscriptions%rowtype;
  contact accounts%rowtype;
begin
  select * into acc from accounts where id = auth.uid();
  if not found then
    return null;
  end if;
  select * into cur from subscriptions
  where dietitian_id = acc.id and status = 'active' and starts_at <= now() and ends_at > now()
  order by ends_at desc limit 1;
  select * into last from subscriptions
  where dietitian_id = acc.id and status = 'active'
  order by ends_at desc limit 1;
  select * into contact from accounts
  where role = 'admin' and not disabled order by created_at limit 1;
  return json_build_object(
    'role', acc.role,
    'active', acc.role = 'admin' or cur.id is not null,
    -- The end of everything already paid for (renewals queue after it).
    'ends_at', last.ends_at,
    'current_package', cur.package_name,
    'days_left', case when last.ends_at is null or last.ends_at <= now() then 0
                      else ceil(extract(epoch from last.ends_at - now()) / 86400)::int end,
    'admin_contact', case when contact.id is null then null else json_build_object(
      'name', contact.full_name, 'email', contact.email, 'phone', contact.phone) end
  );
end $$;

-- Every dietitian's standing (internal; the admin RPCs below expose it).
-- status: active | expiring (ends within 7 days) | expired | none (never
-- subscribed) | disabled.
create or replace function public.dietitian_standing()
returns table (id uuid, ends_at timestamptz, days_left int, status text)
language sql stable security definer set search_path = public as $$
  with d as (
    select a.id, a.disabled,
      (select max(s.ends_at) from subscriptions s
        where s.dietitian_id = a.id and s.status = 'active') as last_end,
      public.has_active_subscription(a.id) as running
    from accounts a
    where a.role = 'dietitian'
  )
  select d.id, d.last_end,
    case when d.last_end is null or d.last_end <= now() then 0
         else ceil(extract(epoch from d.last_end - now()) / 86400)::int end,
    case when d.disabled then 'disabled'
         when d.last_end is null then 'none'
         when not d.running then 'expired'
         when d.last_end <= now() + interval '7 days' then 'expiring'
         else 'active' end
  from d
$$;

-- Dietitians for the admin area: search by name or email, optional status
-- filter, paginated, with the total for paging.
create or replace function public.admin_dietitians(
  search text default '', status_filter text default null,
  page int default 0, page_size int default 50
) returns table (
  id uuid, email text, full_name text, phone text, disabled boolean,
  must_change_password boolean, created_at timestamptz,
  ends_at timestamptz, days_left int, status text, total bigint
)
language plpgsql stable security definer set search_path = public as $$
begin
  if not public.is_admin() then
    raise exception 'admin only' using errcode = '42501';
  end if;
  page_size := least(greatest(coalesce(page_size, 50), 1), 200);
  page := greatest(coalesce(page, 0), 0);
  return query
  select a.id, a.email, a.full_name, a.phone, a.disabled, a.must_change_password, a.created_at,
    st.ends_at, st.days_left, st.status, count(*) over ()
  from accounts a
  join public.dietitian_standing() st on st.id = a.id
  where (coalesce(search, '') = ''
         or a.full_name ilike '%' || search || '%'
         or a.email ilike '%' || search || '%')
    and (status_filter is null or st.status = status_filter)
  order by a.full_name, a.id
  offset page * page_size limit page_size;
end $$;

-- Overview counts for the admin home.
create or replace function public.admin_overview() returns json
language plpgsql stable security definer set search_path = public as $$
declare result json;
begin
  if not public.is_admin() then
    raise exception 'admin only' using errcode = '42501';
  end if;
  select json_build_object(
    'active', count(*) filter (where status in ('active', 'expiring')),
    'expiring', count(*) filter (where status = 'expiring'),
    'expired', count(*) filter (where status = 'expired'),
    'never', count(*) filter (where status = 'none'),
    'disabled', count(*) filter (where status = 'disabled')
  ) into result
  from public.dietitian_standing();
  return result;
end $$;

revoke all on function public.activate_subscription(uuid, uuid) from public, anon;
revoke all on function public.delete_package(uuid) from public, anon;
revoke all on function public.admin_dietitians(text, text, int, int) from public, anon;
revoke all on function public.dietitian_standing() from public, anon, authenticated;
revoke all on function public.admin_overview() from public, anon;
revoke all on function public.my_status() from public, anon;
grant execute on function public.activate_subscription(uuid, uuid) to authenticated;
grant execute on function public.delete_package(uuid) to authenticated;
grant execute on function public.admin_dietitians(text, text, int, int) to authenticated;
grant execute on function public.admin_overview() to authenticated;
grant execute on function public.my_status() to authenticated;
