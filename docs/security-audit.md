# Security audit — NutriFlow release-prep

Date: 2026-11-19. Branch `release-prep`. Scope: Flutter app
(`nutri_flow/`), FastAPI backend (`NutriFlow-backend/`), Supabase schema,
row-level security and migrations (`supabase/`).

How it was done:

1. The `security-and-hardening` checklist, applied during Steps 3 and 4.
2. An independent review by the `agent-protocols:security-auditor` agent,
   which had not seen the release-prep work. It was read-only and proved
   its database findings with probes against a local throwaway Postgres
   (never a hosted database). The full findings list, with the planned
   fixes, is in `docs/security-audit-findings.md`.
3. Every finding was fixed in code with a test that failed before the fix
   (commit `66da434`), except the items marked **manual**, which only the
   owner can do in the Supabase dashboard, the hosting provider or the app
   stores.

Result: 0 critical, 0 high, 5 medium, 9 low, 4 informational. All medium
and low findings are fixed in code; two are partly fixed (noted below).

## Checklist

### Backend and database

| Check | Result | Evidence / fix |
|---|---|---|
| Every endpoint requires auth except login | **Pass** (after fix) | `/generate-plan-pdf`, `/account/password`, `/admin/*` return 401 without a token. Login is Supabase Auth itself. `/` and `/health` are unauthenticated probes returning `{"status":"ok"}` only. **Fixed:** `/docs`, `/redoc` and `/openapi.json` were public (L3); now off unless `ENABLE_API_DOCS=true`. **Fixed:** `PDF_REQUIRE_AUTH=false` could turn the PDF check off (L4); the setting is removed and a token is always required. |
| A dietitian cannot reach another dietitian's data by changing an id | **Pass** (proven) | RLS on all 21 tables, ownership through `owns()`. Dietitian B probed against A: 0 rows on direct reads/updates/deletes of every table; writes into A's rows, links from B's plan to A's recipes/drinks/supplements/food lists/patients/day blocks, moving a day into A's plan, A's storage folders: all refused. RPCs (`set_day_meal_order`, `apply_meal_order_to_all_days`, `seed_day_meals`, `save_food_to_my_bank`, `list_plans`, `search_foods`) refuse or return nothing of A's. The PDF backend checks access as the caller before any service-role read and filters library rows by the plan's owner. |
| Admin routes check the role | **Pass** (proven) | Role read from `accounts`, never from JWT metadata. As a dietitian, `admin_*` RPCs raise "admin only"; `revoke_user_sessions`, `assign_existing_data` etc. are not executable; inserting into `subscriptions`/`packages`/`accounts` or setting `role='admin'` changes nothing. Admin sees no clinical rows. |
| Subscription expiry enforced on the server | **Pass** (proven) | Enforced in the request gate (`pgrst.db_pre_request` → `check_request`) and again in RLS (`is_active_dietitian()`). An expired dietitian reads 0 clinical rows, cannot insert or update, cannot upload to storage, list RPCs raise, PDF export is refused. The clinic profile stays editable by design. |
| Passwords hashed | **Pass** | Supabase Auth (GoTrue) stores bcrypt hashes; the app and backend never store passwords. |
| Password changes go through the rules | **Fixed** (M1) | Any signed-in user could change the password directly at GoTrue's `/user` endpoint, bypassing the current-password check and length rule. A trigger on `auth.users` now refuses any password change without a 30-second single-use ticket that only the backend issues (migration `20261119200000_password_guard`, 11 DB tests). Consequence: password recovery / invite / magic "set password" links cannot set a password; the admin reset replaces them. |
| Login rate-limited | **Pass** (backend) / **manual** (Auth) | Sign-in is rate-limited by Supabase Auth (dashboard setting). The backend limits password changes (5 / 15 min), admin actions (30 / min) and PDF exports (per token and per account, one export at a time). |
| Tokens expire and can be revoked | **Pass** / **manual** | Access tokens are short-lived JWTs (expiry is a dashboard setting); disabling an account bans the user and deletes refresh tokens and sessions; a password reset revokes sessions; a changed password ends every session; sign-out revokes the device's session. |
| No sensitive data in logs or error responses | **Pass** | One error shape `{"detail":{"code","message"}}` for every response, including 422/404/405/500; inputs and exception text are never echoed. Logs carry ids and codes, not tokens, passwords or bodies. |
| Input validation on every endpoint | **Pass** (after fix) | Pydantic models with constraints on every route; RPCs validate their parameters. **Fixed (M2):** no column had a length limit (a 20 MB note was accepted) and meals per day were unbounded; migration `20261119110000_input_limits` adds length checks to 40 columns and row caps per day and per plan. |
| File upload limits and type checks | **Fixed** (M3) | Storage buckets had no size or type limit (an HTML file could be served from the project domain). Migration `20261119100000_storage_bucket_limits`: 2 MB, JPEG/PNG/WebP only. The app refuses larger images after compression and always sends an image content type. Upload paths are limited to the user's own folder by RLS (proven). |
| PDF rendering: SSRF, injection, resource use | **Fixed** (M2, M4) | Jinja autoescape on; layout/theme names allowlisted. **Fixed:** the image allowlist accepted `..` paths (proven) and WeasyPrint 66 had fetcher CVEs; now a strict URL policy (exact host, two buckets, no dot segments or encoded separators) in the backend and a stricter DB rule (migration `20261119120000`), images fetched without redirects, size-capped and sniffed; WeasyPrint 70. Oversized plans are refused before rendering (413); each render runs in a child process killed after a timeout (504); concurrency is bounded (503). |
| CORS restricted | **Pass** (after fix) | Was `*` (safe with bearer-only auth, but loose). Now `ALLOWED_ORIGINS` (exact origins, validated at start-up); default empty = no CORS, which native clients do not need. |
| Debug mode off in production config | **Pass** | FastAPI runs without debug; uvicorn in the Dockerfile has no reload/debug; API docs off by default. Security headers on every response: HSTS, CSP `default-src 'none'`, X-Frame-Options DENY, nosniff, Referrer-Policy no-referrer, Cache-Control no-store. |
| Secrets only in environment variables | **Pass** | `app/config.py` reads everything from the environment; `.env` is git-ignored; `.env.example` has placeholders only. |
| Secrets in code and git history | **Pass**, one note | All 96 revisions on all branches scanned (JWTs, `sb_secret_`, private keys, cloud/API tokens, DB URLs with passwords): no service-role key, private key or real database password was ever committed. **Found:** the Supabase project URL and the publishable (anon) key in `nutri_flow/README.md` history (commits `1e5d652`, `f8d5aa4`); removed from the working tree, history not rewritten (as instructed). The publishable key is designed to ship inside the app; rotate it if the repository changes hands. The only database URL in the repo is the local test one (`127.0.0.1`). |
| Dependency vulnerability audit | **Pass** (after fix) | `pip-audit` found 11 known vulnerabilities in 4 packages. Updated: fastapi 0.121.2 → 0.165.0 (starlette 0.49.3 → 1.10.0), jinja2 3.1.5 → 3.1.6, weasyprint 66.0 → 70.0, pillow pinned 13.0.0, python-dotenv 1.0.1 → 1.2.4; dev: pytest 9.0.3, pypdf 7.1.1. `pip-audit` now reports none. Dart: `flutter pub get` reports no security advisories (two discontinued transitive packages, `flutter_secure_storage_macos` and `js`, have no advisory). |
| Backend container | **Fixed** (L9) | Runs as a non-root user (uid 10001). |
| Admin audit trail | **Partly fixed** (L8) | New append-only `admin_audit` table (admins read, nobody updates or deletes): account create, take-over, reset, disable, enable, subscription activations/changes, package changes. Refusals (401/403/429) on admin and account routes are logged with ids only. Not yet: the PDF route's own 401/429 refusals, and no app screen for the trail (readable through PostgREST or SQL). |
| Admin take-over of an existing auth user | **Fixed** (L1) | Refuses users who have signed in or have MFA factors; otherwise confirms the email, sets the password and revokes sessions. |

