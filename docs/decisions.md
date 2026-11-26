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

## Step 5 — logo and brand

- **Name:** NutriFlow; the Arabic wordmark is the transliteration
  "نيوتري فلو" (no Arabic name existed). The OS display name is "NutriFlow"
  everywhere (Android label, iOS `CFBundleDisplayName`/`CFBundleName`, which
  were "Nutri Flow"; macOS `PRODUCT_NAME`, which was `nutri_flow`, so the app
  bundle is now `NutriFlow.app`, with the scheme and test host updated; web
  manifest; Linux window title). It is not localized, so the store and the
  home screen read the same. In the app, the logo's screen-reader label is
  localized (`brandName`).
- **Three concepts** were made as hand-written SVG on a 48 grid: *nun* (the
  Arabic letter ن as a bowl with a diamond dot), *wave* (one stroke writing
  "nu") and *closing-ring* (a ring that a dot completes). The wordmark is the
  same for all three.
- **Independent judge** (a fresh general-purpose subagent that did not
  design them) saw only the owner's criteria and the renders (24/48/512 px,
  colour and one colour, light and dark, lockups, app icon). Scores out of
  30: nun 27, wave 21, closing-ring 20. **Chosen: nun.** Its reasons: the
  only mark that comes from the Arabic side of an Arabic-first app; it still
  reads as a bowl and portion in Latin contexts; it has the strongest
  one-colour form and stays clear at 24 px. The judge rejected closing-ring
  as reading like a loading spinner, refresh icon or donut chart, and wave
  as a Latin-only "nu" monogram that loses its accent idea in one colour.
  Defects it noted, and what was done:
  - Accent dot only 1.7:1 on the light page: on light backgrounds the
    whole mark is the brand colour. The accent appears only on dark
    backgrounds and on the brand tile, the same rule the app's light/dark
    primaries follow. (Colours since corrected: see "Brand colour
    correction" below.)
  - Pixel snapping: arms are 8 units, which is 4 px at 24 px, and the
    diamond's corners sit on the pixel grid.
  - Pen-like heavier cup bottom: done (9.5 against 8).
  - Mark on the right in Arabic layouts: done (`-rtl` lockup, Arabic name
    first).
  - Possible likeness to noon.com in the Gulf: **not checked**. The owner
    should run a trademark search before launch (open issue).
  The other two concepts are kept in `brand/concepts/`; switching is
  `brand/tools/build_brand.py --chosen <id>`.
- **Colours unchanged:** the logo used exactly the palette's brand colours
  of the time (brand, accent `#2FD8A0`, ink, dark ink, onBrand white;
  superseded by "Brand colour correction" below). The seeds in `tool/gen_ink_palettes.py` did not change, so
  nothing was regenerated. The app draws the logo from
  `lib/theme/brand_art.dart` (generated SVG with colour placeholders),
  filled in from the palette slots at run time. `test/theme/brand_test.dart`
  checks that the brand files, the app's copy and the palette agree.
- **Type:** the wordmark is Alexandria 600, outlined by the build script
  (HarfBuzz shaping, so the Arabic joins correctly). Following the
  typography skill (at most 3 weights, none above 700, line height 1.1 or
  more), the app's hero style went from 800 to 700, line height from 1.05
  to 1.1 and tracking from -1.2 to -0.8 (about -0.02 em). App weights are
  now 400/600/700.
- **App icon:** iOS gets a full-bleed brand-colour square with no alpha.
  Android gets an adaptive icon (brand background, white mark with the
  accent dot, a white
  monochrome layer for Android 13 themed icons; the foreground is sized for
  the 16% inset that `flutter_launcher_icons` adds). macOS gets the rounded
  tile on Apple's 824/1024 grid. Web and Windows were regenerated too. All
  PNGs are rendered from the chosen SVG by `brand/tools/build_brand.py`
  (cairosvg in a scratch virtualenv; nothing installed system-wide).
- **Splash:** no splash package; the native launch screens were edited by
  hand. Light and dark page colours are the app canvases, with the rounded
  tile (96 dp/pt) in the centre. Android 12+ uses the system splash with the
  mark on a brand-colour circle. The first Flutter frame (session loading) shows the
  same tile, so the hand-over is seamless.
- **App bars:** the app has no Material app bars (root pages use large
  titles). The logo goes where the name used to be printed: the sign-in /
  change-password page, first-run onboarding, the setup screen and the admin
  sidebar header. The licence page keeps the plain name.
- **PDF header default:** when a dietitian has no logo, every cover layout
  prints the NutriFlow mark in its clinic badge, not the initials: the
  brand colour in Fresh Ink (the brand layout), and the plan theme's primary colour
  in the five other layouts, so it fits each of the eight themes. The PDF
  stays Arabic.
- **Old brand removed:** `appIcon.jpeg`, `logo.jpeg`, `logo_no_background.jpeg`
  at the repo root were deleted, and `assets/icon/app_icon.png` was replaced.
  The backend preview tool's stand-in clinic logo now uses
  `brand/png/mark-light-512.png`.
- **Pre-existing, not fixed:** the aurora PDF layout does not show its
  clinic badge (seen in a render without a logo; the cover rendered from
  the pre-Step-5 templates is the same). Left as an open issue for Step 6.

## Step 6 — release readiness

- **Android toolchain upgraded, not a second JDK.** Only Java 25 is on this
  Mac and Gradle 8.14 rejects it; installing a JDK 17/21 system-wide was
  not allowed. Flutter 3.47.5's own template now uses Gradle 9.3.1, AGP
  9.1.0 and Kotlin 2.4.0 (`flutter_tools/lib/src/android/gradle_utils.dart`),
  which run on Java 25, so the project moved to exactly those. AGP 9
  defaults to its new DSL and to built-in Kotlin, which the Flutter Gradle
  plugin does not support yet; `android.newDsl=false` and
  `android.builtInKotlin=false` are set, as in Flutter's template, and the
  app module no longer applies `kotlin-android` itself (the Flutter plugin
  applies it) and uses `kotlin { compilerOptions }` instead of
  `kotlinOptions`. Five plugins still apply the Kotlin Gradle plugin
  (Flutter prints a warning); they need newer plugin releases before a
  future Flutter makes that an error.
- **R8 stated explicitly.** Flutter enables code and resource shrinking
  for release by default; `isMinifyEnabled`/`isShrinkResources` are now
  written in `build.gradle.kts` (and checked by `platform_config_test`)
  so a template merge cannot drop them silently. `mobile_check.py`'s HIGH
  "signing password written in the Gradle file" is a false positive: the
  passwords are read from `key.properties` (git-ignored).
- **Obfuscation:** every store build uses `--obfuscate
  --split-debug-info=<dir outside the repo, one per version+build>`; the
  symbols must be kept with the artifact (README). Not wired into a script:
  there is no release pipeline in the repo, and the owner builds and signs.
- **Ids:** the macOS bundle id was still the template's
  `com.example.nutriFlow`; it is now `com.TechToc.nutriFlow`, the same as
  iOS (one Apple identity; the Mac App Store refuses `com.example`). The
  macOS copyright line no longer says `com.example`. The iOS/macOS test
  targets and the Linux `APPLICATION_ID` (`com.techtoc.nutriflow`, the
  Android id) were renamed too. `platform_config_test` fails if any
  platform file still carries `com.example`. Changing the macOS id means a
  developer Mac's saved session (sandbox container, keychain entry) is not
  found once: sign in again.
- **Permissions, checked against the code:**
  - Android: `INTERNET` only (Supabase, PDF service). image_picker uses the
    system photo picker, which needs no storage permission; no camera use.
    Nothing to remove; a test now pins the set. The merged manifest is
    checked from the release build (see release-progress).
  - iOS: `NSPhotoLibraryUsageDescription` kept (gallery picking).
    `NSCameraUsageDescription` **kept, reworded**: the app never opens the
    camera (`ImageSource.gallery` in all three pickers), but
    `image_picker_ios` calls `AVCaptureDevice requestAccessForMediaType:`,
    and App Store upload validation rejects a binary that references a
    privacy API without its purpose string (ITMS-90683). The old text
    ("uses the camera when you choose to take a photo") claimed a use the
    app does not make; it now says the camera is not used and photos come
    from the library (Arabic and English).
  - macOS release entitlements: sandbox, `network.client`,
    `files.user-selected.read-only` (the picker's open panel). All used;
    the debug-only `network.server` and `allow-jit` stay in
    `DebugProfile.entitlements` for the Flutter tool. Pinned by a test.
  - No privacy manifest of the app's own: the Runner code calls no
    required-reason API; the plugins and the Flutter engine ship their
    own `PrivacyInfo.xcprivacy`.
- **First run:** the walk test (`test/features/onboarding/first_run_test.dart`,
  Arabic and English) found one empty state without an action: the public
  food bank of a new clinic ("No one has shared any foods yet") now offers
  "Add your first food". The libraries' empty states keep their single
  line, because the screen's own add button sits right under it (an action
  in the empty state too would show two identical buttons).
- **READMEs rewritten from the code:** root (what the parts are, local
  run, first admin, tests, release pointers), app (the three
  `--dart-define` names from `lib/config/env.dart`, run, tests and policy
  checks, release builds per platform with signing and obfuscation), and
  backend (endpoints, every variable in `app/config.py`, local run,
  database, `create-admin`, tests, PDF designs, Docker). Removed as stale:
  the spec-roadmap checklist, the exchange-system status list, the "debug
  key / com.example" release notes, `PDF_REQUIRE_AUTH`, the five-design /
  forty-combination count (there are six designs), the long Render
  click-through (deploying is the owner's job; a short note remains) and
  the claim that pinging `/health` keeps Supabase awake (it does not touch
  Supabase).
- **`nutri_flow/docs/` removed.** `backend-gaps.md`, `product-review.md`
  and `design-review-2026-11-12.md` described the app before accounts and
  before the cleanup (paths such as `lib/ui/`, "no sign-in", "RLS
  `allow_all_v1`"); everything they asked for is done or recorded in
  `docs/decisions.md` and `docs/security-audit.md`, and git history keeps
  them (tag `pre-cleanup`). `accounts-plan.md` still described the current
  model accurately, so it moved to `docs/accounts.md` as a reference (the
  "today" table, branch notes and the superseded security section dropped).
- **iOS project migrations kept.** The first `flutter build ios` applied
  Flutter 3.47's own migrations: minimum iOS 13.0 → 15.0 (the oldest this
  Flutter supports; `ios_deployment_target_migration.dart`) in the Xcode
  project, `Podfile` and `AppFrameworkInfo.plist`, and the UIScene
  migration (`AppDelegate` registers plugins through
  `FlutterImplicitEngineDelegate`; `UIApplicationSceneManifest` with
  `FlutterSceneDelegate` in `Info.plist`). They are Flutter's templates,
  the release build compiles with them, and Apple is making scenes
  mandatory, so they stay. `Podfile.lock` was refreshed by `pod install`
  (sqflite gone, secure storage and printing listed).
- **iOS stays on CocoaPods for now.** Flutter also tried to move the iOS
  project to Swift Package Manager; that needs to clone SDWebImage from
  GitHub, and the clone failed three times on this network, so Flutter
  rolled the change back. The verification build was made with
  `enable-swift-package-manager: false` put in `pubspec.yaml` for that one
  command and removed straight after (the committed pubspec is unchanged).
  On a good connection the next `flutter build ios` will try the SPM
  migration again; that is expected (macOS already uses SPM).
- **Android release verified with a throwaway key.** A one-day RSA key
  made with `keytool` in the scratch folder (outside the repository) and a
  temporary `android/key.properties` (git-ignored) signed one
  `flutter build apk --release --target-platform android-arm64 --obfuscate`
  build; both were deleted right after. arm64 only, to download one
  engine (the network here ran at tens of KB/s and dropped twice). The
  merged manifest asks for `INTERNET` plus AndroidX's own signature-level
  `DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION` (not a user-visible
  permission). The real upload key stays the owner's job.

## Step 7 — final verification

- **Every check re-run fresh** on the final tree; results and the
  comparison with the baseline are in `docs/cleanup-final.md`. Nothing
  failed, so no code was changed in Step 7.
- **Database tests still not run.** `docker start nutriflow-test-pg` still
  fails ("read-only file system"); Docker Desktop was not restarted (owner's
  rule). A throwaway Postgres from the `pgserver` wheel's binaries, in the
  scratch folder, was tried as a substitute and refused by the
  environment's permission check, so it was dropped (the wheel was removed
  again). The 197 DB tests and the 9 new migrations stay unverified on the
  final tree.
- **Corrections to earlier notes:** the throwaway Android signing key from
  Step 6 (`throwaway.jks`) was still in the scratch folder (outside the
  repository, never committed), although Step 6 says it was deleted; it is
  deleted now. `docs/release-handoff.md` gave 235 non-DB backend tests and
  "~2,050" Flutter tests; corrected to the counts measured now (238, 2,072).
- **Not changed:** ruff's default rule set (no project config, as in the
  baseline) reports 7 B008 (FastAPI's `Depends` idiom, allowed in the
  project config) and 1 RET501 (style, not in the project's rule set); the
  project's own `ruff check` is clean. Dependency upgrades shown by
  `flutter pub outdated` (Riverpod 3, share_plus 13, secure storage 11) are
  major versions and were left for after the release.

## Brand colour correction (2026-11-19)

The owner's decision: no blue anywhere in the brand. The primary brand
colour is the green the theme already used, `#2FD8A0` (unchanged), with one
companion, **Forest `#1A7053`** (option A of `brand/color-options.png`:
the green's own hue, 160°, deeper; white on it 6.02:1, it on paper 5.57:1,
it against the green 3.28:1).

- **Single source:** `nutri_flow/tool/palette_seeds.json` holds every seed
  (green, companion, paper, ink, the four macros, danger). How each
  consumer reads it:
  - `nutri_flow/tool/gen_ink_palettes.py` loads it (`load_seeds()`) and
    generates `lib/theme/ink_palettes.dart` and
    `NutriFlow-backend/app/pdf_palettes.py`;
  - `brand/tools/build_brand.py` imports the generator and takes the logo
    colours from `derive()`'s slots (so the files use the palette's exact
    values, derived ones included), and writes the platform colours too:
    Android `colors.xml` / `splash_colors.xml` (light and night), the iOS
    `LaunchBackground` colour set and the storyboard's copy, the
    `flutter_launcher_icons` colours in `pubspec.yaml`, `web/manifest.json`;
  - the app draws the logo from `lib/theme/brand_art.dart` filled in from
    the palette at run time (`lib/theme/brand.dart`);
  - the PDF reads `pdf_palettes.py` (Fresh Ink layout and its mark).
  JSON rather than a Dart or Python constant, so both languages and the
  Dart test (`test/theme/brand_test.dart`) read the same file without
  importing each other.
