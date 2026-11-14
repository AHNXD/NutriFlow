-- ============================================================================
-- Fixes from the independent security review of the accounts work.
-- ============================================================================

-- ---- 1. A plan may only point at the owner's own library rows ----------
-- Foreign-key checks ignore RLS, so without this a dietitian could attach
-- another dietitian's recipe / drink / supplement / list (or private food)
-- to their own plan and read it back through the PDF. The subqueries run
-- under the caller's RLS: they see only what the caller may see.

create or replace function public.can_use_recipe(rid uuid) returns boolean
language sql stable as $$
  select rid is null or exists (select 1 from recipes r where r.id = rid)
$$;

drop policy if exists "plan_meals_owner" on plan_meals;
create policy "plan_meals_owner" on plan_meals for all
  using (public.owns_plan_day(plan_day_id))
  with check (public.owns_plan_day(plan_day_id) and public.can_use_recipe(recipe_id));

drop policy if exists "plan_drinks_owner" on plan_drinks;
create policy "plan_drinks_owner" on plan_drinks for all
  using (public.owns_plan(plan_id))
  with check (public.owns_plan(plan_id)
              and exists (select 1 from helper_drinks d where d.id = drink_id));

drop policy if exists "plan_supplements_owner" on plan_supplements;
create policy "plan_supplements_owner" on plan_supplements for all
  using (public.owns_plan(plan_id))
  with check (public.owns_plan(plan_id)
              and (supplement_id is null or exists (select 1 from supplements s where s.id = supplement_id)));

drop policy if exists "plan_food_lists_owner" on plan_food_lists;
create policy "plan_food_lists_owner" on plan_food_lists for all
  using (public.owns_plan(plan_id))
  with check (public.owns_plan(plan_id)
              and exists (select 1 from food_lists f where f.id = food_list_id));

-- A food in a meal links back only to a food the caller can see (own, or
-- public and not hidden).
drop policy if exists "meal_food_items_owner" on meal_food_items;
create policy "meal_food_items_owner" on meal_food_items for all
  using (public.owns_plan_day(plan_day_id))
  with check (public.owns_plan_day(plan_day_id)
              and (food_id is null or exists (select 1 from exchange_foods f where f.id = food_id)));

-- ---- 6. Helpers that answer about OTHER accounts: not for anon ----------
revoke all on function public.has_active_subscription(uuid) from public, anon;
revoke all on function public.is_admin_account(uuid) from public, anon;
grant execute on function public.has_active_subscription(uuid) to authenticated, service_role;
grant execute on function public.is_admin_account(uuid) to authenticated, service_role;

-- ---- 7. exchange_foods: moderation and source fields on insert too ------
create or replace function public.guard_food_insert() returns trigger
language plpgsql set search_path = public, pg_temp as $$
begin
  if current_user in ('postgres', 'service_role', 'supabase_admin') then
    return new;
  end if;
  -- save_food_to_my_bank (SECURITY DEFINER, runs as owner) sets the
  -- source; nobody else may.
  new.source_food_id := null;
  new.hidden := false;
  new.hidden_at := null;
  new.hidden_by := null;
  return new;
end $$;
drop trigger if exists trg_exchange_foods_insert_guard on exchange_foods;
create trigger trg_exchange_foods_insert_guard before insert on exchange_foods
  for each row execute function public.guard_food_insert();

create or replace function public.guard_food_moderation() returns trigger
language plpgsql set search_path = public, pg_temp as $$
begin
  if current_user in ('postgres', 'service_role', 'supabase_admin') then
    return new;
  end if;
  if new.hidden is distinct from old.hidden then
    if not public.is_admin() then
      raise exception 'only an admin can hide or unhide a food' using errcode = '42501';
    end if;
    new.hidden_at := case when new.hidden then now() end;
    new.hidden_by := case when new.hidden then auth.uid() end;
  elsif new.hidden_at is distinct from old.hidden_at or new.hidden_by is distinct from old.hidden_by then
    raise exception 'moderation fields are set by hiding' using errcode = '42501';
  end if;
  return new;
end $$;

-- ---- 9. search_path hardening for every SECURITY DEFINER function -------
do $$
declare f record;
begin
  for f in
    select p.oid::regprocedure as sig
    from pg_proc p join pg_namespace n on n.oid = p.pronamespace
    where n.nspname = 'public' and p.prosecdef
  loop
    execute format('alter function %s set search_path = public, pg_temp', f.sig);
  end loop;
end $$;

-- admin_dietitians: the search is text, not a pattern.
create or replace function public.admin_dietitians(
  search text default '', status_filter text default null,
  page int default 0, page_size int default 50
) returns table (
  id uuid, email text, full_name text, phone text, disabled boolean,
  must_change_password boolean, created_at timestamptz,
  ends_at timestamptz, days_left int, status text, total bigint
)
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare q text := public.like_escape(btrim(coalesce(search, '')));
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
  where (q = ''
         or a.full_name ilike '%' || q || '%' escape '\'
         or a.email ilike '%' || q || '%' escape '\')
    and (status_filter is null or st.status = status_filter)
  order by a.full_name, a.id
  offset page * page_size limit page_size;
end $$;

-- ---- 4. Ending an account's sessions (service role only) ----------------
-- Used after a password reset and when disabling an account, so a session
-- signed in with an old or temporary password cannot keep refreshing.
create or replace function public.revoke_user_sessions(uid uuid) returns void
language plpgsql security definer set search_path = public, pg_temp as $$
begin
  delete from auth.refresh_tokens where user_id::text = uid::text;
  delete from auth.sessions where user_id = uid;
end $$;
revoke all on function public.revoke_user_sessions(uuid) from public, anon, authenticated;
grant execute on function public.revoke_user_sessions(uuid) to service_role;

-- ---- 2. Storage: no bucket-wide listing ---------------------------------
-- The buckets stay public (PDFs fetch images by URL); these SELECT policies
-- only added the ability to LIST every object, i.e. every recipe id and
-- account folder.
drop policy if exists "recipe_images_public_read" on storage.objects;
drop policy if exists "dietitian_logo_public_read" on storage.objects;
-- Owners still list and manage their own folder (the *_write_own policies).
