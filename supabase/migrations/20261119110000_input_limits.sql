-- ============================================================================
-- Bounds on what one account can store, so no single row or plan can be
-- made large enough to stall the shared PDF service (or fill the
-- database): every free-text, list and JSON column gets a length limit,
-- and the rows that hang off a plan or a day get a count limit.
--
-- The numbers are far above what the app writes (a name is a line, a note
-- a few paragraphs, a day a handful of meals) and below what would take
-- the renderer minutes. The PDF service applies the same numbers before
-- rendering (NutriFlow-backend/app/plan_limits.py), for rows written
-- before this migration.
--
--   names, items, doses, timings ..................... 200 characters
--   food-list item ..................................... 300
--   notes, tips, messages, closing text .............. 4000
--   steps / ingredients (array or JSON, as text) .... 32000
--   theme, layout ids .................................. 40
--   plan_days.day_number ........................... 1..31  (=> 31 days a plan)
--   per day: 40 dishes (plan_meals), 60 foods (meal_food_items),
--            40 meal blocks (day_meals)
--   per plan: 50 drinks, 50 supplements, 300 allowed/forbidden items
--
-- Length checks are added NOT VALID, then validated where every stored row
-- already fits; a table holding an older, longer row keeps it (a NOTICE
-- says which), and new and edited rows must follow the rule. Count limits
-- apply to rows added or moved from now on.
-- ============================================================================

-- ---- 1. Lengths -------------------------------------------------------------
do $$
declare
  r record;
  con text;
begin
  for r in
    select * from (values
      ('plans', 'patient_name', 'length(patient_name) <= 200'),
      ('plans', 'dietitian_name', 'length(dietitian_name) <= 200'),
      ('plans', 'general_notes', 'length(general_notes) <= 4000'),
      ('plans', 'fasting_notes', 'length(fasting_notes) <= 4000'),
      ('plans', 'closing_message', 'length(closing_message) <= 4000'),
      ('plans', 'theme', 'length(theme) <= 40'),
      ('plans', 'pdf_layout', 'length(pdf_layout) <= 40'),
      ('plan_days', 'motivational_text', 'length(motivational_text) <= 4000'),
      ('plan_days', 'day_number', 'day_number between 1 and 31'),
      ('plan_meals', 'custom_name', 'length(custom_name) <= 200'),
      ('plan_meals', 'custom_ingredients', 'length(custom_ingredients::text) <= 32000'),
      ('plan_meals', 'custom_steps', 'length(custom_steps::text) <= 32000'),
      ('plan_supplements', 'dose', 'length(dose) <= 200'),
      ('plan_supplements', 'timing', 'length(timing) <= 200'),
      ('plan_supplements', 'notes', 'length(notes) <= 4000'),
      ('recipes', 'name', 'length(name) <= 200'),
      ('recipes', 'tip', 'length(tip) <= 4000'),
      ('recipes', 'ingredients', 'length(ingredients::text) <= 32000'),
      ('recipes', 'steps', 'length(steps::text) <= 32000'),
      ('recipes', 'tags', 'length(tags::text) <= 2000'),
      ('helper_drinks', 'name', 'length(name) <= 200'),
      ('helper_drinks', 'timing', 'length(timing) <= 200'),
      ('helper_drinks', 'ingredients', 'length(ingredients::text) <= 32000'),
      ('helper_drinks', 'steps', 'length(steps::text) <= 32000'),
      ('supplements', 'name', 'length(name) <= 200'),
      ('supplements', 'default_dose', 'length(default_dose) <= 200'),
      ('supplements', 'default_timing', 'length(default_timing) <= 200'),
      ('supplements', 'default_notes', 'length(default_notes) <= 4000'),
      ('tips', 'text', 'length(text) <= 4000'),
      ('tips', 'category', 'length(category) <= 200'),
      ('motivational_messages', 'text', 'length(text) <= 4000'),
      ('food_lists', 'item', 'length(item) <= 300'),
      ('food_lists', 'category', 'length(category) <= 200'),
      ('dietitian_profile', 'name', 'length(name) <= 200'),
      ('exchange_foods', 'household_measure', 'length(household_measure) <= 200'),
      ('exchange_foods', 'notes', 'length(notes) <= 4000'),
      ('exchange_foods', 'exchanges', 'length(exchanges::text) <= 4000'),
      ('meal_food_items', 'household_measure', 'length(household_measure) <= 200'),
      ('meal_food_items', 'exchanges', 'length(exchanges::text) <= 4000'),
      ('packages', 'features', 'length(features::text) <= 4000')
    ) as v(tbl, col, rule)
  loop
    con := r.tbl || '_' || r.col || '_size';
    execute format('alter table public.%I drop constraint if exists %I', r.tbl, con);
    execute format('alter table public.%I add constraint %I check (%s) not valid', r.tbl, con, r.rule);
    begin
      execute format('alter table public.%I validate constraint %I', r.tbl, con);
    exception when check_violation then
      raise notice '%.% keeps older rows over its limit; new and edited rows must follow it', r.tbl, r.col;
    end;
  end loop;
end $$;

-- ---- 2. Rows per day and per plan -----------------------------------------
-- AFTER the row is written, so the count includes it (and every row an
-- earlier trigger placed). The advisory lock serialises writers of the same
-- day or plan: two sessions adding the last allowed row at once cannot both
-- pass. SECURITY DEFINER so the count sees every row of that day, whatever
-- the caller's row-level security lets them read.
create or replace function public.cap_rows_per_parent() returns trigger
language plpgsql security definer set search_path = public, pg_temp as $$
declare
  parent_col text := tg_argv[0];
  max_rows int := tg_argv[1]::int;
  parent uuid;
  n int;
begin
  execute format('select ($1).%I', parent_col) into parent using new;
  if parent is null then
    return null;
  end if;
  perform pg_advisory_xact_lock(hashtextextended('cap:' || tg_table_name || ':' || parent::text, 0));
  execute format('select count(*) from public.%I where %I = $1', tg_table_name, parent_col) into n using parent;
  if n > max_rows then
    raise exception '% allows at most % rows per %', tg_table_name, max_rows, parent_col
      using errcode = '23514';
  end if;
  return null;
end $$;
revoke execute on function public.cap_rows_per_parent() from public, anon, authenticated;

do $$
declare
  r record;
begin
  for r in
    select * from (values
      ('plan_meals', 'plan_day_id', 40),
      ('meal_food_items', 'plan_day_id', 60),
      ('day_meals', 'plan_day_id', 40),
      ('plan_drinks', 'plan_id', 50),
      ('plan_supplements', 'plan_id', 50),
      ('plan_food_lists', 'plan_id', 300)
    ) as v(tbl, col, max_rows)
  loop
    execute format('drop trigger if exists %I on public.%I', 'trg_' || r.tbl || '_cap', r.tbl);
    execute format(
      'create trigger %I after insert or update of %I on public.%I for each row '
      'execute function public.cap_rows_per_parent(%L, %L)',
      'trg_' || r.tbl || '_cap', r.col, r.tbl, r.col, r.max_rows::text);
  end loop;
end $$;
