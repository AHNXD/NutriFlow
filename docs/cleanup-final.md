# Cleanup final state (Step 7)

Measured on 2026-11-19 on branch `release-prep`, tree of commit `958f2a4`
plus this step's documentation changes (no code changed in Step 7).
Compared against `docs/cleanup-baseline.md` (tag `pre-cleanup`, commit
`74065a7`). Every number below comes from a command run in Step 7; the
logs are in the scratch folder (`s7_*.txt` / `s7_*.log`).

This is one repository: app (`nutri_flow/`), backend
(`NutriFlow-backend/`) and database (`supabase/`). "Both repos" in the
plan means this one.

## Verification run (Step 7)

| Check | Command | Result |
|---|---|---|
| Flutter analyzer | `flutter analyze` (Flutter 3.47.5) | **No issues found!** exit 0 |
| Flutter tests | `flutter test` | **2,072 passed**, 0 failed, 0 skipped ("All tests passed!", 4 min) |
| `tool/check_raw_values.sh` | | pass (exit 0) |
| `tool/check_i18n_bans.sh` | | pass (exit 0) |
| `tool/check_forms.sh` | | pass (exit 0) |
| `tool/check_adaptive.sh` | | pass (exit 0) |
| `tool/check_font_bundling.sh` | | pass (exit 0) |
| `tool/check-widget-composition.sh` | advisory | **fail** (exit 1): the two known rules, `GlobalKey` (15 lines: Flutter's `Form` API and scroll-to anchors) and `DateTime.now()` outside a clock seam (16 lines) |
| Dart dependencies | `flutter pub outdated` | no security advisories; 2 discontinued transitive packages (`flutter_secure_storage_macos`, `js`); major upgrades available (Riverpod 3, share_plus 13, flutter_secure_storage 11) |
| Backend tests without a database | `pytest -q` | **238 passed, 197 skipped** (the DB tests), 1 deprecation warning (starlette test client) |
| Backend tests with a database | needs `nutriflow-test-pg` | **NOT RUN** — `docker start nutriflow-test-pg` fails: "read-only file system" (Docker Desktop's VM) |
| Backend lint (project config) | `ruff check app tests tools` | **All checks passed!** |
| Backend format | `ruff format --check app tests tools` | **62 files already formatted** |
| Backend lint (ruff defaults, as in the baseline) | `ruff check --isolated ...` | 8 findings: 7 B008 (FastAPI `Depends(...)` defaults, allowed in the project config), 1 RET501 (style) |
| Python dependencies | `pip-audit -r requirements.txt` and `-r requirements-dev.txt` | **No known vulnerabilities found** (both) |
| macOS release build | `flutter build macos --release` | **built**, exit 0: `NutriFlow.app` (Flutter reports 55.6 MB), id `com.TechToc.nutriFlow`, version 1.0.0 (1), entitlements sandbox, network.client, files.user-selected.read-only and the local ad-hoc `get-task-allow`. Not launched in Step 7; `nutri_flow/build` deleted afterwards (disk) |

## Compared with the baseline

| Measure | Baseline (`pre-cleanup`) | Now | Why it changed |
|---|---|---|---|
| Analyzer | 0 issues, `flutter_lints` 6 | 0 issues, `very_good_analysis` 11 (pinned) with silent-failure rules as errors | Far stricter rule set (Step 3a); every finding fixed, none suppressed file-wide |
| Flutter tests | 716 | 2,072 | Legacy-UI tests and screenshot tests deleted with the legacy UI (Step 1: 23 test files); new tests for every reproduced bug, the 1,426-case screen-state matrix, the l10n policy, brand, platform config and first-run walks |
| Dart files in `lib/` (without generated l10n) | 157 | 135 | Legacy UI removed (Step 1), dead code out (Step 2) |
| Lines of Dart in `lib/` | 39,514 | 31,085 | Same |
| Lines of Dart in `test/` | 7,520 | 16,046 (100 files) | New tests |
| ARB keys en / ar | 61 / 61 | 1,050 / 1,050, none missing either way | Every user-facing string localized (Step 3h-3i); English added as a full language |
| Source lines with hard-coded Arabic | ~1,685 in 77 files | 9 code lines in 3 files, all deliberate: Arabic letter folding for search (`core/text/fold.dart`), Arabic initials (`core/text/format.dart`), the PDF's default closing line (`plan_sheets.dart`, PDF content, allow-listed by the policy test) | `test/policy/l10n_policy_test.dart` fails on any other |
| Failing check scripts | 3 (`check-widget-composition`, `check_adaptive`, `check_forms`) | 1, advisory (`check-widget-composition`) | `check_adaptive` and `check_forms` fixed in Step 3k; widget-composition's two rules need a clock seam and a Form-API change (docs/decisions.md, Step 3) |
| Backend tests | 151 with a DB (70 + 11 skipped without) | 238 without a DB + 197 DB tests not run; 432 passed with a DB in the last run that had one (Step 4, before the disk filled, not the final tree) | New API, PDF, security and migration tests |
| ruff findings (defaults) | 34 | 8 (7 B008 by design, 1 RET501); 0 with the project config | `pyproject.toml` ruff config and fixes in Step 2 |
| Lines of Python in `app/` | 1,823 | 2,843 | Error shape, render sandbox, plan limits, audit trail |
| pip-audit | not recorded | 0 (was 11 in 4 packages at Step 4) | Upgrades in Step 4 (L2) |
| Supabase migrations | 14 | 23 | 9 new, none edited |

## Final report

### Commits

28 commits from `pre-cleanup` to `958f2a4` (plus this step's docs commit):
one or more per step, each step's commit message lists what it fixed.
`git diff --stat pre-cleanup..HEAD`: 663 files changed, 54,054 insertions,
28,132 deletions; 313 added, 107 deleted, 149 modified, 94 detected as
renames (`-M`).

### What was deleted (107 files)

- **Step 1, the legacy UI (75 files):** `lib/screens/` (22), the old
  `lib/ui/` (12), legacy `lib/widgets/` (6) and `lib/theme/`
  (`app_theme`, `tokens`, `primitives`, `breakpoints`, `pdf_miniatures`),
  the `LEGACY_UI` flag `lib/ui_flag.dart`, legacy-only providers, the
  Cairo font and its licence (the app no longer uses it; the backend still
  bundles Cairo for PDFs), old logo images in `assets/images/`, and the
  legacy and screenshot tests (`test/screenshots/` 12, 7 root test files,
  `test/legacy/`, `test/a11y/sweep_test.dart`). The sunset and midnight
  palettes and the palette picker went with them.
- **Step 2:** dead code (`lib/services/{exchange_food,patient,recipe}_service.dart`
  replaced by repositories, unused helpers), unused packages
  (`cupertino_icons`, `cached_network_image`).
- **Step 5:** the old brand images at the repo root (`appIcon.jpeg`,
  `logo.jpeg`, `logo_no_background.jpeg`).
- **Step 6:** `nutri_flow/docs/` (stale reviews and gap lists; the accounts
  plan moved to `docs/accounts.md`).

### What was moved (Step 2: 117 moves)

`lib/ui_v2` became `lib/ui` (Step 1), then the feature-first layout
(`docs/architecture.md`): old `lib/ui` → `lib/features/<feature>/` (30),
`lib/widgets/` (16), `lib/theme/` (5), `lib/routing/`, `lib/core/`,
`lib/services/`, `lib/app.dart`; `lib/models` → `lib/core/models` (23);
`lib/providers` → `lib/data/` (10) and features (2); Supabase services →
`lib/data/repositories` (8, renamed `*Repository`); tests moved to mirror
`lib/` (`test/features`, `test/policy`, `test/theme`, `test/core`,
`test/data`, ...). Git detects 94 of them as renames; the rest changed too
much to be matched.

### Bugs fixed (Step 3, each reproduced by a failing test first)

- **Async and errors:** taps that dropped Futures, context used after
  `await`, catch-alls; failures now reach the user; Undo restore failures
  reported.
- **Data loss:** plan drinks/food-list sheets opened while loading wiped
  the plan's choices on save; meal Undo lost its block; settings edits
  during a save were lost; deleting a recipe emptied existing plans, and
  unsharing a public food broke other dietitians' plans (plans now keep a
  snapshot); a failed plan save created the patient twice on retry; "apply
  order to all days" and day copies lost block order and snack names.
- **Auth and session:** forced password change never cleared its flag;
  sign-in, account load and refresh could spin forever (30 s timeouts);
  offline reported as sign-out; an iOS reinstall restored the previous
  user's keychain session; lists stayed failed after a renewal; status not
  refreshed on resume; `has_active_subscription` revealed other
  dietitians' status.
- **Admin:** orphaned auth users blocked an email; wrong "email taken"
  messages; phone validation; stale renewal preview; swiped-away sheets
  popped the page below.
- **Food and library:** entries being deleted could still be saved; dead
  photo URLs; copies republished under the copier's name; picker and
  server-side filters; weight validation.
- **PDF:** rendering blocked the event loop; meal foods cut off at
  PostgREST max-rows; HTML entities in footers; one malformed ingredient
  failed every export; failed logo fetches cached; shared PDFs left in
  temp; web sharing.
- **Calculator:** targets beyond what the database accepts; infants
  (age 0); comparison on a hidden activity level.
- **Screens:** plan builder error state crashed; overflows at 2x text and
  on a 320 pt phone across sheets, headers and rows; missing loading /
  error / empty states.
- **Backend:** one error shape for every response (no input or exception
  text echoed); the rate limiter never forgot idle callers (memory growth).
- **Scale:** patients and plans lists page from the server with server
  search.

### Security findings and fixes (Step 4, `docs/security-audit.md`)

Independent audit: 0 critical, 0 high, 5 medium, 9 low, 4 informational.
All medium and low fixed in code with failing-then-passing tests (commit
`66da434`); two partly:

- M1 password changes directly at GoTrue bypassed the backend's rules →
  trigger plus single-use backend ticket. M2 unbounded input and PDF
  renders → column limits, row caps, size check before render, child
  process with timeout, bounded concurrency. M3 storage buckets without
  size/type limits → 2 MB JPEG/PNG/WebP. M4 PDF image allowlist accepted
  `..` and WeasyPrint 66 CVEs → strict URL policy, own fetch, WeasyPrint 70.
  M5 Android release signed with the debug key under `com.example` →
  `com.techtoc.nutriflow`, signing from git-ignored `key.properties`.
- L1 admin take-over of a pre-registered user; L2 Python CVEs (fastapi /
  starlette, jinja2, python-dotenv, weasyprint); L3 public API docs; L4
  `PDF_REQUIRE_AUTH=false` failed open; L5 app accepted http URLs and
  secret keys; L6 Android backup on, iOS usage texts missing; L7 web CSP
  (partly: the web session stays in localStorage); L8 audit trail (partly:
  PDF-route refusals not logged, no screen); L9 container ran as root.
- Secret scan of all history: no service-role key, private key or DB
  password ever committed; the Supabase URL and publishable key are in old
  README history (public by design; rotate if the repo changes hands).
- Step 7 re-check: `pip-audit` clean, no Dart advisories, no keystore,
  `key.properties` or `prod.json` tracked by git.

### Where the brand files are (Step 5)

- `brand/` — `brand-guide.md` (colours, type, clear space, misuse, where
  applied), `logo/` (mark, wordmarks, horizontal / RTL / stacked lockups ×
  light / dark / mono / mono-reverse, SVG), `icon/` (app icon sources),
  `png/` (exports), `concepts/` (the two concepts not chosen),
  `tools/build_brand.py` (regenerates everything), `preview.png`.
- In the app: `lib/theme/brand_art.dart` (generated), `lib/widgets/brand.dart`,
  launcher icons for every platform, native launch screens; PDF covers
  print the mark when a clinic has no logo
  (`NutriFlow-backend/app/templates/brand_mark.html`).

### Choices made

All in `docs/decisions.md`, by step. The main ones: legacy UI removed,
palette "ocean" only, PDF layouts and themes kept; feature-first layout,
`*Repository` naming, no feature-to-feature imports; very_good_analysis
pinned with silent-failure rules as errors; bugs fixed only after a
reproducing test; server-paged patients and plans; Arabic (default) and
English, PDF stays Arabic; one backend error shape; no CORS by default;
password changes only through the backend (recovery links can no longer
set a password); input limits; logo "nun" chosen by an independent judge;
display name "NutriFlow"; Android toolchain moved to Flutter 3.47's
template versions (Gradle 9.3.1 / AGP 9.1 / Kotlin 2.4) instead of a
second JDK; macOS id `com.TechToc.nutriFlow`; iOS kept on CocoaPods for
now; camera usage text kept but reworded. Step 7 decisions: see the
Step 7 section of `docs/decisions.md`.

### What could not be run or verified

- **Backend database tests (197) were NOT RUN on the final tree.**
  Docker Desktop's VM is still read-only (`docker start nutriflow-test-pg`
  fails), Docker Desktop was not restarted (owner's rule), and a
  substitute local Postgres from a pip wheel was refused by the
  environment. This means the **9 new migrations, RLS, the password guard,
  input limits and admin audit SQL are not verified on the final combined
  tree** (each was verified by its own agent with the full DB suite before
  the disk filled: 432 passed). After restarting Docker Desktop:
  `docker start nutriflow-test-pg` and run the full suite with
  `NUTRIFLOW_TEST_DATABASE_URL` (README).
- **`docker build` of the backend image** was never run after the
  dependency upgrades (same cause).
- **No live end-to-end run**: no local Supabase stack could be started; the
  app was never driven against a real backend. Flows are covered by widget
  tests with fakes and by backend/SQL tests.
- **iOS**: the release build compiled in Step 6 (`--no-codesign`) but was
  never launched (no device; release mode does not run on the simulator);
  the launch storyboard is checked only by compiling. The pending Swift
  Package Manager migration could not complete (network).
- **Android**: the release was launched on an emulator only (Step 6), never
  on a phone; the pre-Android-12 launch screen is not seen; Step 7 did not
  rebuild Android or iOS (only macOS was rebuilt).
- **macOS**: no screenshot was possible (no screen-recording permission);
  the build is ad-hoc signed with `get-task-allow` (distribution signing
  is the owner's).
- **Web** is not a supported release target and was not re-tested.
- **Owner's manual tasks** (not doable here): Supabase dashboard settings
  and applying the migrations on staging, then production
  (`docs/security-audit.md`, "What the owner must do by hand"); Render
  environment; upload keystore and Play App Signing; Apple signing; store
  paperwork (privacy policy, Data safety, privacy labels, screenshots,
  reviewer account); trademark search for the mark (possible likeness to
  noon.com).
- **Left open in code**: form fields do not show the new server limits;
  no per-account row counts; PDF-route refusals not in the audit log; no
  audit screen; aurora PDF cover badge does not render (pre-existing);
  the advisory widget-composition rules; five Android plugins still apply
  the Kotlin Gradle plugin; major Dart dependency upgrades.
