-- The parts of a Supabase project that supabase/schema.sql and the
-- migrations rely on, for a plain local Postgres in tests. Mirrors
-- Supabase's own definitions: auth.uid() reads the JWT `sub` claim that
-- PostgREST puts in `request.jwt.claim.sub`.
do $$ begin
  if not exists (select 1 from pg_roles where rolname = 'anon') then create role anon nologin; end if;
  if not exists (select 1 from pg_roles where rolname = 'authenticated') then create role authenticated nologin; end if;
  if not exists (select 1 from pg_roles where rolname = 'service_role') then create role service_role nologin bypassrls; end if;
end $$;

create schema if not exists auth;
create or replace function auth.uid() returns uuid language sql stable as $$
  select nullif(current_setting('request.jwt.claim.sub', true), '')::uuid
$$;

create schema if not exists storage;
create table if not exists storage.buckets (id text primary key, name text, public boolean);
create table if not exists storage.objects (
  id uuid primary key default gen_random_uuid(), bucket_id text, name text
);
alter table storage.objects enable row level security;

grant usage on schema public, auth, storage to anon, authenticated, service_role;
grant execute on function auth.uid() to anon, authenticated, service_role;

-- Supabase Auth's user table (only the columns the schema references).
create table if not exists auth.users (
  id uuid primary key default gen_random_uuid(),
  email text
);

-- PostgREST connects as `authenticator` and switches to anon/authenticated.
do $$ begin
  if not exists (select 1 from pg_roles where rolname = 'authenticator') then
    create role authenticator nologin;
  end if;
end $$;

-- Supabase Storage helper: the folders of an object path.
create or replace function storage.foldername(name text) returns text[]
language sql immutable as $$
  select (string_to_array(name, '/'))[1:array_length(string_to_array(name, '/'), 1) - 1]
$$;
grant usage on schema storage to anon, authenticated;
grant all on storage.objects to anon, authenticated, service_role;

-- Supabase Auth's session tables (the columns revoke_user_sessions uses).
create table if not exists auth.sessions (id uuid primary key default gen_random_uuid(), user_id uuid not null);
create table if not exists auth.refresh_tokens (id bigserial primary key, user_id varchar(255), token varchar(255));

-- Supabase Auth's database role (GoTrue connects as it, for the admin API
-- and for /user alike) and the column it keeps the password hash in.
alter table auth.users add column if not exists encrypted_password varchar(255);
alter table auth.users add column if not exists last_sign_in_at timestamptz;
alter table auth.users add column if not exists email_confirmed_at timestamptz;
do $$ begin
  if not exists (select 1 from pg_roles where rolname = 'supabase_auth_admin') then
    create role supabase_auth_admin nologin noinherit;
  end if;
end $$;
grant usage on schema auth to supabase_auth_admin;
grant all on auth.users, auth.sessions, auth.refresh_tokens to supabase_auth_admin;

-- Supabase Storage's per-bucket upload limits (storage.buckets columns).
alter table storage.buckets add column if not exists file_size_limit bigint;
alter table storage.buckets add column if not exists allowed_mime_types text[];
