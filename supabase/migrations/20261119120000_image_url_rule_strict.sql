-- ============================================================================
-- A stricter image link rule (replaces the one from 20261115170000).
--
-- The old pattern took any path after /storage/v1/object/public/, so
-- '.../object/public/../../sign/x' or '%2e%2e/...' passed: an HTTP client
-- collapses those dot segments and asks for another Storage (or Supabase)
-- endpoint. Now a link must name one of the app's two public buckets and
-- an object path in it with no empty, '.' or '..' segment, no backslash,
-- no percent-encoded dot, slash, backslash or percent, no whitespace or control
-- characters and no fragment. A query string (a cache-buster) is allowed.
--
-- The host stays any https host: the database does not know its own
-- public URL. The PDF service checks the host (app/fetch_policy.py) and
-- applies this same path rule before fetching anything.
--
-- Same name and signature, so the CHECK constraints that use it
-- (recipes, plan_meals, dietitian_profile) apply it to every new and
-- edited row from now on; stored rows are not re-checked.
-- ============================================================================

create or replace function public.is_storage_image_url(u text) returns boolean
language sql immutable parallel safe as $$
  select u is null or (
    u ~ '^https://[A-Za-z0-9.-]+(:[0-9]+)?/storage/v1/object/public/(recipe-images|dietitian-logo)/[^?#]+([?][^#]*)?$'
    and u !~ '[[:space:][:cntrl:]\\]'
    and u !~* '%(2e|2f|5c|25)'
    and split_part(substr(u, 9), '?', 1) !~ '//'
    and split_part(substr(u, 9), '?', 1) !~ '/\.\.?(/|$)'
  )
$$;
