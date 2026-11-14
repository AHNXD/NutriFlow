# Accounts, admin, subscriptions, shared food bank, meal order — plan

Branch `accounts-subscriptions` (from `ui-v2-support`). Both "repos" are
one git repository (`nutri_flow/`, `NutriFlow-backend/`, `supabase/`);
each step lands as a backend commit then a Flutter commit.

## 1. The data model today

Supabase (Postgres + PostgREST + Auth + Storage). The app calls PostgREST
directly with `supabase_flutter`; FastAPI (`NutriFlow-backend`) renders
PDFs with the service-role key. No sign-in yet.

| Table | Owner today | Notes |
|---|---|---|
| `plans` | `owner_id` (null on old rows) | days, meals, drinks, supplements, lists hang off it |
| `plan_days`, `plan_meals`, `plan_drinks`, `plan_supplements`, `plan_food_lists` | via plan | `plan_meals` = one dish (recipe or hand-written) in a slot (`meal_type` + `sort_order`) |
| `patients`, `patient_measurements` | `owner_id` / via patient | |
| `exchange_foods` | none | the Food bank (exchanges per household portion) |
| `recipes`, `helper_drinks`, `supplements`, `tips`, `motivational_messages`, `food_lists` | none | the other libraries, shared by everyone today |
| `dietitian_profile` | none | single row |
| Storage `recipe-images`, `dietitian-logo` | none | public read, anyone with the anon key writes |

RLS: owner policies on plans/patients (`is not distinct from auth.uid()`,
so owner-less rows are open to the anon key); `allow_all_v1` everywhere
else.

## 2. Identity and authorization

- **Supabase Auth** is the identity provider: email + password, bcrypt
  hashes (what the stack offers; GoTrue has no argon2 option), short-lived
  JWT access tokens with rotating refresh tokens, `signOut` revokes the
  refresh token, built-in rate limits on `/token`. Project settings to
  apply (dashboard, not code): **disable sign-ups**, access-token expiry
  **900 s**, refresh-token rotation **on** with reuse interval 10 s,
  sign-in rate limit **30 / 5 min per IP** (the default).
- **`accounts`** — one row per user: `id` (= `auth.users.id`), `email`,
  `full_name`, `phone`, `role` (`admin` | `dietitian`), `disabled`,
  `must_change_password`, `created_by`, timestamps. A user without an
  accounts row (e.g. a sign-up slipped through) can do nothing.
- **Every query is scoped in Postgres.** RLS on every table; ownership
  is `owner_id = auth.uid()` (strict — owner-less rows are no longer
  reachable). Admins get no access to patients or plans (not needed by
  the admin area; patient data stays with its dietitian).
- **Request gate** — PostgREST `db-pre-request` hook
  `public.check_request()` runs before every API call and raises a clear
  error with an HTTP status:
  - `account_disabled` (403), `password_change_required` (403),
  - `subscription_expired` (402) for dietitians without an active
    subscription,
  - exempt: the caller's own `accounts` row, `subscriptions`,
    `packages`, `dietitian_profile` (the clinic profile), and the RPC
    `my_status`.
  RLS repeats the same checks (defence in depth).

## 3. New tables and fields (migrations in `supabase/migrations/`)

| Step | Migration | Adds |
|---|---|---|
| 1 | `…_accounts` | `accounts`; helpers `is_admin()`, `is_active_dietitian()`; `owner_id` on `exchange_foods`, `recipes`, `helper_drinks`, `supplements`, `tips`, `motivational_messages`, `food_lists`, `dietitian_profile`; strict owner RLS on all of them and on plans/patients; storage writes only under the caller's own folder; `assign_existing_data(dietitian uuid)` |
| 3 | `…_subscriptions` | `packages` (`name`, `duration_days`, `price`, `currency`, `active`, `features jsonb default '["all"]'`), `subscriptions` (`dietitian_id`, `package_id`, `starts_at`, `ends_at`, `status`, `activated_by`, `created_at`); `has_active_subscription(uid)`; `is_active_dietitian()` now requires a running subscription (so every owner policy does); the gate's `subscription_expired` (402); RPCs `activate_subscription` (renewal extends from the current end), `my_status`, `admin_dietitians(search, status_filter, page, page_size)`, `admin_overview`, `delete_package` (refuses a used package) |
| 4 | `…_food_moderation` | `exchange_foods.hidden`, `hidden_at`, `hidden_by`; only an admin changes `hidden` (trigger); hidden foods leave everyone's bank but the owner's |
| 5 | `…_food_visibility` | `exchange_foods.visibility` (`public`/`private`), `source_food_id` (+ unique per owner); RPCs `search_foods(scope, query, by, page, page_size)` and `save_food_to_my_bank(food_id)` |
| 5 | `…_meal_food_items` | `meal_food_items`: a food in a meal with its **own snapshot** (name, measure, grams, portions, exchanges, kcal, protein, carb, fat) and `food_id` → `on delete set null` |
| 7 | `…_day_meals` | `day_meals` (`plan_day_id`, `meal_type` incl. `snack`, `title`, `position`); `plan_meals.day_meal_id`, `meal_food_items.day_meal_id` (a row without a block joins the first block of its type, so older clients keep working); new days seeded with the five default blocks; RPCs `set_day_meal_order(day, ids)` and `apply_meal_order_to_all_days(day)` |

