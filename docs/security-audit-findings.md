# Independent security audit findings (HEAD 17802bd) — to fix

Probe files from the auditor (local Postgres only): /private/tmp/claude-501/-Users-ahn-Documents-App-NutriFlow/c80556c4-15fb-48ee-ae39-7ad3a3c27abd/scratchpad/audit/ (test_probe_rls.py, test_probe_backend.py, test_probe_sizes.py, probe_out.txt). Reuse them as a starting point for regression tests.

## M1 Password change directly at GoTrue bypasses the backend's current-password check and rules
account.py:45-58 enforces current password + min 10 chars, but any signed-in user can PUT /auth/v1/user {"password": ...} with the anon key + their access token. A stolen token -> attacker sets a new password, victim locked out.
Fix idea: backend writes a short-lived ticket row (e.g. password_change_tickets(user_id, expires_at), service-role only) just before admin_update_user; a BEFORE UPDATE OF encrypted_password trigger on auth.users rejects changes without a fresh ticket (consume it). Must not break: admin reset-password (also via backend -> needs a ticket too), the forced first change, GoTrue's own internal updates that don't touch encrypted_password. Dashboard: secure password change on, min length 10, leaked-password protection (manual).

## M2 Unbounded input + unbounded PDF render can stall the shared PDF service
No length limits on text/jsonb columns (plans, recipes, tips, food_lists, helper_drinks, supplements, dietitian_profile, plan_meals.custom_*, ingredients/steps); meals per day unbounded; render_plan_pdf has no timeout (app/pdf_renderer.py:368-381); PDF limiter keyed on token hash (app/routers/plan_pdf.py:31-37) so refreshing the session gets new keys. Proven locally: 20 MB general_notes, 20 MB custom_name, 5,000 meals/day accepted; WeasyPrint ~linear (400 meals 3.8 s).
Fix: CHECK limits (names <= 200, notes <= 4000, jsonb pg_column_size caps), trigger capping meals + food items per day (e.g. 40) and days per plan already 1..31; backend refuses oversized contexts before rendering, renders with a hard timeout (subprocess or equivalent so a stuck render is killed), one concurrent export per account and the limiter keyed on the user id, not the token.

## M3 Storage buckets: no size/type limit, client chooses content type
schema.sql:250-252, 270-272 create public buckets recipe-images and dietitian-logo without file_size_limit / allowed_mime_types; app uploads raw bytes when compression fails, no size check (recipe_repository.dart:105-124, dietitian_profile_repository.dart:96-103). Attack: upload text/html or 50 MB to own folder -> served publicly from the project domain.
Fix: migration: update storage.buckets set file_size_limit = 2097152, allowed_mime_types = array['image/jpeg','image/png','image/webp'] where id in (...); app refuses > 2 MB after compression and always sends an image content type.

## M4 PDF fetch allowlist accepts '..'; WeasyPrint 66 fetcher CVEs
fetch_policy.py:22-37 checks only the path prefix; DB rule (migration 20261115170000_image_url_rule.sql:12) is loose too (any host, [^?#]+). '.../storage/v1/object/public/../../sign/x' passes and httpx collapses it (proven). weasyprint==66.0: CVE-2025-68616 (default_url_fetcher follows redirects past a custom fetcher; fixed 68.0), CVE-2026-106443 (image bytes to any Pillow decoder; fixed 70.0).
Fix: weasyprint>=70, pin pillow; allowed_image_url rejects '..' in unquote(path), backslashes, %2e/%2f; fetch remote images yourself with httpx (follow_redirects=False, size cap, content-type check) and hand WeasyPrint {"string": bytes, "mime_type": ...}; tighten the SQL rule to the project's storage public path and exclude '/../'.

## M5 Android release signed with the debug key; placeholder app id
android/app/build.gradle.kts:24 applicationId "com.example.nutri_flow", :37 release signingConfig debug, :9 namespace com.example. iOS bundle id is com.TechToc.nutriFlow.
Fix: real application id; release signing from key.properties (git-ignored) with a clear failure when it is missing for a release build; keep debug builds working.

## L1 Admin create 'take over' adopts a user pre-registered via public sign-up
admin.py:136-162 _take_over: sessions not revoked, email_confirm not set, MFA factors kept. Fix: refuse users with last_sign_in_at or factors; otherwise admin_update_user(password, email_confirm=True) then revoke_user_sessions. Dashboard: disable sign-ups (manual).

## L2 Python dependency CVEs
starlette 0.49.3 (via fastapi 0.121.2) 5 CVEs; jinja2 3.1.5 CVE-2025-27516; python-dotenv 1.0.1 CVE-2026-28684; weasyprint (M4). Fix: upgrade fastapi so starlette >= 1.3.1, jinja2 >= 3.1.6, python-dotenv >= 1.2.2, weasyprint >= 70, pin pillow; pip-audit clean.

## L3 /docs, /redoc, /openapi.json public
main.py:9. Fix: disable them (docs_url=None, redoc_url=None, openapi_url=None) unless an explicit dev setting enables them.

## L4 PDF_REQUIRE_AUTH=false fails open
access.py:109-112. Fix: remove the setting; always require a token; update README/.env.example.

## L5 App does not validate build config
lib/config/env.dart: SUPABASE_URL not required https; nothing stops a sb_secret_ / service_role key being passed as SUPABASE_ANON_KEY. Fix: require https and a publishable/anon key (sb_publishable_ prefix, or a JWT whose role claim is anon); treat anything else as not configured (setup screen) and assert loudly in debug.

## L6 Android backup on; iOS permission texts missing
AndroidManifest.xml: no allowBackup="false" / dataExtractionRules. ios/Runner/Info.plist: no NSPhotoLibraryUsageDescription / NSCameraUsageDescription (image_picker). Fix both (Arabic + English via InfoPlist.strings if the project localizes, else English).

## L7 Web build: session in localStorage, no CSP
web/index.html has no CSP. Fix: add a strict CSP meta (connect-src limited to https: Supabase + PDF service origins via build-time placeholders or https: generally; no unsafe-eval if Flutter web allows — check what CanvasKit needs) and document that web is not a supported release target unless hosted with that CSP; CORS can then be narrowed by an env setting (ALLOWED_ORIGINS, default '*' only for native-only deployments... prefer: env-configurable, documented).

## L8 No audit trail
Admin create / reset-password / disable / enable / activate are not recorded. Fix: admin_audit(actor, action, target, at, detail jsonb) table (admin-readable only, service-role insert), written by the admin routes and the activate_subscription / package RPCs; log 401/403/429 counts (no tokens or bodies) at warning level.

## L9 Backend container runs as root
Dockerfile. Fix: non-root user.

## Info (document, no change needed)
I1 publishable key + project URL in git history (public by design; rotate if repo changes hands). I2 is_admin_account(uuid) callable by any signed-in user; search_foods returns owner_id + owner name for public foods. I3 my_status shows the first admin's email/phone to every account (intended). I4 CORS * is safe with bearer-only auth.

## Manual (owner) — Supabase dashboard / hosting
Disable sign-ups; JWT expiry 900 s; refresh-token rotation + reuse interval <= 10 s; secure password change + secure email change; min password length 10 with required characters; leaked-password protection; auth rate limits; site URL + redirect allowlist; bucket limits match the migration; verify pgrst.db_pre_request on the hosted authenticator role; Render env (service-role key only there, https URL); prod.json uses https + sb_publishable_ key; Android upload keystore + Play App Signing; optional key rotation and log drains.
