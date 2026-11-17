-- ============================================================================
-- Lists that grow without bound, a page at a time; the indexes those lists
-- and cascading deletes need; and per-row lookups made set-based.
--
-- Plans grow by about one per patient per week, forever, and patients
-- accumulate; loading either whole gets slower every month and, past
-- PostgREST's max-rows, silently drops the oldest rows. list_plans and
-- list_patients page them on the server (page / page_size, at most 100 a
-- page, enforced here) with the same Arabic-insensitive search the app
-- does on the device. Libraries (recipes, tips, drinks, supplements, food
-- lists) are written by hand, one row at a time, and stay whole.
-- Additive: no table, column or existing function signature changes.
-- ============================================================================

-- ---- 1. One search folding: the app's own (lib/core/text/fold.dart) -------
-- Diacritics (U+064B-U+065F, U+0670) and tatweel removed; alef forms to
-- alef; ta marbuta to ha; alef maqsura to ya; hamza on waw / ya to waw / ya;
-- Latin lower-cased; runs of whitespace to one space; trimmed.
-- Arabic-Indic digits are kept (they are part of a phone or a file number).
create or replace function public.fold_ar(s text) returns text
language sql immutable parallel safe as $$
  select btrim(regexp_replace(
    lower(translate(
      regexp_replace(coalesce(s, ''), '[ً-ٰٟـ]', '', 'g'),
      'أإآٱىةؤئ', 'اااايهوي')),
    '\s+', ' ', 'g'))
$$;

-- ---- 2. A plan's length is bounded (the app offers 1 to 31 days) ---------
-- Every plan has one plan_days row per day, so this bounds the day list a
-- plan can carry. NOT VALID: an older row outside the range stays readable;
-- new and edited rows must follow the rule.
alter table plans drop constraint if exists plans_duration_days_range;
alter table plans add constraint plans_duration_days_range
  check (duration_days between 1 and 31) not valid;

