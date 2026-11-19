-- ============================================================================
-- An audit trail of account and subscription actions.
--
-- Written by:
--   * the service (FastAPI, service role) after each admin action that
--     succeeded: dietitian created / taken over, password reset,
--     disabled, enabled — and a user's own password change;
--   * the database itself, in the same transaction as the change:
--     subscriptions (activate_subscription, or any other insert/update)
--     and packages (insert, update, delete — delete_package included).
-- Read by admins only. Nobody updates or deletes a row (no grant).
-- `detail` holds ids, names, dates and prices: never a password or token
-- (refused at the top level by a CHECK, and never put there by the code).
-- ============================================================================

create table if not exists public.admin_audit (
  id uuid primary key default gen_random_uuid(),
  at timestamptz not null default now(),
  -- The account that acted; null for an operator working in SQL. Not a
  -- foreign key: the trail outlives the accounts it names.
  actor uuid,
  action text not null check (action in (
    'dietitian_created', 'dietitian_taken_over', 'password_reset',
    'dietitian_disabled', 'dietitian_enabled', 'password_changed',
    'subscription_activated', 'subscription_updated',
    'package_created', 'package_updated', 'package_deleted'
  )),
  -- The account or package acted on.
  target uuid,
  detail jsonb not null default '{}'::jsonb check (
    jsonb_typeof(detail) = 'object'
    and not (detail ?| array['password', 'temporary_password', 'new_password', 'current_password',
                             'token', 'access_token', 'refresh_token'])
  )
);
create index if not exists idx_admin_audit_at on public.admin_audit (at desc);
create index if not exists idx_admin_audit_target on public.admin_audit (target, at desc);

alter table public.admin_audit enable row level security;
revoke all on public.admin_audit from public, anon, authenticated, service_role;
grant select on public.admin_audit to authenticated;
grant select, insert on public.admin_audit to service_role;
drop policy if exists "admin_audit_read" on public.admin_audit;
create policy "admin_audit_read" on public.admin_audit for select using (public.is_admin());

-- ------------------------------------------------------- subscriptions
create or replace function public.audit_subscription() returns trigger
language plpgsql security definer set search_path = public, pg_temp as $$
begin
  if tg_op = 'INSERT' then
    insert into public.admin_audit (actor, action, target, detail)
    values (coalesce(auth.uid(), new.activated_by), 'subscription_activated', new.dietitian_id,
            jsonb_build_object(
              'subscription_id', new.id, 'package_id', new.package_id, 'package_name', new.package_name,
              'starts_at', new.starts_at, 'ends_at', new.ends_at, 'price', new.price, 'currency', new.currency));
  elsif (old.status, old.starts_at, old.ends_at, old.package_id)
        is distinct from (new.status, new.starts_at, new.ends_at, new.package_id) then
    insert into public.admin_audit (actor, action, target, detail)
    values (auth.uid(), 'subscription_updated', new.dietitian_id,
            jsonb_build_object(
              'subscription_id', new.id,
              'before', jsonb_build_object('status', old.status, 'starts_at', old.starts_at,
                                           'ends_at', old.ends_at, 'package_id', old.package_id),
              'after', jsonb_build_object('status', new.status, 'starts_at', new.starts_at,
                                          'ends_at', new.ends_at, 'package_id', new.package_id)));
  end if;
  return null;
end $$;
revoke all on function public.audit_subscription() from public, anon, authenticated, service_role;

drop trigger if exists trg_subscriptions_audit on public.subscriptions;
create trigger trg_subscriptions_audit after insert or update on public.subscriptions
  for each row execute function public.audit_subscription();

-- ------------------------------------------------------------ packages
create or replace function public.audit_package() returns trigger
language plpgsql security definer set search_path = public, pg_temp as $$
declare
  fields text[] := array['name', 'duration_days', 'price', 'currency', 'features', 'active'];
  old_row jsonb;
  new_row jsonb;
  f text;
  changed_before jsonb := '{}'::jsonb;
  changed_after jsonb := '{}'::jsonb;
begin
  if tg_op = 'INSERT' then
    new_row := to_jsonb(new);
    insert into public.admin_audit (actor, action, target, detail)
    values (auth.uid(), 'package_created', new.id,
            (select jsonb_object_agg(k, new_row -> k) from unnest(fields) k));
    return null;
  end if;
  if tg_op = 'DELETE' then
    old_row := to_jsonb(old);
    insert into public.admin_audit (actor, action, target, detail)
    values (auth.uid(), 'package_deleted', old.id,
            (select jsonb_object_agg(k, old_row -> k) from unnest(fields) k));
    return null;
  end if;
  old_row := to_jsonb(old);
  new_row := to_jsonb(new);
  foreach f in array fields loop
    if old_row -> f is distinct from new_row -> f then
      changed_before := changed_before || jsonb_build_object(f, old_row -> f);
      changed_after := changed_after || jsonb_build_object(f, new_row -> f);
    end if;
  end loop;
  if changed_after <> '{}'::jsonb then
    insert into public.admin_audit (actor, action, target, detail)
    values (auth.uid(), 'package_updated', new.id,
            jsonb_build_object('before', changed_before, 'after', changed_after));
  end if;
  return null;
end $$;
revoke all on function public.audit_package() from public, anon, authenticated, service_role;

drop trigger if exists trg_packages_audit on public.packages;
create trigger trg_packages_audit after insert or update or delete on public.packages
  for each row execute function public.audit_package();
