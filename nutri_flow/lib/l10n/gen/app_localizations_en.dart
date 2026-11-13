// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appearanceTitle => 'Appearance';

  @override
  String get appearanceSystem => 'System';

  @override
  String get appearanceLight => 'Light';

  @override
  String get appearanceDark => 'Dark';

  @override
  String get appearanceHint =>
      'System follows your device\'s light or dark setting.';

  @override
  String get appearancePreview => 'Preview';

  @override
  String get paletteTitle => 'Palette (temporary)';

  @override
  String get paletteHint =>
      'For comparison only; removed once one palette is chosen.';
}
