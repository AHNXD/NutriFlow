-- ============================================================================
-- Image links are https URLs into Supabase Storage's public objects. The
-- PDF service already refuses anything else when rendering (fetch_policy);
-- this stops other values being stored at all. NOT VALID: rows written
-- before keep working and are checked by the renderer, new and edited rows
-- must follow the rule.
-- ============================================================================

create or replace function public.is_storage_image_url(u text) returns boolean
language sql immutable parallel safe as $$
  select u is null
      or u ~ '^https://[A-Za-z0-9.-]+(:[0-9]+)?/storage/v1/object/public/[^?#]+([?][^#]*)?$'
$$;

alter table recipes drop constraint if exists recipes_image_url_storage;
alter table recipes add constraint recipes_image_url_storage
  check (public.is_storage_image_url(image_url)) not valid;

alter table plan_meals drop constraint if exists plan_meals_image_url_storage;
alter table plan_meals add constraint plan_meals_image_url_storage
  check (public.is_storage_image_url(custom_image_url)) not valid;

alter table dietitian_profile drop constraint if exists dietitian_profile_logo_url_storage;
alter table dietitian_profile add constraint dietitian_profile_logo_url_storage
  check (public.is_storage_image_url(logo_url)) not valid;
