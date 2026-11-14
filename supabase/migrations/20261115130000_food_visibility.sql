-- ============================================================================
-- Food bank visibility. Every food has an owner and is PUBLIC (in every
-- dietitian's search, with its owner's name) or PRIVATE (owner only).
-- The owner chooses on add and may change it; only the owner or an admin
-- edits or deletes (an admin: public foods only — private foods are not
-- theirs to see). "Save to my bank" makes a private copy that remembers
-- its source; saving twice returns the same copy.
-- ============================================================================

alter table exchange_foods
  add column if not exists visibility text not null default 'private'
    check (visibility in ('public', 'private')),
  add column if not exists source_food_id uuid references exchange_foods (id) on delete set null;

-- Existing foods: the shared bank (admin-owned, or not yet assigned —
-- assign_existing_data gives those to the admin) becomes public.
update exchange_foods set visibility = 'public'
where owner_id is null or public.is_admin_account(owner_id);

create unique index if not exists idx_exchange_foods_copy
  on exchange_foods (owner_id, source_food_id) where source_food_id is not null;
create index if not exists idx_exchange_foods_public
  on exchange_foods (visibility) where visibility = 'public' and not hidden;

-- Arabic-insensitive matching: no diacritics or tatweel, one alef, ya for
-- alef maqsura, ha for ta marbuta, case-folded Latin.
create or replace function public.fold_ar(s text) returns text
language sql immutable parallel safe as $$
  select lower(translate(
    regexp_replace(coalesce(s, ''), '[ًٌٍَُِّْٰـ]', '', 'g'),
    'أإآٱىة', 'اااايه'))
$$;

create or replace function public.like_escape(s text) returns text
language sql immutable parallel safe as $$
  select replace(replace(replace(coalesce(s, ''), '\', '\\'), '%', '\%'), '_', '\_')
$$;

-- ------------------------------------------------------------- RLS
drop policy if exists "exchange_foods_read" on exchange_foods;
create policy "exchange_foods_read" on exchange_foods for select using (
  public.owns(owner_id)
  or (public.is_active_dietitian() and visibility = 'public' and not hidden)
  or (public.is_admin() and (visibility = 'public' or owner_id = auth.uid()))
);
drop policy if exists "exchange_foods_write" on exchange_foods;
drop policy if exists "exchange_foods_insert" on exchange_foods;
drop policy if exists "exchange_foods_update" on exchange_foods;
drop policy if exists "exchange_foods_delete" on exchange_foods;
create policy "exchange_foods_insert" on exchange_foods for insert
  with check (public.owns(owner_id) or (public.is_admin() and owner_id = auth.uid()));
create policy "exchange_foods_update" on exchange_foods for update
  using (public.owns(owner_id) or (public.is_admin() and (visibility = 'public' or owner_id = auth.uid())))
  with check (public.owns(owner_id) or public.is_admin());
create policy "exchange_foods_delete" on exchange_foods for delete
  using (public.owns(owner_id) or (public.is_admin() and (visibility = 'public' or owner_id = auth.uid())));

-- Owner and visibility belong to the owner: nobody moves a food to
-- another account, and only the owner shares or unshares it. (Not
-- SECURITY DEFINER: current_user is the caller's role.)
create or replace function public.guard_food_owner() returns trigger
language plpgsql set search_path = public as $$
begin
  if current_user in ('postgres', 'service_role', 'supabase_admin') then
    return new;
  end if;
  if new.owner_id is distinct from old.owner_id then
    raise exception 'a food keeps its owner' using errcode = '42501';
  end if;
  if new.visibility is distinct from old.visibility and old.owner_id is distinct from auth.uid() then
    raise exception 'only the owner shares or unshares a food' using errcode = '42501';
  end if;
  if new.source_food_id is distinct from old.source_food_id then
    raise exception 'source_food_id is set by save_food_to_my_bank' using errcode = '42501';
  end if;
  return new;
end $$;
drop trigger if exists trg_exchange_foods_owner on exchange_foods;
create trigger trg_exchange_foods_owner before update on exchange_foods
  for each row execute function public.guard_food_owner();

-- ------------------------------------------------------------- RPCs

-- Search the bank. scope: public | mine | all. by: food (its name) or
-- owner (the dietitian's name). Paged; `total` is the full count.
-- Public rows carry the owner's name; `saved_copy_id` is the caller's
-- copy of it, if any (the "saved" state).
create or replace function public.search_foods(
  scope text default 'all', query text default '', by text default 'food',
  page int default 0, page_size int default 50
) returns table (
  id uuid, name text, household_measure text, grams numeric, exchanges jsonb,
  notes text, visibility text, hidden boolean, owner_id uuid, owner_name text,
  is_mine boolean, source_food_id uuid, saved_copy_id uuid, total bigint
)
language plpgsql stable security definer set search_path = public as $$
declare
  me uuid := auth.uid();
  admin boolean := public.is_admin();
  q text := public.like_escape(public.fold_ar(btrim(coalesce(query, ''))));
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
         (select c.id from exchange_foods c where c.owner_id = me and c.source_food_id = f.id),
         count(*) over ()
  from exchange_foods f
  left join accounts a on a.id = f.owner_id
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

-- A private copy of a public food in the caller's bank. Saving the same
-- food again returns the existing copy; saving one's own food returns it.
create or replace function public.save_food_to_my_bank(food uuid) returns uuid
language plpgsql security definer set search_path = public as $$
declare
  me uuid := auth.uid();
  src exchange_foods%rowtype;
  copy_id uuid;
begin
  if not public.is_active_dietitian() then
    raise exception 'not allowed' using errcode = '42501';
  end if;
  select * into src from exchange_foods where id = food;
  if not found or (src.owner_id is distinct from me and (src.visibility <> 'public' or src.hidden)) then
    raise exception 'food not found' using errcode = 'P0002';
  end if;
  if src.owner_id = me then
    return src.id;
  end if;
  insert into exchange_foods (name, household_measure, grams, exchanges, notes,
                              owner_id, visibility, source_food_id)
  values (src.name, src.household_measure, src.grams, src.exchanges, src.notes,
          me, 'private', src.id)
  on conflict (owner_id, source_food_id) where source_food_id is not null do nothing
  returning id into copy_id;
  if copy_id is null then
    select id into copy_id from exchange_foods where owner_id = me and source_food_id = src.id;
  end if;
  return copy_id;
end $$;

revoke all on function public.search_foods(text, text, text, int, int) from public, anon;
revoke all on function public.save_food_to_my_bank(uuid) from public, anon;
grant execute on function public.search_foods(text, text, text, int, int) to authenticated;
grant execute on function public.save_food_to_my_bank(uuid) to authenticated;
