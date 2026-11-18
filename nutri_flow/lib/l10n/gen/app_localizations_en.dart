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
  String get signInTitle => 'Sign in';

  @override
  String get signInLead =>
      'Accounts are created by the administrator. There is no sign-up.';

  @override
  String get emailLabel => 'Email';

  @override
  String get passwordLabel => 'Password';

  @override
  String get showPassword => 'Show password';

  @override
  String get hidePassword => 'Hide password';

  @override
  String get signInAction => 'Sign in';

  @override
  String get fieldRequired => 'This field is required.';

  @override
  String get emailInvalid => 'Enter a valid email address.';

  @override
  String get authInvalidCredentials => 'The email or password is incorrect.';

  @override
  String get authRateLimited =>
      'Too many attempts. Wait a few minutes, then try again.';

  @override
  String get authNetwork =>
      'No internet connection. Check the network and try again.';

  @override
  String get authSessionExpired => 'Your session ended. Sign in again.';

  @override
  String get authAccountDisabled =>
      'This account is disabled. Contact the administrator.';

  @override
  String get authNoAccount =>
      'This user has no account in the app. Contact the administrator.';

  @override
  String get authWeakPassword =>
      'That password is too weak. Choose a longer, more varied one.';

  @override
  String get authServiceNotConfigured =>
      'This build is not connected to the accounts service.';

  @override
  String get authUnknown => 'That did not work. Try again in a moment.';

  @override
  String get changePasswordTitle => 'Choose a new password';

  @override
  String get changePasswordLead =>
      'You signed in with a temporary password from the administrator. Choose your own before you continue.';

  @override
  String get newPasswordLabel => 'New password';

  @override
  String get confirmPasswordLabel => 'Confirm password';

  @override
  String get passwordRules => 'At least ten characters, not digits only.';

  @override
  String get passwordTooShort => 'At least ten characters.';

  @override
  String get passwordTooLong => 'Longer than allowed.';

  @override
  String get passwordTooSimple => 'Easy to guess. Mix more characters.';

  @override
  String get passwordMismatch => 'The passwords do not match.';

  @override
  String get changePasswordAction => 'Save and continue';

  @override
  String get signOutAction => 'Sign out';

  @override
  String get sessionErrorTitle => 'Could not load your account';

  @override
  String get accountSection => 'Account';

  @override
  String get adminAreaTitle => 'Administration';

  @override
  String fieldRequiredNamed(String field) {
    return 'Enter $field.';
  }

  @override
  String get subscriptionExpiredTitle => 'Your subscription has ended';

  @override
  String subscriptionExpiredLead(String date) {
    return 'It ended on $date. Renew it with the administrator to keep working.';
  }

  @override
  String get subscriptionExpiredLeadNever =>
      'This account has no subscription yet. The administrator activates one.';

  @override
  String get subscriptionDataKept =>
      'Your patients, plans and foods are kept as they are. They open again as soon as the subscription is renewed.';

  @override
  String get subscriptionCheckAgain => 'Check again';

  @override
  String get subscriptionContactAdmin => 'Contact the administrator';

  @override
  String get contactCall => 'Call';

  @override
  String get contactEmail => 'Email';

  @override
  String subscriptionEndsIn(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'Your subscription ends in $days days.',
      one: 'Your subscription ends tomorrow.',
      zero: 'Your subscription ends today.',
    );
    return '$_temp0';
  }

  @override
  String subscriptionRenewWith(String name) {
    return 'Renew with $name.';
  }

  @override
  String get subscriptionSection => 'Subscription';

  @override
  String subscriptionActiveUntil(String date) {
    return 'Active until $date';
  }

  @override
  String subscriptionDaysLeft(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days left',
      one: 'one day left',
      zero: 'ends today',
    );
    return '$_temp0';
  }

  @override
  String subscriptionPeriod(String from, String to) {
    return '$from – $to';
  }

  @override
  String get fieldTooLong => 'Too long.';

  @override
  String get durationInvalid => 'Enter a number of days between 1 and 3660.';

  @override
  String get priceInvalid => 'Enter a price of 0 or more.';

  @override
  String get currencyInvalid => 'Three capital letters, e.g. USD.';

  @override
  String get authPasswordUnchanged =>
      'Choose a password different from the temporary one.';

  @override
  String get languageTitle => 'Language';

  @override
  String get languageArabic => 'العربية';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageHint => 'Exported PDFs stay in Arabic.';

  @override
  String get unitKcal => 'kcal';

  @override
  String get unitKcalPerDay => 'kcal a day';

  @override
  String get unitGrams => 'g';

  @override
  String get unitKg => 'kg';

  @override
  String get unitCm => 'cm';

  @override
  String get macroProtein => 'Protein';

  @override
  String get macroCarbs => 'Carbs';

  @override
  String get macroFat => 'Fat';

  @override
  String get macroFiber => 'Fibre';

  @override
  String get listSeparator => ', ';

  @override
  String get actionSave => 'Save';

  @override
  String get actionCancel => 'Cancel';

  @override
  String get actionDelete => 'Delete';

  @override
  String get actionRemove => 'Remove';

  @override
  String get actionEdit => 'Edit';

  @override
  String get actionAdd => 'Add';

  @override
  String get actionRetry => 'Try again';

  @override
  String get actionClose => 'Close';

  @override
  String get actionBack => 'Back';

  @override
  String get actionUndo => 'Undo';

  @override
  String get actionShowAll => 'Show all';

  @override
  String get actionShowMore => 'Show more';

  @override
  String get actionClearSearch => 'Clear search';

  @override
  String get actionNewPatient => 'New patient';

  @override
  String get actionNewPlan => 'New plan';

  @override
  String get actionNewFood => 'New food';

  @override
  String get failedSave => 'Could not save.';

  @override
  String get failedDelete => 'Could not delete.';

  @override
  String get failedUndo => 'Could not undo.';

  @override
  String get labelAll => 'All';

  @override
  String get labelNotes => 'Notes';

  @override
  String get labelName => 'Name';

  @override
  String get labelPhone => 'Phone';

  @override
  String get labelWeight => 'Weight';

  @override
  String get labelHeight => 'Height';

  @override
  String get labelAge => 'Age';

  @override
  String get labelSex => 'Sex';

  @override
  String get labelGoal => 'Goal';

  @override
  String get labelOptional => '(optional)';

  @override
  String get labelPublic => 'Public';

  @override
  String get labelPrivate => 'Private';

  @override
  String get labelDietitianName => 'Dietitian\'s name';

  @override
  String get navPatients => 'Patients';

  @override
  String get navPlans => 'Plans';

  @override
  String get navHome => 'Home';

  @override
  String get navFoods => 'Foods';

  @override
  String get coreMealTypeBreakfast => 'Breakfast';

  @override
  String get coreMealTypeLunch => 'Lunch';

  @override
  String get coreMealTypeDinner => 'Dinner';

  @override
  String get coreMealTypeSalad => 'Salad';

  @override
  String get coreMealTypeSnack => 'Snack';

  @override
  String get coreMealTypeDrink => 'Drink';

  @override
  String coreMealNumbered(String meal, int number) {
    return '$meal $number';
  }

  @override
  String get coreTipCategoryGeneral => 'General';

  @override
  String get coreTipCategoryHunger => 'Hunger';

  @override
  String get coreTipCategoryHydration => 'Hydration';

  @override
  String get coreTipCategoryMotivation => 'Motivation';

  @override
  String get coreFoodListAllowed => 'Allowed';

  @override
  String get coreFoodListForbidden => 'Avoid';

  @override
  String get coreSexMale => 'Male';

  @override
  String get coreSexFemale => 'Female';

  @override
  String get corePatientGoalLose => 'Lose weight';

  @override
  String get corePatientGoalMaintain => 'Maintain weight';

  @override
  String get corePatientGoalGain => 'Gain weight';

  @override
  String get corePatientGoalOther => 'Other goal';

  @override
  String get coreActivitySedentary => 'Sedentary';

  @override
  String get coreActivitySedentaryDescription =>
      'Desk job, little or no exercise';

  @override
  String get coreActivityLight => 'Lightly active';

  @override
  String get coreActivityLightDescription => 'Light exercise 1–3 days a week';

  @override
  String get coreActivityModerate => 'Moderately active';

  @override
  String get coreActivityModerateDescription =>
      'Moderate exercise 3–5 days a week';

  @override
  String get coreActivityVeryActive => 'Very active';

  @override
  String get coreActivityVeryActiveDescription =>
      'Hard exercise 6–7 days a week';

  @override
  String get coreActivityExtraActive => 'Extra active';

  @override
  String get coreActivityExtraActiveDescription =>
      'Hard exercise every day, or physical work';

  @override
  String get coreBmiUnderweight => 'Underweight';

  @override
  String get coreBmiNormal => 'Healthy weight';

  @override
  String get coreBmiOverweight => 'Overweight';

  @override
  String get coreBmiObese1 => 'Obesity, class I';

  @override
  String get coreBmiObese2 => 'Obesity, class II';

  @override
  String get coreBmiObese3 => 'Obesity, class III';

  @override
  String get coreCalorieGoalLoseFast => 'Faster loss';

  @override
  String get coreCalorieGoalLoseSlow => 'Gradual loss';

  @override
  String get coreCalorieGoalMaintain => 'Maintain';

  @override
  String get coreCalorieGoalGainSlow => 'Gradual gain';

  @override
  String get coreCalorieGoalGainFast => 'Faster gain';

  @override
  String get coreCalcMethodAmerican => 'American';

  @override
  String get coreCalcMethodBritish => 'British';

  @override
  String get coreHenryBandUpTo3 => '0–3 years';

  @override
  String get coreHenryBandFrom3To10 => '3–10 years';

  @override
  String get coreHenryBandFrom10To18 => '10–18 years';

  @override
  String get coreHenryBandFrom18To30 => '18–30 years';

  @override
  String get coreHenryBandFrom30To60 => '30–60 years';

  @override
  String get coreHenryBandFrom60 => '60+ years';

  @override
  String get coreMilkFatSkim => 'skim';

  @override
  String get coreMilkFatLowFat => 'low-fat';

  @override
  String get coreMilkFatWhole => 'whole';

  @override
  String get coreMeatFatVeryLean => 'very lean';

  @override
  String get coreMeatFatLean => 'lean';

  @override
  String get coreMeatFatMediumFat => 'medium-fat';

  @override
  String get coreMeatFatHighFat => 'high-fat';

  @override
  String get coreExchangeGroupMilk => 'Milk';

  @override
  String get coreExchangeGroupVegetable => 'Vegetables';

  @override
  String get coreExchangeGroupFruit => 'Fruit';

  @override
  String get coreExchangeGroupStarch => 'Starch';

  @override
  String get coreExchangeGroupMeat => 'Protein';

  @override
  String get coreExchangeGroupFat => 'Fat';

  @override
  String coreExchangeAllocation(String count, String group) {
    return '$count $group';
  }

  @override
  String get coreExchangeNone => 'No exchanges';

  @override
  String get corePdfThemeEmerald => 'Emerald';

  @override
  String get corePdfThemeOcean => 'Ocean';

  @override
  String get corePdfThemeSunset => 'Sunset';

  @override
  String get corePdfThemeOrchid => 'Orchid';

  @override
  String get corePdfThemeRose => 'Rose';

  @override
  String get corePdfThemeGold => 'Gold';

  @override
  String get corePdfThemeSand => 'Sand';

  @override
  String get corePdfThemeCharcoal => 'Charcoal';

  @override
  String corePageCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pages',
      one: '1 page',
    );
    return '$_temp0';
  }

  @override
  String get corePdfExportNetwork =>
      'Could not reach the PDF service. Check the connection, then try again.';

  @override
  String get corePdfExportTimeout =>
      'The PDF service took too long to answer. Try again in a moment.';

  @override
  String get corePdfExportNotFound =>
      'This plan does not exist, or is no longer available to this account.';

  @override
  String get corePdfExportNotSignedIn =>
      'Your session has ended. Sign in again, then try again.';

  @override
  String get corePdfExportForbidden =>
      'This account is not allowed to create a PDF for this plan.';

  @override
  String get corePdfExportServiceUnavailable =>
      'The PDF service is not available right now. Try again in a moment.';

  @override
  String get corePdfExportUnknown =>
      'Could not create the PDF. The plan is saved and unaffected.';

  @override
  String get corePdfShareUnsupported =>
      'Sharing files is not available on this device.';

  @override
  String get corePdfShareStorage =>
      'Could not prepare a copy of the file on this device. Check the free space, then try again.';

  @override
  String get corePdfShareUnavailable =>
      'Could not open the share sheet on this device. Try again.';

  @override
  String get coreCalcUnitExchange => 'exchanges';

  @override
  String get coreCalcUnitMjPerDay => 'MJ/day';

  @override
  String get coreCalcUnitBmi => 'kg/m²';

  @override
  String coreCalcPercent(String value) {
    return '$value%';
  }

  @override
  String get coreCalcBmiLabel => 'Body mass index (BMI)';

  @override
  String get coreCalcMifflinResting => 'BMR — Mifflin-St Jeor';

  @override
  String coreCalcMifflinBasis(String factor, String activity) {
    return 'Mifflin-St Jeor × $factor ($activity)';
  }

  @override
  String get coreCalcBmrLabel => 'Basal metabolic rate (BMR)';

  @override
  String coreCalcMifflinSexNote(String term, String sex) {
    return 'Sex term $term kcal ($sex) — the two forms differ by 166 kcal';
  }

  @override
  String get coreCalcTdeeLabel => 'Maintenance calories (TDEE)';

  @override
  String coreCalcActivityFactorNote(String activity) {
    return 'Activity factor: $activity';
  }

  @override
  String get coreCalcUnder3Basis =>
      'Under 3: no American equation — Henry used';

  @override
  String get coreCalcEquationChoice => 'Choice of equation';

  @override
  String get coreCalcUnder3Expression => 'Age < 3 years';

  @override
  String get coreCalcUnder3Note =>
      'Mifflin was fitted on ages 19–78, so a child under three is outside its range. Henry was fitted on 0–3.';

  @override
  String coreCalcHenryResting(String band) {
    return 'BMR — Henry $band';
  }

  @override
  String coreCalcHenryBasis(String band, String factor) {
    return 'Henry $band × $factor';
  }

  @override
  String get coreCalcHenryMjLabel => 'BMR in megajoules';

  @override
  String get coreCalcHenryHeightNote =>
      'This equation takes height in metres, not centimetres';

  @override
  String coreCalcHenrySource(String band, String sex) {
    return 'Henry 2005 — Table 15 · $band · $sex';
  }

  @override
  String get coreCalcToKcalLabel => 'Conversion to kcal';

  @override
  String get coreCalcHenryKcalNote =>
      'The coefficients are stored in megajoules, not kcal: the original paper\'s kcal column has a misprint (males 3–10). 1 kcal = 4.184 kJ by definition.';

  @override
  String get coreCalcMaintenanceLabel => 'Maintenance calories';

  @override
  String coreCalcEerBasis(String activity, String pa) {
    return 'IOM EER — $activity (PA ×$pa) + growth energy';
  }

  @override
  String get coreCalcEerAgeTermLabel => 'Age term';

  @override
  String get coreCalcEerSourceBoysYounger =>
      'IOM DRI 2002/2005 — boys 3–8 years';

  @override
  String get coreCalcEerSourceBoysOlder =>
      'IOM DRI 2002/2005 — boys 9–18 years';

  @override
  String get coreCalcEerSourceGirlsYounger =>
      'IOM DRI 2002/2005 — girls 3–8 years';

  @override
  String get coreCalcEerSourceGirlsOlder =>
      'IOM DRI 2002/2005 — girls 9–18 years';

  @override
  String get coreCalcEerBodyTermLabel => 'Weight and height term';

  @override
  String get coreCalcHeightInMetresNote => 'Height in metres';

  @override
  String get coreCalcEerPaLabel => 'Times the activity coefficient (PA)';

  @override
  String get coreCalcEerPaNote =>
      'PA multiplies this term only, not the whole equation — and it differs between boys and girls, so sex alone is not enough.';

  @override
  String get coreCalcGrowthLabel => 'Growth energy';

  @override
  String get coreCalcGrowthNote => '+20 at ages 3–8 and +25 at ages 9–18';

  @override
  String get coreCalcEerTotalLabel => 'Total energy (EER)';

  @override
  String get coreCalcEerTotalNote =>
      'EER is already a total — it includes activity and growth, so no further activity factor is applied.';

  @override
  String get coreCalcAtwaterSource =>
      'Atwater factors: protein and carbs 4 · fat 9 kcal/g';

  @override
  String get coreCalcStarchUnitLabel => 'Starch portion unit';

  @override
  String coreCalcStarchUnitNote(String carb, String protein, String fat) {
    return 'One portion = carbs $carb · protein $protein · fat $fat g. Protein and fat scale with the carbs, because a bigger portion is more of the same food.';
  }

  @override
  String get coreCalcStarchUnitSource =>
      'Derived from the published starch exchange (15 g carbs)';

  @override
  String get coreCalcAnchorCarbLabel => 'Carbs from the groups you set';

  @override
  String get coreCalcAnchorCarbNote =>
      'Milk · vegetables · fruit — the groups you set';

  @override
  String get coreCalcCarbLeftLabel => 'Carbs left for starch';

  @override
  String get coreCalcStarchCountLabel => 'Starch exchanges';

  @override
  String get coreCalcCarbGroupProteinLabel => 'Protein from the carb groups';

  @override
  String get coreCalcCarbGroupProteinNote =>
      'Vegetables carry 2 g protein and starch 3 g per list exchange — leaving them out inflates the protein exchanges.';

  @override
  String get coreCalcProteinLeftLabel => 'Protein left';

  @override
  String get coreCalcMeatCountLabel => 'Protein exchanges';

  @override
  String get coreCalcOtherFatLabel => 'Fat from the groups above';

  @override
  String coreCalcOtherFatNote(String milk, String meat) {
    return 'Milk: $milk · protein: $meat — changing either changes the fat exchanges left.';
  }

  @override
  String get coreCalcFatLeftLabel => 'Fat left';

  @override
  String get coreCalcFatCountLabel => 'Fat exchanges';

  @override
  String get coreCalcAchievedLabel => 'What these exchanges actually deliver';

  @override
  String coreCalcAchievedExpression(String carb, String protein, String fat) {
    return 'Carbs $carb · protein $protein · fat $fat';
  }

  @override
  String coreCalcAchievedNote(String carb, String protein, String fat) {
    return 'Difference from the target: carbs $carb · protein $protein · fat $fat g. Rounding cannot hit the target exactly; this is the real difference.';
  }

  @override
  String coreCalcClampedNote(String value) {
    return 'The result was negative ($value), so it was held at zero — the groups above used up the target.';
  }

  @override
  String coreCalcRoundedNote(String exact, String step) {
    return 'The exact value $exact was rounded to the nearest $step';
  }

  @override
  String countDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days',
      one: '1 day',
    );
    return '$_temp0';
  }

  @override
  String countPlans(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count plans',
      one: '1 plan',
      zero: 'No plans',
    );
    return '$_temp0';
  }

  @override
  String countMeals(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count meals',
      one: '1 meal',
      zero: 'No meals',
    );
    return '$_temp0';
  }

  @override
  String countPatients(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count patients',
      one: '1 patient',
      zero: 'No patients',
    );
    return '$_temp0';
  }

  @override
  String countItems(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items',
      one: '1 item',
      zero: 'No items',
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
  String get greetingMorning => 'Good morning';

  @override
  String get greetingAfternoon => 'Good afternoon';

  @override
  String get greetingEvening => 'Good evening';
}
