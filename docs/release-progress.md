# Release-prep progress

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
| 6 Release readiness (fresh subagent) | running | |
| 7 Final verification (fresh subagent) | not started | |

### Step 6 sub-tasks (in progress)

- [x] 6a Skills loaded (mobile-release-check, flutter release-and-store-shipping); `mobile_check.py`: 1 high (false positive: the signing passwords are read from key.properties, not written in Gradle), 1 low (R8 not explicit: now explicit).
- [x] 6b Android toolchain moved to Flutter 3.47's template versions: Gradle 9.3.1, AGP 9.1.0, Kotlin 2.4.0 (+ `android.newDsl=false`, `android.builtInKotlin=false`), so Java 25 works. Build result: pending.
- [x] 6c Ids: macOS bundle id was still `com.example.nutriFlow` → `com.TechToc.nutriFlow`; test-target and Linux ids too. Permissions checked against the code (see decisions); iOS camera text made honest. Policy tests added.
- [x] 6d Public food bank empty state gets an action; first-run walk test added (`test/features/onboarding/first_run_test.dart`).
- [x] 6e READMEs rewritten (root, app, backend); `nutri_flow/docs/` removed (accounts plan kept as `docs/accounts.md`).
- [ ] 6f Release builds (macOS launched, Android APK with a throwaway key, iOS no-codesign), analyze, full tests, commit.

### Step 5 sub-tasks

- [x] 5a Three hand-written SVG concepts on a 48 grid (nun ن bowl, wave
  "nu", closing ring), same Alexandria 600 wordmark (EN over AR, outlined
  with HarfBuzz). Rendered at 24/48/512 px, colour and one colour, light
  and dark (cairosvg in a scratch venv).
- [x] 5b Independent judge subagent: nun 27/30, wave 21, closing-ring 20;
  **chosen: nun**. Its refinements applied (all-blue mark on light, since
  mint is 1.7:1 there; pixel-snapped arms and diamond; heavier cup bottom;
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

1. Step 6 (release readiness) in a fresh subagent, then Step 7, checking
   commits, analyzer and tests between them.
2. After Step 7: final report at the top of this file, then stop.

## Open issues / notes for later steps

- **Android builds cannot run here:** every JDK on this Mac is Java 25
  (Homebrew openjdk and Android Studio's JBR), which Gradle 8.14 rejects
  ("compatible Gradle versions for Java 25 are 9.1.0 or newer"). Step 5
  checked Android resources with `aapt2` instead. Step 6: either bump the
  Gradle wrapper (and AGP) or point Flutter at a JDK 17/21. A failed
  `flutter build apk` run lets the Flutter migrator add two lines to
  `android/gradle.properties`; Step 5 reverted them.
- **Trademark check (owner):** the judge noted that the chosen mark (ن with
  a dot) may sit near noon.com in the Gulf. Run a trademark search before
  launch.
- **Aurora PDF layout:** its cover's clinic badge does not render (already
  the case before Step 5). Worth a look in Step 6.
- **Launch screens not seen on a device:** the Android 12+ splash, the
  pre-12 layer-list and the iOS storyboard were checked by compiling, not by
  launching on an emulator or simulator.

- **BLOCKING for Step 7: Docker's VM disk is read-only.** The Mac's disk
  filled during Step 4 (15 GB free again after removing scratch copies and
  `nutri_flow/build`), and Docker Desktop's VM went read-only: no container
  starts, so the backend DB tests (197) and `docker build` cannot run.
  Fix: restart Docker Desktop (Quit, reopen). Not done automatically because
  it would also restart the owner's `n8n` container. After the restart:
  `docker start nutriflow-test-pg` (or recreate it, it is throwaway) and run
  the full backend suite; build the backend image once.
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
- Old internal docs in `nutri_flow/docs/` (accounts-plan, backend-gaps,
  design-review, product-review) predate the cleanup and mention old paths;
  Step 6 should refresh or remove them when rewriting the READMEs.

## Last commit

| Repo | Branch | Last commit |
|---|---|---|
| NutriFlow (app + backend + supabase) | release-prep | `d0493a1` (Step 5), docs after it |
