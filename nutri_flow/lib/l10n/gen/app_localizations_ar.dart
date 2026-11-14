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

  @override
  String get signInTitle => 'تسجيل الدخول';

  @override
  String get signInLead =>
      'الحسابات يُنشئها مسؤول النظام، ولا يوجد تسجيل ذاتي.';

  @override
  String get emailLabel => 'البريد الإلكتروني';

  @override
  String get passwordLabel => 'كلمة المرور';

  @override
  String get showPassword => 'إظهار كلمة المرور';

  @override
  String get hidePassword => 'إخفاء كلمة المرور';

  @override
  String get signInAction => 'دخول';

  @override
  String get fieldRequired => 'هذا الحقل مطلوب.';

  @override
  String get emailInvalid => 'اكتب بريدًا إلكترونيًا صحيحًا.';

  @override
  String get authInvalidCredentials => 'البريد أو كلمة المرور غير صحيحة.';

  @override
  String get authRateLimited =>
      'محاولات كثيرة. انتظر بضع دقائق ثم أعد المحاولة.';

  @override
  String get authNetwork =>
      'لا اتصال بالإنترنت. تحقق من الشبكة ثم أعد المحاولة.';

  @override
  String get authSessionExpired => 'انتهت الجلسة. سجّل الدخول من جديد.';

  @override
  String get authAccountDisabled => 'هذا الحساب موقوف. تواصل مع مسؤول النظام.';

  @override
  String get authNoAccount =>
      'هذا المستخدم ليس له حساب في التطبيق. تواصل مع مسؤول النظام.';

  @override
  String get authWeakPassword =>
      'كلمة المرور ضعيفة. اختر كلمة أطول وأكثر تنوعًا.';

  @override
  String get authServiceNotConfigured => 'هذه النسخة غير متصلة بخدمة الحسابات.';

  @override
  String get authUnknown => 'تعذّر الإكمال. أعد المحاولة بعد قليل.';

  @override
  String get changePasswordTitle => 'اختر كلمة مرور جديدة';

  @override
  String get changePasswordLead =>
      'دخلت بكلمة مرور مؤقتة من المسؤول. اختر كلمة مرور خاصة بك قبل المتابعة.';

  @override
  String get newPasswordLabel => 'كلمة المرور الجديدة';

  @override
  String get confirmPasswordLabel => 'تأكيد كلمة المرور';

  @override
  String get passwordRules => 'عشرة أحرف على الأقل، وليست أرقامًا فقط.';

  @override
  String get passwordTooShort => 'عشرة أحرف على الأقل.';

  @override
  String get passwordTooLong => 'أطول من المسموح.';

  @override
  String get passwordTooSimple => 'سهلة التخمين. نوّع الأحرف أكثر.';

  @override
  String get passwordMismatch => 'كلمتا المرور غير متطابقتين.';

  @override
  String get changePasswordAction => 'حفظ ومتابعة';

  @override
  String get signOutAction => 'تسجيل الخروج';

  @override
  String get sessionErrorTitle => 'تعذّر تحميل حسابك';

  @override
  String get accountSection => 'الحساب';

  @override
  String get adminAreaTitle => 'لوحة المسؤول';

  @override
  String fieldRequiredNamed(String field) {
    return 'اكتب $field.';
  }

  @override
  String get subscriptionExpiredTitle => 'انتهى اشتراكك';

  @override
  String subscriptionExpiredLead(String date) {
    return 'انتهى في $date. جدّده مع مسؤول النظام لتتابع العمل.';
  }

  @override
  String get subscriptionExpiredLeadNever =>
      'لا يوجد اشتراك لهذا الحساب بعد. يفعّله مسؤول النظام.';

  @override
  String get subscriptionDataKept =>
      'مرضاك وخططك وأطعمتك محفوظة كما هي، وتعود فور تجديد الاشتراك.';

  @override
  String get subscriptionCheckAgain => 'تحقّق مجددًا';

  @override
  String get subscriptionContactAdmin => 'تواصل مع المسؤول';

  @override
  String get contactCall => 'اتصال';

  @override
  String get contactEmail => 'بريد إلكتروني';

  @override
  String subscriptionEndsIn(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'ينتهي اشتراكك بعد $days يوم.',
      many: 'ينتهي اشتراكك بعد $days يومًا.',
      few: 'ينتهي اشتراكك بعد $days أيام.',
      two: 'ينتهي اشتراكك بعد يومين.',
      one: 'ينتهي اشتراكك غدًا.',
      zero: 'ينتهي اشتراكك اليوم.',
    );
    return '$_temp0';
  }

  @override
  String subscriptionRenewWith(String name) {
    return 'جدّده مع $name.';
  }

  @override
  String get subscriptionSection => 'الاشتراك';

  @override
  String subscriptionActiveUntil(String date) {
    return 'فعّال حتى $date';
  }

  @override
  String subscriptionDaysLeft(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'بقي $days يوم',
      many: 'بقي $days يومًا',
      few: 'بقيت $days أيام',
      two: 'بقي يومان',
      one: 'بقي يوم واحد',
      zero: 'ينتهي اليوم',
    );
    return '$_temp0';
  }

  @override
  String get subscriptionHistory => 'السجل';

  @override
  String subscriptionPeriod(String from, String to) {
    return '$from – $to';
  }

  @override
  String get fieldTooLong => 'أطول من المسموح.';

  @override
  String get durationInvalid => 'اكتب عدد أيام بين 1 و3660.';

  @override
  String get priceInvalid => 'اكتب سعرًا من 0 فأكثر.';

  @override
  String get currencyInvalid => 'ثلاثة أحرف لاتينية كبيرة، مثل USD.';

  @override
  String get authPasswordUnchanged => 'اختر كلمة مرور مختلفة عن المؤقتة.';
}