- **Role mapping** (new `InkColors.companion` / `onCompanion` slots, also
  in the PDF palette with `accent`):
  - light: `primary` = companion with white text; `brand` (hero tiles,
    brand cards) = companion; `progress` = companion; the green (`accent`)
    is the secondary/accent fill with ink text; the logo is all companion
    (dot included); the app icon, launch tile and PDF band are companion
    with a white mark and the green dot.
  - dark: `primary` = the green with ink text (10.33:1); `brand` = companion
    as a secondary fill with white text; `progress` = the green; the logo is
    the light-ink mark with the green dot.
  - Numbers on the companion (`onBrandAccent`) are the green lifted to
    4.51:1, `#A2EED5`. The generator now asserts that the green itself is
    never moved by the solver.
- **Neutrals re-tinted** from blue-grey to slightly green-tinted grey (hue
  about 150–170°, HSL saturation 0.2–0.25 at most; no slot in the blue
  range, which `ink_palettes_test.dart` now checks). Paper and ink were
  chosen at hue 160° with the same WCAG luminance as before; the derived
  steps are now defined as the old palette's contrast steps (`STEPS` in
  the generator) instead of HSL lightness, because at the same HSL
  lightness a green is brighter than a blue. Every text pair kept its
  ratio within 0.03. New values (the old blue ones are deliberately not
  repeated here, so a search for them finds nothing; see
  `lib/theme/ink_palettes.dart` at e0b78e9):
  - light: canvas `#F3F7F5`, surface `#FCFDFC`, sunken/disabled
    `#E0EBE5`, hairline `#C5D9CF`, ink/inverse/shadow/scrim/selected
    `#0B1210`, inkMuted/onDisabled `#636967`, onInverse/onSelected
    `#F7F9F8`, onInverseMuted `#A4A8A7`, pressed `#140B1210`.
  - dark: canvas `#0B1110`, surface `#101A18`, sunken/disabled `#162420`,
    hairline `#233631`, ink/onInverse/selected `#F7F9F8`,
    inkMuted/onDisabled `#868A89`, inverse `#21332E`, onInverseMuted
    `#ACB4B1`, shadow/scrim `#030404`, pressed `#1AF3F7F5`.
  - brand (both modes): brand/companion `#1A7053`, brandDeep `#155B44`,
    onBrand/onCompanion `#FFFFFF`, onBrandMuted `#D3E4DE`, onBrandAccent
    `#A2EED5`; accent `#2FD8A0` with onAccent `#0B1210`. Macro fills,
    macro text variants and danger did not change.