### App

| Check | Result | Evidence / fix |
|---|---|---|
| Tokens in secure storage only | **Pass** | Session in Keychain / Android Keystore (`lib/services/secure_session_storage.dart`); nothing in SharedPreferences; a keychain session left by a previous install is wiped. On the web build the session sits in localStorage: web is not a supported release target (see L7). |
| No secrets or API keys in the bundle | **Pass** (after fix) | Only the Supabase URL, the publishable key and the PDF service URL are compiled in, via `--dart-define`. **Fixed (L5):** the app now refuses (treats as not configured) a non-https URL or a key that is not publishable (`sb_secret_…`, a service-role JWT). |
| No patient data in logs or crash output | **Pass** | All diagnostics go through `debugLog`, which prints in debug builds only; no analytics or crash SDK; shared PDF copies (patient data) are deleted from temp, also at sign-out. |
| Release build uses the production API over HTTPS | **Pass** | Tokens are only sent over https (local http only in debug builds); production values come from `--dart-define-from-file` at build time (the owner's `env/prod.json`, git-ignored, not read during this audit). |
| No debug flags or test accounts | **Pass** | Supabase client `debug: false`; no test accounts or hard-coded emails in `lib/`. |
| Android release signing | **Fixed** (M5) | Was signed with the debug key under `com.example.nutri_flow`. Now `com.techtoc.nutriflow`; release builds are signed from `android/key.properties` (git-ignored, example provided) and fail with a message without it. |
| Platform config | **Fixed** (L6) | Android backup off (`allowBackup=false`, `dataExtractionRules`); iOS photo/camera usage texts added (Arabic + English). |
| Web build | **Partly fixed** (L7) | CSP added to `web/index.html`; CORS configurable. The session still lives in localStorage on web, which no CSP fully protects: ship web only behind https with the CSP sent as a header, or not at all. |

## Informational (no change)

- `is_admin_account(uuid)` is callable by any signed-in user, and
  `search_foods` returns the owner's id and name for public foods: account
  ids and dietitian names are visible between dietitians. Intended for
  attribution of public foods.
- `my_status` shows the first admin's email and phone to every account, so
  an expired dietitian knows whom to contact. Intended.
- Supabase project URL and publishable key in git history (see above).

## Left open in code

- The app's text editors do not yet enforce the new server limits
  (200 / 300 / 4,000 characters; 40 dishes, 60 foods, 40 blocks per day;
  50 drinks or supplements, 300 list items per plan). A longer entry is
  refused by the server and the app shows its generic "could not save"
  message. Adding `maxLength` and count limits in the forms would make the
  limit visible before saving.
- Library tables have per-row size limits but no per-account row count.
- The backend Docker image was not built after the dependency upgrade (the
  disk filled and Docker's VM went read-only during the audit); the
  database test suite was not re-run on the final combined tree for the
  same reason (each fix was verified with the full suite before that).

## What the owner must do by hand

**Status 2026-11-19 (production rollout, see `docs/decisions.md`):** items
1–3, 6, 8, 9 and 10 are done. In item 4 the minimum length is 10, and
character classes are left at none on purpose (the backend judges
strength). Leaked-password protection needs the Pro plan. Item 5: the
rate limits are at the defaults; the Site URL is still
`http://localhost:3000`, so set it when a domain exists. Item 7 needs a
signed-in check from the app. Item 11: Render built and runs the image;
still do one real PDF export. Items 12–14 are still open.

Supabase dashboard (Authentication):

1. Disable public sign-ups (accounts are created by the admin only).
2. Access-token (JWT) expiry 900 s; refresh-token rotation on with a reuse
   interval of 10 s or less.
3. Secure password change and secure email change on.
4. Minimum password length 10 with required character classes;
   leaked-password protection on (Pro plan).
5. Review the sign-in and token rate limits (for example 30 per 5 minutes
   per IP); site URL and redirect allowlist limited to your own domains.

Supabase database and storage (apply the migrations in order with your
usual tooling, on staging first):

6. Apply the new migrations `20261119100000` … `20261119210000` (and the
   earlier release-prep migrations if not yet applied). Read the NOTICEs
   of `20261119110000_input_limits`: a listed table still holds an older
   over-long row (new and edited rows must follow the limit).
7. The password guard needs the TRIGGER privilege on `auth.users` (the same
   as the usual `handle_new_user` pattern). On staging, check that the
   app's forced and ordinary password change and an admin reset still work,
   and that `PUT /auth/v1/user {"password": …}` with a user token now fails.
8. Confirm in Storage that both buckets show 2 MB and the three image types.
9. Check that `pgrst.db_pre_request` is set on the hosted `authenticator`
   role (`select rolconfig from pg_roles where rolname = 'authenticator'`),
   then reload PostgREST.

Hosting (Render) and builds:

10. Render environment: the service-role key only there; remove
    `PDF_REQUIRE_AUTH` if present; leave `ENABLE_API_DOCS` unset; set
    `ALLOWED_ORIGINS` only if a web build is deployed; optionally tune
    `PDF_MAX_CONCURRENT_RENDERS` / `PDF_RENDER_TIMEOUT_SECONDS`.
11. Free disk space, then `docker build` the backend and do one real PDF
    export from the container before deploying (WeasyPrint 70, non-root).
12. `nutri_flow/env/prod.json`: https URLs and an `sb_publishable_…` key
    (the app now refuses anything else).
13. Android: create the upload keystore, fill in `android/key.properties`,
    enrol in Play App Signing.
14. Optional: rotate the publishable key if the repository changes hands;
    enable Supabase log drains and alert on bursts of 401/403/429.
