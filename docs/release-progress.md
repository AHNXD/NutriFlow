# Release-prep progress

## Post-release 1 (branch `post-release-1`, from `release-prep` at `20e7172`)

**Post-release 1 rollout (2026-11-27):** backup schema `backup_20261127` (23 tables); the 5 new migrations (`20261120100000` … `20261120140000`) applied to the hosted Supabase in filename order, each paste checked against the file's SHA-256, then verified by query (3 plans kept, 20 measurement range checks); `main` pushed at `ed23c30` (sample PDFs kept local, see decisions) and deployed on Render (Live). Smoke test: `/health` 200; `/docs` and `/openapi.json` 404; PDF, admin and account routes without a token 401; HSTS, CSP, nosniff, DENY headers present. The new app build still has to be shipped to devices.

Seven owner items, in order; one commit per item covering app, backend and
database (one repository). Decisions in `docs/decisions.md`, "Post-release 1".
Verify as in "How to verify" below; the local test Postgres
(`docker start nutriflow-test-pg`) is running, so the DB tests now run.

Environment note (2026-11-26): the scratch virtualenv was lost to a reboot; rebuild with `python3 -m venv <dir> && <dir>/bin/pip install -r NutriFlow-backend/requirements-dev.txt` and run WeasyPrint with `DYLD_FALLBACK_LIBRARY_PATH=/opt/homebrew/lib`. Docker Desktop had to be started (`open -a Docker`, then `docker start nutriflow-test-pg`).

Baseline before item 1: Flutter 2,085 passed, analyze clean; backend 436
passed, 1 skipped (with the database).

| Item | Status | Commit | Notes |
|---|---|---|---|
| 1 Profile admin-only | done | `1b13281` | DB guard (403), admin RLS + audit, admin-only logo bucket, clinic_name/photo_url, admin profile sheet with photo+logo upload, read-only card + Change password in Settings, onboarding removed. Backend 500 passed, 1 skipped; Flutter 2,126 passed; analyze clean |
| 2 Plan structure | done | `03b3777` | One plan type: dishes + portions (new: group-only portions) under meal blocks; `plans.plan_style` recipes/portions/mixed set at creation, sets builder default and PDF day layout; lossless derived migration; recipes PDFs byte-identical. Backend 563 passed; Flutter 2,289 passed; analyze clean |
| 3 Logo in the app | done | `9fb1d30` | Vector lockup (32 px) in every main-screen header incl. home, RTL lockup in Arabic, light/dark variants; 24 px mark in pushed screens' top bars; login unchanged (40 px); no duplicate in the wide admin layout. Flutter 2,303 passed (+84 opt-in snapshot cases skipped); analyze clean; backend unchanged |
| 4 Support contact + PDF footer | done | `027e4b2` | One-row admin-only `app_settings` (audited) + admin Settings tab (also language/theme for the admin); outlined-lockup footer with the support contact on every page of every layout and style, logo+name only without a number. Backend 648 passed; Flutter 2,365 passed; analyze clean |
| 5 Choose PDF design first | done | `4fb8ea8` | Export opens a sheet first (design thumbnails, colour, watermark, Generate; one save; nothing before Generate); 5 brand-fitting colours, brand green default, Fresh Ink brand-only; thumbnails rendered from the real templates with sample data + staleness hash test; last choice remembered per user on the device; new plans default Fresh Ink + brand colour. Backend 677 passed; Flutter 2,443 passed; analyze clean |
| 6 PDF templates polish + samples | done | `5a34316` | One margin token (15 mm) on every page of every layout; one 30×14 mm logo box (contain) in a running header repeated on every content page incl. continuation sheets ("· تابع"); one 32×24 mm photo box (cover crop, 2.5 mm radius, hairline border) in all six layouts incl. Fresh Ink; meal blocks never split; RTL/digit fixes (Fresh Ink phone order, Western digits, Arabic counts); known layout bugs fixed; watermark as faint page background. 24 sample PDFs + 247 PNGs in `docs/pdf-samples/`; two rounds of blind PNG-only review (102 then 61 findings) fixed or rejected with reasons; thumbnails 2x. Backend 883 passed; Flutter 2,444 passed; analyze clean |
| 7 Full measurements | done | (this commit; see `git log`) | Per-visit dated entries with every requested measurement (all optional, realistic ranges enforced by DB and app alike), BP pair rules, custom fields (archived never deleted), BMI and WHR calculated (never stored) with shared Dart/Python test vectors; history table + one chart per measurement with change since previous and first visit, target line on weight; calculator uses latest weight and latest height (each separately, with source date); per-plan "Include measurements summary" PDF option rendered in all six layouts. Backend 1,020 passed; Flutter 2,704 passed; analyze clean |