- **Macros:** distance to the new pair (CIEDE2000 / CIE76 / hue gap):
  protein vs green 66.3 / 111.0 / 150°, vs Forest 58.0 / 92.4 / 150°;
  carbs vs green 41.0 / 85.6 / 120°, vs Forest 47.8 / 82.6 / 120°;
  fat vs green 80.1 / 121.4 / 175°, vs Forest 67.1 / 97.9 / 175°;
  fiber vs green 20.2 / 47.0 / 78°, vs Forest 34.0 / 58.1 / 77°.
  The closest pair, fiber against the green, is well above a just-visible
  difference and above the palette test's floor (CIE76 30), and the green
  is not one of the macro data series. **Verdict: no macro re-tuned.**
  (For comparison, fat against the old blue was 36.4 CIEDE2000.)
- **PDF:** Fresh Ink's cover band is the companion; with no clinic logo the
  mark sits straight on the band, white with the green dot (no white
  badge). A clinic logo keeps its white badge. The other five layouts
  print the mark in the plan theme's primary colour, as before; the
  default theme is emerald (green), so no default is blue.
- **Kept, not identity:** the PDF's per-plan colour themes
  (`lib/theme/pdf_theme.dart` ↔ `app/themes.py`) are a colour the
  dietitian picks for a document. They still include `ocean` (`#0284C7`,
  `#38BDF8`, dark `#075985`, soft `#F0F9FF`, tint `#E0F2FE`), `orchid`
  (`#4F46E5`, `#A855F7`, `#3730A3`, …) and the cool grey `charcoal`
  (`#3F4A5A`, `#7A889B`, `#1E2733`, …). The `noir` layout's own design
  greys are cool too. None is a default (theme default `emerald`, layout
  default `aurora`).
