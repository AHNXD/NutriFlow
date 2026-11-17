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

  @override
  String get languageTitle => 'اللغة';

  @override
  String get languageArabic => 'العربية';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageHint => 'تبقى ملفات PDF المُصدَّرة بالعربية.';

  @override
  String get unitKcal => 'سعرة';

  @override
  String get unitKcalPerDay => 'سعرة يوميًا';

  @override
  String get unitGrams => 'غ';

  @override
  String get unitKg => 'كغ';

  @override
  String get unitCm => 'سم';

  @override
  String get macroProtein => 'بروتين';

  @override
  String get macroCarbs => 'كربوهيدرات';

  @override
  String get macroFat => 'دهون';

  @override
  String get macroFiber => 'ألياف';

  @override
  String get listSeparator => '، ';

  @override
  String get actionSave => 'حفظ';

  @override
  String get actionCancel => 'إلغاء';

  @override
  String get actionDelete => 'حذف';

  @override
  String get actionRemove => 'إزالة';

  @override
  String get actionEdit => 'تعديل';

  @override
  String get actionAdd => 'إضافة';

  @override
  String get actionRetry => 'إعادة المحاولة';

  @override
  String get actionClose => 'إغلاق';

  @override
  String get actionBack => 'رجوع';

  @override
  String get actionUndo => 'تراجع';

  @override
  String get actionShowAll => 'عرض الكل';

  @override
  String get actionShowMore => 'عرض المزيد';

  @override
  String get actionClearSearch => 'مسح البحث';

  @override
  String get actionNewPatient => 'مريض جديد';

  @override
  String get actionNewPlan => 'خطة جديدة';

  @override
  String get actionNewFood => 'صنف جديد';

  @override
  String get failedSave => 'تعذّر الحفظ.';

  @override
  String get failedDelete => 'تعذّر الحذف.';

  @override
  String get failedUndo => 'تعذّر التراجع.';

  @override
  String get labelAll => 'الكل';

  @override
  String get labelNotes => 'ملاحظات';

  @override
  String get labelName => 'الاسم';

  @override
  String get labelPhone => 'الهاتف';

  @override
  String get labelWeight => 'الوزن';

  @override
  String get labelHeight => 'الطول';

  @override
  String get labelAge => 'العمر';

  @override
  String get labelSex => 'الجنس';

  @override
  String get labelGoal => 'الهدف';

  @override
  String get labelOptional => '(اختياري)';

  @override
  String get labelPublic => 'عام';

  @override
  String get labelPrivate => 'خاص';

  @override
  String get labelDietitianName => 'اسم الأخصائي';

  @override
  String get navPatients => 'المرضى';

  @override
  String get navPlans => 'الخطط';

  @override
  String get navHome => 'الرئيسية';

  @override
  String get navFoods => 'الأطعمة';

  @override
  String countDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count يوم',
      many: '$count يومًا',
      few: '$count أيام',
      two: 'يومان',
      one: 'يوم واحد',
      zero: '0 يوم',
    );
    return '$_temp0';
  }

  @override
  String countPlans(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count خطة',
      many: '$count خطة',
      few: '$count خطط',
      two: 'خطتان',
      one: 'خطة واحدة',
      zero: 'لا خطط',
    );
    return '$_temp0';
  }

  @override
  String countMeals(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count وجبة',
      many: '$count وجبة',
      few: '$count وجبات',
      two: 'وجبتان',
      one: 'وجبة واحدة',
      zero: 'لا وجبات',
    );
    return '$_temp0';
  }

  @override
  String countPatients(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count مريض',
      many: '$count مريضًا',
      few: '$count مرضى',
      two: 'مريضان',
      one: 'مريض واحد',
      zero: 'لا مرضى',
    );
    return '$_temp0';
  }

  @override
  String countItems(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count صنف',
      many: '$count صنفًا',
      few: '$count أصناف',
      two: 'صنفان',
      one: 'صنف واحد',
      zero: 'لا أصناف',
    );
    return '$_temp0';
  }

  @override
  String dateDayMonth(int day, String month) {
    return '$day $month';
  }

  @override
  String dateDayMonthYear(int day, String month, int year) {
    return '$day $month $year';
  }

  @override
  String get greetingMorning => 'صباح الخير';

  @override
  String get greetingAfternoon => 'مساء الخير';

  @override
  String get greetingEvening => 'مساء النور';
}
