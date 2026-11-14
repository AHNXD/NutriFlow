-- ============================================================================
-- Follow-up to day_meals: a client that changes only a row's meal_type
-- (the legacy screens move a dish that way) moves it to the first block
-- of the new type, instead of being snapped back to its old block.
-- ============================================================================

create or replace function public.attach_to_day_meal() returns trigger
language plpgsql as $$
declare b day_meals%rowtype;
begin
  if tg_op = 'UPDATE'
     and new.meal_type is distinct from old.meal_type
     and new.day_meal_id is not distinct from old.day_meal_id then
    new.day_meal_id := null; -- type changed alone: re-attach below
  end if;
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
