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
  String get coreMealTypeBreakfast => 'فطور';

  @override
  String get coreMealTypeLunch => 'غداء';

  @override
  String get coreMealTypeDinner => 'عشاء';

  @override
  String get coreMealTypeSalad => 'سلطة';

  @override
  String get coreMealTypeSnack => 'سناك';

  @override
  String get coreMealTypeDrink => 'مشروب';

  @override
  String coreMealNumbered(String meal, int number) {
    return '$meal $number';
  }

  @override
  String get coreTipCategoryGeneral => 'عام';

  @override
  String get coreTipCategoryHunger => 'الجوع';

  @override
  String get coreTipCategoryHydration => 'الترطيب';

  @override
  String get coreTipCategoryMotivation => 'تحفيز';

  @override
  String get coreFoodListAllowed => 'مسموح';

  @override
  String get coreFoodListForbidden => 'ممنوع';

  @override
  String get coreSexMale => 'ذكر';

  @override
  String get coreSexFemale => 'أنثى';

  @override
  String get corePatientGoalLose => 'نزول الوزن';

  @override
  String get corePatientGoalMaintain => 'ثبات الوزن';

  @override
  String get corePatientGoalGain => 'زيادة الوزن';

  @override
  String get corePatientGoalOther => 'هدف آخر';

  @override
  String get coreActivitySedentary => 'قليل الحركة';

  @override
  String get coreActivitySedentaryDescription =>
      'عمل مكتبي وبلا تمارين تقريبًا';

  @override
  String get coreActivityLight => 'خفيف الحركة';

  @override
  String get coreActivityLightDescription => 'تمارين خفيفة ١–٣ أيام في الأسبوع';

  @override
  String get coreActivityModerate => 'متوسط الحركة';

  @override
  String get coreActivityModerateDescription =>
      'تمارين متوسطة ٣–٥ أيام في الأسبوع';

  @override
  String get coreActivityVeryActive => 'عالي الحركة';

  @override
  String get coreActivityVeryActiveDescription =>
      'تمارين شاقة ٦–٧ أيام في الأسبوع';

  @override
  String get coreActivityExtraActive => 'شديد الحركة';

  @override
  String get coreActivityExtraActiveDescription =>
      'تمارين شاقة يوميًا أو عمل بدني شاق';

  @override
  String get coreBmiUnderweight => 'نقص في الوزن';

  @override
  String get coreBmiNormal => 'وزن طبيعي';

  @override
  String get coreBmiOverweight => 'زيادة في الوزن';

  @override
  String get coreBmiObese1 => 'سمنة من الدرجة الأولى';

  @override
  String get coreBmiObese2 => 'سمنة من الدرجة الثانية';

  @override
  String get coreBmiObese3 => 'سمنة مفرطة';

  @override
  String get coreCalorieGoalLoseFast => 'نزول أسرع';

  @override
  String get coreCalorieGoalLoseSlow => 'نزول تدريجي';

  @override
  String get coreCalorieGoalMaintain => 'ثبات';

  @override
  String get coreCalorieGoalGainSlow => 'زيادة تدريجية';

  @override
  String get coreCalorieGoalGainFast => 'زيادة أسرع';

  @override
  String get coreCalcMethodAmerican => 'أمريكية';

  @override
  String get coreCalcMethodBritish => 'بريطانية';

  @override
  String get coreHenryBandUpTo3 => '٠–٣ سنوات';

  @override
  String get coreHenryBandFrom3To10 => '٣–١٠ سنوات';

  @override
  String get coreHenryBandFrom10To18 => '١٠–١٨ سنة';

  @override
  String get coreHenryBandFrom18To30 => '١٨–٣٠ سنة';

  @override
  String get coreHenryBandFrom30To60 => '٣٠–٦٠ سنة';

  @override
  String get coreHenryBandFrom60 => '٦٠+ سنة';

  @override
  String get coreMilkFatSkim => 'خالي الدسم';

  @override
  String get coreMilkFatLowFat => 'قليل الدسم';

  @override
  String get coreMilkFatWhole => 'كامل الدسم';

  @override
  String get coreMeatFatVeryLean => 'قليل الدهن جدًا';

  @override
  String get coreMeatFatLean => 'قليل الدهن';

  @override
  String get coreMeatFatMediumFat => 'متوسط الدهن';

  @override
  String get coreMeatFatHighFat => 'عالي الدهن';

  @override
  String get coreExchangeGroupMilk => 'حليب';

  @override
  String get coreExchangeGroupVegetable => 'خضار';

  @override
  String get coreExchangeGroupFruit => 'فواكه';

  @override
  String get coreExchangeGroupStarch => 'نشويات';

  @override
  String get coreExchangeGroupMeat => 'بروتين';

  @override
  String get coreExchangeGroupFat => 'دهون';

  @override
  String coreExchangeAllocation(String count, String group) {
    return '$count $group';
  }

  @override
  String get coreExchangeNone => 'بلا حصص';

  @override
  String get corePdfThemeEmerald => 'زمردي';

  @override
  String get corePdfThemeOcean => 'محيطي';

  @override
  String get corePdfThemeSunset => 'غروب';

  @override
  String get corePdfThemeOrchid => 'بنفسجي';

  @override
  String get corePdfThemeRose => 'وردي';

  @override
  String get corePdfThemeGold => 'ذهبي';

  @override
  String get corePdfThemeSand => 'رملي';

  @override
  String get corePdfThemeCharcoal => 'فحمي';

  @override
  String corePageCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count صفحة',
      many: '$count صفحة',
      few: '$count صفحات',
      two: 'صفحتان',
      one: 'صفحة واحدة',
      zero: '0 صفحة',
    );
    return '$_temp0';
  }

  @override
  String get corePdfExportNetwork =>
      'تعذّر الوصول إلى خدمة الملفات. تحقق من الاتصال ثم أعد المحاولة.';

  @override
  String get corePdfExportTimeout =>
      'استغرقت خدمة الملفات وقتًا طويلًا في الرد. أعد المحاولة بعد قليل.';

  @override
  String get corePdfExportNotFound =>
      'هذه الخطة غير موجودة، أو لم تعد متاحة لهذا الحساب.';

  @override
  String get corePdfExportNotSignedIn =>
      'انتهت الجلسة. سجّل الدخول من جديد ثم أعد المحاولة.';

  @override
  String get corePdfExportForbidden =>
      'لا يملك هذا الحساب صلاحية إنشاء ملف لهذه الخطة.';

  @override
  String get corePdfExportServiceUnavailable =>
      'خدمة إنشاء الملفات غير متاحة الآن. أعد المحاولة بعد قليل.';

  @override
  String get corePdfExportUnknown =>
      'تعذّر إنشاء الملف. الخطة محفوظة ولم تتأثر.';

  @override
  String get corePdfShareUnsupported =>
      'مشاركة الملفات غير متاحة على هذا الجهاز.';

  @override
  String get corePdfShareStorage =>
      'تعذّر تجهيز نسخة من الملف على هذا الجهاز. تحقق من المساحة المتاحة ثم أعد المحاولة.';

  @override
  String get corePdfShareUnavailable =>
      'تعذّر فتح نافذة المشاركة على هذا الجهاز. أعد المحاولة.';

  @override
  String get coreCalcUnitExchange => 'حصة';

  @override
  String get coreCalcUnitMjPerDay => 'ميغاجول/يوم';

  @override
  String get coreCalcUnitBmi => 'كغ/م²';

  @override
  String coreCalcPercent(String value) {
    return '$value٪';
  }

  @override
  String get coreCalcBmiLabel => 'مؤشر كتلة الجسم (BMI)';

  @override
  String get coreCalcMifflinResting => 'BMR — Mifflin-St Jeor';

  @override
  String coreCalcMifflinBasis(String factor, String activity) {
    return 'Mifflin-St Jeor × $factor ($activity)';
  }

  @override
  String get coreCalcBmrLabel => 'الأيض الأساسي (BMR)';

  @override
  String coreCalcMifflinSexNote(String term, String sex) {
    return 'حدّ الجنس $term سعرة ($sex) — الفرق بين الصيغتين ١٦٦ سعرة';
  }

  @override
  String get coreCalcTdeeLabel => 'سعرات الثبات (TDEE)';

  @override
  String coreCalcActivityFactorNote(String activity) {
    return 'عامل النشاط: $activity';
  }

  @override
  String get coreCalcUnder3Basis =>
      'تحت ٣ سنوات: لا معادلة أمريكية — استُخدمت Henry';

  @override
  String get coreCalcEquationChoice => 'اختيار المعادلة';

  @override
  String get coreCalcUnder3Expression => 'العمر < ٣ سنوات';

  @override
  String get coreCalcUnder3Note =>
      'معادلة Mifflin مبنية على أعمار ١٩–٧٨ سنة، فمدّها إلى طفل دون الثالثة خارج نطاقها. Henry مبنية على ٠–٣.';

  @override
  String coreCalcHenryResting(String band) {
    return 'BMR — Henry $band';
  }

  @override
  String coreCalcHenryBasis(String band, String factor) {
    return 'Henry $band × $factor';
  }

  @override
  String get coreCalcHenryMjLabel => 'الأيض الأساسي بالميغاجول';

  @override
  String get coreCalcHenryHeightNote =>
      'الطول بالأمتار لا بالسنتيمترات في هذه المعادلة';

  @override
  String coreCalcHenrySource(String band, String sex) {
    return 'Henry 2005 — جدول ١٥ · $band · $sex';
  }

  @override
  String get coreCalcToKcalLabel => 'تحويل إلى سعرات';

  @override
  String get coreCalcHenryKcalNote =>
      'المعاملات مخزّنة بالميغاجول لا بالسعرات: عمود السعرات في الورقة الأصلية فيه خطأ مطبعي (ذكور ٣–١٠). ١ سعرة = ٤.١٨٤ كيلوجول بالتعريف.';

  @override
  String get coreCalcMaintenanceLabel => 'سعرات الثبات';

  @override
  String coreCalcEerBasis(String activity, String pa) {
    return 'IOM EER — $activity (PA ×$pa) + طاقة النمو';
  }

  @override
  String get coreCalcEerAgeTermLabel => 'حدّ العمر';

  @override
  String get coreCalcEerSourceBoysYounger =>
      'IOM DRI 2002/2005 — أولاد ٣–٨ سنة';

  @override
  String get coreCalcEerSourceBoysOlder => 'IOM DRI 2002/2005 — أولاد ٩–١٨ سنة';

  @override
  String get coreCalcEerSourceGirlsYounger =>
      'IOM DRI 2002/2005 — بنات ٣–٨ سنة';

  @override
  String get coreCalcEerSourceGirlsOlder => 'IOM DRI 2002/2005 — بنات ٩–١٨ سنة';

  @override
  String get coreCalcEerBodyTermLabel => 'حدّ الوزن والطول';

  @override
  String get coreCalcHeightInMetresNote => 'الطول بالأمتار';

  @override
  String get coreCalcEerPaLabel => 'ضرب معامل النشاط (PA)';

  @override
  String get coreCalcEerPaNote =>
      'PA يضرب هذا الحدّ فقط، لا المعادلة كلها — ويختلف بين الأولاد والبنات، فالجنس وحده لا يكفي.';

  @override
  String get coreCalcGrowthLabel => 'طاقة النمو';

  @override
  String get coreCalcGrowthNote => '+٢٠ للأعمار ٣–٨ و +٢٥ للأعمار ٩–١٨';

  @override
  String get coreCalcEerTotalLabel => 'الطاقة الكلية (EER)';

  @override
  String get coreCalcEerTotalNote =>
      'EER طاقة كلية أصلًا — تشمل النشاط والنمو، فلا يُضرب عليها عامل نشاط آخر.';

  @override
  String get coreCalcAtwaterSource =>
      'معاملات Atwater: بروتين وكارب ٤ · دهون ٩ سعرة/غ';

  @override
  String get coreCalcStarchUnitLabel => 'وحدة حصة النشويات';

  @override
  String coreCalcStarchUnitNote(String carb, String protein, String fat) {
    return 'حصة واحدة = كارب $carb · بروتين $protein · دهون $fat غ. البروتين والدهن يتضاعفان مع الكارب لأن الحصة الأكبر هي كمية أكبر من نفس الطعام.';
  }

  @override
  String get coreCalcStarchUnitSource =>
      'مشتقة من حصة النشويات المنشورة (١٥غ كارب)';

  @override
  String get coreCalcAnchorCarbLabel => 'كارب المجموعات المحددة';

  @override
  String get coreCalcAnchorCarbNote => 'حليب · خضار · فواكه — وهي ما تحدده أنت';

  @override
  String get coreCalcCarbLeftLabel => 'الكارب المتبقي للنشويات';

  @override
  String get coreCalcStarchCountLabel => 'حصص النشويات';

  @override
  String get coreCalcCarbGroupProteinLabel => 'البروتين من مجموعات الكارب';

  @override
  String get coreCalcCarbGroupProteinNote =>
      'الخضار فيها ٢غ بروتين والنشويات ٣غ لكل حصة قائمة — إسقاطهما ينفخ حصص البروتين.';

  @override
  String get coreCalcProteinLeftLabel => 'البروتين المتبقي';

  @override
  String get coreCalcMeatCountLabel => 'حصص البروتين';

  @override
  String get coreCalcOtherFatLabel => 'الدهون من المجموعات السابقة';

  @override
  String coreCalcOtherFatNote(String milk, String meat) {
    return 'حليب $milk · بروتين $meat — تغيير أي منهما يغيّر حصص الدهون المتبقية.';
  }

  @override
  String get coreCalcFatLeftLabel => 'الدهون المتبقية';

  @override
  String get coreCalcFatCountLabel => 'حصص الدهون';

  @override
  String get coreCalcAchievedLabel => 'ما تحققه هذه الحصص فعليًا';

  @override
  String coreCalcAchievedExpression(String carb, String protein, String fat) {
    return 'كارب $carb · بروتين $protein · دهون $fat';
  }

  @override
  String coreCalcAchievedNote(String carb, String protein, String fat) {
    return 'الفرق عن الهدف: كارب $carb · بروتين $protein · دهون $fat غ. التقريب لا يصيب الهدف بالضبط، وهذا هو الفرق الحقيقي.';
  }

  @override
  String coreCalcClampedNote(String value) {
    return 'الناتج كان سالبًا ($value) فثُبّت على صفر — المجموعات السابقة استهلكت الهدف.';
  }

  @override
  String coreCalcRoundedNote(String exact, String step) {
    return 'القيمة الدقيقة $exact قُرّبت إلى أقرب $step';
  }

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
