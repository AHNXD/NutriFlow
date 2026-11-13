/// The one switch between the two UIs.
///
/// v2 ("Fresh Ink", `lib/ui_v2/`) is the default. Build or run with
/// `--dart-define=LEGACY_UI=true` to get the previous UI (`lib/screens/`),
/// which is kept intact and still works against the same providers.
const bool useUiV2 = !bool.fromEnvironment('LEGACY_UI');
