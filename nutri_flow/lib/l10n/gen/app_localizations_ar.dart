// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class AppLocalizationsAr extends AppLocalizations {
  AppLocalizationsAr([String locale = 'ar']) : super(locale);

  @override
  String get appearanceTitle => 'المظهر';

  @override
  String get appearanceSystem => 'النظام';

  @override
  String get appearanceLight => 'فاتح';

  @override
  String get appearanceDark => 'داكن';

  @override
  String get appearanceHint => '«النظام» يتبع إعداد الجهاز الفاتح أو الداكن.';

  @override
  String get appearancePreview => 'معاينة';

  @override
  String get paletteTitle => 'لوحة الألوان (مؤقت)';

  @override
  String get paletteHint => 'للمقارنة فقط؛ تُحذف بعد اختيار هوية واحدة.';
}
