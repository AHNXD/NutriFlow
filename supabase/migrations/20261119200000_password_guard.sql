-- ============================================================================
-- Passwords change through the NutriFlow service only.
--
-- The service checks the current password and its own rules before it sets
-- a new one (POST /account/password), and the admin routes set temporary
-- passwords. Supabase Auth would also take a new password straight from
-- any signed-in user (PUT /auth/v1/user), so a stolen access token alone
-- could set a password and lock the owner out. This guard refuses that.
--
-- How the service gets through: just before it asks Auth's admin API to
-- set a password, it issues a ticket for that user (allow_password_change,
-- service role only, valid 30 seconds). The trigger below lets a change of
-- auth.users.encrypted_password through only with a fresh ticket, and uses
-- the ticket up. Auth runs as its own database role (supabase_auth_admin)
-- for the admin API and for /user alike, so the ticket is what tells them
-- apart.
--
-- What it leaves alone:
--   * every update that does not change the hash (sign-in, refresh, email
--     confirmation, bans, metadata): the trigger does not even fire;
--   * new users (create, sign-up) are INSERTs;
--   * clearing a password (Auth's soft delete) cannot let anyone in;
--   * Auth re-hashing the SAME password at sign-in (a bcrypt cost other
--     than its default 10, or hash encryption at rest): that change is
--     dropped silently — the stored hash still signs the user in — rather
--     than failing the sign-in.
-- Refused, by design: password recovery, invite and "set password" links
-- and any /user password change. The app uses none of them; an admin
-- reset (POST /admin/dietitians/{id}/reset-password) replaces them.
-- ============================================================================

create table if not exists public.password_change_tickets (
  user_id uuid primary key references auth.users (id) on delete cascade,
  expires_at timestamptz not null
);
alter table public.password_change_tickets enable row level security;
-- No policies and no grants: reached only through the functions below.
revoke all on public.password_change_tickets from public, anon, authenticated, service_role;

-- Issued by the service right before it sets [uid]'s password.
create or replace function public.allow_password_change(uid uuid) returns void
language plpgsql security definer set search_path = public, pg_temp as $$
begin
  delete from public.password_change_tickets where expires_at <= clock_timestamp();
  insert into public.password_change_tickets (user_id, expires_at)
  values (uid, clock_timestamp() + interval '30 seconds')
  on conflict (user_id) do update set expires_at = excluded.expires_at;
end $$;

-- Withdrawn by the service when Auth did not set the password after all.
create or replace function public.cancel_password_change(uid uuid) returns void
language plpgsql security definer set search_path = public, pg_temp as $$
begin
  delete from public.password_change_tickets where user_id = uid;
end $$;

revoke all on function public.allow_password_change(uuid) from public, anon, authenticated;
revoke all on function public.cancel_password_change(uuid) from public, anon, authenticated;
grant execute on function public.allow_password_change(uuid) to service_role;
grant execute on function public.cancel_password_change(uuid) to service_role;

-- A plain bcrypt hash at Auth's default cost: Auth never re-hashes one of
-- these at sign-in, so a change away from it is a new password.
create or replace function public.is_default_bcrypt(h text) returns boolean
language sql immutable set search_path = public, pg_temp as $$
  select coalesce(h ~ '^\$2[aby]\$10\$', false)
$$;

create or replace function public.guard_password_change() returns trigger
language plpgsql security definer set search_path = public, pg_temp as $$
declare
  fresh boolean;
begin
  delete from public.password_change_tickets where user_id = new.id
  returning expires_at > clock_timestamp() into fresh;
  if coalesce(fresh, false) then
    return new;
  end if;
  if coalesce(new.encrypted_password, '') = '' then
    return new; -- a password removed, not set
  end if;
  if coalesce(old.encrypted_password, '') <> ''
     and (not public.is_default_bcrypt(old.encrypted_password)
          or not public.is_default_bcrypt(new.encrypted_password)) then
    -- Possibly Auth re-hashing the password the user just signed in with.
    -- Keep the stored hash: it still works, and nothing changes.
    new.encrypted_password := old.encrypted_password;
    return new;
  end if;
  raise exception 'password changes go through the NutriFlow service'
    using errcode = '42501';
end $$;
revoke all on function public.guard_password_change() from public, anon, authenticated, service_role;

drop trigger if exists trg_auth_users_password_guard on auth.users;
create trigger trg_auth_users_password_guard
  before update of encrypted_password on auth.users
  for each row
  when (old.encrypted_password is distinct from new.encrypted_password)
  execute function public.guard_password_change();
