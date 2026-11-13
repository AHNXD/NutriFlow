-- ============================================================================
-- Ownership for plans and everything inside them.
-- Apply after schema.sql. Additive: no column or table is renamed or dropped.
--
-- Every plan gets an owner (default: the caller, auth.uid()). A caller
-- reaches a plan — and its days, meals, drinks, supplements and lists —
-- only when the plan's owner equals theirs. The comparison is
-- `is not distinct from`, so:
--   * today's sign-in-less app (anon key, auth.uid() is null) keeps
--     reaching owner-less rows, i.e. all existing data, unchanged;
--   * once Supabase Auth is added, each signed-in user reaches only their
--     own rows, and the anon key no longer reaches any of them.
-- The PDF service uses the service-role key, which bypasses RLS; it checks
-- the caller separately (see NutriFlow-backend/app/access.py).
--
-- NOTE: schema.sql's permissive loop recreates "allow_all_v1" on these
-- tables if it is re-run; policies are OR'd, so remove these tables from
-- that loop before re-running it.
-- ============================================================================

alter table plans add column if not exists owner_id uuid default auth.uid();
create index if not exists idx_plans_owner on plans (owner_id);

-- Is the caller this row's owner?
create or replace function public.owns(owner uuid) returns boolean
language sql stable as $$
  select owner is not distinct from auth.uid()
$$;

-- Does the caller own this plan? (Runs under the caller's own RLS.)
create or replace function public.owns_plan(pid uuid) returns boolean
language sql stable as $$
  select exists (select 1 from plans p where p.id = pid and public.owns(p.owner_id))
$$;

create or replace function public.owns_plan_day(did uuid) returns boolean
language sql stable as $$
  select exists (select 1 from plan_days d where d.id = did and public.owns_plan(d.plan_id))
$$;

drop policy if exists "allow_all_v1" on plans;
drop policy if exists "plans_owner" on plans;
create policy "plans_owner" on plans
  for all using (public.owns(owner_id)) with check (public.owns(owner_id));

drop policy if exists "allow_all_v1" on plan_days;
drop policy if exists "plan_days_owner" on plan_days;
create policy "plan_days_owner" on plan_days
  for all using (public.owns_plan(plan_id)) with check (public.owns_plan(plan_id));

drop policy if exists "allow_all_v1" on plan_meals;
drop policy if exists "plan_meals_owner" on plan_meals;
create policy "plan_meals_owner" on plan_meals
  for all using (public.owns_plan_day(plan_day_id)) with check (public.owns_plan_day(plan_day_id));

do $$
declare t text;
begin
  foreach t in array array['plan_drinks', 'plan_supplements', 'plan_food_lists'] loop
    execute format('drop policy if exists "allow_all_v1" on %I;', t);
    execute format('drop policy if exists "%s_owner" on %I;', t, t);
    execute format(
      'create policy "%s_owner" on %I for all using (public.owns_plan(plan_id)) with check (public.owns_plan(plan_id));',
      t, t
    );
  end loop;
end $$;