## 4. Endpoints

PostgREST resources are scoped by RLS + the gate. FastAPI routes check
the caller's Supabase token (GoTrue `/auth/v1/user`) and their
`accounts.role`.

| Endpoint | Who | Step |
|---|---|---|
| Supabase Auth `/auth/v1/token`, `/logout`, `/user` | all | 1–2 |
| `GET /rest/v1/accounts?id=eq.<me>` | self | 1 |
| `POST /account/password` (FastAPI: sets the password and clears the forced change together; rate limited) | self | 1–2 |
| `POST /admin/dietitians` → `{account, temporary_password}` (shown once) | admin | 4 |
| `POST /admin/dietitians/{id}/disable` · `/enable` · `/reset-password` | admin | 4 |
| `POST /rest/v1/rpc/admin_dietitians` (search, status filter, days left, paged) · `admin_overview` | admin | 3 |
| `packages` CRUD; `POST /rest/v1/rpc/delete_package` (refuses if used) | admin; read: all | 3 |
| `POST /rest/v1/rpc/activate_subscription(dietitian, package)` | admin | 3 |
| `GET /rest/v1/subscriptions` | admin: all; dietitian: own | 3 |
| `POST /rest/v1/rpc/my_status` (active, days left, admin contact; works when expired) | self | 3 |
| `POST /rest/v1/rpc/search_foods`, `save_food_to_my_bank` | dietitian | 5 |
| `exchange_foods` update `hidden` / delete (any public food) | admin | 4–5 |
| `POST /rest/v1/rpc/apply_meal_order_to_all_days` | owner | 7 |
| `POST /generate-plan-pdf` — token **required** now; 402 when expired | owner | 1, 3, 7 |
| CLI `python -m app.cli create-admin` (env `ADMIN_EMAIL`, `ADMIN_PASSWORD`, `ADMIN_NAME`) | operator | 1 |
| CLI `python -m app.cli assign-existing-data --dietitian-id <uuid>` | operator | 1 |

## 5. Migrating existing rows

Order on a dev database: apply the migrations → `create-admin` → the admin
creates the first dietitian (or `create-dietitian` via the API) →
`assign-existing-data --dietitian-id <id>`, which calls
`assign_existing_data(dietitian)`:

- `exchange_foods` with no owner → **public**, owned by the (first)
  admin (step 5 adds the visibility column with default `public` for
  those rows and `private` for new ones).
- `plans`, `patients`, the other libraries and `dietitian_profile` with
  no owner → the given dietitian. Plan children follow their plan.
- Idempotent (only owner-less rows), refuses an id that is not an active
  dietitian, and runs as `service_role` only.

Until it runs, owner-less rows are unreachable (not deleted).

Step 7 gives every existing day the five blocks the builder always showed,
in the old slot order (breakfast, lunch, dinner, salad, snack), and links
each dish and food to the block of its type; no dish is changed or dropped.

## 6. Security review (step 8)

An independent review found and the branch fixed: the PDF printing the
first clinic profile instead of the owner's; plans pointing at another
dietitian's library rows (now refused by RLS and dropped by the PDF);
server-side fetches of arbitrary image URLs (fetch allowlist, https-only
image links in the database); sessions surviving a password change, reset
or disable (revoked); `schema.sql` re-runs reopening tables (skipped once
accounts exist); anon probes of account facts; forgeable moderation fields;
internal error text; storage listing; SECURITY DEFINER search paths.
Migrations `…160000_security_review`, `…170000_image_url_rule`.
