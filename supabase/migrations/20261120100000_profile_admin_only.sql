-- ============================================================================
-- The clinic profile is managed by the admin only.
--
-- To stop several people sharing one account, a dietitian can no longer
-- change what identifies them on their plans: their name, photo, clinic
-- name, clinic logo or contact details. They still read their own profile
-- (with or without a subscription). The admin edits every field, and
-- uploads the photo and the logo, for any dietitian account.
--
-- The database is the single place this is enforced, so a hand-crafted
-- PostgREST request gets the same answer as the app:
--   * a trigger refuses a dietitian's insert, delete, or update of any
--     column but updated_at, with SQLSTATE 42501 (PostgREST: HTTP 403).
--     The owner policy stays FOR ALL on purpose: a PATCH must reach the
--     trigger and fail loudly, not match 0 rows and return 200 [];
--   * the admin gets its own policy, and may only attach a profile to a
--     dietitian account;
--   * Storage: only an admin writes into dietitian-logo, and only into a
--     folder named after a dietitian account. Otherwise a dietitian could
--     swap the bytes behind their unchanged logo link. Type and size are
--     the bucket's limits (20261119100000);
--   * a profile stays with the account it belongs to: owner_id never
--     changes (only the service may move one), so its audit trail is
--     always filed under the right dietitian;
--   * the logo and photo links must name the dietitian-logo bucket. A link
--     into recipe-images (which every dietitian writes, under their own
--     folder) would let them swap the bytes behind it; such links, which
--     only a hand-written request could have stored, are cleared;
--   * every admin change (a delete too) is audited with a per-field
--     before/after diff;
--   * plans.dietitian_name (printed on every PDF cover) is set from the
--     profile for a dietitian's insert or update, so a per-plan name
--     cannot stand in for the locked one;
--   * accounts is written by the service only: the API roles lose their
--     insert/update/delete grant, so a crafted write is a 403 too.
-- Existing rows are left as they are, but for those links.
-- ============================================================================

-- ------------------------------------------------------------ 1. columns
alter table public.dietitian_profile add column if not exists clinic_name text;
alter table public.dietitian_profile drop constraint if exists dietitian_profile_clinic_name_size;
alter table public.dietitian_profile add constraint dietitian_profile_clinic_name_size
  check (length(clinic_name) <= 200);

alter table public.dietitian_profile add column if not exists photo_url text;
alter table public.dietitian_profile drop constraint if exists dietitian_profile_photo_url_storage;
alter table public.dietitian_profile add constraint dietitian_profile_photo_url_storage
  check (public.is_storage_image_url(photo_url)) not valid;

-- Only an admin writes dietitian-logo (section 4); recipe-images is every
-- dietitian's. NOT VALID: a link stored before the strict rules (another
-- host) is left to the operator, like the other image checks.
update public.dietitian_profile set logo_url = null
  where logo_url ~ '/storage/v1/object/public/recipe-images/';
update public.dietitian_profile set photo_url = null
  where photo_url ~ '/storage/v1/object/public/recipe-images/';
alter table public.dietitian_profile drop constraint if exists dietitian_profile_images_bucket;
alter table public.dietitian_profile add constraint dietitian_profile_images_bucket check (
  (logo_url is null or logo_url ~ '^https://[^/]+/storage/v1/object/public/dietitian-logo/')
  and (photo_url is null or photo_url ~ '^https://[^/]+/storage/v1/object/public/dietitian-logo/')
) not valid;

-- --------------------------------------------------------------- 2. guard
-- SECURITY INVOKER on purpose: current_user must be the caller's role.
-- Every column but updated_at (which set_updated_at() moves) is managed,
-- including columns added later, so the rule fails closed. owner_id is
-- the service's alone: not even an admin moves a profile to another
-- account (the app never does; the audit trail is filed by owner).
create or replace function public.guard_dietitian_profile() returns trigger
language plpgsql set search_path = public, pg_temp as $$
begin
  if current_user in ('postgres', 'service_role', 'supabase_admin') then
    return coalesce(new, old);
  end if;
  if tg_op = 'UPDATE' and new.owner_id is distinct from old.owner_id then
    raise exception 'a clinic profile stays with its account' using errcode = '42501';
  end if;
  if public.is_admin() then
    return coalesce(new, old);
  end if;
  if tg_op = 'UPDATE'
     and (to_jsonb(new) - 'updated_at') is not distinct from (to_jsonb(old) - 'updated_at') then
    return new;
  end if;
  raise exception 'the clinic profile is managed by the administrator' using errcode = '42501';
end $$;
revoke all on function public.guard_dietitian_profile() from public, anon, authenticated;

drop trigger if exists trg_dietitian_profile_guard on public.dietitian_profile;
create trigger trg_dietitian_profile_guard before insert or update or delete on public.dietitian_profile
  for each row execute function public.guard_dietitian_profile();

