# Backend gaps for the ui_v2 screens

## The backend, as found

- **Stack.** Supabase (Postgres 15+ with PostgREST, Storage) is the data
  backend; the Flutter app reads and writes tables directly through
  `supabase_flutter` with the anon key. `NutriFlow-backend/` is a FastAPI
  service (Python, WeasyPrint, Jinja2) with one data route:
  `POST /generate-plan-pdf {plan_id}` → PDF, plus `GET /health`. It reads
  through PostgREST with the service-role key (`app/supabase_rest.py`).
- **Schema.** One file, `supabase/schema.sql`, re-runnable (`if not
  exists` guards plus "migration guard" `alter table … add column if not
  exists` lines). No migrations directory, no backend test suite.
- **Tables.** Banks: `recipes`, `tips`, `motivational_messages`,
  `helper_drinks`, `supplements`, `food_lists`, `exchange_foods`. Plans:
  `plans`, `plan_days`, `plan_meals`, `plan_drinks`, `plan_supplements`,
  `plan_food_lists`. Branding: `dietitian_profile` (one row: `name`,
  `logo_url`). Storage buckets `recipe-images`, `dietitian-logo`.
- **Authorization.** None by design in v1: no sign-in, and every table has
  an `allow_all_v1` RLS policy (`using (true)`), marked "TIGHTEN LATER".
  Anyone with the anon key reaches every row.

"Endpoint" below means the PostgREST resource `/rest/v1/<table>` that the
app calls through `supabase_flutter`, unless it says FastAPI.

## Per screen

| Screen | Endpoints and fields used | Missing or weak |
|---|---|---|
| Home | `plans` (all: `patient_name`, `duration_days`, `created_at`); `dietitian_profile.name` | "Running" is guessed from `created_at` + `duration_days` (no start date). Recent patients are grouped from plan names. |
| Patients | `plans` (all), grouped client-side by folded `patient_name` | **No patient records**: two people with one name merge; no goal, sex, age, phone. Filters run client-side over every plan. |
| Patient profile | `plans` of that name | **No patient record**, **no measurements history** (section omitted), **needs parsed from `general_notes` text**. |
| Plans | `plans` (all) | No server-side search or paging. |
| Plan builder | `plans`, `plan_days`, `plan_meals`, `plan_drinks`, `plan_supplements`, `plan_food_lists`, `recipes`, `helper_drinks`, `supplements`, `food_lists`, `motivational_messages`, `tips` | **No calorie/macro target on the plan** (pinned bar tracks slots, not kcal). Meals carry no nutrition values. Templates are faked by copying another plan's days. Moving a meal saves each changed row separately (no batch reorder). |
| New plan sheet | `plans` insert (+ `plan_days` seed) | Patient is free text; no link to a record. |
| Calculator | none (pure client) | "Use in a plan" can only write the targets into `general_notes` text. |
| Food bank | `exchange_foods` (all) | kcal per household portion only (no per-100 g); client-side search/filter over all rows. |
| Libraries | `recipes`, `helper_drinks`, `supplements`, `tips`, `motivational_messages`, `food_lists`; Storage `recipe-images` | Client-side search only. |
| PDF preview | FastAPI `POST /generate-plan-pdf`; `plans.pdf_layout`, `theme`, `logo_watermark` | **No clinic contact** for the footer (profile has name + logo only). **No authorization**: any `plan_id` renders. Ring needs parsed from notes. Fresh Ink PDF colours are fixed, not the app's palette. |
| Settings / onboarding | `dietitian_profile` (`name`, `logo_url`); Storage `dietitian-logo` | **No phone / email / address** to print. |
| Setup | none | — |

## Ranked list

### Required by the new UI — built on `ui-v2-support`

Migrations in `supabase/migrations/` (2026-11-14), each with tests in
`NutriFlow-backend/tests/`; the app reads and writes the new fields.

1. **Ownership and authorization for patients and plans.** Rows carry an
   `owner_id` (default `auth.uid()`); RLS lets a caller reach only rows
   whose owner equals theirs (`is not distinct from`, so today's sign-in-
   less app keeps working on owner-less rows, and once Supabase Auth is
   added each user sees only their own). Plan children are scoped through
   their plan. The PDF route checks a caller's bearer token against the
   plan before rendering, and can be made to require one.
2. **Patient records**: `patients` table, `plans.patient_id`, and a
   backfill that creates one patient per distinct plan name and links the
   plans. Replaces the client-side name grouping.
3. **Daily targets on plans**: `plans.target_kcal`, `target_protein_g`,
   `target_carb_g`, `target_fat_g`, backfilled from the calculator text in
   `general_notes`. Replaces parsing notes in the app and the PDF.
4. **Measurements history**: `patient_measurements` (date, weight, waist,
   body fat, notes). Enables the profile's Measurements section.
5. **Clinic contact for the PDF**: `dietitian_profile.phone`, `email`,
   `address`, printed in the Fresh Ink footer and cover.
6. **PDF palette**: optional `palette` in the PDF request so the Fresh Ink
   document uses the app's colour identity instead of the removed forest/
   lime.

### Improvements (listed, not built)

- **Plan templates** as named, reusable records (`plan_templates`,
  `template_days`, `template_meals`). Copying a previous plan covers the
  UI today.
- **Server-side search, filters and paging** for plans, patients, recipes
  and exchange foods (PostgREST `ilike`/`range`), plus Arabic-folded search
  (an `unaccent`-style normalised column). Client-side is fine at a single
  clinic's volume.
- **Nutrition values on recipes and meals** (kcal and macros per serving),
  which would let the builder's bar show kcal against the target and turn
  Danger when over.
- **Per-100 g values** on exchange foods, for portions by weight.
- **A plan start date**, so "running" and "day N" do not depend on
  `created_at`.
- **A batch reorder** (one RPC) for moving meals, instead of one update
  per row.
- **Supabase Auth in the app** (sign-in screen), which turns the ownership
  rules above from "ready" into "enforced per person"; then set
  `PDF_REQUIRE_AUTH=true` and tighten the shared banks and the storage
  buckets the same way.
- **`schema.sql` re-run safety**: its permissive loop recreates
  `allow_all_v1` on the plan tables if the file is run again after the new
  migrations, and Postgres ORs policies together. Remove the plan tables
  from that loop when `schema.sql` is next edited.
