-- ============================================================================
-- App-level settings, managed by the admin: the support contact printed in
-- the footer of every exported PDF (with the app logo and name).
--
--   * one row only: the primary key is a boolean that must be true, and the
--     row is seeded here. Clients never insert or delete (no grant);
--   * the admin reads and updates it through PostgREST (RLS: is_admin());
--     dietitians and anon read nothing. Only the PDF service reads it, with
--     the service role (which bypasses RLS);
--   * every field is optional. A field left empty is stored as null; the
--     PDF then prints the logo and the name only (no number);
--   * updated_by is always the caller (a trigger sets it), never a value
--     the client sends;
--   * every change is audited with a per-field before/after diff
--     ('app_settings_updated').
-- ============================================================================

create table if not exists public.app_settings (
  id boolean primary key default true check (id),
  support_phone text check (support_phone is null or support_phone ~ '^[0-9 +().-]{3,40}$'),
  support_email text check (
    support_email is null
    or (length(support_email) <= 120 and support_email ~* '^[^@\s]+@[^@\s]+\.[^@\s]+$')
  ),
  support_website text check (
    support_website is null
    or (length(support_website) <= 120 and support_website ~* '^https?://[^\s]+$')
  ),
  updated_at timestamptz not null default now(),
  updated_by uuid default auth.uid()
);

insert into public.app_settings (id) values (true) on conflict (id) do nothing;

drop trigger if exists trg_app_settings_updated_at on public.app_settings;
create trigger trg_app_settings_updated_at before update on public.app_settings
  for each row execute function set_updated_at();

-- SECURITY INVOKER: auth.uid() is the caller's (null for an operator in SQL).
create or replace function public.stamp_app_settings_updated_by() returns trigger
language plpgsql set search_path = public, pg_temp as $$
begin
  new.updated_by := auth.uid();
  return new;
end $$;
revoke all on function public.stamp_app_settings_updated_by() from public, anon, authenticated;

drop trigger if exists trg_app_settings_updated_by on public.app_settings;
create trigger trg_app_settings_updated_by before update on public.app_settings
  for each row execute function public.stamp_app_settings_updated_by();

-- ------------------------------------------------------------ access
-- service_role is in the revoke too: Supabase's default privileges give it
-- everything, and the PDF service only reads.
alter table public.app_settings enable row level security;
revoke all on public.app_settings from public, anon, authenticated, service_role;
grant select, update on public.app_settings to authenticated;
grant select on public.app_settings to service_role;

drop policy if exists "app_settings_admin_read" on public.app_settings;
create policy "app_settings_admin_read" on public.app_settings for select
  using (public.is_admin());
drop policy if exists "app_settings_admin_update" on public.app_settings;
create policy "app_settings_admin_update" on public.app_settings for update
  using (public.is_admin()) with check (public.is_admin());

-- ------------------------------------------------------------- audit
alter table public.admin_audit drop constraint if exists admin_audit_action_check;
alter table public.admin_audit add constraint admin_audit_action_check check (action in (
  'dietitian_created', 'dietitian_taken_over', 'password_reset',
  'dietitian_disabled', 'dietitian_enabled', 'password_changed',
  'subscription_activated', 'subscription_updated',
  'package_created', 'package_updated', 'package_deleted',
  'dietitian_profile_updated',
  'app_settings_updated'
));

-- detail = {field: {before, after}} for each field that changed. No
-- target: the settings belong to the app, not to an account or package.
create or replace function public.audit_app_settings() returns trigger
language plpgsql security definer set search_path = public, pg_temp as $$
declare
  fields text[] := array['support_phone', 'support_email', 'support_website'];
  old_row jsonb := to_jsonb(old);
  new_row jsonb := to_jsonb(new);
  f text;
  diff jsonb := '{}'::jsonb;
begin
  foreach f in array fields loop
    if old_row -> f is distinct from new_row -> f then
      diff := diff || jsonb_build_object(
        f, jsonb_build_object('before', old_row -> f, 'after', new_row -> f));
    end if;
  end loop;
  if diff <> '{}'::jsonb then
    insert into public.admin_audit (actor, action, target, detail)
    values (auth.uid(), 'app_settings_updated', null, diff);
  end if;
  return null;
end $$;
revoke all on function public.audit_app_settings() from public, anon, authenticated, service_role;

drop trigger if exists trg_app_settings_audit on public.app_settings;
create trigger trg_app_settings_audit after update on public.app_settings
  for each row execute function public.audit_app_settings();
