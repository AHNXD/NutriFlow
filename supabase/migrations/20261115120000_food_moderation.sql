-- ============================================================================
-- Moderation of shared foods. An admin can hide any shared food (it stays
-- with its owner, out of everyone else's bank) or delete it. Step 5 makes
-- dietitians' own foods shareable (visibility); this column applies to
-- those too.
-- ============================================================================

alter table exchange_foods
  add column if not exists hidden boolean not null default false,
  add column if not exists hidden_at timestamptz,
  add column if not exists hidden_by uuid references accounts (id) on delete set null;

-- Only an admin changes `hidden`; owners keep editing everything else.
-- Not SECURITY DEFINER: current_user must be the caller's role.
create or replace function public.guard_food_moderation() returns trigger
language plpgsql set search_path = public as $$
begin
  if new.hidden is distinct from old.hidden then
    if not public.is_admin() and current_user not in ('postgres', 'service_role', 'supabase_admin') then
      raise exception 'only an admin can hide or unhide a food' using errcode = '42501';
    end if;
    new.hidden_at := case when new.hidden then now() end;
    new.hidden_by := case when new.hidden then auth.uid() end;
  end if;
  return new;
end $$;
drop trigger if exists trg_exchange_foods_moderation on exchange_foods;
create trigger trg_exchange_foods_moderation before update on exchange_foods
  for each row execute function public.guard_food_moderation();

drop policy if exists "exchange_foods_read" on exchange_foods;
create policy "exchange_foods_read" on exchange_foods for select using (
  public.is_admin()
  or public.owns(owner_id)
  or (public.is_active_dietitian() and public.is_admin_account(owner_id) and not hidden)
);
