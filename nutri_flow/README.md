# NutriFlow app (Flutter)

The dietitian's app: patients, weekly plans, the food bank and libraries
(recipes, drinks, supplements, tips, messages, allowed/avoid lists), the
energy and exchange calculator, and PDF export. Admins get an admin area in
the same app (dietitians, packages and subscriptions, shared foods).

Arabic (default, right to left) and English, chosen in Settings. Exported
PDFs are always Arabic. Platforms: Android, iOS, macOS, Windows and web.

Layout and code conventions: [`../docs/architecture.md`](../docs/architecture.md).

## Configuration (build time)

The app has no runtime configuration file: three values are compiled in
with `--dart-define` (read in `lib/config/env.dart`).

| Name | Required | What it is |
|---|---|---|
| `SUPABASE_URL` | yes | The Supabase project URL, `https://<project>.supabase.co`. Plain `http` is accepted only for `localhost`, `127.0.0.1` or `10.0.2.2`, and only in debug builds. |
| `SUPABASE_ANON_KEY` | yes | The project's **publishable** key (`sb_publishable_...`, or the legacy anon JWT). A secret or service-role key is refused: it would bypass row-level security for anyone who unpacks the app. |
| `PDF_SERVICE_URL` | for PDF export | Base URL of `NutriFlow-backend`. Without it, the PDF screen says export is not set up. Also used for admin actions and password changes. |

If either Supabase value is missing or refused, the app opens on its
**setup screen** and contacts nothing (this is also what `flutter test`
and an unconfigured release build show).

Keep the values in a git-ignored JSON file under `env/` (the whole folder
is ignored), never in the repository:

```json
// env/dev.json
{
  "SUPABASE_URL": "https://<dev-project>.supabase.co",
  "SUPABASE_ANON_KEY": "sb_publishable_...",
  "PDF_SERVICE_URL": "http://127.0.0.1:8000"
}
```

## Run locally

```sh
flutter pub get
flutter run -d macos --dart-define-from-file=env/dev.json   # or -d chrome, an emulator, a device
flutter run -d macos                                         # no config: the setup screen
```

The database and the backend come first (see the root
[`README.md`](../README.md) and [`../NutriFlow-backend/README.md`](../NutriFlow-backend/README.md)).
The first account is an admin created with the backend's
`python -m app.cli create-admin`. Signed in as that admin: create a
package (Packages), create a dietitian (Dietitians; the temporary password
is shown once) and activate a subscription for them. The dietitian
changes the temporary password at first sign-in, then lands on the
first-run screen (clinic name, which every PDF carries; "Later" skips it).

## Tests and checks

```sh
flutter analyze      # must print "No issues found!" (very_good_analysis, pinned)
flutter test         # unit, widget and policy tests; no network, no configuration needed
```

`test/policy/` holds the cross-cutting checks: every user-facing string is
localized in both languages (`l10n_policy_test.dart`), every screen renders
loading / empty / error / content in light and dark, Arabic and English,
on a small phone and at 2x text without overflow (`screen_matrix_test.dart`),
and the platform release settings stay put (`platform_config_test.dart`).
`test/features/onboarding/first_run_test.dart` walks a brand-new
dietitian's first session. Fakes for every repository and service are in
`test/support/`.

Project check scripts (exit 0 when clean):

```sh
bash tool/check_raw_values.sh     # colours, durations, radii only in lib/theme/
bash tool/check_i18n_bans.sh
bash tool/check_forms.sh
bash tool/check_adaptive.sh
bash tool/check_font_bundling.sh
bash tool/check-widget-composition.sh   # advisory
```

Screenshots from widget tests: `flutter test test/policy --dart-define=SHOT_DIR=/tmp/nf-shots`.

## Release builds

Version: `version: x.y.z+N` in `pubspec.yaml` is the only source
(`x.y.z` = Android `versionName` / iOS `CFBundleShortVersionString`,
`N` = `versionCode` / `CFBundleVersion`). Raise `N` for every store upload;
a number once uploaded can never be reused.