- **`brand/color-options.png`** (the comparison sheet the owner chose
  from) is left untracked: it shows the rejected options and the old
  neutrals.

### Brand colour correction — review follow-ups (2026-11-19)

- Independent reviewers checked the recolour (blue hunt over text and every
  raster image; visual/contrast review). Fixed: Forest used as an icon colour
  on dark surfaces (2.95:1) now uses `primary`, with a guard test
  (`test/theme/brand_usage_test.dart`); the brand PDF's page numbers and
  generic greys use the palette's green-greys; the noir layout's blue-greys
  re-tinted at the same luminance (#151917, #242a28); the blue band in the
  mock PDF test fixture recoloured; brand-guide figures corrected.
- `brand/color-options.png` (the A/B/C decision sheet, which shows the old
  neutrals) moved to `docs/archive/brand-color-options-2026-11-19.png` as the
  record of the decision, so `brand/` holds no old-identity colour.
- Left as is: in dark mode, accent-kind buttons are the green like primary
  buttons (the preview showed Forest for the secondary); the brand preview's
  caption shows the Arabic letter as a box (caption font, pre-existing).
- The backend Docker image could not be built here: pip timed out three
  times on this network (files.pythonhosted.org). The Dockerfile now sets
  PIP_DEFAULT_TIMEOUT=120 and PIP_RETRIES=10; Render builds the image in its
  own network.

## Production rollout (2026-11-19)

The owner asked for the final Supabase and Render steps and chose: use the
Supabase dashboard in Chrome, deploy Render by pushing `main`, apply the
Auth hardening. The never-print/never-commit-secrets rule still held;
`nutri_flow/env/prod.json` was not read.

- **Order:** database first, then the backend straight after, because the
  password guard refuses password changes that lack a ticket from the new
  backend. The gap was a few minutes; all data is demo data.
- **Backup:** before any change, every public table was copied into the
  schema `backup_20261119` (21 tables). The API roles cannot read it (grants
  revoked). Drop it once the release looks good:
  `drop schema backup_20261119 cascade;`
- **Migrations:** a read-only detection query showed which migrations were
  already in production. The 9 missing ones were pasted one at a time, in
  filename order, into the SQL editor. Each paste was checked against the
  file's character count. All 9 ran with "Success", and a verification
  query afterwards reported all 9 as applied. The storage buckets
  show 2 MB with the three image types; `pgrst.db_pre_request` is set on
  `authenticator`.
- **Render:** `main` fast-forwarded to `cb19f06` and pushed. Auto-deploy is
  off on the service, so a manual deploy of `cb19f06` was started; it is
  Live. The environment was already clean: no `PDF_REQUIRE_AUTH`, no
  `ENABLE_API_DOCS`, no `ALLOWED_ORIGINS`. Read-only smoke test:
  `/health` 200; `/docs` and `/openapi.json` 404; PDF, admin and account
  routes without a token 401; HSTS, CSP, nosniff and DENY headers present.
- **Auth, applied:** secure password change (recently signed in) and
  "require current password" on. This does not affect the app, because
  every password change goes through the backend's service-role call,
  which checks the current password itself. The minimum password length
  went from 6 to 10, the backend's own rule.
- **Auth, already set:** public sign-ups off, anonymous sign-ins off,
  confirm email on, secure email change on, access-token expiry 900 s,
  refresh-token rotation on with a 10 s reuse interval. Rate limits are at
  the defaults (30 per 5 minutes for verify/OTP, 150 for token refresh).
- **Auth, deliberately not set:**
  - Required character classes: left at none. `temporary_password()`
    guarantees only letters and digits, and the backend's `check_strength`
    is the single place that judges strength. A Supabase character rule
    could reject the admin's own temporary passwords.
  - Leaked-password protection: refused by Supabase ("available on Pro
    Plans and up"), so it is off.
  - Session time-box and inactivity timeout: Pro only.
  - Magic link / OTP left on. Sign-ups are off, so it only reaches existing
    accounts, and the app does not use it. Turning it off is a reasonable
    extra step for the owner.
  - The Site URL is the default `http://localhost:3000` with no redirect
    URLs. The app sends no email links, so nothing breaks today. Set it to
    the real domain when one exists.
- **Not done in production:** checking that `PUT /auth/v1/user` with a
  user token is refused, and a real PDF export. Both need a signed-in
  account, so the owner does them once, from the app.

## Post-release 1 (2026-11-20, branch `post-release-1`)

Seven owner items, worked in order, one commit each. The owner said not to
ask: every choice below was made here, with its reason.

### Item 1 — the dietitian profile is admin-only

- **The database is the single enforcement point, not a new backend
  endpoint.** The app writes `dietitian_profile` straight through PostgREST,
  so a backend check would leave that door open. A `BEFORE INSERT OR UPDATE
  OR DELETE` trigger (`guard_dietitian_profile`) raises SQLSTATE 42501,
  which PostgREST returns as **HTTP 403**, for any write by a non-admin. It
  compares the whole row except `updated_at`, so columns added later are
  covered too. The owner's `FOR ALL` policy stays on purpose: without it a
  crafted PATCH would match 0 rows and return 200 `[]` instead of 403.
  Column `REVOKE`s were rejected: admins and dietitians share the
  `authenticated` role.
- **New columns `clinic_name` and `photo_url`.** Neither existed. `name`
  stays the dietitian's printed name (the "prepared by" signature).
  `clinic_name`, when set, is the clinic title on the cover and in the
  footer; otherwise `name` is used.
- **Admin edits go through RLS (`dietitian_profile_admin`), not the
  backend**, as packages already do, and every insert, update and delete is
  audited by a trigger (`dietitian_profile_updated`, a before/after diff).
  An admin can only assign a profile to a dietitian account. Nobody but the
  service can change a profile's `owner_id`, so audit rows always stay with
  the right dietitian.
- **Images:** only an admin may write to the `dietitian-logo` bucket, and
  only into a dietitian's folder. Each upload is a new object
  (`<dietitianId>/logo-<uuid>.<ext>`, `photo-<uuid>.<ext>`), never an
  overwrite, so the printed image changes only when an audited row points
  at it. After each admin save, objects the row no longer uses are deleted
  (best effort). Type (JPEG/PNG/WebP from the file's bytes) and size
  (2 MB) are checked in the app before upload and by the bucket limits on
  the server. `logo_url`/`photo_url` must point into `dietitian-logo`; the
  migration cleared the few links into `recipe-images`. That is the only
  change it makes to existing rows.
- **The printed name on plans can't be changed per plan.** `plans.dietitian_name`
  was free text printed on every cover, which would have kept the
  account-sharing loophole open. A trigger now sets it from the profile
  (else the account's name) on every dietitian insert or update. When a
  profile name exists, the PDF also prints it in place of an older plan's
  stored text. Stored plan rows were not rewritten.
- **`accounts` is read-only to clients** (`insert/update/delete/truncate`
  revoked from `anon` and `authenticated`). Before, a crafted PATCH returned
  200 with 0 rows; now it gets 403. Nothing in the app writes it.
- **Password, theme and language:** theme and language were already
  device settings and are unchanged. There was no voluntary password
  change, only the forced first one. Settings now has "Change password"
  (current, new, confirm), using the backend's existing `current_password`
  check. A wrong current password has its own message.
- **Onboarding removed.** Its only step was typing the profile name, which
  a dietitian can no longer do. A dietitian with an empty profile goes
  straight to the app. The new-plan sheet shows the dietitian's name read-only.
- **Rollout note (owner):** apply `20261120100000_profile_admin_only.sql`
  before deploying this app build. An older app build would get 403 when
  saving the profile, which is the intended effect.

### Item 2 — plan structure: recipes and portions

**Decision: one plan type, the owner's suggested default, built on what
the code already had.** A plan is days → ordered meal blocks (`day_meals`),
and each item in a block is either a **dish** (`plan_meals`: a recipe from
the bank or a hand-written dish, with ingredients, steps and a photo) or a
**portion** (`meal_food_items`: a number of exchange-list servings, either
of a specific bank food or, new, of a food group alone, e.g. "2 starch").
A plan **style** (`plans.plan_style`: `recipes` | `portions` | `mixed`) is
chosen when the plan is created and can be changed later.

Why:
- **Two plan systems would duplicate everything for no gain.** The code
  never had two: `plan_kind` was only ever a README TODO. Days, blocks,
  ordering RPCs, copy-day, templates, sharing, caps, RLS and the PDF loader
  all work on the one structure. A second system would mean two builders
  and two PDF paths, and a dietitian could not mix a recipe breakfast with
  portion-based lunches.
- **The two item tables stay separate** (not merged into one "item" table).
  A dish and a portion have different shapes (ingredients/steps/photo vs.
  count/exchanges/kcal). Each table carries its own snapshot rules
  (copy-on-delete of recipes, private-food link clearing), caps (40 dishes
  and 60 foods per day), image and size rules, and RLS checks. Merging them
  would mean rewriting and backfilling all of that, with no gain for the
  user. The common parent (`day_meals`) already makes them "items of a meal".
- **Style sets defaults, never limits.** It picks the block's primary Add
  action in the builder: recipes opens the dish sheet, portions the new
  portion sheet, and mixed asks which. It also picks how the PDF lays out
  the day. Any plan can still hold both kinds, so changing a style never
  hides or loses an item.

Details:
- **Group-only portions:** `meal_food_items.exchange_group` (the six
  `ExchangeGroup` values) and `note` (≤ 200 characters). `name` is now
  nullable, with `name or exchange_group` required. Such a row stores
  `exchanges = [{group, count}]`, so every totals path is the same, and
  its kcal comes from the exchange values at the skim-milk / lean-meat
  assumption that bank foods already use. The group's name is never
  stored: the app shows it in the reader's language, the PDF in Arabic.
  "Choose a specific food instead" opens the food bank filtered to that
  group. Portion counts can now be edited after adding (0.5–20 everywhere).
- **One shared order per block:** a new dish or portion goes after the
  last item of either kind, and readers sort by (order, dish first, id).
  The app now breaks ties by id too, as the PDF does.
- **PDF:** a recipes-style plan prints byte-for-byte as before (tested
  against the previous output in all six layouts). A portions plan prints
  each meal as portion lines, with a per-meal exchange sum and a per-day
  totals strip. A mixed plan interleaves full dish cards and portion lines
  in block order, plus the totals strip. All six layouts support both.
- **Migration (`20261120110000_plan_style.sql`), lossless:** each existing
  plan's style is derived from what it holds. Foods and no dishes give
  portions, both give mixed, and anything else gives recipes. Re-running
  it never overwrites a chosen style, and `updated_at` is left untouched.
  One deliberate row change: in plans that become mixed, each block's
  portions get order numbers after its last dish, so those blocks still
  read dishes-then-portions exactly as they did. Nothing else in the item
  tables changes. Older rows that break later size rules (NOT VALID checks)
  cannot make the migration fail; the rules are lifted around the backfill
  and restored as they were.
- **Kept as is:** a plan created from a template keeps the style the
  dietitian just chose rather than copying the template's. Portions are not
  draggable (dishes already were; not part of the request). A recipes→mixed
  switch can reorder a block, because mixed shows the shared stored order.
- **Not done (follow-up):** per-plan exchange targets carried over from
  the calculator's exchange solution, so a portions plan could show
  "4 of 6 starch". The calculator computes them but no plan stores them yet.
- **Rollout note (owner):** apply the migration, then ship this app build
  before anyone uses group portions. An older app build reads a group
  portion's empty name as "" and drops its group, so its copy-day and Undo
  of such a row are refused by the database.

### Item 3 — the app logo inside the app

- **Drawn from the generated vector art** (`lib/theme/brand_art.dart`,
  built from `brand/logo/*.svg` by `brand/tools/build_brand.py`) with
  flutter_svg, so it is sharp at every size and pixel density. The 512 px
  PNGs are never used in the app. No art was regenerated: the existing mark
  and lockups, plus a white "reverse" colouring that is checked against
  `brand/logo/mark-mono-reverse.svg`, cover every case.
- **Main screens (home, patients, plans, food bank, admin pages)** show the
  horizontal lockup, mark plus "NutriFlow" over "نيوتري فلو", at 32 px at
  the top of the shared header (`InkRootPage`). That one place covers every
  main screen. Arabic uses the right-to-left lockup (Arabic name first,
  mark on the right). The mark is never mirrored. The light theme uses
  Forest; dark uses the near-white mark with the green dot. It is a
  fixed-size picture (it does not grow with the text size), and screen
  readers hear the app name once.
- **"App bars where a title is shown":** the app has no Material app bars.
  Pushed screens have a top bar (back button and actions) and print their
  title below it. At 320 pt with 2× text the full lockup does not fit next
  to the back button and actions, and the brand guide says to use the mark
  alone below a 24 px lockup. So those top bars show the **mark** (24 px)
  beside the back button.
- **No duplicates:** the wide admin layout already shows the lockup in its
  side rail, so its pages don't repeat it (`BrandScope`). The compact
  layout shows it in the page header.
- **Patient profile:** its header sits on the Forest band, so it shows the
  white mark, and only while the header is open. Collapsed, the mark next
  to the patient's Arabic name read as the letter ن joined to the name
  (found in review), so it gives way to the name. For the same reason the
  mark is never placed right before a title in a top bar.
- **Login:** the sign-in screen (and change-password, subscription-ended
  and setup) already showed the 40 px lockup. It was checked in light,
  dark, Arabic and English and left as it was.
- **Screenshots on demand:** `test/theme/brand_screens_snapshot_test.dart`
  renders the main screens in light/dark × Arabic/English at phone size and
  at 320 pt with 2× text. It is skipped unless `NF_SNAPSHOTS=1`
  (with `NF_SNAPSHOT_DIR`), so a normal `flutter test` stays fast.
- **Seen in the screenshots, not changed (outside this item):** at 320 pt
  with 2× text the bottom navigation labels are cut short, and a few large
  titles break mid-word (sign-in, calculator). The PDF preview share
  button clips a glyph in Arabic dark at 2×.

### Item 4 — support contact and app branding in every PDF

- **Stored on the server in a one-row table `app_settings`**
  (`support_phone`, `support_email`, `support_website`, `updated_at`,
  `updated_by`). The row's id is the boolean `true`, so a second row cannot
  exist. Only an admin can read or update it, through RLS. Clients can't
  insert or delete. The PDF service, which uses the service role, can only
  read it. Dietitians don't need it: they see it on every exported PDF.
  Every change is audited (`app_settings_updated`, before/after per field).
  A trigger sets `updated_by`, so the value can't be forged.
- **Admin screen:** a new Settings tab in the admin area holds the support
  number, email and website. Its note says they print in the footer of
  every exported PDF and that an empty number prints only the logo and the
  name. The app requires at least 3 digits in the number, the same rule as
  dietitians' phones; the database rule is looser. Pasted invisible
  characters are cleaned before saving.
  The admin had no way to change language or theme, so the same tab now
  has those controls too. They were moved to `lib/widgets/` so both
  settings screens share them. With five tabs, the admin bottom bar uses
  short labels ("Home", "Foods") and sizes each tab to its label. Page
  titles and the wide-layout rail keep the full names.
- **Footer on every page of every PDF** (cover, overflow pages, closing;
  all six layouts and all three plan styles). It is one repeating element
  in the bottom margin, on the end side in Arabic. It shows the logo with
  the app name as the **outlined** right-to-left lockup, generated from the
  brand files by `build_brand.py` (the brand guide forbids typing the name),
  at 6.4 mm, the lockup's minimum size. It sits on a small white rounded
  backing, so it reads on every cover colour.
  - With a number set, the number follows, then the email and the website
    (without `https://`) when set.
  - With no number, it shows the logo and name only, and no email or
    website either, as the owner described.
  - Contact values are wrapped so a `+` or an address keeps its order in
    right-to-left text.
- **No collisions:** the page number and Fresh Ink's clinic footer stay
  where they were. A very long email or website can make the footer taller
  than the logo row; the renderer then measures it and deepens the bottom
  margin of content pages by the difference, so no page text runs under it.
  Realistic contacts never trigger this, so page breaks don't change. Two
  layouts were adjusted so their own text clears the footer: Editorial's
  closing signature and Noir's frame.
- **Older database:** if `app_settings` doesn't exist yet, the PDF still
  renders, with the logo and name only. A database outage still fails the
  export, as for the other optional tables.
- **Known, not changed (older than this item):** Fresh Ink's clinic footer
  prints a dietitian's phone with its digit groups reversed (no right-to-left
  isolation in that CSS string). Editorial's closing page types "NUTRIFLOW"
  as text. Both are handled in item 6.
- **Rollout note (owner):** apply `20261120120000_app_settings.sql` with or
  before the backend deploy (the backend also runs without it). Then set
  the number in the admin's Settings tab.

### Item 5: choose the PDF design before generating

- **Flow:** every Export entry point (builder button and menu, plans list
  icon and menu) opens the new export sheet first. It shows design cards
  with thumbnails, colour swatches, the watermark switch and **Generate**.
  Nothing is saved or built until Generate. Generate saves design, colour
  and watermark in one write (`updatePdfStyle`; the old per-field writes are
  gone), then opens the preview. Closing the sheet saves nothing. While the
  save runs, the choice is locked and back and the barrier are held. A swipe
  during the save still generates what was saved, because Flutter's
  drag-to-close ignores `PopScope`. The preview's Design button reopens the
  same sheet and regenerates.
- **Colours:** a fixed set of five, in this order: **nutriflow** (the
  default), terracotta, amber, berry, graphite.
  - nutriflow is built from `pdf_palettes.PALETTE`: Forest #1A7053 as the
    primary, and the brand green #2FD8A0 as the secondary. White text on the
    green is only 1.83:1, so the green cannot be the primary.
  - Tests hold the other four to these rules: no blue; white on the primary
    ≥ 4.5:1; dark text on the soft and tint colours ≥ 4.5:1; primaries and
    secondaries at least ΔE 20 from each other and from the macro colours;
    graphite is a green-grey.
  - Amber's secondary moved to #C9A66B because #DDA640 was too close to the
    carbs colour.
  - The eight older colours still render for existing plans but are no
    longer offered. A Flutter test reads the Python catalogs, so the Dart
    copy cannot drift.
- **Fresh Ink stays the brand design** (brand guide). With Fresh Ink
  selected, only the brand colour can be picked and the other swatches show
  the existing note. The remembered colour is kept for the other designs.
- **New plans** default to Fresh Ink + nutriflow (migration
  `20261120130000_pdf_style_defaults.sql`; existing rows untouched). The
  backend still falls back to Aurora for an unknown layout id.
- **Thumbnails come from the real templates:**
  - `tools/render_thumbnails.py` renders each (design, offered colour) pair
    through `render_plan_pdf` with fixed sample data from
    `tools/sample_context.py`. That data is realistic Arabic, and its
    photos and logo are drawn in memory as `data:` URIs, which the fetch
    policy allows.
  - Each pair is rasterized with pypdfium2 into one WebP of about 360 px
    showing the cover and day 1. That gives 26 images (Fresh Ink once),
    6–8 KB each, in `nutri_flow/assets/pdf_thumbnails/` with a
    `manifest.json`.
  - The manifest stores a hash of everything that affects the output: the
    templates, the catalogs, the renderer, the fetch policy, the font
    files, the sample data, the tools, and the WeasyPrint, pypdfium2 and
    Pillow pins. `tests/test_pdf_thumbnails.py` fails with "run
    tools/render_thumbnails.py" when anything changes, so the thumbnails
    cannot drift. Rendering is deterministic: two runs give the same bytes.
  - Thumbnails show the recipes style with the watermark on. One image per
    pair keeps the set small; the design and colour are what the card has
    to show.
- **Last choice is remembered on the device, per signed-in user**
  (SharedPreferences, key `pdf_style.last.v1.<user id>`, failures ignored).
  Theme and language are device settings too, and since item 1 the profile
  is admin-only, so it cannot hold the dietitian's preferences. The sheet
  pre-selects, in order: the last choice if it is still offered, then the
  plan's own design and colour, then Fresh Ink + nutriflow.
- **Labels:** the builder bar button reads "PDF" in both languages, because
  "Export" overflows at 320 pt with 2× text. Menu rows read "Export the
  PDF" / "تصدير ملف PDF".
- **Tools replaced:** `tools/make_sample_photos.py` and `tools/rasterize.sh`
  became `sample_context.py` and `rasterize.py`; pypdf became pypdfium2
  (dev only).
- **Left for item 6 (template work):** Minimal and Noir barely change with
  the colour; Editorial prints its second title word in the secondary
  colour, too light on white with the brand green.