-- ---- 3. Indexes -----------------------------------------------------------
-- The pages below: newest plans first per owner (optionally one patient's),
-- patients and foods by folded name per owner, public foods by folded name.
create index if not exists idx_plans_owner_created
  on plans (owner_id, created_at desc nulls last, id desc);
create index if not exists idx_plans_owner_patient
  on plans (owner_id, patient_id, created_at desc nulls last);
create index if not exists idx_patients_owner_fold
  on patients (owner_id, public.fold_ar(full_name), id);
create index if not exists idx_exchange_foods_owner_fold
  on exchange_foods (owner_id, public.fold_ar(name), id);
create index if not exists idx_exchange_foods_public_fold
  on exchange_foods (public.fold_ar(name), id) where visibility = 'public';

-- Foreign keys whose parent delete (or ON DELETE SET NULL / CASCADE) would
-- otherwise scan the whole child table: deleting one recipe, drink,
-- supplement, list item or food used to read every plan's rows.
create index if not exists idx_plan_meals_recipe
  on plan_meals (recipe_id) where recipe_id is not null;
create index if not exists idx_plan_drinks_drink on plan_drinks (drink_id);
create index if not exists idx_plan_supplements_supplement
  on plan_supplements (supplement_id) where supplement_id is not null;
create index if not exists idx_plan_food_lists_item on plan_food_lists (food_list_id);
create index if not exists idx_meal_food_items_food
  on meal_food_items (food_id) where food_id is not null;
create index if not exists idx_exchange_foods_source
  on exchange_foods (source_food_id) where source_food_id is not null;
-- delete_package() asks "is this package used?" before deleting.
create index if not exists idx_subscriptions_package on subscriptions (package_id);

-- ---- 4. Plans, a page at a time -------------------------------------------
-- The caller's plans, newest first. `query` matches the patient's name
-- (folded); `patient` narrows to one patient. Each row is the full plan
-- (`plan`, every column of `plans`) and `total`, the count of all matches.
-- A page past the end is empty.
create or replace function public.list_plans(
  query text default '', patient uuid default null,
  page int default 0, page_size int default 50
) returns table (plan plans, total bigint)
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  me uuid := auth.uid();
  q text := public.like_escape(public.fold_ar(query));
begin
  if not public.is_active_dietitian() then
    raise exception 'not allowed' using errcode = '42501';
  end if;
  page_size := least(greatest(coalesce(page_size, 50), 1), 100);
  page := greatest(coalesce(page, 0), 0);
  return query
  select p, count(*) over ()
  from plans p
  where p.owner_id = me
    and (list_plans.patient is null or p.patient_id = list_plans.patient)
    and (q = '' or public.fold_ar(p.patient_name) like '%' || q || '%' escape '\')
  order by p.created_at desc nulls last, p.id desc
  offset page * page_size limit page_size;
end $$;

-- ---- 5. Patients, a page at a time, with what the list shows ---------------
-- The caller's patients with, from their plans (one grouped pass, not a
-- query per patient): how many, how many days in all, when the newest was
-- made, and `running_until`, the last day any of them runs, as a date on
-- the caller's clock (`utc_offset_minutes`, e.g. +180 for Baghdad). A plan
-- runs from the day it was made for `duration_days` days, so a patient has
-- a running plan when running_until >= today.
-- Filters: name (folded), goal, running only. Order: by folded name, or
-- newest activity first (`newest_first`: newest plan, else when added).
create or replace function public.list_patients(
  query text default '', goal_filter text default null, running_only boolean default false,
  newest_first boolean default false, utc_offset_minutes int default 0,
  page int default 0, page_size int default 50
) returns table (
  patient patients, plan_count int, total_days int, last_plan_at timestamptz,
  running_until date, total bigint
)
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  me uuid := auth.uid();
  q text := public.like_escape(public.fold_ar(query));
  shift interval;
  today date;
begin
  if not public.is_active_dietitian() then
    raise exception 'not allowed' using errcode = '42501';
  end if;
  if goal_filter is not null and goal_filter not in ('lose', 'maintain', 'gain', 'other') then
    raise exception 'goal_filter is lose|maintain|gain|other' using errcode = '22023';
  end if;
  shift := make_interval(mins => least(greatest(coalesce(utc_offset_minutes, 0), -840), 840));
  today := ((now() at time zone 'UTC') + shift)::date;
  page_size := least(greatest(coalesce(page_size, 50), 1), 100);
  page := greatest(coalesce(page, 0), 0);
  return query
  with s as (
    select pl.patient_id,
           count(*)::int as n,
           coalesce(sum(pl.duration_days), 0)::int as days,
           max(pl.created_at) as last_at,
           max(((pl.created_at at time zone 'UTC') + shift)::date + greatest(pl.duration_days, 1) - 1) as until
    from plans pl
    where pl.owner_id = me and pl.patient_id is not null
    group by pl.patient_id
  )
  select x, coalesce(s.n, 0), coalesce(s.days, 0), s.last_at, s.until, count(*) over ()
  from patients x
  left join s on s.patient_id = x.id
  where x.owner_id = me
    and (q = '' or public.fold_ar(x.full_name) like '%' || q || '%' escape '\')
    and (goal_filter is null or x.goal = goal_filter)
    and (not coalesce(running_only, false) or s.until >= today)
  order by
    case when newest_first then coalesce(s.last_at, x.created_at) end desc nulls last,
    public.fold_ar(x.full_name), x.id
  offset page * page_size limit page_size;
end $$;

revoke all on function public.list_plans(text, uuid, int, int) from public, anon;
revoke all on function public.list_patients(text, text, boolean, boolean, int, int, int) from public, anon;
grant execute on function public.list_plans(text, uuid, int, int) to authenticated;
grant execute on function public.list_patients(text, text, boolean, boolean, int, int, int) to authenticated;

-- ---- 6. Every dietitian's standing, in one grouped pass --------------------
-- Was a correlated max() and a has_active_subscription() call per
-- dietitian; admin_dietitians and admin_overview read it for all of them.
-- Same answers (see 20261115110000_subscriptions).
create or replace function public.dietitian_standing()
returns table (id uuid, ends_at timestamptz, days_left int, status text)
language sql stable security definer set search_path = public, pg_temp as $$
  with s as (
    select sub.dietitian_id,
           max(sub.ends_at) as last_end,
           bool_or(sub.starts_at <= now() and sub.ends_at > now()) as running
    from subscriptions sub
    where sub.status = 'active'
    group by sub.dietitian_id
  )
  select a.id, s.last_end,
    case when s.last_end is null or s.last_end <= now() then 0
         else ceil(extract(epoch from s.last_end - now()) / 86400)::int end,
    case when a.disabled then 'disabled'
         when s.last_end is null then 'none'
         when not coalesce(s.running, false) then 'expired'
         when s.last_end <= now() + interval '7 days' then 'expiring'
         else 'active' end
  from accounts a
  left join s on s.dietitian_id = a.id
  where a.role = 'dietitian'
$$;

-- ---- 7. search_foods: the caller's saved copy by join, not per row ---------
-- Same signature, rows and order as before (20261115130000_food_visibility).
-- The copy is unique per (owner, source) (idx_exchange_foods_copy), so the
-- join never repeats a food.
create or replace function public.search_foods(
  scope text default 'all', query text default '', by text default 'food',
  page int default 0, page_size int default 50
) returns table (
  id uuid, name text, household_measure text, grams numeric, exchanges jsonb,
  notes text, visibility text, hidden boolean, owner_id uuid, owner_name text,
  is_mine boolean, source_food_id uuid, saved_copy_id uuid, total bigint
)
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  me uuid := auth.uid();
  admin boolean := public.is_admin();
  q text := public.like_escape(public.fold_ar(query));
begin
  if not (public.is_active_dietitian() or admin) then
    raise exception 'not allowed' using errcode = '42501';
  end if;
  if scope not in ('public', 'mine', 'all') or by not in ('food', 'owner') then
    raise exception 'scope is public|mine|all, by is food|owner' using errcode = '22023';
  end if;
  page_size := least(greatest(coalesce(page_size, 50), 1), 100);
  page := greatest(coalesce(page, 0), 0);
  return query
  select f.id, f.name, f.household_measure, f.grams, f.exchanges, f.notes,
         f.visibility, f.hidden, f.owner_id,
         case when f.visibility = 'public' or f.owner_id = me then a.full_name end,
         f.owner_id = me, f.source_food_id,
         c.id,
         count(*) over ()
  from exchange_foods f
  left join accounts a on a.id = f.owner_id
  left join exchange_foods c on c.owner_id = me and c.source_food_id = f.id
  where (
      (scope in ('mine', 'all') and f.owner_id = me)
      or (scope in ('public', 'all') and f.visibility = 'public'
          and (not f.hidden or admin) and f.owner_id is distinct from me)
    )
    and (q = ''
         or (by = 'food' and public.fold_ar(f.name) like '%' || q || '%' escape '\')
         or (by = 'owner' and public.fold_ar(a.full_name) like '%' || q || '%' escape '\'))
  order by public.fold_ar(f.name), f.id
  offset page * page_size limit page_size;
end $$;