Every release build takes the configuration file and Dart obfuscation.
Keep the symbol files of each build, outside the repository and backed up:
they are the only way to read that build's crash stack traces
(`flutter symbolize -i <trace> -d <symbols dir>/app.android-arm64.symbols`).

```sh
V=1.0.0+1                               # the pubspec version
SYMBOLS=~/nutriflow-symbols/$V          # outside the repo
FLAGS="--release --dart-define-from-file=env/prod.json --obfuscate --split-debug-info=$SYMBOLS"
```

| Platform | Command | Output |
|---|---|---|
| Android (Play) | `flutter build appbundle $FLAGS` | `build/app/outputs/bundle/release/app-release.aab` |
| Android (testers) | `flutter build apk $FLAGS` | `build/app/outputs/flutter-apk/app-release.apk` |
| iOS | `flutter build ipa $FLAGS` | `build/ios/ipa/` (signed with the Xcode team) |
| macOS | `flutter build macos $FLAGS` | `build/macos/Build/Products/Release/NutriFlow.app` |
| Windows | `flutter build windows $FLAGS` (on Windows, or the GitHub Actions workflow below) | `build/windows/x64/runner/Release/` |
| Web | `flutter build web --release --dart-define-from-file=env/prod.json` | `build/web/` |

### Android signing

Ids: application id `com.techtoc.nutriflow` (fixed for the life of the Play
listing). Release builds are signed from `android/key.properties`, which is
git-ignored; without it a release build **stops** with a message (it is
never signed with the debug key). To set it up once:

1. Create the upload keystore outside the repository and back it up:
   `keytool -genkeypair -v -keystore ~/keys/nutriflow-upload.jks -storetype JKS -keyalg RSA -keysize 4096 -validity 10000 -alias upload`
2. Copy `android/key.properties.example` to `android/key.properties` and
   fill in the path and passwords.
3. Enrol the app in Play App Signing (the default for new apps): Google
   holds the app signing key, and a lost upload key can be reset.

Release builds run R8 code and resource shrinking. Toolchain: Gradle 9.3.1,
Android Gradle plugin 9.1, Kotlin 2.4 (Flutter 3.47's template versions;
they run on JDK 17 to 25). Permissions: `INTERNET` only (photos come from
the system photo picker).

### iOS and macOS

Bundle id `com.TechToc.nutriFlow` on both; minimum iOS 15, macOS 12. Signing uses the Xcode team set
in the project (automatic signing); `flutter build ipa` needs that team's
certificates on the machine. Without them, `flutter build ios --release
--no-codesign` checks that the app compiles. Permission texts (photo
library; camera, which the app never opens but the image picker library
needs declared) are in `ios/Runner/*.lproj/InfoPlist.strings`, Arabic and
English. The macOS release sandbox allows outgoing network and reading a
file the user picks, nothing else.

### Windows

Flutter cannot cross-compile Windows. On a Windows PC with Visual Studio
2022 (Desktop development with C++), run the command in the table. Without
one, run `.github/workflows/windows-release.yml` from the Actions tab
("Windows release" → "Run workflow"); it needs the repository secrets
`SUPABASE_URL`, `SUPABASE_ANON_KEY` and `PDF_SERVICE_URL`, and uploads a
`NutriFlow-windows` artifact. The output is a folder (`NutriFlow.exe` needs
the DLLs and `data/` next to it); it is not code-signed, so SmartScreen
warns on first launch.

### Before a store submission

Not in the repository, and the owner's to do: a privacy policy URL, the
Play Data safety form and App Store privacy labels (the app sends account
email, patient and plan data to the clinic's own Supabase project and the
PDF service; no analytics, ads or crash reporting SDKs), screenshots, and
a reviewer demo account (sign-in is required).

## Notes

- Image compression (`flutter_image_compress`) has native codecs on
  Android, iOS, macOS and web only; on Windows the original image is
  uploaded if it is within the 2 MB limit (`lib/data/repositories/image_upload.dart`).
- A free Supabase project pauses after 7 days without activity, and a
  free Render instance of the PDF service sleeps after 15 minutes (the
  first export then takes 30-60 s).
