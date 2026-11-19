-- ============================================================================
-- Upload limits for the two public image buckets.
--
-- Both buckets are public: whatever an account uploads into its own folder
-- is served from the project's domain to anyone with the link. Without
-- limits that could be a 50 MB file, or a text/html page that a browser
-- renders as a page of the project's origin. Supabase Storage enforces
-- these two columns on every upload (the API refuses a larger body or
-- another Content-Type), whoever the client is.
--
-- 2 MB and JPEG/PNG/WebP match the app (lib/data/repositories/
-- image_upload.dart): it compresses, checks the bytes and sends the type
-- it read from them. Objects already stored are not touched.
--
-- On a hosted project, check Storage > the bucket > settings afterwards:
-- the dashboard shows the same two values.
-- ============================================================================

update storage.buckets
set file_size_limit = 2097152,
    allowed_mime_types = array['image/jpeg', 'image/png', 'image/webp']
where id in ('recipe-images', 'dietitian-logo');
