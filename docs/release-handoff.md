# Release-prep handoff (for Steps 5–7)

Everything a fresh agent needs. Read this, then `docs/release-progress.md`
(status, open issues, last commits) and `docs/decisions.md` (choices made
and why). Layout and code conventions: `docs/architecture.md`. Security
state: `docs/security-audit.md`.

## Hard rules (from the owner)

- Never deploy. Never touch a production database or any hosted service.
  Never print or commit secrets. Do not read `nutri_flow/env/prod.json`
  (real configuration, git-ignored).
- The owner is away: do not stop to ask. Make the reasonable choice, log it
  in `docs/decisions.md`, continue. If you hit a usage limit, stop; the
  session resumes on its own.
- Commit after each step (and at checkpoints inside it). Do not start a step
  until the previous one passes analyze and tests.
- Keep `docs/release-progress.md` updated after every sub-task: done, next,
  open issues, last commit. It must be enough to resume from zero.
- All data is demo data; local data may be reset.
- Do not restart Docker Desktop and do not install system-wide software:
  both were refused by the environment. Report what you could not run.

## Repository

- One git repository: `/Users/ahn/Documents/App/NutriFlow`
  - `nutri_flow/` — Flutter app (Android, iOS, macOS, web). Riverpod 2,
    Supabase. Arabic (default, RTL) and English (LTR).
  - `NutriFlow-backend/` — FastAPI service: plan PDFs (WeasyPrint 70),
    admin and account endpoints.
  - `supabase/` — `schema.sql` plus `migrations/` applied in filename order.
- Branch: `release-prep` (created from tag `pre-cleanup`). Work and commit
  on this branch only.
- The "two repos" in the owner's plan are this one repo: one commit per
  step covers app, backend and database.

## How to verify

```sh
cd /Users/ahn/Documents/App/NutriFlow/nutri_flow
flutter analyze      # must print "No issues found!" (very_good_analysis, pinned)
flutter test         # 2,072 tests, all must pass (~4 min; policy tests included)
bash tool/check_raw_values.sh; bash tool/check_i18n_bans.sh; bash tool/check_forms.sh
bash tool/check_adaptive.sh;   bash tool/check_font_bundling.sh   # all exit 0
# tool/check-widget-composition.sh is advisory (known GlobalKey/DateTime.now hits)
```

Backend (a virtualenv outside the repo; the in-repo `.venv` has a broken pip):

```sh
VENV=/private/tmp/claude-501/-Users-ahn-Documents-App-NutriFlow/c80556c4-15fb-48ee-ae39-7ad3a3c27abd/scratchpad/venv
# if it is gone: python3 -m venv /tmp/nf-venv && /tmp/nf-venv/bin/pip install -r NutriFlow-backend/requirements-dev.txt
cd /Users/ahn/Documents/App/NutriFlow/NutriFlow-backend
DYLD_FALLBACK_LIBRARY_PATH=/opt/homebrew/lib $VENV/bin/python -m pytest -q   # DB tests skip without Postgres
$VENV/bin/ruff check app tests tools && $VENV/bin/ruff format --check app tests tools
$VENV/bin/pip-audit -r requirements.txt
```

Database tests need a local throwaway Postgres (never a hosted one):
`NUTRIFLOW_TEST_DATABASE_URL=postgresql://postgres:localtest@127.0.0.1:55432/postgres`
with the container `nutriflow-test-pg` (`docker start nutriflow-test-pg`).
**Currently blocked:** Docker's VM went read-only when the Mac's disk filled
(see open issues in `docs/release-progress.md`); 238 non-DB backend tests
run, 197 DB tests skip until the owner restarts Docker Desktop.

## Running the app

- `cd nutri_flow && flutter run -d macos` — without `--dart-define` values
  the app opens on its setup screen (no backend contacted). Do NOT pass
  `env/prod.json`.
