-- ============================================================================
-- A day is an ordered list of meals. Each block has a type (breakfast,
-- lunch, dinner, salad, snack), an optional name (snacks can be renamed)
-- and a position; a day may hold any number of snacks, anywhere. Dishes
-- (plan_meals) and bank foods (meal_food_items) belong to a block.
--
-- Existing plans: every day gets the five blocks the builder always showed,
-- in the old order (breakfast, lunch, dinner, salad, snack), and each dish
-- and food joins the block of its type. Nothing is changed or dropped.
-- Clients that still write meal_type only (the legacy screens) keep
-- working: a row without a block joins the first block of its type.
-- ============================================================================

create table if not exists day_meals (
  id uuid primary key default gen_random_uuid(),
  plan_day_id uuid not null references plan_days (id) on delete cascade,
  meal_type text not null check (meal_type in ('breakfast', 'lunch', 'dinner', 'salad', 'snack')),
  title text check (title is null or length(btrim(title)) between 1 and 60),
  position int not null default 0,
  created_at timestamptz default now()
);
create index if not exists idx_day_meals_day on day_meals (plan_day_id, position);

alter table day_meals enable row level security;
drop policy if exists "day_meals_owner" on day_meals;
create policy "day_meals_owner" on day_meals for all
  using (public.owns_plan_day(plan_day_id))
  with check (public.owns_plan_day(plan_day_id));

alter table plan_meals
  add column if not exists day_meal_id uuid references day_meals (id) on delete cascade;
alter table meal_food_items
  add column if not exists day_meal_id uuid references day_meals (id) on delete cascade;
create index if not exists idx_plan_meals_block on plan_meals (day_meal_id);
create index if not exists idx_meal_food_items_block on meal_food_items (day_meal_id);

-- The five default blocks for a day that has none.
create or replace function public.seed_day_meals(day uuid) returns void
language sql as $$
  insert into day_meals (plan_day_id, meal_type, position)
  select day, t.meal_type, t.position
  from (values ('breakfast', 0), ('lunch', 1), ('dinner', 2), ('salad', 3), ('snack', 4))
       as t(meal_type, position)
  where not exists (select 1 from day_meals where plan_day_id = day)
$$;

-- ------------------------------------------- existing plans (no loss)
select public.seed_day_meals(d.id) from plan_days d;

update plan_meals m set day_meal_id = b.id
from day_meals b
where m.day_meal_id is null and b.plan_day_id = m.plan_day_id and b.meal_type = m.meal_type;

update meal_food_items f set day_meal_id = b.id
from day_meals b
where f.day_meal_id is null and b.plan_day_id = f.plan_day_id and b.meal_type = f.meal_type;

-- ----------------------------------------------------------- triggers
create or replace function public.plan_days_seed_meals() returns trigger
language plpgsql as $$
begin
  perform public.seed_day_meals(new.id);
  return new;
end $$;
drop trigger if exists trg_plan_days_seed_meals on plan_days;
create trigger trg_plan_days_seed_meals after insert on plan_days
  for each row execute function public.plan_days_seed_meals();

-- A dish or food row: its block decides its day and type; without a block
-- it joins the first block of its type (created at the end if missing).
create or replace function public.attach_to_day_meal() returns trigger
language plpgsql as $$
declare b day_meals%rowtype;
begin
  if new.day_meal_id is not null then
    select * into b from day_meals where id = new.day_meal_id;
    if not found or b.plan_day_id <> new.plan_day_id then
      raise exception 'the meal block belongs to another day' using errcode = '23503';
    end if;
    new.meal_type := b.meal_type;
    return new;
  end if;
  select * into b from day_meals
  where plan_day_id = new.plan_day_id and meal_type = new.meal_type
  order by position limit 1;
  if not found then
    insert into day_meals (plan_day_id, meal_type, position)
    values (new.plan_day_id, new.meal_type,
            coalesce((select max(position) + 1 from day_meals where plan_day_id = new.plan_day_id), 0))
    returning * into b;
  end if;
  new.day_meal_id := b.id;
  return new;
end $$;
drop trigger if exists trg_plan_meals_block on plan_meals;
create trigger trg_plan_meals_block before insert or update of day_meal_id, meal_type, plan_day_id on plan_meals
  for each row execute function public.attach_to_day_meal();