## Final report — all seven steps done (2026-11-19)

**Production rollout (2026-11-19):** backup schema `backup_20261119`; the 9 new migrations applied to the hosted Supabase (verified); `main` pushed at `cb19f06` and deployed on Render (Live; smoke test: health 200, docs 404, no token 401); Auth: minimum password length 10, secure password change and current-password check on (sign-ups off, 900 s tokens and refresh rotation were already set); leaked-password protection and session limits need the Pro plan. Details in `docs/decisions.md` "Production rollout".

**Brand colour correction (2026-11-19, after Step 7):** no blue anywhere — green `#2FD8A0` (unchanged) + companion Forest `#1A7053`, neutrals re-tinted to green-greys at the same lightness, single colour source `nutri_flow/tool/palette_seeds.json`; logos, icons, splash, PDF header and brand guide regenerated; analyze clean, 2,084 Flutter tests and 239 backend non-DB tests pass (197 DB tests skipped, Docker read-only) — commit 68ae5ac, details in `docs/decisions.md` "Brand colour correction".

Branch `release-prep` (from tag `pre-cleanup`). One repository holds the
app, the backend and the database, so "both repos" is this one. The full
report with the comparison against `docs/cleanup-baseline.md` is in
`docs/cleanup-final.md`; every choice and its reason is in
`docs/decisions.md`; security details in `docs/security-audit.md`.

