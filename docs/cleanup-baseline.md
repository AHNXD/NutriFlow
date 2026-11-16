# Cleanup baseline

Recorded on 2026-11-16 at tag `pre-cleanup` (commit `74065a7`), before
any release-prep work. The final state is compared against this file in
`docs/cleanup-final.md`.

This is one git repository (a monorepo), not two: the Flutter app is in
`nutri_flow/`, the backend (FastAPI PDF + account service) is in
`NutriFlow-backend/`, and the database schema and migrations are in
`supabase/`. Tags and branches therefore cover both.

## Flutter app (`nutri_flow/`)

Toolchain: Flutter 3.47.5 stable.

| Check | Result |
|---|---|
| `flutter analyze` | **0 issues** (0 errors, 0 warnings, 0 infos) with `flutter_lints` 6 |
| `flutter test` | **716 passed**, 0 failed, 0 skipped |
| Dart files in `lib/` (excluding generated l10n) | 157 |
| Lines of Dart in `lib/` (excluding generated l10n) | 39,514 |
| Lines of Dart in `test/` | 7,520 |
| ARB keys (`app_en.arb` / `app_ar.arb`) | 61 / 61, no missing keys |
| Source lines holding a hard-coded Arabic string literal | ~1,685 lines in 77 files |
| `tool/check_font_bundling.sh` | pass |
| `tool/check_i18n_bans.sh` | pass |
| `tool/check_raw_values.sh` | pass |
| `tool/check-widget-composition.sh` | **fail** (2 hits) |
| `tool/check_adaptive.sh` | **fail** (`Platform.is*` in `recipe_service.dart`) |
| `tool/check_forms.sh` | **fail** (literal `'وجبة'` returned from a widget) |

Two UIs ship side by side: `lib/ui_v2/` ("Fresh Ink", default) and the
legacy UI (`lib/screens/`, `lib/widgets/`, `lib/ui/`, `lib/theme/app_theme.dart`)
behind `--dart-define=LEGACY_UI=true` (`lib/ui_flag.dart`).

## Backend (`NutriFlow-backend/`)

Toolchain: Python 3.14, run from a fresh virtualenv (the checked-in-place
`.venv` has a broken `pip` and no `pytest`). WeasyPrint needs Homebrew's
Pango: `DYLD_FALLBACK_LIBRARY_PATH=/opt/homebrew/lib`.

| Check | Result |
|---|---|
| `pytest` without a database | 70 passed, 11 skipped (database tests) |
| `pytest` with a local throwaway Postgres 16 (Docker, `NUTRIFLOW_TEST_DATABASE_URL`) | **151 passed**, 0 failed, 0 skipped |
| `ruff check app tests tools` (ruff 0.17.5 defaults, no project config) | **34 findings**: 17 RUF100, 7 B008, 5 I001, 2 RUF015, 1 SIM102, 1 SIM117, 1 RUF059 |
| Lines of Python in `app/` | 1,823 |

## How these were produced

```sh
# Flutter
cd nutri_flow
flutter analyze
flutter test

# Backend (Postgres is a local container, never a shared database)
docker run -d --name nutriflow-test-pg -e POSTGRES_PASSWORD=localtest \
  -p 127.0.0.1:55432:5432 postgres:16-alpine
cd NutriFlow-backend
python3 -m venv /tmp/nf-venv && /tmp/nf-venv/bin/pip install -r requirements-dev.txt "psycopg[binary]" ruff
NUTRIFLOW_TEST_DATABASE_URL=postgresql://postgres:localtest@127.0.0.1:55432/postgres \
DYLD_FALLBACK_LIBRARY_PATH=/opt/homebrew/lib /tmp/nf-venv/bin/python -m pytest -q
/tmp/nf-venv/bin/ruff check app tests tools --statistics
```