-- ------------------------------------------------------------ 3. policies
-- "dietitian_profile_owner" (20261115110000) is kept as it is: the owner
-- reads their row in good standing, and their writes reach the guard.
drop policy if exists "dietitian_profile_admin" on public.dietitian_profile;
create policy "dietitian_profile_admin" on public.dietitian_profile for all
  using (public.is_admin())
  with check (
    public.is_admin()
    and exists (select 1 from public.accounts a where a.id = owner_id and a.role = 'dietitian')
  );

-- -------------------------------------------------------------- 4. storage
-- <dietitianId>/logo-<uuid>.png and photo-<uuid>.png, written by an admin.
-- The bucket stays public for reading (the PDFs fetch these by URL).
drop policy if exists "dietitian_logo_write_own" on storage.objects;
drop policy if exists "dietitian_logo_admin_write" on storage.objects;
create policy "dietitian_logo_admin_write" on storage.objects for all
  using (
    bucket_id = 'dietitian-logo' and public.is_admin()
    and exists (
      select 1 from public.accounts a
      where a.id::text = (storage.foldername(name))[1] and a.role = 'dietitian'
    )
  )
  with check (
    bucket_id = 'dietitian-logo' and public.is_admin()
    and exists (
      select 1 from public.accounts a
      where a.id::text = (storage.foldername(name))[1] and a.role = 'dietitian'
    )
  );

-- ---------------------------------------------------------------- 5. audit
alter table public.admin_audit drop constraint if exists admin_audit_action_check;
alter table public.admin_audit add constraint admin_audit_action_check check (action in (
  'dietitian_created', 'dietitian_taken_over', 'password_reset',
  'dietitian_disabled', 'dietitian_enabled', 'password_changed',
  'subscription_activated', 'subscription_updated',
  'package_created', 'package_updated', 'package_deleted',
  'dietitian_profile_updated'
));

-- detail = {field: {before, after}} for each field that changed (an
-- insert's "before" is null, a delete's "after"). Target: the dietitian
-- the profile belongs to.
create or replace function public.audit_dietitian_profile() returns trigger
language plpgsql security definer set search_path = public, pg_temp as $$
declare
  fields text[] := array['name', 'clinic_name', 'logo_url', 'photo_url', 'phone', 'email', 'address', 'owner_id'];
  old_row jsonb := case when tg_op in ('UPDATE', 'DELETE') then to_jsonb(old) else '{}'::jsonb end;
  new_row jsonb := case when tg_op in ('INSERT', 'UPDATE') then to_jsonb(new) else '{}'::jsonb end;
  f text;
  diff jsonb := '{}'::jsonb;
begin
  foreach f in array fields loop
    if coalesce(old_row -> f, 'null'::jsonb) is distinct from coalesce(new_row -> f, 'null'::jsonb) then
      diff := diff || jsonb_build_object(
        f, jsonb_build_object('before', coalesce(old_row -> f, 'null'::jsonb),
                              'after', coalesce(new_row -> f, 'null'::jsonb)));
    end if;
  end loop;
  if diff <> '{}'::jsonb then
    insert into public.admin_audit (actor, action, target, detail)
    values (auth.uid(), 'dietitian_profile_updated',
            case when tg_op = 'DELETE' then old.owner_id else new.owner_id end, diff);
  end if;
  return null;
end $$;
revoke all on function public.audit_dietitian_profile() from public, anon, authenticated, service_role;

drop trigger if exists trg_dietitian_profile_audit on public.dietitian_profile;
create trigger trg_dietitian_profile_audit after insert or update or delete on public.dietitian_profile
  for each row execute function public.audit_dietitian_profile();

-- ------------------------------------------- 6. the name printed on plans
-- plans.dietitian_name is printed on every cover. For a dietitian it is
-- the profile's name, else the account's full name (set by the admin);
-- the value sent is kept only when neither exists. Operators, the service
-- and SECURITY DEFINER functions (current_user = their owner) are not
-- overridden. SECURITY INVOKER: the lookups run under the caller's RLS,
-- which reaches their own profile and account row.
create or replace function public.force_plan_dietitian_name() returns trigger
language plpgsql set search_path = public, pg_temp as $$
declare
  printed text;
begin
  if current_user in ('postgres', 'service_role', 'supabase_admin') or public.is_admin() then
    return new;
  end if;
  select nullif(btrim(p.name), '') into printed
  from public.dietitian_profile p where p.owner_id = new.owner_id;
  if printed is null then
    select nullif(btrim(a.full_name), '') into printed
    from public.accounts a where a.id = new.owner_id;
  end if;
  new.dietitian_name := coalesce(printed, new.dietitian_name);
  return new;
end $$;
revoke all on function public.force_plan_dietitian_name() from public, anon, authenticated;

drop trigger if exists trg_plans_dietitian_name on public.plans;
create trigger trg_plans_dietitian_name before insert or update on public.plans
  for each row execute function public.force_plan_dietitian_name();

-- ------------------------------------------------------------- 7. accounts
-- Rows are written by the service (FastAPI, the CLI) only; the app selects.
-- Without a grant, a crafted write is refused (403) instead of matching 0
-- rows. SECURITY DEFINER functions run as their owner and are unaffected.
revoke insert, update, delete, truncate on public.accounts from anon, authenticated;
