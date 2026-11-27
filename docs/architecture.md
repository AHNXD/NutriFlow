# Architecture and conventions

NutriFlow is one repository with three parts:

| Folder | What it is |
|---|---|
| `nutri_flow/` | Flutter app (Android, iOS, macOS, Windows, web), Arabic first, RTL |
| `NutriFlow-backend/` | FastAPI service: plan PDF rendering, admin and account endpoints |
| `supabase/` | Postgres schema, row-level security and migrations (`schema.sql` + `migrations/`) |

The app reads and writes most data directly in Supabase; row-level
security decides what each signed-in user can see. The backend handles
what the app must not do with its own key: rendering PDFs, creating
dietitian accounts (service-role key) and password changes.

## Flutter app layout

Feature-first, over a shared foundation split by role. Dependencies point
downward only: `features → routing/widgets/theme → data/services → core`.
A feature never imports another feature; shared pieces live in a lower
layer, and navigation goes through `routing/`.

```
lib/
├── main.dart            # runs bootstrap(), nothing else
├── bootstrap.dart       # composition root: licences, Supabase, saved appearance, runApp
├── app.dart             # MaterialApp, theme, locale, session gate, first-run gate
├── config/              # build-time configuration (--dart-define values)
├── core/                # pure Dart, no Flutter import
│   ├── models/          # entities mirroring supabase/schema.sql
│   ├── nutrition/       # energy equations, exchange solver, macro math
│   └── text/            # formatting, Arabic search folding, digit normalisation
├── data/
│   ├── repositories/    # one class per table group; the only code that queries Supabase
│   └── providers/       # Riverpod state shared by several features
├── services/            # side effects that are not table access: auth, admin API,
│                        #   PDF service, secure session storage, haptics, debug log
├── routing/             # every navigation (routes.dart), the tab shell, library kinds
├── theme/               # design tokens, palette (generated), ThemeData, icons, appearance
├── widgets/             # shared design-system components and charts
├── l10n/                # ARB files and generated AppLocalizations
└── features/<feature>/  # one folder per surface: screens, sheets, feature-only providers
```

Tests mirror `lib/` (`test/core/...`, `test/features/...`). Cross-cutting
checks that belong to no single file (every screen renders, every sheet
opens, wiring between screens) are in `test/policy/`; fakes and harnesses
in `test/support/`.

## Naming

- Files and folders: `lower_snake_case`. Types: `UpperCamelCase`.
  Members, variables and constants: `lowerCamelCase`.
- A file is named after the single public type it holds
  (`plan_repository.dart` → `PlanRepository`). A file holding a family of
  small related widgets is named for the family (`buttons.dart` →
  `InkButton`, `InkIconButton`, `InkBackButton`). Riverpod providers for one
  entity are grouped in `<entity>_providers.dart`.
- Role suffixes say which layer a type belongs to:
  `…Screen` (a page), `…Sheet` (a bottom sheet), `…Notifier` (Riverpod
  state), `…Repository` (Supabase table access, in `data/repositories/`),
  `…Service` (any other side effect, in `services/`), `…Calculator` (pure
  maths in `core/`).
- Design-system types carry the `Ink` prefix (`InkButton`, `InkColors`,
  `InkSpace`) so they never collide with Material's widgets of the same
  role. App-level types use `App` (`AppShell`, `AppEntrance`).
- Imports are always `package:nutri_flow/...`, never relative.

## Localization

Arabic (default) and English, chosen in Settings and saved on the device;
layout direction follows the language. Exported PDFs stay Arabic.

- Every user-facing string is a key in `lib/l10n/app_en.arb` (template, with
  descriptions) and `lib/l10n/app_ar.arb`. `test/policy/l10n_policy_test.dart`
  fails the build on a hard-coded Arabic literal in `lib/`, a key missing in
  either language, an empty message, or placeholders that differ.
- Counted nouns use ICU plurals (Arabic has zero/one/two/few/many/other).
  Numbers print as Latin digits in both languages (the design's rule).
- Dates and counts: the `AppFormat` extension (`lib/l10n/app_format.dart`).
  Enum labels: `lib/l10n/app_labels.dart`. Typed failures to text:
  `lib/l10n/app_failures.dart`. Calculator wording: `core/` emits its working
  through the `CalcText` interface, implemented by `lib/l10n/app_calc_text.dart`,
  so `core/` stays pure Dart.
- Providers, repositories and services return typed values, never display
  text; widgets map them to messages. Server error codes are mapped in the
  app; a server's own `message` is never shown.

## Generated files (do not edit by hand)

| File | Generator |
|---|---|
| `lib/theme/ink_palettes.dart` | `python3 tool/gen_ink_palettes.py > lib/theme/ink_palettes.dart` |
| `NutriFlow-backend/app/pdf_palettes.py` | `python3 tool/gen_ink_palettes.py --python > ../NutriFlow-backend/app/pdf_palettes.py` |
| `lib/theme/ink_icons.dart` | `python3 tool/gen_ink_icons.py <lucide icons dir> lib/theme/ink_icons.dart` |
| `lib/l10n/gen/*` | `flutter gen-l10n` (also runs on `flutter pub get`) |
| `assets/pdf_thumbnails/*` (`<layout>-<theme>.webp`, `manifest.json`) | `python tools/render_thumbnails.py` from `NutriFlow-backend/` (dev requirements; on macOS `DYLD_FALLBACK_LIBRARY_PATH=/opt/homebrew/lib`). Rendered from the real PDF templates with the sample plan in `tools/sample_context.py`; `tests/test_pdf_thumbnails.py` fails while they are stale |
| `docs/pdf-samples/*` (`<layout>/<case>.pdf`, `<layout>/<case>/page-NN.png`, `README.md`) | `python tools/make_pdf_samples.py` from `NutriFlow-backend/` (same setup). Every design in the owner's four review cases, through the real renderer; deterministic, so a template change shows as a diff |

## Backend conventions

PDF templates share one page geometry. The margin token and the boxes
built on it live in `app/pdf_tokens.py`. `templates/page_geometry.css` is
rendered from them and included last. The logo box, the photo box and
the running header are macros in `templates/partials/page_kit.html`. A
layout styles those hooks but never sets page margins, page padding, or
the size of the shared boxes; `tests/test_pdf_geometry.py` enforces this.

A section every layout prints the same way is one shared partial under
each layout's own running header: the measurements summary
(`plans.pdf_measurements`) is `templates/partials/measurements.html` and
`templates/measurements.css`, included from `layouts/<id>/measurements.html`
after the cover. Its numbers come from `app/measurement_summary.py` and
`app/body_metrics.py`, which mirror the app's measurement catalog and
`lib/core/nutrition/body_metrics.dart`; both sides test against
`NutriFlow-backend/tests/data/body_metrics_vectors.json`.

Python 3.12, FastAPI. Modules are `snake_case`, one router per area in
`app/routers/`. Lint and format with ruff (`pyproject.toml`): `ruff check`
and `ruff format`, 120 columns. Client-facing errors are raised as
`HTTPException(..., detail={"code": ..., "message": ...})` with `from None`
so internal exception chains never reach a response.
