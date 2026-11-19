# Release-prep decisions

Choices made without asking, during the unattended release-prep run
(2026-11-16 onwards), with the reason for each. Newest last within each
step.

## General

- **One repository, not two.** The Flutter app (`nutri_flow/`), the backend
  (`NutriFlow-backend/`) and the database (`supabase/`) live in one git
  repository. "Both repos" is applied to this one repo: one `pre-cleanup`
  tag, one `release-prep` branch, one commit per step covering both sides.
- **Test environment.** The checked-in `NutriFlow-backend/.venv` has a broken
  `pip`, so backend tests run from a fresh virtualenv outside the repo. The
  database tests run against a local throwaway Postgres 16 container
  (`127.0.0.1:55432`), never a shared database. WeasyPrint needs
  `DYLD_FALLBACK_LIBRARY_PATH=/opt/homebrew/lib` on macOS.
- **No live end-to-end run.** Starting a local Supabase stack (auth +
  PostgREST + storage) needed downloading and running the Supabase CLI
  binary, which the environment refused. Flows were verified with widget
  tests against in-repo fakes and backend/SQL tests against real local
  Postgres (RLS, RPCs, triggers, migrations), not by driving the app
  against a live backend.
- **Usage limits.** Work was split into small agent batches (at most 3-4 at
  once, conflicting files kept in one agent) and committed between batches,
  so a usage-limit stop leaves at most one batch of partial edits. An
  hourly in-session check resumes interrupted work.
