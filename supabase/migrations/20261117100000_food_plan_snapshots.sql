-- ============================================================================
-- A plan keeps what it was written with, whatever happens later to the
-- bank row it came from; and the food bank accepts only what a plan can
-- hold.
-- ============================================================================

-- ---- 1. meal_food_items: the link back never blocks the snapshot --------
-- The row is a self-contained snapshot; food_id is only a link back.
-- Requiring that food to be visible (security review) made copy-day and
-- Undo fail as soon as the food's owner unshared it or an admin hid it,
-- and refused any edit of the item (reorder, portions). Now a link the
-- caller cannot see is dropped instead of the row: set on insert, or
-- changed on update, it must point at a food the caller sees (own, or
-- public and not hidden), else it is stored as null. An unchanged link
-- is kept. Not SECURITY DEFINER: the lookup runs under the caller's RLS.
create or replace function public.keep_visible_food_link() returns trigger
language plpgsql set search_path = public, pg_temp as $$
begin
  if new.food_id is null
     or (tg_op = 'UPDATE' and new.food_id is not distinct from old.food_id) then
    return new;
  end if;
  if not exists (select 1 from exchange_foods f where f.id = new.food_id) then
    new.food_id := null;
  end if;
  return new;
end $$;
drop trigger if exists trg_meal_food_items_link on meal_food_items;
create trigger trg_meal_food_items_link before insert or update of food_id on meal_food_items
  for each row execute function public.keep_visible_food_link();

drop policy if exists "meal_food_items_owner" on meal_food_items;
create policy "meal_food_items_owner" on meal_food_items for all
  using (public.owns_plan_day(plan_day_id))
  with check (public.owns_plan_day(plan_day_id));

-- ---- 2. recipes: deleting one copies it into the plans that use it -------
-- plan_meals.recipe_id is a link (on delete set null). Before the recipe
-- goes, every meal that links to it takes its name, ingredients, steps
-- and photo into its own custom_* columns, keeping whatever the
-- dietitian had already written there. The photo is copied only when it
-- passes the plan's own image rule (legacy links would block the delete).
-- SECURITY DEFINER: the plans are updated whoever's RLS view they are in.
create or replace function public.copy_recipe_into_plans() returns trigger
language plpgsql security definer set search_path = public, pg_temp as $$
begin
  update plan_meals m set
    custom_name = case when nullif(btrim(m.custom_name), '') is null then old.name else m.custom_name end,
    custom_ingredients = coalesce(m.custom_ingredients, old.ingredients),
    custom_steps = coalesce(m.custom_steps, old.steps),
    custom_image_url = coalesce(
      m.custom_image_url,
      case when public.is_storage_image_url(old.image_url) then old.image_url end
    )
  where m.recipe_id = old.id;
  return old;
end $$;
revoke all on function public.copy_recipe_into_plans() from public, anon, authenticated;
drop trigger if exists trg_recipes_copy_into_plans on recipes;
create trigger trg_recipes_copy_into_plans before delete on recipes
  for each row execute function public.copy_recipe_into_plans();

-- ---- 3. exchange_foods: a saved copy is not re-shared --------------------
-- A copy (source_food_id set) made public would put the source's content
-- back into everyone's search under the copier's name, past an admin's
-- hide and without its author. It stays private while its source exists
-- (the source's deletion clears source_food_id).
alter table exchange_foods drop constraint if exists exchange_foods_copy_private;
alter table exchange_foods add constraint exchange_foods_copy_private
  check (source_food_id is null or visibility = 'private') not valid;

-- ---- 4. exchange_foods: only what a plan's snapshot accepts --------------
-- The same rules meal_food_items enforces, so a food that saves can be
-- added to a plan. NOT VALID: rows written before keep working; new and
-- edited rows follow the rule. (numeric 'NaN' compares above every
-- number, so it is excluded by name.)
alter table exchange_foods drop constraint if exists exchange_foods_name_length;
alter table exchange_foods add constraint exchange_foods_name_length
  check (length(btrim(name)) between 1 and 200) not valid;
alter table exchange_foods drop constraint if exists exchange_foods_grams_valid;
alter table exchange_foods add constraint exchange_foods_grams_valid
  check (grams is null or (grams >= 0 and grams <> 'NaN'::numeric)) not valid;
alter table exchange_foods drop constraint if exists exchange_foods_exchanges_array;
alter table exchange_foods add constraint exchange_foods_exchanges_array
  check (jsonb_typeof(exchanges) = 'array') not valid;

-- ---- 5. search_foods: filter by exchange group on the server -------------
-- The food bank's group chips filtered only the pages loaded so far, so
-- "no fat foods" could show while dozens sat on later pages. The group is
-- now part of the search. Same rows and order as 20261116100000_list_pages;
-- food_group (milk|vegetable|fruit|starch|meat|fat, default none) keeps
-- foods with an exchange of that group. Old signature dropped so a call
-- without food_group is not ambiguous.
drop function if exists public.search_foods(text, text, text, int, int);
create or replace function public.search_foods(
  scope text default 'all', query text default '', by text default 'food',
  page int default 0, page_size int default 50, food_group text default null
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
  if food_group is not null
     and food_group not in ('milk', 'vegetable', 'fruit', 'starch', 'meat', 'fat') then
    raise exception 'food_group is milk|vegetable|fruit|starch|meat|fat' using errcode = '22023';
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
    and (food_group is null
         or f.exchanges @> jsonb_build_array(jsonb_build_object('group', food_group)))
  order by public.fold_ar(f.name), f.id
  offset page * page_size limit page_size;
end $$;
revoke all on function public.search_foods(text, text, text, int, int, text) from public, anon;
grant execute on function public.search_foods(text, text, text, int, int, text) to authenticated;
