// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class AppLocalizationsAr extends AppLocalizations {
  AppLocalizationsAr([String locale = 'ar']) : super(locale);

  @override
  String get brandName => 'نيوتري فلو';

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
  String get adminErrorEmailTaken => 'هذا البريد مسجّل لحساب آخر.';

  @override
  String get adminErrorPackageInUse =>
      'هذه الباقة استُخدمت في اشتراكات، فلا تُحذف. أوقفها بدلًا من ذلك.';

  @override
  String get adminErrorPackageInactive =>
      'هذه الباقة لم تعد فعّالة. اختر باقة أخرى.';

  @override
  String get adminErrorNotFound => 'الحساب غير موجود.';

  @override
  String get adminErrorInvalidRequest =>
      'رفض الخادم بعض البيانات. راجع الحقول ثم أعد المحاولة.';

  @override
  String get adminErrorRateLimited =>
      'محاولات كثيرة في وقت قصير. انتظر دقيقة ثم أعد المحاولة.';

  @override
  String get adminErrorForbidden => 'هذه العملية للمسؤول فقط.';

  @override
  String get adminErrorTimeout =>
      'استغرق الخادم وقتًا طويلًا في الرد. أعد المحاولة.';

  @override
  String get adminErrorUnknown =>
      'حدث خطأ في الخادم. البيانات المحفوظة لم تتأثر.';

  @override
  String get adminListReloadFailed => 'تعذّر تحديث القائمة؛ اسحبها للتحديث.';

  @override
  String adminDoneListStale(String done) {
    return '$done تعذّر تحديث القائمة؛ اسحبها للتحديث.';
  }

  @override
  String get adminTabOverview => 'نظرة عامة';

  @override
  String get adminTabDietitians => 'الأخصائيون';

  @override
  String get adminTabPackages => 'الباقات';

  @override
  String get adminTabSharedFoods => 'الأطعمة العامة';

  @override
  String get adminTabSettings => 'الإعدادات';

  @override
  String get adminBarOverview => 'الرئيسية';

  @override
  String get adminBarFoods => 'الأطعمة';

  @override
  String get adminSettingsSupportSection => 'بيانات التواصل مع الدعم';

  @override
  String get adminSettingsSupportLead =>
      'تُطبع في تذييل كل ملف PDF يُصدَّر، بجانب شعار التطبيق واسمه. اترك الرقم فارغًا لطباعة الشعار والاسم فقط.';

  @override
  String get adminSettingsPhoneLabel => 'رقم هاتف الدعم';

  @override
  String get adminSettingsEmailLabel => 'بريد الدعم الإلكتروني (اختياري)';

  @override
  String get adminSettingsWebsiteLabel => 'الموقع الإلكتروني (اختياري)';

  @override
  String get adminSettingsWebsiteHelper => 'يبدأ بـ ⁦http://⁩ أو ⁦https://⁩';

  @override
  String get adminSettingsPhoneInvalid =>
      'استخدم من 3 إلى 40 خانة، منها 3 أرقام على الأقل: أرقامًا ومسافات والرموز + ( ) - . فقط.';

  @override
  String get adminSettingsEmailInvalid =>
      'اكتب بريدًا إلكترونيًا مثل ⁦support@example.com⁩.';

  @override
  String get adminSettingsWebsiteInvalid =>
      'اكتب عنوانًا كاملًا يبدأ بـ ⁦http://⁩ أو ⁦https://⁩ ومن دون مسافات.';

  @override
  String adminSettingsTooLong(int max) {
    String _temp0 = intl.Intl.pluralLogic(
      max,
      locale: localeName,
      other: '$max خانة',
      many: '$max خانة',
      few: '$max خانات',
      two: 'خانتين',
      one: 'خانة واحدة',
      zero: '0 خانة',
    );
    return 'استخدم $_temp0 على الأكثر.';
  }

  @override
  String get adminSettingsSaved => 'حُفظت الإعدادات.';

  @override
  String get adminSettingsLoadFailed => 'تعذّر تحميل إعدادات التطبيق';

  @override
  String adminStandingActive(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days يوم',
      many: '$days يومًا',
      few: '$days أيام',
      two: 'يومان',
      one: 'يوم واحد',
      zero: '0 يوم',
    );
    return 'فعّال · $_temp0';
  }

  @override
  String adminStandingExpiring(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days يوم',
      many: '$days يومًا',
      few: '$days أيام',
      two: 'يومان',
      one: 'يوم واحد',
      zero: '0 يوم',
    );
    return 'ينتهي خلال $_temp0';
  }

  @override
  String get adminStandingExpired => 'منتهٍ';

  @override
  String adminStandingExpiredOn(String date) {
    return 'انتهى $date';
  }

  @override
  String get adminStandingNone => 'بلا اشتراك';

  @override
  String get adminStandingDisabled => 'موقوف';

  @override
  String get adminFilterActive => 'فعّال';

  @override
  String get adminFilterExpiring => 'ينتهي قريبًا';

  @override
  String get adminNewShort => 'جديد';

  @override
  String get adminDietitianSearchHint => 'ابحث بالاسم أو البريد';

  @override
  String get adminDietitiansLoadFailed => 'تعذّر تحميل الأخصائيين';

  @override
  String get adminDietitiansEmpty => 'لا أخصائيين بعد.';

  @override
  String get adminDietitiansCreateFirst => 'أنشئ أول حساب';

  @override
  String get adminDietitiansEmptyFilter => 'لا أحد في هذا التصنيف.';

  @override
  String adminNoResults(String query) {
    return 'لا نتائج لـ «$query».';
  }

  @override
  String get adminPickDietitian => 'اختر أخصائيًا لعرض حسابه واشتراكاته.';

  @override
  String get adminResetPasswordTitle => 'إعادة تعيين كلمة المرور؟';

  @override
  String adminResetPasswordBody(String name) {
    return 'تتوقف كلمة مرور $name الحالية فورًا، ويدخل بكلمة مؤقتة جديدة تظهر لك مرة واحدة.';
  }

  @override
  String get adminResetPasswordConfirm => 'إعادة التعيين';

  @override
  String get adminResetPasswordAction => 'إعادة تعيين كلمة المرور';

  @override
  String adminDisableTitle(String name) {
    return 'إيقاف حساب $name؟';
  }

  @override
  String get adminDisableBody =>
      'يُسجَّل خروجه من كل الأجهزة ولا يستطيع الدخول حتى تعيد تفعيله. بياناته واشتراكه يبقيان كما هما.';

  @override
  String get adminDisableAction => 'إيقاف الحساب';

  @override
  String get adminDisabled => 'أُوقف الحساب.';

  @override
  String get adminEnabled => 'أُعيد تفعيل الحساب.';

  @override
  String get adminEnableAction => 'إعادة التفعيل';

  @override
  String adminActivatedUntil(String date) {
    return 'فُعّل حتى $date.';
  }

  @override
  String get adminMustChangePassword => 'لم يغيّر كلمة المرور المؤقتة بعد.';

  @override
  String get adminRenew => 'تجديد';

  @override
  String get adminActivate => 'تفعيل اشتراك';

  @override
  String get adminHistorySection => 'سجل الاشتراكات';

  @override
  String get adminHistoryLoadFailed => 'تعذّر تحميل السجل';

  @override
  String get adminHistoryEmpty => 'لا اشتراكات بعد.';

  @override
  String get adminPeriodRunning => 'جارٍ';

  @override
  String get adminPeriodUpcoming => 'قادم';

  @override
  String get adminNewDietitianTitle => 'أخصائي جديد';

  @override
  String get adminNewDietitianLead =>
      'يصله بريده وكلمة مرور مؤقتة منك، ويغيّرها عند أول دخول.';

  @override
  String get adminCreateAccount => 'إنشاء الحساب';

  @override
  String get adminFullName => 'الاسم الكامل';

  @override
  String get adminPhoneInvalid => 'اكتب رقم هاتف صحيحًا.';

  @override
  String get adminTempPasswordTitle => 'كلمة المرور المؤقتة';

  @override
  String adminTempPasswordLead(String name) {
    return 'تظهر مرة واحدة فقط. انسخها وسلّمها إلى $name؛ سيُطلب منه تغييرها عند أول دخول.';
  }

  @override
  String get adminTempPasswordDone => 'تم، سلّمتها';

  @override
  String get adminCopied => 'نُسخت';

  @override
  String get adminCopyFailed => 'تعذّر النسخ، انسخها يدويًا';

  @override
  String get adminCopy => 'نسخ';

  @override
  String adminSubscriptionActivated(String name, String date) {
    return 'فُعّل اشتراك $name حتى $date.';
  }

  @override
  String get adminRenewTitle => 'تجديد الاشتراك';

  @override
  String adminRenewLead(String date) {
    return 'يمتد من نهاية الاشتراك الحالي ($date)، فلا يضيع يوم.';
  }

  @override
  String get adminActivateLead => 'يبدأ اليوم.';

  @override
  String get adminChoosePackage => 'اختر باقة';

  @override
  String adminActivateUntil(String date) {
    return 'تفعيل حتى $date';
  }

  @override
  String get adminPackagesLoadFailed => 'تعذّر تحميل الباقات';

  @override
  String get adminNoActivePackages =>
      'لا باقات فعّالة. أنشئ باقة من «الباقات» أولًا.';

  @override
  String get adminSelected => 'مختارة';

  @override
  String get adminNewPackage => 'باقة جديدة';

  @override
  String get adminPackagesEmpty => 'لا باقات بعد.';

  @override
  String get adminPackagesCreateFirst => 'أنشئ أول باقة';

  @override
  String get adminPackageAllFeatures => 'كل المزايا';

  @override
  String get adminPackageInactive => 'موقوفة';

  @override
  String adminDeletePackageTitle(String name) {
    return 'حذف «$name»؟';
  }

  @override
  String get adminDeletePackageBody =>
      'تُحذف الباقة نهائيًا. إن كانت استُخدمت في اشتراك فلن تُحذف؛ أوقفها بدلًا من ذلك.';

  @override
  String get adminDeletePackage => 'حذف الباقة';

  @override
  String get adminEditPackage => 'تعديل الباقة';

  @override
  String get adminPackageLead => 'كل باقة تفتح كل مزايا التطبيق.';

  @override
  String get adminCreatePackage => 'إنشاء الباقة';

  @override
  String get adminPackageDuration => 'المدة';

  @override
  String get adminPackageDays => 'يومًا';

  @override
  String get adminPackagePrice => 'السعر';

  @override
  String get adminPackagePriceTooHigh =>
      'السعر أكبر من المسموح (أقل من 100000000).';

  @override
  String get adminPackageCurrency => 'العملة';

  @override
  String get adminPackageActive => 'فعّالة';

  @override
  String get adminPackageActiveHint =>
      'الموقوفة لا تظهر عند تفعيل اشتراك، وتبقى في سجل من اشتراها.';

  @override
  String get adminOverviewLoadFailed => 'تعذّر تحميل النظرة العامة';

  @override
  String get adminFigureActive => 'اشتراك فعّال';

  @override
  String get adminFigureExpiring => 'ينتهي خلال 7 أيام';

  @override
  String get adminOtherAccounts => 'بقية الحسابات';

  @override
  String get adminNoSubscriptionYet => 'بلا اشتراك بعد';

  @override
  String get adminDisabledAccounts => 'موقوفة';

  @override
  String adminFigureSemantics(String label, int value) {
    return '$label: $value';
  }

  @override
  String adminFoodShown(String name) {
    return 'عاد «$name» ظاهرًا.';
  }

  @override
  String adminFoodHidden(String name) {
    return 'أُخفي «$name».';
  }

  @override
  String adminDeleteFoodTitle(String name) {
    return 'حذف «$name» نهائيًا؟';
  }

  @override
  String adminDeleteFoodBody(String owner) {
    return 'يُحذف من بنك $owner ومن البحث العام. الخطط التي استخدمته تحتفظ بنسختها منه.';
  }

  @override
  String get adminDeleteFoodBodyNoOwner =>
      'يُحذف من بنك صاحبه ومن البحث العام. الخطط التي استخدمته تحتفظ بنسختها منه.';

  @override
  String get adminDeleteFood => 'حذف الصنف';

  @override
  String adminFoodDeleted(String name) {
    return 'حُذف «$name».';
  }

  @override
  String get adminFoodSearchHint => 'ابحث باسم الصنف';

  @override
  String get adminFoodsLoadFailed => 'تعذّر تحميل الأطعمة';

  @override
  String get adminFoodsEmpty => 'لا أطعمة عامة بعد.';

  @override
  String get adminFoodHiddenTag => 'مخفي';

  @override
  String get adminShowFood => 'إظهار';

  @override
  String get adminHideFood => 'إخفاء';

  @override
  String authCallFailed(String phone) {
    return 'تعذّر فتح تطبيق الهاتف. الرقم: $phone';
  }

  @override
  String authEmailFailed(String email) {
    return 'تعذّر فتح تطبيق البريد. العنوان: $email';
  }

  @override
  String get calculatorTitle => 'حساب سريع';

  @override
  String calculatorForPatient(String name) {
    return 'لـ $name';
  }

  @override
  String get calculatorMethodLabel => 'طريقة الحساب';

  @override
  String get calculatorMethodAmerican => 'مرجع أمريكي · IOM';

  @override
  String get calculatorMethodBritish => 'مرجع بريطاني · SACN';

  @override
  String calculatorMethodCaption(String source, int grams) {
    return '$source · حصة الكارب $grams غ';
  }

  @override
  String get calculatorMacrosHeader => 'الماكروز';

  @override
  String get calculatorExchangesHeader => 'الحصص اليومية';

  @override
  String get calculatorExchangesNeedBody =>
      'تظهر الحصص بعد إدخال العمر والطول والوزن.';

  @override
  String get calculatorExchangesNeedTarget => 'أدخل سعرات مستهدفة أكبر من صفر.';

  @override
  String get calculatorExchangesNeedSplit =>
      'صحّح نسب الماكروز ليصبح مجموعها 100٪.';

  @override
  String get calculatorCompareHeader => 'مقارنة الطريقتين';

  @override
  String get calculatorShowWorking => 'عرض خطوات الحساب';

  @override
  String get calculatorHideWorking => 'إخفاء خطوات الحساب';

  @override
  String calculatorKcalOutOfRange(int min, int max) {
    return 'السعرات المستهدفة يجب أن تكون بين $min و$max لتُحفظ في خطة.';
  }

  @override
  String calculatorMacroTooHigh(int max) {
    return 'كل ماكرو يجب ألا يتجاوز $max غ يوميًا لتُحفظ في خطة.';
  }

  @override
  String get calculatorYearsUnit => 'سنة';

  @override
  String get calculatorChildBritish =>
      'طفل/ة: معادلة Henry بالنطاق العمري المناسب.';

  @override
  String get calculatorChildIom =>
      'طفل/ة: معادلة IOM EER، وهي تعطي الطاقة الكلية مباشرة (تشمل النشاط والنمو).';

  @override
  String get calculatorChildUnder3 =>
      'تحت 3 سنوات: لا توجد معادلة أمريكية بالوزن والطول، فتُستخدم Henry.';

  @override
  String get calculatorActivityChildTitle => 'مستوى النشاط (معامل PA)';

  @override
  String get calculatorActivityChildSemantic => 'مستوى نشاط الطفل';

  @override
  String get calculatorActivityTitle => 'مستوى النشاط';

  @override
  String get calculatorCustomTargetEnter => 'إدخال رقم مخصص';

  @override
  String get calculatorCustomTarget => 'رقم مخصص';

  @override
  String get calculatorTargetKcal => 'السعرات المستهدفة';

  @override
  String calculatorDeficitLine(int kcal, String kg) {
    return 'عجز $kcal سعرة يوميًا ≈ $kg كغ أسبوعيًا (تقديري)';
  }

  @override
  String calculatorSurplusLine(int kcal, String kg) {
    return 'فائض $kcal سعرة يوميًا ≈ $kg كغ أسبوعيًا (تقديري)';
  }

  @override
  String get calculatorAnchorMilk => 'الحليب';

  @override
  String get calculatorAnchorVegetable => 'الخضار';

  @override
  String get calculatorAnchorFruit => 'الفواكه';

  @override
  String get calculatorAnchorsHint =>
      'حدّد الحليب والخضار والفواكه؛ تُحسب النشويات والبروتين والدهون مما يتبقّى.';

  @override
  String get calculatorMilkType => 'نوع الحليب';

  @override
  String get calculatorProteinType => 'نوع البروتين';

  @override
  String get calculatorStarchPortionTitle => 'غرامات الكارب في حصة النشويات';

  @override
  String calculatorPortionByMethod(int grams) {
    return 'حسب الطريقة ($grams غ)';
  }

  @override
  String calculatorGrams(int grams) {
    return '$grams غ';
  }

  @override
  String get calculatorFigureMaintenance => 'الثبات';

  @override
  String get calculatorFigureResting => 'الأيض الأساسي';

  @override
  String get calculatorRingEmptySemantic =>
      'لا نتيجة بعد. أدخل العمر والطول والوزن';

  @override
  String calculatorRingSemantic(
    int kcal,
    String protein,
    String carb,
    String fat,
  ) {
    return 'السعرات المستهدفة $kcal سعرة يوميًا. بروتين $protein٪، كارب $carb٪، دهون $fat٪';
  }

  @override
  String get calculatorEnterBody => 'أدخل العمر والطول والوزن';

  @override
  String get calculatorChildBmiNote =>
      '* للأطفال يُقرأ BMI بمنحنيات النمو، لا بفئات البالغين';

  @override
  String calculatorDecrease(String macro) {
    return 'إنقاص $macro';
  }

  @override
  String calculatorIncrease(String macro) {
    return 'زيادة $macro';
  }

  @override
  String get calculatorSplitTotalOk => 'المجموع 100٪';

  @override
  String calculatorSplitTotalBad(String total) {
    return 'المجموع $total٪ — يجب أن يكون 100٪';
  }

  @override
  String get calculatorExchangeSet => 'محدَّد';

  @override
  String get calculatorExchangeComputed => 'محسوب';

  @override
  String calculatorExchangeTileSemantic(
    String group,
    String count,
    String state,
  ) {
    return '$group: $count حصة، $state';
  }

  @override
  String calculatorExchangeTileSemanticOver(
    String group,
    String count,
    String state,
  ) {
    return '$group: $count حصة، $state، تجاوز الهدف';
  }

  @override
  String calculatorAchievedLine(
    int carb,
    String carbDelta,
    int protein,
    String proteinDelta,
    int fat,
    String fatDelta,
  ) {
    return 'ما تحققه فعليًا: كارب $carb غ ($carbDelta) · بروتين $protein غ ($proteinDelta) · دهون $fat غ ($fatDelta). التقريب لأنصاف الحصص لا يصيب الهدف بالضبط.';
  }

  @override
  String calculatorCarbPortions(String portions, String grams) {
    return 'الكارب = $portions حصة ($grams غ للحصة)';
  }

  @override
  String get calculatorAndSeparator => ' و';

  @override
  String calculatorOvershot(String groups) {
    return 'الحصص المحددة استهلكت الهدف قبل $groups. قلّل الحليب أو الخضار أو الفواكه، أو ارفع السعرات.';
  }

  @override
  String calculatorMethodsClose(int kcal) {
    return 'الطريقتان متقاربتان (فرق $kcal سعرة).';
  }

  @override
  String calculatorMethodsApart(int kcal) {
    return 'فرق $kcal سعرة بين الطريقتين — اختر ما تعمل به عادةً.';
  }

  @override
  String calculatorSource(String source) {
    return 'المصدر: $source';
  }

  @override
  String calculatorMacroGramsCompact(String macro, int grams) {
    return '$macro $gramsغ';
  }

  @override
  String get calculatorUseInPlan => 'استخدمها في خطة';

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
  String get corePdfThemeNutriflow => 'أخضر الهوية';

  @override
  String get corePdfThemeTerracotta => 'طيني';

  @override
  String get corePdfThemeAmber => 'كهرماني';

  @override
  String get corePdfThemeBerry => 'توتي';

  @override
  String get corePdfThemeGraphite => 'رمادي';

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
  String get foodMacroCarbsShort => 'كارب';

  @override
  String foodMacroDotsSemantics(String protein, String carb, String fat) {
    return 'بروتين $protein غ، كارب $carb غ، دهون $fat غ';
  }

  @override
  String get foodSaveToMyBank => 'حفظ في بنكي';

  @override
  String get foodSavedInMyBank => 'محفوظ في بنكي';

  @override
  String foodSavedToYourBank(String name) {
    return 'حُفظ «$name» في بنكك.';
  }

  @override
  String foodNoLongerShared(String name) {
    return 'تعذّر الحفظ. لم يعد «$name» متاحًا: أوقف صاحبه مشاركته أو أخفاه المسؤول.';
  }

  @override
  String foodDeleteTitle(String name) {
    return 'حذف «$name»؟';
  }

  @override
  String get foodDeleteBody => 'يُحذف من بنك الأطعمة. لا يمكن التراجع عن هذا.';

  @override
  String get foodDeleteConfirm => 'حذف الصنف';

  @override
  String foodDeleted(String name) {
    return 'حُذف $name.';
  }

  @override
  String foodDeleteNamed(String name) {
    return 'حذف $name';
  }

  @override
  String foodGramsAmount(String grams) {
    return '$grams غ';
  }

  @override
  String foodKcalAmount(int kcal) {
    return '$kcal سعرة';
  }

  @override
  String foodOwnedBy(String name) {
    return 'من $name';
  }

  @override
  String get foodHiddenByAdminLong =>
      'مخفي من المسؤول: لا يظهر لغيرك حتى يعيده.';

  @override
  String get foodPublicLong => 'عام: يظهر لكل الأخصائيين باسمك';

  @override
  String get foodPrivateLong => 'خاص: في بنكك وحدك';

  @override
  String foodPortionMeasure(String measure) {
    return 'الحصة: $measure';
  }

  @override
  String get foodEdit => 'تعديل الصنف';

  @override
  String get foodKcalInOnePortion => 'سعرة في 1 حصة';

  @override
  String foodKcalInPortions(String portions) {
    return 'سعرة في $portions حصص';
  }

  @override
  String get foodPortionCount => 'عدد الحصص';

  @override
  String get foodOnePortion => '1 حصة';

  @override
  String foodPortionsValue(String portions) {
    return '$portions حصة';
  }

  @override
  String get foodExchangesPerPortion => 'الحصص في الحصة الواحدة';

  @override
  String foodAdded(String name) {
    return 'أُضيف $name.';
  }

  @override
  String foodSaved(String name) {
    return 'حُفظ $name.';
  }

  @override
  String get foodSaveFailed => 'تعذّر حفظ الصنف.';

  @override
  String get foodFormSubtitle => 'إلى بنك الأطعمة، بمقياسه المنزلي وحصصه.';

  @override
  String get foodAddAction => 'إضافة الصنف';

  @override
  String get foodSaveAction => 'حفظ الصنف';

  @override
  String get foodNameLabel => 'اسم الصنف';

  @override
  String get foodNameHint => 'مثال: خبز عربي';

  @override
  String get foodMeasureLabel => 'المقياس المنزلي';

  @override
  String get foodMeasureHint => 'مثال: 2 حبة';

  @override
  String get foodWeightInvalid => 'وزن أكبر من صفر.';

  @override
  String get foodExchangesQuestion => 'كم حصة يساوي؟';

  @override
  String get foodExchangeRequired => 'حدّد حصة واحدة على الأقل.';

  @override
  String get foodWhoSees => 'من يراه؟';

  @override
  String get foodWhoSeesSemantics => 'من يرى الصنف';

  @override
  String get foodCopyNote =>
      'نسخة محفوظة من صنف عام؛ تبقى في بنكك ولا تُعاد مشاركتها.';

  @override
  String get foodHiddenNote =>
      'أخفاه المسؤول من «عام»؛ لا يظهر لغيرك حتى يعيده.';

  @override
  String get foodPublicNote =>
      'يظهر لكل الأخصائيين في بحث «عام» باسمك، ويستطيعون حفظ نسخة منه. لا يعدّله غيرك.';

  @override
  String get foodPrivateNote => 'في بنكك وحدك. يمكنك مشاركته لاحقًا.';

  @override
  String get foodBankTitle => 'بنك الأطعمة';

  @override
  String foodBankLoadMoreFailed(String reason) {
    return 'تعذّر تحميل المزيد. $reason';
  }

  @override
  String get foodBankTabsSemantics => 'أي الأطعمة';

  @override
  String get foodBankMine => 'بنكي';

  @override
  String get foodBankSearchByOwner => 'ابحث باسم الأخصائي';

  @override
  String get foodBankSearchByFood => 'ابحث باسم الصنف';

  @override
  String get foodBankSearchIn => 'البحث في';

  @override
  String get foodBankLoadFailed => 'تعذّر تحميل الأصناف';

  @override
  String foodBankNoResults(String query) {
    return 'لا نتائج لـ «$query».';
  }

  @override
  String get foodBankNothingShared => 'لم يشارك أحد أصنافًا بعد.';

  @override
  String get foodBankEmpty => 'بنكك فارغ. أضف صنفًا، أو احفظ أصنافًا من «عام».';

  @override
  String get foodBankAddFirst => 'أضف أول صنف';

  @override
  String get foodBankNothingHere => 'لا أصناف هنا.';

  @override
  String foodBankCardSemantics(String name, int kcal) {
    return '$name. $kcal سعرة للحصة';
  }

  @override
  String get foodBankHiddenByAdmin => 'مخفي من المسؤول';

  @override
  String get foodBankSavedInYourBank => 'محفوظ في بنكك';

  @override
  String get foodBankKcalPerPortion => 'سعرة/حصة';

  @override
  String foodBankKcalPer(String measure) {
    return 'سعرة/$measure';
  }

  @override
  String foodBankLibrarySemantics(String library, int count) {
    return '$library، $count';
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

  @override
  String get homeTitle => 'نظرة اليوم';

  @override
  String homeEyebrowDate(String weekday, String date) {
    return '$weekday $date';
  }

  @override
  String get homeSettings => 'الإعدادات';

  @override
  String get homeRefreshPlansFailed => 'تعذّر تحديث الخطط';

  @override
  String get homeLoadPlansFailed => 'تعذّر تحميل الخطط';

  @override
  String homeGreetingNamed(String greeting, String name) {
    return '$greeting، $name';
  }

  @override
  String homeRunningTodayLabel(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'خطط جارية اليوم',
      one: 'خطة جارية اليوم',
    );
    return '$_temp0';
  }

  @override
  String homeRunningTodaySemantics(int count) {
    return '$count خطط جارية اليوم';
  }

  @override
  String get homeNoPlansYet => 'لا خطط بعد.';

  @override
  String get homeCreateFirstPlan => 'أنشئ أول خطة';

  @override
  String get homeNoPlansCreatedToday => 'لم تُنشأ خطط جديدة اليوم';

  @override
  String homeCreatedToday(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'أنشأت اليوم $count خطة',
      many: 'أنشأت اليوم $count خطة',
      few: 'أنشأت اليوم $count خطط',
      two: 'أنشأت اليوم خطتان',
      one: 'أنشأت اليوم خطة واحدة',
    );
    return '$_temp0';
  }

  @override
  String get homeInProgress => 'قيد التنفيذ';

  @override
  String homeInProgressSemantics(int count) {
    return 'قيد التنفيذ: $count. كل الخطط';
  }

  @override
  String get homeNoRunningPlans => 'لا خطط جارية';

  @override
  String homePlanDayOf(int day, int total) {
    return 'يوم $day من $total';
  }

  @override
  String homeRunningPlanSemantics(String name, String day) {
    return 'خطة $name، $day. فتح';
  }

  @override
  String get homeLoadPatientsFailed => 'تعذّر تحميل المرضى';

  @override
  String get homeNoPatientsYet => 'لا مرضى بعد';

  @override
  String homePatientsTileSemantics(String summary) {
    return '$summary. فتح المرضى';
  }

  @override
  String homeLatestPatient(String name) {
    return 'آخرهم $name';
  }

  @override
  String get homeLastSevenDays => 'آخر 7 أيام';

  @override
  String get homeCalculator => 'الحاسبة';

  @override
  String get homeCalculatorLine => 'السعرات والماكروز والحصص لأي شخص، دون خطة';

  @override
  String get homeCalculatorSemantics =>
      'الحاسبة: السعرات والماكروز والحصص لأي شخص';

  @override
  String libraryEyebrow(int count, String line) {
    return '$count · $line';
  }

  @override
  String librarySearchHint(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'recipes': 'ابحث في الوصفات',
      'drinks': 'ابحث في المشروبات',
      'supplements': 'ابحث في المكملات',
      'tips': 'ابحث في النصائح',
      'messages': 'ابحث في الرسائل',
      'other': 'ابحث في المسموح والممنوع',
    });
    return '$_temp0';
  }

  @override
  String libraryLoadFailed(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'recipes': 'تعذّر تحميل الوصفات',
      'drinks': 'تعذّر تحميل المشروبات',
      'supplements': 'تعذّر تحميل المكملات',
      'tips': 'تعذّر تحميل النصائح',
      'messages': 'تعذّر تحميل الرسائل',
      'other': 'تعذّر تحميل المسموح والممنوع',
    });
    return '$_temp0';
  }

  @override
  String libraryEmpty(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'recipes': 'لا الوصفات بعد.',
      'drinks': 'لا المشروبات بعد.',
      'supplements': 'لا المكملات بعد.',
      'tips': 'لا النصائح بعد.',
      'messages': 'لا الرسائل بعد.',
      'other': 'لا المسموح والممنوع بعد.',
    });
    return '$_temp0';
  }

  @override
  String libraryAddItem(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'recipes': 'إضافة وصفة',
      'drinks': 'إضافة مشروب',
      'supplements': 'إضافة مكمّل',
      'tips': 'إضافة نصيحة',
      'messages': 'إضافة رسالة',
      'other': 'إضافة صنف',
    });
    return '$_temp0';
  }

  @override
  String libraryFoodListEmpty(String list) {
    String _temp0 = intl.Intl.selectLogic(list, {
      'allowed': 'قائمة مسموح فارغة.',
      'other': 'قائمة ممنوع فارغة.',
    });
    return '$_temp0';
  }

  @override
  String libraryAddToList(String list) {
    String _temp0 = intl.Intl.selectLogic(list, {
      'allowed': 'إضافة إلى مسموح',
      'other': 'إضافة إلى ممنوع',
    });
    return '$_temp0';
  }

  @override
  String get libraryNoResults => 'لا نتائج.';

  @override
  String libraryQuoted(String text) {
    return '«$text»';
  }

  @override
  String get librarySaved => 'حُفظ.';

  @override
  String libraryDeleteTitle(String name) {
    return 'حذف «$name»؟';
  }

  @override
  String libraryDeleted(String name) {
    return 'حُذف «$name».';
  }

  @override
  String libraryDeleteNamed(String name) {
    return 'حذف «$name»';
  }

  @override
  String get libraryDeleteNote => 'يُحذف من المكتبة.';

  @override
  String get libraryRemovedFromPlansNote =>
      'يُحذف من المكتبة ويُزال من كل خطة اختارته.';

  @override
  String get libraryRecipeNew => 'وصفة جديدة';

  @override
  String get libraryRecipeEdit => 'تعديل الوصفة';

  @override
  String get libraryRecipeAdd => 'إضافة الوصفة';

  @override
  String get libraryRecipeSave => 'حفظ الوصفة';

  @override
  String get libraryRecipeDeleteNote =>
      'يُحذف من المكتبة. الخطط التي استخدمته تحتفظ بنسخة منه.';

  @override
  String get libraryRecipeName => 'اسم الوصفة';

  @override
  String get libraryRecipeNameHint => 'مثال: شوفان بالحليب والموز';

  @override
  String get libraryMealType => 'نوع الوجبة';

  @override
  String get libraryPhotoChange => 'تغيير الصورة';

  @override
  String get libraryPhotoAdd => 'إضافة صورة';

  @override
  String get libraryPhotoFailed =>
      'تعذّر فتح الصورة. تحقق من إذن الوصول إلى الصور.';

  @override
  String get libraryIngredients => 'المكوّنات';

  @override
  String get libraryMethod => 'طريقة التحضير';

  @override
  String get libraryRecipeTip => 'نصيحة الوصفة';

  @override
  String get libraryRecipeTipHelper => 'تظهر تحت الوجبة في ملف الخطة.';

  @override
  String get libraryTags => 'الوسوم';

  @override
  String get libraryTagsHint => 'مثال: عالي البروتين، نباتي';

  @override
  String get libraryTagsHelper => 'افصل بينها بفاصلة. يُبحث بها في الوصفات.';

  @override
  String get libraryDrinkNew => 'مشروب جديد';

  @override
  String get libraryDrinkEdit => 'تعديل المشروب';

  @override
  String get libraryDrinkAdd => 'إضافة المشروب';

  @override
  String get libraryDrinkSave => 'حفظ المشروب';

  @override
  String get libraryDrinkName => 'اسم المشروب';

  @override
  String get libraryDrinkNameHint => 'مثال: ماء بالليمون والنعناع';

  @override
  String get libraryTiming => 'التوقيت';

  @override
  String get libraryTimingHint => 'مثال: مرة يوميًا بعد الغداء بساعة';

  @override
  String get librarySupplementNew => 'مكمّل جديد';

  @override
  String get librarySupplementEdit => 'تعديل المكمّل';

  @override
  String get librarySupplementAdd => 'إضافة المكمّل';

  @override
  String get librarySupplementSave => 'حفظ المكمّل';

  @override
  String get librarySupplementDeleteNote =>
      'يُحذف من المكتبة. الخطط التي تضمّنته تبقي جرعته وتوقيته بلا اسمه.';

  @override
  String get librarySupplementName => 'اسم المكمّل';

  @override
  String get librarySupplementNameHint => 'مثال: فيتامين د';

  @override
  String get libraryDefaultDose => 'الجرعة الافتراضية';

  @override
  String get libraryDefaultDoseHint => 'مثال: 1000 وحدة';

  @override
  String get libraryDefaultTiming => 'التوقيت الافتراضي';

  @override
  String get libraryDefaultTimingHint => 'مثال: بعد الفطور';

  @override
  String get libraryTipNew => 'نصيحة جديدة';

  @override
  String get libraryTipEdit => 'تعديل النصيحة';

  @override
  String get libraryTipAdd => 'إضافة النصيحة';

  @override
  String get libraryTipSave => 'حفظ النصيحة';

  @override
  String get libraryTipText => 'نص النصيحة';

  @override
  String get libraryTipTextHint => 'مثال: النوم الكافي يساعد على ضبط الشهية.';

  @override
  String get libraryCategory => 'التصنيف';

  @override
  String get libraryMessageNew => 'رسالة جديدة';

  @override
  String get libraryMessageEdit => 'تعديل الرسالة';

  @override
  String get libraryMessageAdd => 'إضافة الرسالة';

  @override
  String get libraryMessageSave => 'حفظ الرسالة';

  @override
  String get libraryMessageText => 'نص الرسالة';

  @override
  String get libraryMessageTextHelper => 'تُطبع عنوانًا لليوم في ملف الخطة.';

  @override
  String get libraryListItemNew => 'صنف جديد';

  @override
  String get libraryListItemEdit => 'تعديل الصنف';

  @override
  String get libraryListItemAdd => 'إضافة الصنف';

  @override
  String get libraryListItemSave => 'حفظ الصنف';

  @override
  String get libraryListItemName => 'اسم الصنف';

  @override
  String get libraryListItemNameHint => 'مثال: خبز أسمر';

  @override
  String get libraryCategoryHint => 'مثال: نشويات';

  @override
  String get libraryUsedCategories => 'تصنيفات مستخدمة';

  @override
  String get onboardingSetupTitle => 'الإعداد لم يكتمل.';

  @override
  String get onboardingSetupNoDatabase =>
      'هذه النسخة لم تُربط بقاعدة البيانات بعد.';

  @override
  String get onboardingSetupContact =>
      'تواصل مع من ثبّت التطبيق لإكمال الإعداد.';

  @override
  String get onboardingSetupDetails => 'تفاصيل للمطوّر';

  @override
  String get onboardingSetupRunWith => 'شغّل التطبيق مع:';

  @override
  String get patientsFilterRunning => 'خطة جارية';

  @override
  String get patientsLoadMoreFailed => 'تعذّر تحميل المزيد.';

  @override
  String get patientsSearchHint => 'ابحث باسم المريض';

  @override
  String get patientsRefreshFailed => 'تعذّر تحديث المرضى';

  @override
  String get patientsLoadFailed => 'تعذّر تحميل المرضى';

  @override
  String get patientsEmpty => 'لا مرضى بعد.';

  @override
  String get patientsAddFirst => 'أضف أول مريض';

  @override
  String patientsNoneInFilter(String filter) {
    return 'لا مرضى في «$filter».';
  }

  @override
  String patientsNoResults(String query) {
    return 'لا نتائج لـ «$query».';
  }

  @override
  String get patientsNoPlansYet => 'لا خطط بعد';

  @override
  String patientsLastPlan(String date) {
    return 'آخر خطة $date';
  }

  @override
  String patientsRunningUntil(String date) {
    return 'خطة جارية حتى $date';
  }

  @override
  String get patientsNoRunningPlan => 'لا خطة جارية';

  @override
  String get patientsScrubber => 'فهرس الحروف';

  @override
  String patientsScrubberJump(String letter) {
    return 'الانتقال إلى $letter';
  }

  @override
  String patientsAdded(String name) {
    return 'أُضيف $name.';
  }

  @override
  String patientsRecordSaved(String name) {
    return 'حُفظ ملف $name.';
  }

  @override
  String get patientsSaveFailed => 'تعذّر حفظ المريض.';

  @override
  String get patientsBirthDate => 'تاريخ الميلاد';

  @override
  String patientsBirthDateWithAge(String date, int age) {
    return '$date · $age سنة';
  }

  @override
  String get patientsRecordTitle => 'ملف المريض';

  @override
  String get patientsAddPatient => 'إضافة المريض';

  @override
  String get patientsSaveRecord => 'حفظ الملف';

  @override
  String get patientsNameHint => 'مثال: سارة أحمد';

  @override
  String get patientsNameTooLong => 'الاسم أطول من 120 حرفًا.';

  @override
  String get patientsSexUnspecified => 'غير محدد';

  @override
  String get patientsClearBirthDate => 'مسح تاريخ الميلاد';

  @override
  String get patientsHeightUnit => 'سم · اختياري';

  @override
  String get patientsPhoneTooLong => 'رقم أطول من المسموح.';

  @override
  String get patientsPlanAfterSave => 'يمكن إنشاء خطته بعد الحفظ من ملفه.';

  @override
  String get patientsLoadOneFailed => 'تعذّر تحميل المريض';

  @override
  String get patientsGone => 'لم يعد هذا المريض موجودًا.';

  @override
  String patientsAgeYears(int age) {
    return '$age سنة';
  }

  @override
  String patientsHeightCm(String height) {
    return '$height سم';
  }

  @override
  String get patientsAddDetails => 'أضف العمر والطول والهدف';

  @override
  String get patientsNeeds => 'الاحتياجات';

  @override
  String get patientsCalculate => 'احسب';

  @override
  String get patientsRecalculate => 'إعادة الحساب';

  @override
  String get patientsNeedsEmpty =>
      'لم تُحسب احتياجاته بعد. احسبها ثم «استخدمها في خطة» لتظهر هنا.';

  @override
  String get patientsMeasurements => 'القياسات';

  @override
  String get patientsAddMeasurement => 'إضافة قياس';

  @override
  String get patientsMeasurementsEmpty =>
      'لا قياسات بعد. سجّلها في كل زيارة لتتابع تطوّرها.';

  @override
  String get patientsMeasurementsLoadFailed => 'تعذّر تحميل القياسات';

  @override
  String get patientsNotes => 'الملاحظات';

  @override
  String patientsWeightTrend(String from, String to, int count) {
    return 'الوزن من $from إلى $to كغ عبر $count قياسات';
  }

  @override
  String get patientsMeasurementDeleted => 'حُذف القياس.';

  @override
  String get patientsMeasurementSaved => 'سُجّل القياس.';

  @override
  String get patientsMeasurementSaveFailed => 'تعذّر حفظ القياس.';

  @override
  String get patientsNewMeasurement => 'قياس جديد';

  @override
  String get patientsSaveMeasurement => 'حفظ القياس';

  @override
  String patientsMeasuredOn(String weekday, String date) {
    return '$weekday $date';
  }

  @override
  String get patientsPercentUnit => '٪';

  @override
  String get patientsMeasurementEmpty =>
      'أدخل قياسًا واحدًا على الأقل لتتمكن من الحفظ.';

  @override
  String patientsStatPlans(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'خطط',
      one: 'خطة',
    );
    return '$_temp0';
  }

  @override
  String patientsStatPlannedDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'يومًا مخططًا',
    );
    return '$_temp0';
  }

  @override
  String get patientsStatCurrentDay => 'اليوم الحالي';

  @override
  String patientsStatDaysSinceLastPlan(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'يومًا منذ آخر خطة',
    );
    return '$_temp0';
  }

  @override
  String get patientsEditRecord => 'تعديل ملف المريض';

  @override
  String patientsNeedsSemantics(int kcal) {
    return 'الاحتياج $kcal سعرة يوميًا';
  }

  @override
  String get patientsMacroCarbs => 'كارب';

  @override
  String patientsGrams(int value) {
    return '$value غ';
  }

  @override
  String get patientsKcalOnly => 'السعرات فقط؛ لم تُحفظ الماكروز.';

  @override
  String patientsFromPlan(String date) {
    return 'من خطة $date';
  }

  @override
  String get patientsFromPlanUndated => 'من خطة';

  @override
  String patientsPlanDayOf(int day, int total) {
    return 'يوم $day من $total';
  }

  @override
  String get patientsPlanFinished => 'انتهت';

  @override
  String patientsPlanCardSemantics(String date, String status) {
    return 'خطة $date، $status. فتح';
  }

  @override
  String patientsPlanCardSemanticsUndated(String status) {
    return 'خطة، $status. فتح';
  }

  @override
  String get patientsPlan => 'خطة';

  @override
  String patientsFastingHours(int hours) {
    return 'صيام $hours';
  }

  @override
  String patientsNewPlanFor(String name) {
    return 'خطة جديدة لـ $name';
  }

  @override
  String get patientsAboutPatient => 'عن المريض';

  @override
  String get patientsFastingNotes => 'الصيام';

  @override
  String get patientsNoNotes => 'لا ملاحظات بعد.';

  @override
  String pdfShareFailed(String reason) {
    return 'تعذّرت مشاركة الملف. $reason';
  }

  @override
  String get pdfShareText => 'الخطة الغذائية';

  @override
  String pdfShareTextNamed(String name) {
    return 'الخطة الغذائية — $name';
  }

  @override
  String get pdfTryAgain => 'أعد المحاولة.';

  @override
  String get pdfUpdating => 'جارٍ تحديث المعاينة';

  @override
  String get pdfEyebrow => 'ملف الخطة';

  @override
  String get pdfPlanLoadFailed => 'تعذّر تحميل بيانات الخطة';

  @override
  String get pdfNotConfigured =>
      'إنشاء الملفات غير متاح في هذه النسخة. الخطة محفوظة، وتُعاين حين تُفعَّل الخدمة.';

  @override
  String get pdfPrepareFailed => 'تعذّر تجهيز الملف';

  @override
  String get pdfDesign => 'التصميم';

  @override
  String get pdfPreparing => 'جارٍ التجهيز…';

  @override
  String get pdfShare => 'مشاركة الملف';

  @override
  String pdfPageSemantic(int page, int count) {
    return 'الصفحة $page من $count';
  }

  @override
  String get pdfPreparingFile => 'جارٍ تجهيز الملف…';

  @override
  String get pdfPreparingHint =>
      'عادةً ثوانٍ قليلة، وقد يصل إلى دقيقة في أول ملف من اليوم.';

  @override
  String get pdfDesignSaveFailed => 'تعذّر حفظ التصميم.';

  @override
  String get pdfSelected => 'مختار';

  @override
  String get pdfFreshInkFixedColours =>
      'لتصميم «حبر طازج» ألوانه الثابتة: الأخضر الداكن وألوان الماكروز.';

  @override
  String get pdfWatermark => 'الشعار كعلامة مائية';

  @override
  String get pdfWatermarkSubtitle =>
      'يظهر خفيفًا خلف محتوى الصفحات، ويبقى على الغلاف في الحالتين.';

  @override
  String get pdfExportTitle => 'تصدير الملف';

  @override
  String get pdfExportSubtitle => 'اختر التصميم واللون، ثم أنشئ الملف.';

  @override
  String get pdfTemplateHeading => 'التصميم';

  @override
  String get pdfColourHeading => 'اللون';

  @override
  String get pdfPlanOptionsHeading => 'لهذه الخطة';

  @override
  String get pdfGenerate => 'إنشاء الملف';

  @override
  String get pdfExport => 'PDF';

  @override
  String get pdfLayoutFreshInk => 'حبر طازج';

  @override
  String get pdfLayoutFreshInkDescription =>
      'هوية التطبيق: غلاف أخضر داكن، أرقام بارزة، وألوان الماكروز';

  @override
  String get pdfLayoutAurora => 'أورورا';

  @override
  String get pdfLayoutAuroraDescription =>
      'تدرّجات لونية ناعمة وبطاقات مستديرة — حديث ومشرق';

  @override
  String get pdfLayoutEditorial => 'مجلة';

  @override
  String get pdfLayoutEditorialDescription =>
      'طباعة جريئة وخطوط فاصلة رفيعة بأسلوب المجلات';

  @override
  String get pdfLayoutMinimal => 'بسيط';

  @override
  String get pdfLayoutMinimalDescription =>
      'مساحات بيضاء واسعة وتفاصيل هادئة — مثالي للطباعة';

  @override
  String get pdfLayoutBloom => 'ناعم';

  @override
  String get pdfLayoutBloomDescription =>
      'ألوان باستيل وأشكال دائرية دافئة بروح العافية';

  @override
  String get pdfLayoutNoir => 'ليلي';

  @override
  String get pdfLayoutNoirDescription =>
      'غلاف داكن فاخر مع لمسات لونية وإطار أنيق';

  @override
  String get planBuilderLoadMoreFailed => 'تعذّر تحميل المزيد.';

  @override
  String planBuilderFoodAdded(String food, String meal) {
    return 'أُضيف $food إلى $meal.';
  }

  @override
  String get planBuilderAddFailed => 'تعذّرت الإضافة.';

  @override
  String planBuilderFoodPickerTitle(String meal) {
    return 'صنف إلى $meal';
  }

  @override
  String get planBuilderWhichFoods => 'أي الأطعمة';

  @override
  String get planBuilderMyBank => 'بنكي';

  @override
  String get planBuilderSearchByDietitian => 'ابحث باسم الأخصائي';

  @override
  String get planBuilderSearchByFood => 'ابحث باسم الصنف';

  @override
  String get planBuilderSearchIn => 'البحث في';

  @override
  String get planBuilderFoodName => 'اسم الصنف';

  @override
  String get planBuilderFoodsLoadFailed => 'تعذّر تحميل الأصناف';

  @override
  String planBuilderNoResults(String query) {
    return 'لا نتائج لـ «$query».';
  }

  @override
  String get planBuilderNoPublicFoods => 'لم يشارك أحد أصنافًا بعد.';

  @override
  String get planBuilderMyBankEmpty =>
      'بنكك فارغ. ابحث في «عام» واحفظ ما تحتاج.';

  @override
  String planBuilderKcalValue(int kcal) {
    return '$kcal سعرة';
  }

  @override
  String planBuilderPortionMeasure(String measure) {
    return 'الحصة: $measure';
  }

  @override
  String planBuilderFromOwner(String name) {
    return 'من $name';
  }

  @override
  String planBuilderAddTo(String meal) {
    return 'أضف إلى $meal';
  }

  @override
  String get planBuilderPortionsLabel => 'عدد الحصص';

  @override
  String get planBuilderPortionUnit => 'حصة';

  @override
  String get planBuilderSnapshotNote =>
      'تُحفظ في الخطة نسخة من الصنف بقيمه الحالية، فلا تتغير الخطة إن عُدّل الصنف لاحقًا.';

  @override
  String get planBuilderPhotoPickFailed =>
      'تعذّر فتح الصور. تحقق من إذن الوصول إلى الصور.';

  @override
  String get planBuilderPickRecipeError =>
      'اختر وصفة من القائمة، أو انتقل إلى «يدوي».';

  @override
  String get planBuilderMealNameRequired => 'اكتب اسم الوجبة.';

  @override
  String get planBuilderMealSaveFailed => 'تعذّر حفظ الوجبة.';

  @override
  String get planBuilderMealDeleted => 'حُذفت الوجبة.';

  @override
  String get planBuilderEditMeal => 'تعديل الوجبة';

  @override
  String planBuilderAddMealOf(String meal) {
    return 'إضافة $meal';
  }

  @override
  String planBuilderDayN(int day) {
    return 'اليوم $day';
  }

  @override
  String get planBuilderDeleteMeal => 'حذف الوجبة';

  @override
  String get planBuilderSaveMeal => 'حفظ الوجبة';

  @override
  String get planBuilderAddMeal => 'إضافة الوجبة';

  @override
  String get planBuilderMealSource => 'مصدر الوجبة';

  @override
  String get planBuilderFromRecipeBank => 'من بنك الوصفات';

  @override
  String get planBuilderManual => 'يدوي';

  @override
  String get planBuilderMealTime => 'الفترة';

  @override
  String get planBuilderRecipeSearchHint => 'ابحث في الوصفات بالاسم أو الوسم';

  @override
  String get planBuilderRecipesLoadFailed => 'تعذّر تحميل الوصفات';

  @override
  String get planBuilderAdjustQuantities => 'تعديل الكميات لهذا المريض';

  @override
  String get planBuilderAdjustQuantitiesHint =>
      'تبقى الوصفة الأصلية في البنك كما هي.';

  @override
  String get planBuilderMealName => 'اسم الوجبة';

  @override
  String get planBuilderMealNameHint => 'مثال: شوفان بالحليب والموز';

  @override
  String get planBuilderMealPhoto => 'صورة الوجبة (اختياري)';

  @override
  String get planBuilderChangePhoto => 'تغيير الصورة';

  @override
  String get planBuilderChoosePhoto => 'اختيار صورة';

  @override
  String get planBuilderSaveCopyToBank => 'حفظ نسخة في بنك الوصفات';

  @override
  String get planBuilderSaveCopyHint =>
      'لاستخدامها في خطط أخرى. تعديلها لاحقًا لا يغيّر هذه الخطة.';

  @override
  String get planBuilderIngredients => 'المكوّنات';

  @override
  String get planBuilderMethod => 'طريقة التحضير';

  @override
  String get planBuilderRecipeBankEmpty =>
      'بنك الوصفات فارغ. اكتب الوجبة في «يدوي» واحفظ نسخة منها في البنك.';

  @override
  String planBuilderNoRecipesMatch(String query) {
    return 'لا وصفات تطابق «$query».';
  }

  @override
  String planBuilderRecipesOf(String meal) {
    return 'وصفات $meal';
  }

  @override
  String get planBuilderOtherRecipes => 'وصفات أخرى';

  @override
  String planBuilderShowMoreLeft(int count) {
    return 'عرض المزيد ($count متبقية)';
  }

  @override
  String get planBuilderMessageSaveFailed => 'تعذّر حفظ الرسالة.';

  @override
  String planBuilderDayMessageTitle(int day) {
    return 'رسالة اليوم $day';
  }

  @override
  String get planBuilderDayMessageSubtitle =>
      'تُطبع عنوانًا لهذا اليوم في ملف الخطة.';

  @override
  String get planBuilderSaveMessage => 'حفظ الرسالة';

  @override
  String get planBuilderMessageText => 'النص';

  @override
  String get planBuilderDayMessageHint => 'اكتب رسالة، أو اختر من البنك أدناه';

  @override
  String get planBuilderFromMessageBank => 'من بنك الرسائل';

  @override
  String get planBuilderNoMessages => 'لا رسائل في البنك بعد.';

  @override
  String get planBuilderMessagesLoadFailed => 'تعذّر تحميل الرسائل';

  @override
  String get planBuilderHelperDrinks => 'المشروبات المساعدة';

  @override
  String get planBuilderHelperDrinksSubtitle =>
      'تظهر بتوقيتها في صفحة المشروبات من ملف الخطة.';

  @override
  String planBuilderSaveCount(int count) {
    return 'حفظ ($count)';
  }

  @override
  String get planBuilderNoDrinks =>
      'لا مشروبات في البنك بعد. أضفها من مكتبة المشروبات.';

  @override
  String get planBuilderDrinksLoadFailed => 'تعذّر تحميل المشروبات';

  @override
  String get planBuilderSupplementFallback => 'مكمّل';

  @override
  String get planBuilderSupplements => 'المكملات';

  @override
  String get planBuilderSupplementsSubtitle =>
      'تظهر في ملف الخطة بالجرعة والتوقيت المكتوبين هنا.';

  @override
  String get planBuilderAddSupplementTitle => 'إضافة مكمّل';

  @override
  String get planBuilderNoSupplements => 'لا مكملات في هذه الخطة.';

  @override
  String planBuilderRemoveNamed(String name) {
    return 'إزالة $name';
  }

  @override
  String planBuilderRemovedNamed(String name) {
    return 'أُزيل $name.';
  }

  @override
  String get planBuilderRemoveFailed => 'تعذّرت الإزالة.';

  @override
  String get planBuilderSupplementSaveFailed => 'تعذّر حفظ المكمّل.';

  @override
  String get planBuilderEditSupplement => 'تعديل المكمّل';

  @override
  String get planBuilderAddSupplement => 'إضافة المكمّل';

  @override
  String get planBuilderSaveSupplement => 'حفظ المكمّل';

  @override
  String get planBuilderSupplementLabel => 'المكمّل';

  @override
  String get planBuilderRequired => 'مطلوب';

  @override
  String get planBuilderSupplementBankEmpty =>
      'بنك المكملات فارغ. أضف المكملات من المكتبة أولًا.';

  @override
  String get planBuilderSupplementsLoadFailed => 'تعذّر تحميل المكملات';

  @override
  String get planBuilderPickSupplement => 'اختر مكمّلًا من البنك.';

  @override
  String get planBuilderDose => 'الجرعة';

  @override
  String get planBuilderDoseHint => 'مثال: 1000 وحدة';

  @override
  String get planBuilderTiming => 'التوقيت';

  @override
  String get planBuilderTimingHint => 'مثال: بعد الفطور';

  @override
  String get planBuilderFoodListsSaved => 'حُفظت قائمتا المسموح والممنوع.';

  @override
  String get planBuilderFoodLists => 'المسموح والممنوع';

  @override
  String planBuilderLabelCount(String label, int count) {
    return '$label ($count)';
  }

  @override
  String get planBuilderNothingChosenAllowed =>
      'لم يُختر شيء، فلن تظهر صفحة المسموح في الملف.';

  @override
  String get planBuilderNothingChosenForbidden =>
      'لم يُختر شيء، فلن تظهر صفحة الممنوع في الملف.';

  @override
  String planBuilderChosenOf(int chosen, int total) {
    return 'المختار $chosen من $total.';
  }

  @override
  String get planBuilderSelectAll => 'تحديد الكل';

  @override
  String get planBuilderClearSelection => 'إلغاء التحديد';

  @override
  String get planBuilderListsLoadFailed => 'تعذّر تحميل القوائم';

  @override
  String get planBuilderNoAllowedItems => 'لا أصناف مسموحة في المكتبة بعد.';

  @override
  String get planBuilderNoForbiddenItems => 'لا أصناف ممنوعة في المكتبة بعد.';

  @override
  String get planBuilderClosingMessage => 'رسالة الختام';

  @override
  String get planBuilderClosingSubtitle => 'تظهر في آخر صفحة من ملف الخطة.';

  @override
  String get planBuilderClosingStandard => 'الافتراضية';

  @override
  String get planBuilderClosingFromTips => 'من النصائح';

  @override
  String get planBuilderClosingCustom => 'مخصصة';

  @override
  String get planBuilderClosingDefaultNote => 'تُطبع بالعربية مثل باقي الملف.';

  @override
  String get planBuilderClosingText => 'نص الرسالة الختامية';

  @override
  String get planBuilderNoTips => 'لا نصائح في البنك بعد.';

  @override
  String get planBuilderTipsLoadFailed => 'تعذّر تحميل النصائح';

  @override
  String planBuilderTemplateCopied(String name) {
    return 'نُسخت أيام خطة $name.';
  }

  @override
  String get planBuilderCopyFailed => 'تعذّر النسخ.';

  @override
  String get planBuilderStartFromTemplate => 'ابدأ من قالب';

  @override
  String get planBuilderTemplateSubtitle =>
      'تُنسخ وجبات كل يوم ورسالته من خطة سابقة إلى اليوم المقابل هنا. تعدّل النسخة بحرية دون أن تتغير الخطة الأصلية.';

  @override
  String get planBuilderPlansLoadFailed => 'تعذّر تحميل الخطط';

  @override
  String get planBuilderNoTemplatePlans => 'لا خطط سابقة لتنسخ منها.';

  @override
  String get planBuilderCopy => 'نسخ';

  @override
  String planBuilderMovedTo(String meal) {
    return 'نُقلت إلى $meal';
  }

  @override
  String planBuilderMoveFailed(String reason) {
    return 'تعذّر نقل الوجبة. $reason';
  }

  @override
  String planBuilderBlockMoved(String meal, int position) {
    return 'نُقل $meal إلى الموضع $position';
  }

  @override
  String planBuilderOrderSaveFailed(String reason) {
    return 'تعذّر حفظ الترتيب. $reason';
  }

  @override
  String get planBuilderSnackAdded => 'أُضيف سناك.';

  @override
  String get planBuilderSnackAddFailed => 'تعذّرت إضافة السناك.';

  @override
  String get planBuilderRenameReset => 'عاد الاسم إلى «سناك».';

  @override
  String planBuilderRenamed(String name) {
    return 'سُمّي «$name».';
  }

  @override
  String get planBuilderRenameFailed => 'تعذّرت التسمية.';

  @override
  String planBuilderDeleteBlockTitle(String meal) {
    return 'حذف «$meal»؟';
  }

  @override
  String planBuilderDeleteBlockBody(int count) {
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
    return 'يُحذف مع $_temp0 فيه من هذا اليوم.';
  }

  @override
  String planBuilderDeleteNamed(String name) {
    return 'حذف $name';
  }

  @override
  String planBuilderDeletedNamed(String name) {
    return 'حُذف $name.';
  }

  @override
  String planBuilderMealDeletedNamed(String name) {
    return 'حُذفت $name.';
  }

  @override
  String planBuilderMealOfDay(String meal, int day) {
    return '$meal · اليوم $day';
  }

  @override
  String get planBuilderMoveTo => 'نقل إلى';

  @override
  String planBuilderServeBefore(String name) {
    return 'تقديمها قبل $name';
  }

  @override
  String planBuilderServeAfter(String name) {
    return 'تأخيرها بعد $name';
  }

  @override
  String planBuilderBefore(String meal) {
    return 'قبل $meal';
  }

  @override
  String planBuilderAfter(String meal) {
    return 'بعد $meal';
  }

  @override
  String get planBuilderRenameSnack => 'تسمية السناك';

  @override
  String planBuilderApplyOrderTitle(int day) {
    return 'تطبيق ترتيب اليوم $day على كل الأيام؟';
  }

  @override
  String get planBuilderApplyOrderBody =>
      'تأخذ الأيام الأخرى ترتيب وجباته وأسماء سناكاته. لا يُحذف شيء: ما ينقص يوم يُضاف فارغًا، وما يزيد يبقى في آخره.';

  @override
  String planBuilderApplyTo(int count) {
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
    return 'تطبيق على $_temp0';
  }

  @override
  String get planBuilderOrderApplied => 'طُبّق الترتيب على كل الأيام.';

  @override
  String get planBuilderApplyFailed => 'تعذّر التطبيق.';

  @override
  String planBuilderDeletePlanTitle(String name) {
    return 'حذف خطة $name؟';
  }

  @override
  String get planBuilderDeletePlanBody =>
      'تُحذف أيامها ووجباتها ومكملاتها معها. لا يمكن التراجع عن هذا.';

  @override
  String get planBuilderDeletePlan => 'حذف الخطة';

  @override
  String planBuilderPlanDeleted(String name) {
    return 'حُذفت خطة $name.';
  }

  @override
  String get planBuilderStartFromTemplateHint => 'انسخ أيام خطة سابقة';

  @override
  String get planBuilderPreviewPdf => 'تصدير ملف PDF';

  @override
  String get planBuilderOpenFailed => 'تعذّر فتح الخطة';

  @override
  String get planBuilderNoDays =>
      'لا أيام في هذه الخطة. تُنشأ الأيام مع الخطة.';

  @override
  String planBuilderCompleteOf(int done, int total) {
    return 'مكتمل $done من $total';
  }

  @override
  String planBuilderFasting(int hours) {
    return 'صيام $hours ساعة';
  }

  @override
  String planBuilderCreatedOn(String date) {
    return 'أُنشئت $date';
  }

  @override
  String get planBuilderPlanOptions => 'خيارات الخطة';

  @override
  String get planBuilderPlanEyebrow => 'خطة';

  @override
  String planBuilderCopyToEmptyDays(int day, int count) {
    return 'انسخ اليوم $day إلى الأيام الفارغة ($count)';
  }

  @override
  String planBuilderCopiedToEmptyDays(int day) {
    return 'نُسخ اليوم $day إلى الأيام الفارغة.';
  }

  @override
  String planBuilderDayMealsCopied(int day) {
    return 'نُسخت وجبات اليوم $day.';
  }

  @override
  String get planBuilderApplyOrderAction => 'طبّق هذا الترتيب على كل الأيام';

  @override
  String get planBuilderMealFallback => 'وجبة';

  @override
  String get planBuilderRecipeDeleted => 'وصفة حُذفت من البنك';

  @override
  String get planBuilderDrinks => 'المشروبات';

  @override
  String get planBuilderNone => 'لا شيء';

  @override
  String planBuilderChosenCount(int count) {
    return '$count مختارة';
  }

  @override
  String planBuilderDayChipSemantics(int day, int filled, int total) {
    return 'اليوم $day، $filled من $total فترات';
  }

  @override
  String planBuilderDayMessageEmptySemantics(int day) {
    return 'رسالة اليوم $day: لم تُختر. إضافة رسالة';
  }

  @override
  String planBuilderDayMessageSemantics(int day, String message) {
    return 'رسالة اليوم $day: $message. تعديل';
  }

  @override
  String planBuilderDayMessageAdd(int day) {
    return 'رسالة لليوم $day';
  }

  @override
  String get planBuilderEmptyPlan => 'خطة فارغة';

  @override
  String get planBuilderEmptyPlanTitle => 'ابدأ من قالب، وعدّل ما يلزم';

  @override
  String get planBuilderEmptyPlanBody =>
      'تُنسخ أيام خطة سابقة كما هي إلى هذه الخطة.';

  @override
  String get planBuilderOrAddFirstMeal => 'أو أضف أول وجبة';

  @override
  String planBuilderRepeatDay(int day) {
    return 'كرّر وجبات اليوم $day';
  }

  @override
  String planBuilderOptionsFor(String name) {
    return 'خيارات $name';
  }

  @override
  String get planBuilderDropHere => 'أفلت هنا';

  @override
  String get planBuilderNoMealYet => 'لا وجبة بعد';

  @override
  String get planBuilderAdjusted => 'كميات معدّلة';

  @override
  String planBuilderDragToMove(String name) {
    return 'اسحب لنقل $name';
  }

  @override
  String get planBuilderTapToEdit => 'اضغط للتعديل';

  @override
  String get planBuilderMoveOrDelete => 'نقل أو حذف';

  @override
  String planBuilderTotalsSemantics(int day, int filled, int total, int count) {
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
    return 'اليوم $day: $filled من $total فترات، $_temp0';
  }

  @override
  String planBuilderDayChip(int day) {
    return 'يوم $day';
  }

  @override
  String planBuilderPortions(num count, String portions) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$portions حصة',
    );
    return '$_temp0';
  }

  @override
  String get planBuilderSnackHere => 'سناك هنا';

  @override
  String get planBuilderRenameSubtitle =>
      'يظهر الاسم في الخطة وملف PDF. اتركه فارغًا ليعود «سناك».';

  @override
  String get planBuilderRenameHint => 'مثال: سناك الصباح';

  @override
  String get plansLoadMoreFailed => 'تعذّر تحميل المزيد.';

  @override
  String plansDeleteTitle(String name) {
    return 'حذف خطة $name؟';
  }

  @override
  String get plansDeleteBody =>
      'تُحذف أيامها ووجباتها ومكملاتها معها. لا يمكن التراجع عن هذا.';

  @override
  String get plansDeletePlan => 'حذف الخطة';

  @override
  String plansDeleted(String name) {
    return 'حُذفت خطة $name.';
  }

  @override
  String get plansOpenPlan => 'فتح الخطة';

  @override
  String get plansPreviewPdf => 'تصدير ملف PDF';

  @override
  String get plansSearchHint => 'ابحث باسم المريض';

  @override
  String get plansRefreshFailed => 'تعذّر تحديث الخطط';

  @override
  String get plansLoadFailed => 'تعذّر تحميل الخطط';

  @override
  String get plansEmpty => 'لا خطط بعد.';

  @override
  String get plansCreateFirst => 'أنشئ أول خطة';

  @override
  String plansNoResults(String query) {
    return 'لا نتائج لـ «$query».';
  }

  @override
  String get plansRunningNow => 'جارية الآن';

  @override
  String get plansNotRunning => 'غير جارية';

  @override
  String plansRunningSemantic(String name, int day, int total) {
    return 'خطة $name، يوم $day من $total. فتح';
  }

  @override
  String get plansDayWord => 'يوم';

  @override
  String plansOfTotal(int total) {
    return 'من $total';
  }

  @override
  String plansFastingHours(int hours) {
    return 'صيام $hours ساعة';
  }

  @override
  String plansPdfTooltip(String name) {
    return 'PDF خطة $name';
  }

  @override
  String plansOptionsTooltip(String name) {
    return 'خيارات خطة $name';
  }

  @override
  String get plansFinished => 'انتهت';

  @override
  String get plansCreateFailed => 'تعذّر إنشاء الخطة.';

  @override
  String get plansNewSubtitle => 'تُنشأ الأيام فارغة، ثم تبنيها وجبةً وجبة.';

  @override
  String get plansCreate => 'إنشاء الخطة';

  @override
  String get plansFromCalculator =>
      'من الحساب السريع · يُحفظ في الخطة ويُطبع في ملفها';

  @override
  String plansKcalPerDay(int kcal) {
    return '$kcal سعرة يوميًا';
  }

  @override
  String plansMacroLine(int protein, int carb, int fat) {
    return 'بروتين $protein غ · كارب $carb غ · دهون $fat غ';
  }

  @override
  String get plansWhoFor => 'لمن الخطة؟';

  @override
  String get plansSearchPatient => 'ابحث عن مريض';

  @override
  String get plansPickPatient => 'اختر مريضًا أو أضف اسمًا جديدًا.';

  @override
  String get plansPatientName => 'اسم المريض';

  @override
  String get plansPatientNameHint => 'مثال: سارة أحمد';

  @override
  String get plansDuration => 'مدة الخطة';

  @override
  String get plansOtherDuration => 'مدة أخرى';

  @override
  String get plansDayCount => 'عدد الأيام';

  @override
  String get plansDayCountUnit => 'يوم · من 1 إلى 31';

  @override
  String get plansDurationMin => 'المدة يوم واحد على الأقل.';

  @override
  String get plansFasting => 'صيام متقطع';

  @override
  String get plansFastingSubtitle => 'يظهر عدد الساعات وملاحظاته في ملف الخطة.';

  @override
  String get plansFastingHoursLabel => 'ساعات الصيام';

  @override
  String get plansHoursUnit => 'ساعة';

  @override
  String get plansFastingHoursMin => 'ساعات الصيام ساعة واحدة على الأقل.';

  @override
  String get plansFastingNotes => 'ملاحظات الصيام';

  @override
  String get plansFastingNotesHint => 'مثال: الأكل من 12 ظهرًا إلى 8 مساءً';

  @override
  String get plansGeneralNotes => 'ملاحظات عامة';

  @override
  String get plansGeneralNotesHelper => 'تظهر في صفحة الملاحظات من ملف الخطة.';

  @override
  String get plansDietitianPrefix => 'الأخصائي: ';

  @override
  String get routingCreate => 'إنشاء';

  @override
  String get routingCreateSemantics => 'إنشاء: مريض، خطة، حساب سريع، أو صنف';

  @override
  String get routingCreateSheetTitle => 'ابدأ';

  @override
  String get routingCreatePatientLine => 'ملفه وقياساته وخططه';

  @override
  String get routingCreatePlanLine => 'لمريض حالي أو جديد';

  @override
  String get routingCreateQuickCalc => 'حساب سريع';

  @override
  String get routingCreateQuickCalcLine => 'السعرات والماكروز والحصص';

  @override
  String get routingCreateFoodLine => 'إلى بنك الأطعمة';

  @override
  String routingCreateEntrySemantics(String title, String line) {
    return '$title. $line';
  }

  @override
  String get routingLibraryRecipes => 'الوصفات';

  @override
  String get routingLibraryRecipe => 'وصفة';

  @override
  String get routingLibraryRecipesLine => 'وجبات تُختار منها أيام الخطة';

  @override
  String get routingLibraryDrinks => 'المشروبات';

  @override
  String get routingLibraryDrink => 'مشروب';

  @override
  String get routingLibraryDrinksLine => 'مشروبات مساعدة بتوقيتها';

  @override
  String get routingLibrarySupplements => 'المكملات';

  @override
  String get routingLibrarySupplement => 'مكمّل';

  @override
  String get routingLibrarySupplementsLine => 'بجرعاتها وتوقيتها الافتراضي';

  @override
  String get routingLibraryTips => 'النصائح';

  @override
  String get routingLibraryTip => 'نصيحة';

  @override
  String get routingLibraryTipsLine => 'رسالة الختام في آخر الخطة';

  @override
  String get routingLibraryMessages => 'الرسائل';

  @override
  String get routingLibraryMessage => 'رسالة';

  @override
  String get routingLibraryMessagesLine => 'عنوان كل يوم في الخطة';

  @override
  String get routingLibraryFoodLists => 'المسموح والممنوع';

  @override
  String get routingLibraryFoodListItem => 'صنف';

  @override
  String get routingLibraryFoodListsLine => 'قوائم الأصناف لكل خطة';

  @override
  String get settingsTitle => 'الإعدادات';

  @override
  String get settingsClinicSection => 'العيادة';

  @override
  String get settingsPreferencesSection => 'التفضيلات';

  @override
  String get settingsHaptics => 'اهتزاز خفيف عند الحفظ';

  @override
  String get settingsHapticsHint =>
      'عند الحفظ والإضافة والحذف والمشاركة فقط. يعود مفعّلًا عند إعادة فتح التطبيق.';

  @override
  String get settingsAboutSection => 'حول';

  @override
  String get settingsLicenses => 'التراخيص';

  @override
  String get settingsLicensesHint => 'الخطوط والأيقونات والمكتبات';

  @override
  String settingsAppearancePreview(String mode) {
    return 'معاينة: $mode';
  }

  @override
  String get settingsSignOutFailed => 'تعذّر تسجيل الخروج.';

  @override
  String get settingsHistoryLoadFailed => 'تعذّر تحميل سجل الاشتراك';

  @override
  String get widgetsFieldRequired => 'مطلوب';

  @override
  String widgetsStepperValue(String label, String value, String unit) {
    return '$label، $value $unit';
  }

  @override
  String get widgetsStepperHint => 'اكتب';

  @override
  String widgetsStepperDecrease(String label) {
    return 'إنقاص $label';
  }

  @override
  String widgetsStepperIncrease(String label) {
    return 'زيادة $label';
  }

  @override
  String get widgetsMacroCarbs => 'كارب';

  @override
  String widgetsWeekdayCount(String day, int count) {
    return '$day $count';
  }

  @override
  String widgetsWeekBarsSummary(String plans, String days) {
    return 'آخر سبعة أيام: $plans. $days';
  }

  @override
  String get widgetsActionFailed => 'تعذّر إتمام العملية.';

  @override
  String widgetsFailureWithReason(String failure, String reason) {
    return '$failure $reason';
  }

  @override
  String get widgetsErrorPdfNotConfigured =>
      'هذه النسخة غير متصلة بخدمة إنشاء الملفات.';

  @override
  String get widgetsErrorSubscriptionExpired =>
      'انتهى الاشتراك. بياناتك محفوظة؛ جدّده مع المسؤول.';

  @override
  String get widgetsErrorAccountDisabled =>
      'هذا الحساب موقوف. تواصل مع المسؤول.';

  @override
  String get widgetsErrorPasswordChangeRequired =>
      'غيّر كلمة المرور المؤقتة أولًا.';

  @override
  String get widgetsErrorNoAccount => 'هذا المستخدم ليس له حساب في التطبيق.';

  @override
  String get widgetsErrorTimeout => 'استغرق الخادم وقتًا طويلًا في الرد.';

  @override
  String get widgetsErrorServer =>
      'حدث خطأ في الخادم. البيانات المحفوظة لم تتأثر.';

  @override
  String get widgetsErrorFoodNoLongerShared =>
      'لم يعد هذا الصنف مشتركًا: أوقف صاحبه مشاركته أو أخفاه المسؤول.';

  @override
  String get widgetsErrorImageTooLarge =>
      'حجم الصورة أكبر من 2 ميغابايت حتى بعد ضغطها. اختر صورة أصغر.';

  @override
  String get widgetsErrorNotAnImage =>
      'هذا الملف ليس صورة بصيغة JPEG أو PNG أو WebP. اختر صورة أخرى.';

  @override
  String get widgetsProfilePhotosFailed =>
      'تعذّر فتح الصور. تحقّق من إذن الوصول إلى الصور ثم أعد المحاولة.';

  @override
  String get widgetsProfileEmailInvalid => 'بريد غير صالح.';

  @override
  String get widgetsProfileSaved => 'حُفظ ملف العيادة.';

  @override
  String get widgetsProfileLoadFailed => 'تعذّر تحميل ملف العيادة';

  @override
  String get widgetsProfileLogo => 'شعار العيادة';

  @override
  String get widgetsProfileNoLogo => 'لا شعار';

  @override
  String get widgetsProfileChangeLogo => 'تغيير الشعار';

  @override
  String get widgetsProfileAddLogo => 'إضافة شعار';

  @override
  String get widgetsProfileContactSection => 'للتواصل (يُطبع في تذييل الملف)';

  @override
  String get widgetsProfilePhoneTooLong => 'رقم أطول من المسموح.';

  @override
  String get widgetsProfileAddress => 'العنوان';

  @override
  String get widgetsProfileAddressTooLong => 'العنوان أطول من المسموح.';

  @override
  String get widgetsIngredientFallback => 'المكوّن';

  @override
  String get widgetsSubRecipeAdd => '+ طريقة تحضير لهذا المكوّن';

  @override
  String widgetsSubRecipeSummary(int ingredients, int steps) {
    return 'تحضير: $ingredients مكوّنات · $steps خطوات — تعديل';
  }

  @override
  String widgetsIngredientHint(int number) {
    return 'المكوّن $number';
  }

  @override
  String get widgetsAmountHint => 'الكمية';

  @override
  String get widgetsUnitHint => 'الوحدة';

  @override
  String widgetsIngredientDelete(int number) {
    return 'حذف المكوّن $number';
  }

  @override
  String get widgetsIngredientAdd => 'إضافة مكوّن';

  @override
  String widgetsStepHint(int number) {
    return 'الخطوة $number';
  }

  @override
  String widgetsStepDelete(int number) {
    return 'حذف الخطوة $number';
  }

  @override
  String get widgetsStepAdd => 'إضافة خطوة';

  @override
  String widgetsSubRecipeTitle(String name) {
    return 'تحضير: $name';
  }

  @override
  String get widgetsSubRecipeSubtitle => 'يظهر تحت المكوّن في ملف الخطة.';

  @override
  String get widgetsSubRecipeSave => 'حفظ التحضير';

  @override
  String get widgetsIngredients => 'المكوّنات';

  @override
  String get widgetsSteps => 'الخطوات';

  @override
  String get corePdfExportTooLarge =>
      'هذه الخطة أكبر من أن تُحوَّل إلى ملف PDF. اختصر الملاحظات الطويلة أو احذف بعض الوجبات ثم أعد المحاولة.';

  @override
  String get corePdfExportAlreadyExporting =>
      'ما زال ملف PDF آخر لك قيد الإنشاء. انتظر حتى ينتهي ثم أعد المحاولة.';

  @override
  String get profileManagedByAdmin => 'يدير المسؤول هذه البيانات.';

  @override
  String get profileClinicNameLabel => 'اسم العيادة';

  @override
  String get profilePhoto => 'صورة الأخصائي';

  @override
  String get profileNoPhoto => 'لا صورة';

  @override
  String get profileAddPhoto => 'إضافة صورة';

  @override
  String get profileChangePhoto => 'تغيير الصورة';

  @override
  String get profileNotSet => 'غير محدد';

  @override
  String get settingsChangePassword => 'تغيير كلمة المرور';

  @override
  String get settingsChangePasswordLead =>
      'أدخل كلمة المرور الحالية ثم الجديدة. تبقى مسجّل الدخول على هذا الجهاز.';

  @override
  String get settingsPasswordChanged => 'تم تغيير كلمة المرور.';

  @override
  String get settingsPasswordSameAsCurrent =>
      'اختر كلمة مرور مختلفة عن الحالية.';

  @override
  String get currentPasswordLabel => 'كلمة المرور الحالية';

  @override
  String get authCurrentPasswordWrong => 'كلمة المرور الحالية غير صحيحة.';

  @override
  String get adminProfileSection => 'ملف العيادة';

  @override
  String get adminProfileEdit => 'تعديل ملف العيادة';

  @override
  String get adminProfileEditTitle => 'ملف العيادة';

  @override
  String get adminProfileRemoveLogo => 'إزالة الشعار';

  @override
  String get adminProfileRemovePhoto => 'إزالة الصورة';

  @override
  String get adminProfileNameHelper => 'التوقيع على كل خطة.';

  @override
  String get adminProfileClinicHelper => 'على غلاف كل خطة وفي تذييلها.';

  @override
  String adminProfileEditLead(String name) {
    return 'ما تطبعه خطط $name: الغلاف والتوقيع والتذييل.';
  }

  @override
  String get planStyleLabel => 'نمط الخطة';

  @override
  String get planStyleRecipes => 'وصفات';

  @override
  String get planStylePortions => 'حصص';

  @override
  String get planStyleMixed => 'مختلطة';

  @override
  String get planStyleRecipesHint =>
      'الوجبات أطباق: وصفات من بنكك أو مكتوبة بيدك.';

  @override
  String get planStylePortionsHint =>
      'الوجبات حصص من البدائل: عدد من الحصص من مجموعة غذائية، أو صنف محدد.';

  @override
  String get planStyleMixedHint =>
      'الوجبات تجمع الأطباق والحصص معًا، بالترتيب الذي تضيفها به.';

  @override
  String get planStyleSheetSubtitle =>
      'يحدد ما يضيفه زر الإضافة إلى الوجبة وكيف يرتب ملف PDF كل يوم. لا يتغير شيء مما في الخطة.';

  @override
  String planStyleSaved(String style) {
    return 'نمط الخطة: $style.';
  }

  @override
  String planBuilderAddPortionTo(String meal) {
    return 'إضافة حصة إلى $meal';
  }

  @override
  String planBuilderAddDishTo(String meal) {
    return 'إضافة طبق إلى $meal';
  }

  @override
  String planBuilderAddKindTitle(String meal) {
    return 'ماذا تضيف إلى $meal؟';
  }

  @override
  String get planBuilderKindDish => 'طبق';

  @override
  String get planBuilderKindDishHint => 'وصفة من بنكك، أو طبق تكتبه بنفسك';

  @override
  String get planBuilderKindPortion => 'حصة';

  @override
  String get planBuilderKindPortionHint =>
      'عدد من الحصص من مجموعة غذائية، أو صنف محدد';

  @override
  String planBuilderBlockExchanges(String list) {
    return 'البدائل: $list';
  }

  @override
  String planBuilderDayExchanges(String list) {
    return 'بدائل اليوم: $list';
  }

  @override
  String planBuilderGroupOnly(String group) {
    return '$group فقط';
  }

  @override
  String planBuilderNoGroupFoods(String group) {
    return 'لا أصناف من $group هنا.';
  }

  @override
  String portionSheetTitle(String meal) {
    return 'حصة في $meal';
  }

  @override
  String get portionSheetEditTitle => 'تعديل الحصة';

  @override
  String get portionSheetGroup => 'المجموعة الغذائية';

  @override
  String get portionSheetPickGroup =>
      'اختر مجموعة غذائية، أو صنفًا محددًا في الأسفل.';

  @override
  String get portionSheetNote => 'ملاحظة (اختيارية)';

  @override
  String get portionSheetNoteHint => 'مثلًا: خبز أو أرز أو معكرونة';

  @override
  String get portionSheetSpecificFood => 'اختر صنفًا محددًا بدلًا من ذلك';

  @override
  String get portionSheetSaved => 'حُفظت الحصة.';

  @override
  String get measureWeight => 'الوزن';

  @override
  String get measureHeight => 'الطول';

  @override
  String get measureTargetWeight => 'الوزن المستهدف';

  @override
  String get measureWaist => 'محيط الخصر';

  @override
  String get measureHip => 'محيط الورك';

  @override
  String get measureNeck => 'محيط الرقبة';

  @override
  String get measureChest => 'محيط الصدر';

  @override
  String get measureArm => 'محيط الذراع';

  @override
  String get measureThigh => 'محيط الفخذ';

  @override
  String get measureCalf => 'محيط الساق';

  @override
  String get measureBodyFat => 'نسبة الدهون';

  @override
  String get measureFatMass => 'كتلة الدهون';

  @override
  String get measureMuscleMass => 'الكتلة العضلية';

  @override
  String get measureBodyWater => 'نسبة الماء في الجسم';

  @override
  String get measureBoneMass => 'الكتلة العظمية';

  @override
  String get measureVisceralFat => 'مستوى الدهون الحشوية';

  @override
  String get measureBmr => 'معدل الأيض الأساسي من الميزان';

  @override
  String get measureSystolic => 'الانقباضي';

  @override
  String get measureDiastolic => 'الانبساطي';

  @override
  String get measureRestingHr => 'نبض القلب أثناء الراحة';

  @override
  String get measureBmi => 'مؤشر كتلة الجسم';

  @override
  String get measureWhr => 'نسبة الخصر إلى الورك';

  @override
  String get measureBloodPressure => 'ضغط الدم';

  @override
  String measureBloodPressureValue(String systolic, String diastolic) {
    return '$systolic/$diastolic';
  }

  @override
  String get measureGroupBasic => 'القياسات الأساسية';

  @override
  String get measureGroupCircumferences => 'المحيطات';

  @override
  String get measureGroupComposition => 'تركيب الجسم';

  @override
  String get measureGroupOther => 'قياسات أخرى';

  @override
  String get measureGroupCustom => 'حقولك الخاصة';

  @override
  String get unitMmHg => 'ملم زئبق';

  @override
  String get unitBpm => 'نبضة في الدقيقة';

  @override
  String get unitBmi => 'كغ/م²';

  @override
  String measureWithUnit(String label, String unit) {
    return '$label ($unit)';
  }

  @override
  String get measureSheetEdit => 'تعديل القياس';

  @override
  String get measureSaveChanges => 'حفظ التعديلات';

  @override
  String get measureEdited => 'عُدِّل القياس.';

  @override
  String get measureDeleteEntry => 'حذف هذا القياس';

  @override
  String get measureCalculated => 'محسوب تلقائيًا';

  @override
  String get measureBmiNeeds => 'أدخل الوزن والطول لحساب مؤشر كتلة الجسم.';

  @override
  String measureBmiHeightFrom(String date) {
    return 'بالطول المقيس في $date.';
  }

  @override
  String get measureBmiHeightRecord => 'بالطول المسجّل في ملف المريض.';

  @override
  String get measureWhrNeeds => 'أدخل محيط الخصر والورك لحساب النسبة.';

  @override
  String get measureInvalidNumber => 'أدخل رقمًا، مثل 72.5';

  @override
  String get measureWholeNumber => 'أدخل عددًا صحيحًا';

  @override
  String measureTooManyDecimals(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count منازل عشرية على الأكثر',
      two: 'منزلتان عشريتان على الأكثر',
      one: 'منزلة عشرية واحدة على الأكثر',
    );
    return '$_temp0';
  }

  @override
  String measureRange(String min, String max, String unit) {
    return 'بين $min و$max $unit';
  }

  @override
  String measureRangeNoUnit(String min, String max) {
    return 'بين $min و$max';
  }

  @override
  String measureAtLeast(String min) {
    return '$min أو أكثر';
  }

  @override
  String measureAtMost(String max) {
    return '$max أو أقل';
  }

  @override
  String get measureBpBoth => 'أدخل قيمتي ضغط الدم معًا، أو اترك الاثنتين.';

  @override
  String get measureBpOrder => 'يجب أن يكون الانقباضي أعلى من الانبساطي.';

  @override
  String get measureRejected =>
      'لم يقبل السجل إحدى القيم. راجعها وحاول مجددًا.';

  @override
  String get measureDuplicateLabel => 'لديك حقل بهذا الاسم بالفعل.';

  @override
  String get measureManageFields => 'إدارة حقولك';

  @override
  String get measureNoCustomFields => 'أضف حقولك الخاصة لأي قياس آخر تحتاجه.';

  @override
  String get measureFieldsLoadFailed => 'تعذّر تحميل حقولك';

  @override
  String measureArchivedLabel(String label) {
    return '$label (مؤرشف)';
  }

  @override
  String measureLatestVisit(String date) {
    return 'آخر زيارة $date';
  }

  @override
  String measureSincePrevious(String change) {
    return '$change منذ الزيارة السابقة';
  }

  @override
  String measureSinceFirst(String change, String date) {
    return '$change منذ $date';
  }

  @override
  String get measureHistory => 'السجل';

  @override
  String get measureViewTable => 'جدول';

  @override
  String get measureViewCharts => 'رسوم بيانية';

  @override
  String get measureViewLabel => 'عرض القياسات على شكل';

  @override
  String get measureColumnDate => 'التاريخ';

  @override
  String measureRowSemantics(String date, String values) {
    return 'زيارة $date: $values. يفتح القياس للتعديل.';
  }

  @override
  String measureShowOlder(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'عرض $count زيارة أقدم',
      few: 'عرض $count زيارات أقدم',
      two: 'عرض زيارتين أقدم',
      one: 'عرض زيارة أقدم',
    );
    return '$_temp0';
  }

  @override
  String measureChartSemantics(
    int count,
    String label,
    String to,
    String from,
  ) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$label من $from إلى $to عبر $count زيارة',
      few: '$label من $from إلى $to عبر $count زيارات',
      two: '$label من $from إلى $to عبر زيارتين',
      one: '$label: $to في زيارة واحدة',
    );
    return '$_temp0';
  }

  @override
  String measureChartTarget(String value) {
    return 'الهدف $value';
  }

  @override
  String get measureAddVisit => 'إضافة قياس';

  @override
  String get measureFieldsTitle => 'حقول القياس الخاصة بك';

  @override
  String get measureFieldsSubtitle =>
      'تظهر الحقول التي تضيفها في نموذج القياس لكل مرضاك.';

  @override
  String get measureFieldsEmpty =>
      'لا حقول بعد. أضف حقلًا لأي قياس غير موجود في القائمة.';

  @override
  String get measureFieldsArchived => 'المؤرشفة';

  @override
  String get measureFieldAdd => 'إضافة حقل';

  @override
  String get measureFieldNew => 'حقل جديد';

  @override
  String get measureFieldEdit => 'تعديل الحقل';

  @override
  String get measureFieldName => 'الاسم';

  @override
  String get measureFieldNameHint => 'قوة القبضة';

  @override
  String get measureFieldUnit => 'الوحدة';

  @override
  String get measureFieldUnitHint => 'كغ';

  @override
  String get measureFieldDecimals => 'المنازل العشرية';

  @override
  String get measureFieldMin => 'أدنى قيمة مقبولة';

  @override
  String get measureFieldMax => 'أعلى قيمة مقبولة';

  @override
  String get measureFieldRangeHelp => 'اختياري. تُرفض القيم خارج هذا النطاق.';

  @override
  String get measureFieldMinBelowMax =>
      'يجب أن تكون أدنى قيمة أقل من أعلى قيمة.';

  @override
  String get measureFieldSave => 'حفظ الحقل';

  @override
  String get measureFieldSaveFailed => 'تعذّر حفظ الحقل.';

  @override
  String measureFieldArchive(String label) {
    return 'أرشفة $label';
  }

  @override
  String get measureFieldArchivedDone =>
      'أُرشف الحقل. تبقى قيمه السابقة في السجل.';

  @override
  String get measureFieldArchiveFailed => 'تعذّرت أرشفة الحقل.';

  @override
  String measureFieldRestore(String label) {
    return 'استعادة $label';
  }

  @override
  String get measureFieldRestored => 'استُعيد الحقل.';

  @override
  String get measureFieldRestoreFailed => 'تعذّرت استعادة الحقل.';

  @override
  String measureFieldRange(String min, String max) {
    return 'من $min إلى $max';
  }

  @override
  String get measureFieldNoUnit => 'بلا وحدة';

  @override
  String measureFieldLimit(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'لديك $count حقلًا مستخدمًا، وهو الحد الأقصى. أرشِف حقلًا لتضيف غيره.',
    );
    return '$_temp0';
  }

  @override
  String calculatorWeightFrom(String date) {
    return 'الوزن المقيس في $date';
  }

  @override
  String calculatorHeightFrom(String date) {
    return 'الطول المقيس في $date';
  }

  @override
  String get calculatorHeightFromRecord => 'الطول من ملف المريض';

  @override
  String get pdfMeasurements => 'تضمين ملخص القياسات';

  @override
  String get pdfMeasurementsSubtitle => 'آخر القيم وآخر الزيارات، بعد الغلاف.';

  @override
  String get pdfMeasurementsNoPatient =>
      'اربط هذه الخطة بملف مريض لتضمين قياساته.';

  @override
  String measureValueWithUnit(String value, String unit) {
    return '$value $unit';
  }

  @override
  String measureCalculatedValue(String label, String value, String band) {
    return '$label: $value · $band';
  }

  @override
  String measureCalculatedPlain(String label, String value) {
    return '$label: $value';
  }

  @override
  String measureFieldDecimalsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count منزلة عشرية',
      few: '$count منازل عشرية',
      two: 'منزلتان عشريتان',
      one: 'منزلة عشرية واحدة',
      zero: 'أعداد صحيحة',
    );
    return '$_temp0';
  }

  @override
  String measureSpokenValue(String label, String value) {
    return '$label $value';
  }

  @override
  String measureFieldKeptLimit(int count) {
    return 'احتفظت بالحد الأقصى من الحقول ($count)، بما فيها المؤرشفة.';
  }

  @override
  String get measureFieldsFull =>
      'لديك الحد الأقصى من الحقول. أرشِف حقلًا لتضيف غيره.';

  @override
  String get measureEntriesFull =>
      'بلغ سجل هذا المريض الحد الأقصى من الزيارات. احذف زيارة قديمة لتضيف زيارة جديدة.';

  @override
  String get measureArchivedKept =>
      'حقل مؤرشف: تبقى القيمة كما سُجّلت. يمكن حذفها، لا تعديلها.';

  @override
  String get measureArchivedRemoved => 'ستُحذف عند الحفظ.';

  @override
  String measureMeasuredOn(String date) {
    return 'بتاريخ $date';
  }
}