**State at the end (each run fresh in Step 7 and re-checked after it):**
`flutter analyze` — No issues found (under pinned very_good_analysis, much
stricter than the baseline's flutter_lints). `flutter test` — 2,072 passed
(baseline 716; the 23 legacy-UI test files went with the legacy UI).
Backend — 238 passed without a database, ruff clean, pip-audit clean.
**The 197 backend database tests did not run** on the final tree (see
"Not run" below).

**What changed:**

- Deleted (107 files): the legacy UI (75 files: `lib/screens`, old
  `lib/ui`, legacy widgets/theme, the `LEGACY_UI` flag, Cairo font, old
  images, legacy tests), the sunset/midnight palettes and the palette
  picker, old services, two unused packages, the old logos, stale
  `nutri_flow/docs/`.
- Moved (117): feature-first layout — `lib/features/<feature>`,
  `lib/core` (models, nutrition, text), `lib/data` (repositories,
  providers), `lib/services`, `lib/routing`, `lib/theme`, `lib/widgets`;
  Supabase services renamed `*Repository`; tests mirror `lib/`.
- Bugs fixed (each reproduced by a failing test first): dropped futures
  and context-after-await; data loss in plan sheets, meal Undo, deleted
  recipes/unshared foods breaking plans, duplicate patients, day copies
  losing order; forced password change never clearing; endless spinners
  (timeouts); offline treated as sign-out; an iOS reinstall restoring the
  previous user; subscription status never refreshing; admin sheets and
  messages; PDF rendering blocking the server, foods cut off, broken
  footers; calculator edge cases; overflows at 2x text and on a 320 pt
  phone; missing loading/empty/error states. Patients and plans are paged
  from the server. Every string is in Arabic and English (1,050 keys).
- Security: independent audit — 0 critical, 0 high, 5 medium, 9 low; all
  fixed in code with tests (two partly: web build, audit trail). No
  secret was ever committed; the Supabase URL and publishable key are in
  old README history (public by design; rotate if the repo changes hands).
- Brand: the "nun" mark chosen by an independent judge (27/30); files in
  `brand/` (guide, logos, icons, the two other concepts, build script);
  applied to app icons, splash, sign-in, onboarding, admin sidebar, the PDF
  default header and the display name "NutriFlow". The palette was kept.
- Release: ids `com.techtoc.nutriflow` (Android) / `com.TechToc.nutriFlow`
  (iOS, macOS); Android toolchain upgraded for Java 25; release signing
  from `key.properties`; permissions trimmed; obfuscated release builds;
  READMEs rewritten.

**Not run or not verified — said plainly:**

- **Backend database tests (197) and `docker build`:** not run on the final
  code. The Mac's disk filled during Step 4 and Docker's VM went
  read-only; restarting Docker Desktop was refused by the environment.
  The 9 new migrations and the RLS / password-guard / input-limit / audit
  SQL were last tested (432 passed) before the security fixes were
  combined. **Before deploying: restart Docker Desktop, `docker start
  nutriflow-test-pg`, run the full backend suite, build the image.**
- No end-to-end run against a live backend (no local Supabase could be
  started); flows were verified with fakes and SQL tests.
- iOS release build compiled, never launched; Android launched on an
  emulator only, arm64 only; macOS release launched in Step 6, no
  screenshot (no screen-recording permission); no real phones.
- iOS stays on CocoaPods until a `flutter build ios` on a good connection
  completes Flutter's Swift Package Manager move.
- Owner's manual tasks still open (Supabase migrations, bucket limits, Auth
  settings and Render are done, see the rollout line above): upload
  keystore and Play App Signing, Apple signing, store paperwork, a
  trademark search for the mark (may resemble noon.com's), one real sign-in
  and PDF export from the app, dropping `backup_20261119` later — full list
  in `docs/security-audit.md` and `docs/cleanup-final.md`.
- Left open in code: forms do not show the new server limits; no
  per-account row limits; PDF-route refusals not in the audit log, no
  audit screen; aurora PDF badge (pre-existing); advisory
  widget-composition rules; major Dart dependency upgrades available.

---

Read this first after any interruption. Decisions and their reasons are in
`docs/decisions.md`; layout and conventions in `docs/architecture.md`;
the starting point in `docs/cleanup-baseline.md`.

## Where things are

- Repository: `/Users/ahn/Documents/App/NutriFlow` (one git repo holding
  `nutri_flow/` = Flutter app, `NutriFlow-backend/` = FastAPI backend,
  `supabase/` = schema + migrations).
- Branch: `release-prep` (from tag `pre-cleanup`, commit `74065a7`).
- Last commit: see the table at the bottom (updated after every step).
- Never deploy, never touch a production database, never print or commit
  secrets. `nutri_flow/env/prod.json` holds real config: do not read it.

## How to verify

```sh
# Flutter (from nutri_flow/)
flutter analyze          # must show 0 errors, 0 warnings
flutter test             # all must pass

# Backend tests (local throwaway Postgres; never a shared DB)
docker start nutriflow-test-pg 2>/dev/null || \
  docker run -d --name nutriflow-test-pg -e POSTGRES_PASSWORD=localtest \
    -p 127.0.0.1:55432:5432 postgres:16-alpine
python3 -m venv /tmp/nf-venv && /tmp/nf-venv/bin/pip install -r NutriFlow-backend/requirements-dev.txt
cd NutriFlow-backend
NUTRIFLOW_TEST_DATABASE_URL=postgresql://postgres:localtest@127.0.0.1:55432/postgres \
DYLD_FALLBACK_LIBRARY_PATH=/opt/homebrew/lib /tmp/nf-venv/bin/python -m pytest -q
/tmp/nf-venv/bin/ruff check app tests tools && /tmp/nf-venv/bin/ruff format --check app tests tools
```

## Steps

| Step | Status | Commit(s) |
|---|---|---|
| 0 Safety net (tag, branch, baseline) | done | `74065a7` (pending work), `9062357` |
| 1 Remove old UI | done | `830121a` |
| 2 Organize project | done | `55fe83c` |
| 3 Bugs and code quality | done | `3761dc7` … `fcdc744` |
| 4 Security audit | done | `66da434`, report in `docs/security-audit.md` |
| 5 Logo and brand (fresh subagent) | done | `d0493a1`, guide in `brand/brand-guide.md` |
| 6 Release readiness (fresh subagent) | done | `7a920d0`, `2e467ca` |
| 7 Final verification (fresh subagent) | done | `9ef6eda`, report in `docs/cleanup-final.md` |

### Step 7 sub-tasks

- [x] 7a Skill loaded (superpowers:verification-before-completion); every check re-run fresh on the final tree.
- [x] 7b Flutter: `flutter analyze` No issues found; `flutter test` 2,072 passed (0 failed, 0 skipped); check scripts exit 0 except the advisory `check-widget-composition.sh` (known GlobalKey / DateTime.now rules); `flutter pub outdated`: no advisories.
- [x] 7c Backend: 238 passed, 197 DB tests skipped; ruff check and format clean; pip-audit clean (runtime and dev). **DB tests NOT RUN**: Docker's VM still read-only; a scratch Postgres from the pgserver wheel was refused by the environment.
- [x] 7d `flutter build macos --release` built (`NutriFlow.app`, `com.TechToc.nutriFlow` 1.0.0 (1)); not launched; build folder deleted.
- [x] 7e Comparison with the baseline and the final report in `docs/cleanup-final.md`; Step 7 notes in `docs/decisions.md`; stale counts in `docs/release-handoff.md` corrected; leftover throwaway signing key in the scratch folder deleted.

### Step 6 sub-tasks

- [x] 6a Skills loaded (mobile-release-check, flutter release-and-store-shipping). `mobile_check.py`: 1 high (false positive: signing passwords are read from git-ignored `key.properties`, not written in Gradle), 1 low (R8 not explicit: now explicit). Version `1.0.0+1` only in `pubspec.yaml`.
- [x] 6b Android toolchain = Flutter 3.47's template versions: Gradle 9.3.1, AGP 9.1.0, Kotlin 2.4.0, `android.newDsl=false`, `android.builtInKotlin=false`; runs on Java 25. `isMinifyEnabled`/`isShrinkResources` explicit.
- [x] 6c Ids: macOS bundle id `com.example.nutriFlow` → `com.TechToc.nutriFlow`; iOS/macOS test targets and Linux id renamed. Permissions checked against the code: Android `INTERNET` only; iOS photo library + camera key (camera never used, kept because image_picker links camera APIs; text now says so); macOS sandbox + network client + user-selected read-only. Pinned in `test/policy/platform_config_test.dart`.
- [x] 6d First run: public food bank empty state now offers "Add your first food"; `test/features/onboarding/first_run_test.dart` walks onboarding → home → patients → foods (mine, public) → all 6 libraries → plans → new plan, in Arabic and English, failing on any framework error or error state.
- [x] 6e READMEs rewritten from the code (root, `nutri_flow/`, `NutriFlow-backend/`); `nutri_flow/docs/` removed, accounts plan kept as `docs/accounts.md`.
- [x] 6f Release builds, all with `--obfuscate --split-debug-info` (symbols in the scratch folder, not the repo):
  - macOS `flutter build macos --release`: `NutriFlow.app` 51 MB, id `com.TechToc.nutriFlow`, entitlements as above. Launched: process stayed up, its 720×570 window was on screen (CGWindowList); a screenshot was not possible (no screen-recording permission, the capture is black). Profile run with `--trace-startup`: first frame rasterized at 716 ms.
  - Android `flutter build apk --release --target-platform android-arm64` signed with a throwaway key outside the repo (key and `key.properties` deleted afterwards): 21.8 MB, `com.techtoc.nutriflow` 1.0.0 (1), targetSdk 36, merged permissions `INTERNET` + AndroidX's internal `DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION`. Installed on the Pixel_9_Pro emulator (headless): starts in 1.7 s, shows the setup screen (screenshot checked), no app errors in logcat; uninstalled, emulator stopped.
  - iOS `flutter build ios --release --no-codesign`: `Runner.app` 23.4 MB, id `com.TechToc.nutriFlow`, min iOS 15. Built through CocoaPods (SPM migration could not fetch SDWebImage from GitHub; see decisions). Not launched (device build; no device, and release mode does not run on the simulator). Flutter's iOS 15 and UIScene migrations committed.
  - `flutter analyze`: No issues found. `flutter test`: 2,072 passing (2,064 + 2 first-run + 6 platform-config). Check scripts exit 0. Backend: 238 passed, 197 DB tests skipped (Docker still read-only); ruff clean. `nutri_flow/build` (3 GB) deleted afterwards to keep the disk at 9 GB free; rebuild as needed.

### Step 5 sub-tasks

- [x] 5a Three hand-written SVG concepts on a 48 grid (nun ن bowl, wave
  "nu", closing ring), same Alexandria 600 wordmark (EN over AR, outlined
  with HarfBuzz). Rendered at 24/48/512 px, colour and one colour, light
  and dark (cairosvg in a scratch venv).
- [x] 5b Independent judge subagent: nun 27/30, wave 21, closing-ring 20;
  **chosen: nun**. Its refinements applied (one-colour mark on light, since
  the accent is 1.7:1 there; pixel-snapped arms and diamond; heavier cup bottom;
  RTL lockup). Others kept in `brand/concepts/`.
- [x] 5c `brand/`: logo (mark, wordmarks, horizontal + RTL + stacked
  lockups × light/dark/mono/mono-reverse), icon sources, PNG exports,
  misuse sheet, `brand-guide.md` (colours, type, spacing, clear space,
  misuse, where applied). `brand/tools/build_brand.py` regenerates everything
  (`--chosen <id>` switches concept).
- [x] 5d Applied: launcher icons for Android (adaptive + monochrome), iOS
  (no alpha), macOS, web and Windows; native launch screens (light/dark
  canvas + tile, Android 12 system splash); the first Flutter frame shows
  the same tile; lockup on sign-in/change password, onboarding, setup and
  admin sidebar (the app has no Material app bars); PDF covers print the
  mark when there is no clinic logo (all 6 layouts); display name
  "NutriFlow" on every platform (macOS bundle is now `NutriFlow.app`).
- [x] 5e Palette unchanged (the logo uses exactly the palette's brand
  colours, so nothing was regenerated); `test/theme/brand_test.dart` locks
  files ↔ app art ↔ palette ↔ platform colours; hero weight 800→700 so the
  app uses 3 weights (400/600/700). Old brand images removed.

Numbers at `d0493a1`: Flutter 2,064 tests passing (screen matrix and l10n
policy included), `flutter analyze` no issues, all check scripts exit 0;
backend 238 non-DB tests pass, 197 DB tests skipped (Docker still blocked);
ruff clean. `flutter build macos --debug` builds `NutriFlow.app`; the iOS
launch storyboard compiles with `ibtool`; Android resources compile and link
with `aapt2`.

### Step 3 sub-tasks

- [x] 3a Lint config: very_good_analysis pinned, silent-failure rules as errors (`3761dc7`)
- [x] 3b-3f Async safety, error handling, flow bug hunts (login, admin creates dietitian, activate package, add food public/private, save public food, calculator, build plan, reorder snacks, export PDF, expired subscription, logout) — every finding reproduced by a test, then fixed (`2247e85`, `634c006`, `99a82e2`, `64d2985`, `9d88fad`)
- [x] 3g Paginated patients and plans lists; language setting; l10n groundwork (`4813be7`)
- [x] 3h-3i Every user-facing string localized, Arabic + English; policy test (`ca6ea99`, `6cf0c83`)
- [x] 3j Screen-state matrix test (1,426 cases: loading/empty/error/content × light/dark × ar/en × 320x568 + 390x844 × text 1.0/2.0) and overflow + missing-state fixes (`fcdc744`)
- [x] 3k Analyzer at zero issues (errors, warnings and infos); project check scripts pass except advisory widget-composition rules (`fcdc744`)

Numbers at `66da434`: Flutter 2,050 tests passing, `flutter analyze` no issues;
backend 432 tests passing in the last full run with a database (by the
security agent, before the disk filled); on the final tree 235 non-DB tests
pass and the 197 DB tests could not run (see open issues). ruff clean;
pip-audit clean.

### Step 4 sub-tasks

- [x] 4a Independent audit by the agent-protocols:security-auditor agent:
  0 critical, 0 high, 5 medium, 9 low, 4 info. Tenant isolation and
  server-side subscription expiry proven by probes. Findings (with the
  fix plan) in docs/security-audit-findings.md.
- [x] 4b Every finding fixed in code with a failing-then-passing test, two
  partly (L8 audit trail, L7 web) — `66da434`
- [x] 4c docs/security-audit.md: each check, result, fix, owner's manual list
- [x] 4d docs/release-handoff.md written; Steps 5-7 now run in fresh subagents

## Next

1. All seven steps are done. The final report is in `docs/cleanup-final.md`
   (and at the top of this file).
2. Production rollout done (2026-11-19): migrations, Render deploy, Auth
   settings. Owner: the items still open in `docs/security-audit.md`,
   "What the owner must do by hand".

## Open issues / notes for later steps

- **Android builds now run** (Step 6: Gradle 9.3.1 / AGP 9.1 / Kotlin 2.4
  on Java 25). Five plugins still apply the Kotlin Gradle plugin
  (flutter_image_compress_common, image_picker_android, share_plus,
  shared_preferences_android, url_launcher_android); Flutter warns that a
  future version will refuse that. Upgrade them when releases exist.
- **iOS Swift Package Manager migration pending:** `flutter build ios`
  tries it on every build and failed here only because GitHub clones
  (SDWebImage) kept dropping. On a good connection it will change the
  Xcode project; review and commit that diff then.
- **Not verified on hardware:** the iOS release build was compiled, never
  launched (no device; release does not run on the simulator). The
  Android release was launched on an emulator, not a phone. Real-device
  install, upgrade over a previous version, Play App Signing enrolment and
  the real upload key are the owner's (README "Release builds").
- **Store paperwork (owner):** privacy policy URL, Play Data safety and
  App Store privacy labels, screenshots, a reviewer demo account.
- **macOS distribution signing:** the local release build is ad-hoc
  signed and carries `get-task-allow`; a distributed build must be signed
  (Developer ID or Mac App Store) through Xcode with the team.
- **Trademark check (owner):** the judge noted that the chosen mark (ن with
  a dot) may sit near noon.com in the Gulf. Run a trademark search before
  launch.
- **Aurora PDF layout:** its cover's clinic badge does not render (already
  the case before Step 5). Not touched in Step 6 (outside its scope); still
  open.
