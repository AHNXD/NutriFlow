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