- **All data is demo data** (owner's statement, 2026-11-18). Local data may be
  reset; protections are still built in full for real use after launch.

## Step 1 — legacy UI

- The legacy UI was proven unused by an import graph from `main.dart`
  before deletion. Two legacy test contracts that still applied
  (unconfigured build shows the setup screen; Arabic search folding) were
  ported to the surviving UI.
- **Palette kept: "ocean"** (the default at the time). Sunset and midnight,
  the Settings palette picker and the saved palette preference were
  removed. The palette generator (`nutri_flow/tool/gen_ink_palettes.py`)
  now emits one palette for both the app and the PDF service.
- **PDF layouts and PDF themes were kept.** They are a product feature (the
  dietitian picks the document's design and colour per plan), separate from
  the app's own palette.
- The PDF request no longer sends a palette; the backend ignores the field
  if an older app build sends it (no 422 for old clients).

## Step 2 — structure and naming

- `lib/ui_v2` became `lib/ui`, then the feature-first layout in
  `docs/architecture.md`: `core/` (pure Dart), `data/`, `services/`,
  `routing/`, `theme/`, `widgets/`, `l10n/`, `config/`, `features/<name>/`.
- Supabase table access renamed `*Service` → `*Repository`; app-level
  `Ink*` types renamed `App*`; design-system types keep the `Ink` prefix
  (avoids clashes with Material names). Files holding a family of small
  widgets are named for the family (`buttons.dart`).
- No feature imports another feature: shared pieces moved down a layer;
  navigation goes through `routing/routes.dart`, which imports features
  (central routing, Navigator-based; no go_router migration).
- Backend: ruff config added, one format pass at 120 columns (the width
  with the fewest changed lines). Dev tools in `tools/` were kept (they are
  documented preview tools, not dead code).

## Step 3 — bugs and quality

- **Lints:** `very_good_analysis` 11.0.0, version-pinned, with the
  silent-failure rules promoted to errors. `public_member_api_docs` is off:
  this is an application with no external API readers.
- **Bug verification by reproduction:** every reported bug was fixed only
  after a test reproduced it on the old code; reports that could not be
  reproduced are recorded as such.
- **Deferred (product decisions):** (1) making the forced first password
  change fully atomic when clearing the flag fails after the password was
  set (low; the retry path now works); (2) true snapshots for helper drinks,
  supplements and allowed/forbidden lists when the library entry is deleted
  (the delete confirmation now states the effect truthfully); (3) a render
  concurrency limit for WeasyPrint (renders now run off the event loop in a
  thread pool; a semaphore or more workers is a deployment choice).
- **Behaviour changes worth knowing:** after a password change the app signs
  in again with the new password (the server now ends every session);
  existing installs sign in once after this update (install marker that
  clears a keychain session left by a previous install on iOS); the
  ending-soon banner refreshes on app resume.
- **Pagination:** patients and plans lists page from the server
  (`list_patients` / `list_plans`, page size 50, server-side search). Public
  foods, admin dietitians and shared foods were paged already or now are.
  Small bounded sets (recipes, tips, drinks, supplements, food lists of one
  clinic) still load whole. Side effects: the patients row shows "running
  until <date>" instead of a day ring; the new-plan picker lists newest
  patients first; the template sheet offers the newest 50 plans; the home
  screen looks for running plans in the last 31 days.
- **Language:** Arabic (default) and English, chosen in Settings. Exported
  PDFs stay Arabic (the document is for Arabic-reading patients and its
  layouts are RTL by design). Numbers stay Latin digits in both languages.
- **Server messages:** the app maps backend error codes to its own
  localized text and never shows a server's `message` or exception text.
- **Test fixtures** were fixed calendar dates and started failing as time
  passed; they are now anchored to the real today with the same offsets.
- **Screen-state matrix:** six looks per screen and state (the three required
  combinations plus three that pair every language/brightness/size/text
  scale at least once); content state runs in all 16 combinations. Tablet,
  landscape and reduced motion are covered by older policy tests, not the
  matrix. Long single words can still break mid-word at 2x text on a 320 pt
  phone; fixing that would mean shrinking text, which was ruled out.
- **Text-scale clamps removed** (nav bar labels, patient header): the
  project's own rule says never clamp, and the 2x matrix passes unclamped.
- **Autofocus** removed from cold-launch screens (sign-in, change password,
  onboarding); kept, marked `focus-ok`, in sheets the user opens to type.
- **Project check scripts:** `check_raw_values.sh` now scans UI layers only
  (network timeouts in services/data are not aesthetic values); platform
  checks for the image-compression plugin are annotated `adaptive-ok`.
  `check-widget-composition.sh` stays advisory: its GlobalKey and
  DateTime.now() rules would need a broad refactor (Form API, clock seam).

## Step 4 — security

- **Independent review first, fixes after:** the auditor agent saw only the
  owner's checklist and the code; its findings were then fixed by three
  agents with disjoint files, each fix proven by a test that failed before.
- **CORS:** default is no CORS at all (empty `ALLOWED_ORIGINS`): native
  clients do not need it and web is not a supported release target; `*` or
  exact origins must be set explicitly.
- **Password changes only through the backend** (database trigger + ticket).
  Side effect accepted: Supabase password-recovery / invite / magic links can
  no longer set a password; the admin reset is the recovery path.
- **Input limits:** 200 characters for names, 4,000 for notes, 32,000 for
  jsonb as text; 40 dishes / 60 foods / 40 blocks per day; 50 drinks or
  supplements and 300 list items per plan. Added NOT VALID then validated
  where existing rows fit, so the migration never fails on old data.
- **PDF renders** run in a child process with a timeout (100 s default,
  under the app's 120 s) and bounded concurrency.
- **Android app id** `com.techtoc.nutriflow` (iOS keeps
  `com.TechToc.nutriFlow`; the stores do not require them to match).
- **Disk full during the audit:** removed only regenerable artifacts created
  by this work (scratch copies, browser profiles, `nutri_flow/build`). Did
  not restart Docker Desktop (would restart the owner's `n8n`), did not
  install Postgres system-wide; the backend DB suite re-run is left as a
  blocking item for Step 7 after the owner restarts Docker.
- **Docker Desktop restart refused by the environment** (attempted after
  confirming the owner's `n8n` container has restart policy `always`). The
  backend DB suite and the image build stay blocked until the owner restarts
  Docker Desktop.