drop trigger if exists trg_meal_food_items_block on meal_food_items;
create trigger trg_meal_food_items_block before insert or update of day_meal_id, meal_type, plan_day_id on meal_food_items
  for each row execute function public.attach_to_day_meal();

-- A block's type is fixed once dishes are in it (rename instead).
create or replace function public.day_meals_keep_type() returns trigger
language plpgsql as $$
begin
  if new.plan_day_id <> old.plan_day_id then
    raise exception 'a meal block stays on its day' using errcode = '42501';
  end if;
  if new.meal_type <> old.meal_type then
    update plan_meals set meal_type = new.meal_type where day_meal_id = new.id;
    update meal_food_items set meal_type = new.meal_type where day_meal_id = new.id;
  end if;
  return null;
end $$;
-- AFTER: the rows it touches re-read this block with its new type.
drop trigger if exists trg_day_meals_keep_type on day_meals;
create trigger trg_day_meals_keep_type after update on day_meals
  for each row execute function public.day_meals_keep_type();

-- --------------------------------------------------------------- RPCs

-- Saves a day's order in one call: [ids] in their new order. Every block
-- of the day must be listed, once.
create or replace function public.set_day_meal_order(day uuid, ids uuid[]) returns void
language plpgsql as $$
begin
  if not public.owns_plan_day(day) then
    raise exception 'not found' using errcode = 'P0002';
  end if;
  if (select count(*) from day_meals where plan_day_id = day) <> coalesce(array_length(ids, 1), 0)
     or exists (select 1 from unnest(ids) i where not exists (
          select 1 from day_meals b where b.id = i and b.plan_day_id = day))
     or (select count(distinct i) from unnest(ids) i) <> coalesce(array_length(ids, 1), 0) then
    raise exception 'list every block of the day once' using errcode = '22023';
  end if;
  update day_meals b set position = o.ord - 1
  from unnest(ids) with ordinality as o(id, ord)
  where b.id = o.id;
end $$;

-- Gives every other day of the plan this day's order (and snack names).
-- Blocks are matched by type and by their rank among blocks of that type
-- (the 2nd snack to the 2nd snack); a day missing a block gets an empty
-- one; blocks a day has beyond this day's go after, in their own order.
-- Nothing is deleted.
create or replace function public.apply_meal_order_to_all_days(day uuid) returns int
language plpgsql as $$
declare
  plan uuid;
  target uuid;
  n int := 0;
  src record;
  match uuid;
  placed uuid[];
  next_pos int;
begin
  if not public.owns_plan_day(day) then
    raise exception 'not found' using errcode = 'P0002';
  end if;
  select plan_id into plan from plan_days where id = day;
  for target in select id from plan_days where plan_id = plan and id <> day loop
    placed := '{}';
    for src in
      select b.meal_type, b.title, b.position,
             row_number() over (partition by b.meal_type order by b.position) as rank
      from day_meals b where b.plan_day_id = day order by b.position
    loop
      select t.id into match from (
        select x.id, row_number() over (order by x.position) as rank
        from day_meals x where x.plan_day_id = target and x.meal_type = src.meal_type
      ) t where t.rank = src.rank;
      if match is null then
        insert into day_meals (plan_day_id, meal_type, title, position)
        values (target, src.meal_type, src.title, src.position) returning id into match;
      else
        update day_meals set position = src.position, title = src.title where id = match;
      end if;
      placed := placed || match;
    end loop;
    select coalesce(max(position), -1) + 1 into next_pos
    from day_meals where plan_day_id = target and id = any (placed);
    update day_meals b set position = next_pos + o.rn
    from (
      select x.id, row_number() over (order by x.position) - 1 as rn
      from day_meals x where x.plan_day_id = target and not (x.id = any (placed))
    ) o where b.id = o.id;
    n := n + 1;
  end loop;
  return n;
end $$;

revoke all on function public.set_day_meal_order(uuid, uuid[]) from public, anon;
revoke all on function public.apply_meal_order_to_all_days(uuid) from public, anon;
grant execute on function public.set_day_meal_order(uuid, uuid[]) to authenticated;
grant execute on function public.apply_meal_order_to_all_days(uuid) to authenticated;