- **Launch screens:** the Android release was launched on the Pixel_9_Pro
  emulator (Android 12+ path) in Step 6; the pre-12 layer-list and the iOS
  storyboard are still checked only by compiling.

- **Resolved (2026-11-19): Docker's VM disk was read-only.** The owner
  restarted Docker Desktop; the full backend suite with the local
  throwaway Postgres now passes (437 passed). The local `docker build`
  still timed out on pip downloads on this network; Render built the
  image instead (Dockerfile now sets longer pip timeouts and retries).
- Security follow-ups left open in code: see "Left open in code" in
  `docs/security-audit.md` (form max lengths, per-account row counts, PDF
  route refusal logging, no audit screen).

- Secret scan (done early, for Step 4): no service-role key, JWT, private
  key or DB password was ever committed. `nutri_flow/env/prod.json` is
  git-ignored and never committed. The Supabase project URL and the
  publishable (anon) key were committed in `nutri_flow/README.md`
  (history, commits `1e5d652`, `f8d5aa4`) and are now replaced by
  placeholders in the working tree; history not rewritten (as instructed).
  The publishable key is meant to ship in the app, so low risk; rotate if
  the repository changes hands.
- The Step 4 checklist still needs: rate limiting and token revocation review,
  CORS (currently `*` with bearer-only auth), debug flags in production config,
  dependency vulnerability audit (pip-audit installed in the test venv;
  `flutter pub outdated`), upload limits, server-side subscription enforcement
  re-check, app secure storage / no secrets in bundle / no patient data in logs.
- Deferred product decisions: see `docs/decisions.md` (Step 3).
- Advisory check `nutri_flow/tool/check-widget-composition.sh` still lists
  `GlobalKey` (Form state: Flutter's standard Form API) and `DateTime.now()`
  in widgets (no clock seam yet). Both are known; a clock seam is the more
  valuable follow-up because wall-clock reads made date-bound tests fail.

## Last commit

| Repo | Branch | Last commit |
|---|---|---|
| NutriFlow (app + backend + supabase) | release-prep (= main) | see `git log -1`; production runs `cb19f06` |
