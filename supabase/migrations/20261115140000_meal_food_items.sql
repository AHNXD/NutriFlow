-- ============================================================================
-- Foods in a plan's meals. Each item keeps its own snapshot of the food
-- (name, measure, grams, exchanges and the nutrition computed when it was
-- added), so editing, hiding or deleting the food in any bank never
-- changes a plan already written. food_id is only a link back.
-- ============================================================================

create table if not exists meal_food_items (
  id uuid primary key default gen_random_uuid(),
  plan_day_id uuid not null references plan_days (id) on delete cascade,
  meal_type text not null check (meal_type in ('breakfast', 'lunch', 'dinner', 'salad', 'snack')),
  sort_order int not null default 0,
  food_id uuid references exchange_foods (id) on delete set null,
  name text not null check (length(btrim(name)) between 1 and 200),
  household_measure text,
  grams numeric check (grams is null or grams >= 0),
  portions numeric not null default 1 check (portions > 0 and portions <= 100),
  exchanges jsonb not null default '[]'::jsonb check (jsonb_typeof(exchanges) = 'array'),
  kcal numeric check (kcal is null or kcal >= 0),
  protein_g numeric check (protein_g is null or protein_g >= 0),
  carb_g numeric check (carb_g is null or carb_g >= 0),
  fat_g numeric check (fat_g is null or fat_g >= 0),
  created_at timestamptz default now()
);
create index if not exists idx_meal_food_items_day on meal_food_items (plan_day_id, meal_type, sort_order);

alter table meal_food_items enable row level security;
drop policy if exists "meal_food_items_owner" on meal_food_items;
create policy "meal_food_items_owner" on meal_food_items for all
  using (public.owns_plan_day(plan_day_id))
  with check (public.owns_plan_day(plan_day_id));
