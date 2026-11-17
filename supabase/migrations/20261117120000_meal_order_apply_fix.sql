-- ============================================================================
-- "Apply this order to all days" matched a source block to the target's
-- block of the same type and rank, but ranked the target's blocks again on
-- every step, after earlier steps had already moved some of them. When a
-- day's snacks sat earlier than the source's, one snack was placed twice
-- (and renamed) and another never, so the day kept a wrong order.
--
-- Now each source block takes the first target block of its type that is
-- not placed yet, in the target's original order (unplaced blocks are
-- never moved before they are matched), and every block of the target is
-- renumbered 0..n-1: matched ones in the source's order, the rest after,
-- in their own order. Nothing is deleted.
-- ============================================================================

create or replace function public.apply_meal_order_to_all_days(day uuid) returns int
language plpgsql as $$
declare
  plan uuid;
  target uuid;
  n int := 0;
  src record;
  match uuid;
  placed uuid[];
begin
  if not public.owns_plan_day(day) then
    raise exception 'not found' using errcode = 'P0002';
  end if;
  select plan_id into plan from plan_days where id = day;
  for target in select id from plan_days where plan_id = plan and id <> day loop
    placed := '{}';
    for src in
      select b.meal_type, b.title
      from day_meals b where b.plan_day_id = day order by b.position, b.created_at, b.id
    loop
      select x.id into match
      from day_meals x
      where x.plan_day_id = target and x.meal_type = src.meal_type and not (x.id = any (placed))
      order by x.position, x.created_at, x.id
      limit 1;
      if match is null then
        insert into day_meals (plan_day_id, meal_type, title)
        values (target, src.meal_type, src.title) returning id into match;
      else
        update day_meals set title = src.title where id = match;
      end if;
      placed := placed || match;
    end loop;
    update day_meals b set position = o.ord
    from (
      select p.id, p.ord - 1 as ord
      from unnest(placed) with ordinality as p(id, ord)
      union all
      select x.id, cardinality(placed) + row_number() over (order by x.position, x.created_at, x.id) - 1
      from day_meals x where x.plan_day_id = target and not (x.id = any (placed))
    ) o where b.id = o.id;
    n := n + 1;
  end loop;
  return n;
end $$;

revoke all on function public.apply_meal_order_to_all_days(uuid) from public, anon;
grant execute on function public.apply_meal_order_to_all_days(uuid) to authenticated;
