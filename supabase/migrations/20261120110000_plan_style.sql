-- ============================================================================
-- Plan style, and portions of a food group.
--
-- There is one plan system: a plan's days hold ordered meal blocks
-- (day_meals), and a block holds two kinds of item: dishes (plan_meals, a
-- bank recipe or a hand-written dish) and portions (meal_food_items, a
-- self-contained snapshot of an exchange-bank food). This migration adds:
--
--   * plans.plan_style ('recipes' | 'portions' | 'mixed'), chosen when the
--     plan is created. It sets the builder's default item type and how the
--     PDF lays a day out. It never limits what a plan may hold. Existing
--     plans get the style their content already has:
--       portions and no dishes ......... 'portions'
--       dishes and portions ............ 'mixed'
--       dishes only, or nothing yet .... 'recipes' (today's PDF, unchanged)
--     Only rows without a style are filled in, so running this file again
--     never overwrites a style the dietitian chose. updated_at is left as
--     it was (the backfill is not an edit).
--
--     Dishes and portions now share one order inside a block (the app and
--     the PDF list a block's items by sort_order, a dish first on a tie).
--     Before, each kind was numbered on its own from 0 and a block listed
--     its dishes, then its portions. So in each block of a plan marked
--     'mixed' here that holds both kinds with overlapping numbers, the
--     portions move after the last dish (sort_order + last dish + 1): the
--     block reads exactly as it did. Only sort_order changes, and only
--     there; every other item row is left as it was.
--
--   * A portion of a food group with no specific food ("2 starch
--     exchanges"): meal_food_items.exchange_group is set (the same values
--     as the app's ExchangeGroup.value and search_foods' group filter),
--     food_id is null and name may be null. The app writes
--     portions = the count and exchanges = [{"group": g, "count": portions}],
--     so every totals path reads it like a food. The group's label is never
--     stored in name: the app and the PDF print it in their own language.
--     An optional note (<= 200 characters) carries examples ("bread, rice
--     or toast").
--
-- No other existing item row changes.
-- ============================================================================

-- ---- 1. plans.plan_style ---------------------------------------------------
alter table public.plans add column if not exists plan_style text;

-- The backfill and the renumbering are UPDATEs, and an UPDATE re-checks
-- every CHECK on the row, including the NOT VALID ones that let older rows
-- keep a value over a later limit (20261119110000_input_limits: the plan
-- length rule, the size rules). Such a row would fail the whole migration.
-- So those constraints are lifted for the update and put back exactly as
-- they were (pg_get_constraintdef keeps NOT VALID). The updated_at trigger
-- is off for it too. No other trigger fires: none watches sort_order.
do $$
declare
  r record;
  tbls text[] := '{}';
  names text[] := '{}';
  defs text[] := '{}';
  mixed uuid[];
  i int;
begin
  if not exists (select 1 from public.plans where plan_style is null) then
    return;
  end if;

  for r in
    select conrelid::regclass::text as tbl, conname::text as conname, pg_get_constraintdef(oid) as def
    from pg_constraint
    where conrelid in ('public.plans'::regclass, 'public.meal_food_items'::regclass)
      and contype = 'c' and not convalidated
  loop
    tbls := tbls || r.tbl;
    names := names || r.conname;
    defs := defs || r.def;
    execute format('alter table %s drop constraint %I', r.tbl, r.conname);
  end loop;

  alter table public.plans disable trigger trg_plans_updated_at;

  with content as (
    select p.id,
      exists (select 1 from public.plan_meals m join public.plan_days d on d.id = m.plan_day_id
              where d.plan_id = p.id) as has_dishes,
      exists (select 1 from public.meal_food_items f join public.plan_days d on d.id = f.plan_day_id
              where d.plan_id = p.id) as has_portions
    from public.plans p
    where p.plan_style is null
  )
  , styled as (
    update public.plans p
    set plan_style = case
      when c.has_portions and c.has_dishes then 'mixed'
      when c.has_portions then 'portions'
      else 'recipes'
    end
    from content c
    where c.id = p.id and p.plan_style is null
    returning p.id, p.plan_style
  )
  select coalesce(array_agg(id), '{}') into mixed from styled where plan_style = 'mixed';

  alter table public.plans enable trigger trg_plans_updated_at;

  -- Blocks of those plans whose first portion is not after their last dish.
  with blocks as (
    select m.day_meal_id, max(m.sort_order) as last_dish
    from public.plan_meals m
    join public.plan_days d on d.id = m.plan_day_id
    where d.plan_id = any(mixed) and m.day_meal_id is not null
    group by m.day_meal_id
  )
  update public.meal_food_items f
  set sort_order = f.sort_order + b.last_dish + 1
  from blocks b
  where f.day_meal_id = b.day_meal_id
    and exists (
      select 1 from public.meal_food_items g
      where g.day_meal_id = b.day_meal_id and g.sort_order <= b.last_dish
    );

  for i in 1 .. coalesce(array_length(names, 1), 0) loop
    execute format('alter table %s add constraint %I %s', tbls[i], names[i], defs[i]);
  end loop;
end $$;

alter table public.plans alter column plan_style set default 'recipes';
alter table public.plans alter column plan_style set not null;
alter table public.plans drop constraint if exists plans_plan_style_valid;
alter table public.plans add constraint plans_plan_style_valid
  check (plan_style in ('recipes', 'portions', 'mixed'));

-- ---- 2. Portions of a food group -------------------------------------------
alter table public.meal_food_items add column if not exists exchange_group text;
alter table public.meal_food_items add column if not exists note text;

alter table public.meal_food_items drop constraint if exists meal_food_items_exchange_group_valid;
alter table public.meal_food_items add constraint meal_food_items_exchange_group_valid
  check (exchange_group in ('milk', 'vegetable', 'fruit', 'starch', 'meat', 'fat'));

-- A food keeps its name; a group portion may go without one. The existing
-- length check (1..200 after trimming) still applies whenever a name is set.
alter table public.meal_food_items alter column name drop not null;
alter table public.meal_food_items drop constraint if exists meal_food_items_name_or_group;
alter table public.meal_food_items add constraint meal_food_items_name_or_group
  check (name is not null or exchange_group is not null);

-- The note's size rule, written as 20261119110000_input_limits.sql writes
-- them (same name pattern, so a later sweep finds it).
alter table public.meal_food_items drop constraint if exists meal_food_items_note_size;
alter table public.meal_food_items add constraint meal_food_items_note_size
  check (length(note) <= 200) not valid;
alter table public.meal_food_items validate constraint meal_food_items_note_size;
