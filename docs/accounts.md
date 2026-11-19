# Accounts, roles and subscriptions

How sign-in, roles, subscriptions and data ownership work. Schema in
`supabase/schema.sql` and `supabase/migrations/`; the backend side in
`NutriFlow-backend/app/` (`routers/admin.py`, `routers/account.py`,
`cli.py`). Security checks and the owner's manual checklist:
`docs/security-audit.md`.

Two roles. An **admin** creates dietitians, sells packages (activates
subscriptions) and moderates the shared food bank; admins never see
patients or plans. A **dietitian** owns patients, plans, foods, libraries
and the clinic profile, and can use them only while a subscription runs.

## Identity and authorization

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

## What the migrations add

| Migration | Adds |
|---|---|
| `…_accounts` | `accounts`; helpers `is_admin()`, `is_active_dietitian()`; `owner_id` on `exchange_foods`, `recipes`, `helper_drinks`, `supplements`, `tips`, `motivational_messages`, `food_lists`, `dietitian_profile`; strict owner RLS on all of them and on plans/patients; storage writes only under the caller's own folder; `assign_existing_data(dietitian uuid)` |
| `…_subscriptions` | `packages` (`name`, `duration_days`, `price`, `currency`, `active`, `features jsonb default '["all"]'`), `subscriptions` (`dietitian_id`, `package_id`, `starts_at`, `ends_at`, `status`, `activated_by`, `created_at`); `has_active_subscription(uid)`; `is_active_dietitian()` now requires a running subscription (so every owner policy does); the gate's `subscription_expired` (402); RPCs `activate_subscription` (renewal extends from the current end), `my_status`, `admin_dietitians(search, status_filter, page, page_size)`, `admin_overview`, `delete_package` (refuses a used package) |
| `…_food_moderation` | `exchange_foods.hidden`, `hidden_at`, `hidden_by`; only an admin changes `hidden` (trigger); hidden foods leave everyone's bank but the owner's |
| `…_food_visibility` | `exchange_foods.visibility` (`public`/`private`), `source_food_id` (+ unique per owner); RPCs `search_foods(scope, query, by, page, page_size)` and `save_food_to_my_bank(food_id)` |
| `…_meal_food_items` | `meal_food_items`: a food in a meal with its **own snapshot** (name, measure, grams, portions, exchanges, kcal, protein, carb, fat) and `food_id` → `on delete set null` |
| `…_day_meals` | `day_meals` (`plan_day_id`, `meal_type` incl. `snack`, `title`, `position`); `plan_meals.day_meal_id`, `meal_food_items.day_meal_id` (a row without a block joins the first block of its type, so older clients keep working); new days seeded with the five default blocks; RPCs `set_day_meal_order(day, ids)` and `apply_meal_order_to_all_days(day)` |

Later migrations refine these without changing the model: security review
fixes and strict image links, paged list RPCs, food snapshots in plans,
storage and input size limits, the password guard and the admin audit
trail (`supabase/migrations/`, one file each, applied in name order).

## Endpoints

PostgREST resources are scoped by RLS + the gate. FastAPI routes check
the caller's Supabase token (GoTrue `/auth/v1/user`) and their
`accounts.role`.

| Endpoint | Who |
|---|---|
| Supabase Auth `/auth/v1/token`, `/logout`, `/user` | all |
| `GET /rest/v1/accounts?id=eq.<me>` | self |
| `POST /account/password` (FastAPI: sets the password and clears the forced change together; rate limited) | self |
| `POST /admin/dietitians` → `{account, temporary_password}` (shown once) | admin |
| `POST /admin/dietitians/{id}/disable` · `/enable` · `/reset-password` | admin |
| `POST /rest/v1/rpc/admin_dietitians` (search, status filter, days left, paged) · `admin_overview` | admin |
| `packages` CRUD; `POST /rest/v1/rpc/delete_package` (refuses if used) | admin; read: all |
| `POST /rest/v1/rpc/activate_subscription(dietitian, package)` | admin |
| `GET /rest/v1/subscriptions` | admin: all; dietitian: own |
| `POST /rest/v1/rpc/my_status` (active, days left, admin contact; works when expired) | self |
| `POST /rest/v1/rpc/search_foods`, `save_food_to_my_bank` | dietitian |
| `exchange_foods` update `hidden` / delete (any public food) | admin |
| `POST /rest/v1/rpc/apply_meal_order_to_all_days` | owner |
| `POST /generate-plan-pdf` — token required; 402 when the subscription has ended | owner |
| CLI `python -m app.cli create-admin` (env `ADMIN_EMAIL`, `ADMIN_PASSWORD`, `ADMIN_NAME`) | operator |
| CLI `python -m app.cli assign-existing-data --dietitian-id <uuid>` | operator |

## Handing existing rows to their owners

Only for a database that holds rows from before accounts existed. Order:
apply the migrations → `create-admin` → the admin creates the first
dietitian in the app → `python -m app.cli assign-existing-data
--dietitian-id <id>`, which calls `assign_existing_data(dietitian)`:

- `exchange_foods` with no owner → **public**, owned by the (first)
  admin (new foods are `private` by default).
- `plans`, `patients`, the other libraries and `dietitian_profile` with
  no owner → the given dietitian. Plan children follow their plan.
- Idempotent (only owner-less rows), refuses an id that is not an active
  dietitian, and runs as `service_role` only.

Until it runs, owner-less rows are unreachable (not deleted).

The day-meals migration gave every existing day the five blocks the builder always showed,
in the old slot order (breakfast, lunch, dinner, salad, snack), and links
each dish and food to the block of its type; no dish is changed or dropped.