- Release builds: `flutter build macos --release`, `flutter build apk
  --debug`, `flutter build ios --no-codesign`. An Android **release** build
  stops on purpose until `android/key.properties` exists (signing is the
  owner's job; see `android/key.properties.example`).
- Devices available here: macOS desktop, Chrome; an iOS simulator and an
  Android emulator (Pixel_9_Pro) are installed but not started.

## Brand and design facts (current state, before Step 5)

- App name: **NutriFlow** on every platform (Step 5).
- Ids: Android `com.techtoc.nutriflow`; iOS `com.TechToc.nutriFlow`.
- Palette in use (the only one; corrected 2026-11-19, no blue anywhere):
  the single colour source is `nutri_flow/tool/palette_seeds.json`:
  green `#2FD8A0` (the brand's primary colour, palette slot `accent`),
  companion Forest `#1A7053` (slots `companion`/`brand`; light `primary`),
  paper `#F3F7F5`, ink `#0B1210` (green-tinted greys); macros protein
  `#F0654A`, carbs `#F2B233`, fat `#E8508F`, fiber `#8DBF3A`; danger
  `#D8432F`. `brand/tools/build_brand.py` reads the same seeds through the
  generator (see `brand/brand-guide.md`, "Colour"). Derived light/dark colours (every text pair
  solved to ≥ 4.5:1) are generated into `nutri_flow/lib/theme/ink_palettes.dart`
  and the PDF copy `NutriFlow-backend/app/pdf_palettes.py`:
  `python3 tool/gen_ink_palettes.py > lib/theme/ink_palettes.dart` and
  `python3 tool/gen_ink_palettes.py --python > ../NutriFlow-backend/app/pdf_palettes.py`.
  `test/theme/ink_palettes_test.dart` re-checks contrast. Never hand-edit
  the generated files; change the seed file and regenerate.
- The PDF also has its own per-plan colour themes (`lib/theme/pdf_theme.dart`
  ↔ `NutriFlow-backend/app/themes.py`) and layouts (`fresh_ink` = the app's
  brand layout, plus aurora/editorial/minimal/bloom/noir). Keep them; the
  brand PDF layout should follow the brand.
- Fonts: Alexandria (display and numbers, variable) and IBM Plex Sans
  Arabic (body), bundled in `nutri_flow/assets/fonts/` with licences; the
  backend bundles Alexandria, IBM Plex Sans Arabic and Cairo for PDFs.
- Design system: tokens in `lib/theme/ink_tokens.dart`, theme in
  `lib/theme/ink_theme.dart`, components in `lib/widgets/` (`Ink*`).
  Raw colours / durations / radii belong only in `lib/theme/`
  (`tool/check_raw_values.sh`).
- Logo (Step 5, done): the chosen mark is "nun" (ن bowl + diamond dot);
  everything lives in `brand/` (see `brand/brand-guide.md`) and is
  regenerated by `brand/tools/build_brand.py` (scratch venv with fonttools,
  uharfbuzz, cairosvg, pillow), then `dart run flutter_launcher_icons`. The
  app draws the logo from the generated `lib/theme/brand_art.dart`
  (`lib/widgets/brand.dart`); launch screens are native files (no splash
  package); display name is "NutriFlow" everywhere (macOS bundle
  `NutriFlow.app`). Android builds need a JDK below 25 or a newer Gradle
  (see open issues in `docs/release-progress.md`).
- PDF header: the cover templates in
  `NutriFlow-backend/app/templates/layouts/<layout>/cover.html` print the
  dietitian's own logo when set (`app/logo_image.py`); the default when no
  logo is set is the place for the NutriFlow brand mark.

## Rules the code enforces (do not break them)

- Every user-facing string lives in `nutri_flow/lib/l10n/app_en.arb` and
  `app_ar.arb` (then `flutter gen-l10n`); `test/policy/l10n_policy_test.dart`
  fails on any hard-coded Arabic in `lib/`, missing keys or placeholder
  mismatches. English must read naturally. Exported PDFs stay Arabic.
- `test/policy/screen_matrix_test.dart` renders every screen in
  loading/empty/error/content × light/dark × ar/en × small phone × 2× text;
  any overflow fails. New screens (e.g. a splash or login change) must pass it.
- Imports are `package:nutri_flow/...`; features never import features.
- Backend errors: `{"detail": {"code", "message"}}`, raised `from None`.
- New SQL goes in a new migration file, never in an applied one.
- PDF page geometry comes from one margin token (`app/pdf_tokens.py`,
  `templates/page_geometry.css`): layouts never set page margins, page
  paddings or page heights, and use the shared logo box, photo box and
  running header (`templates/partials/page_kit.html`).
  `tests/test_pdf_geometry.py` checks every layout's rendered pages.

## Decisions so far (summary; details in docs/decisions.md)

Legacy UI removed (ui_v2 is the only UI, now `lib/features/...`); palette
"ocean" kept; feature-first structure; `*Repository` for Supabase access;
very_good_analysis with silent-failure rules as errors; every bug fixed
only after a reproducing test; patients/plans lists paginated; Arabic +
English with a language setting (PDF stays Arabic); one backend error shape;
security fixes M1–M5 and L1–L9 (see docs/security-audit.md), owner's manual
security list there; no live backend run was possible (no local Supabase).
