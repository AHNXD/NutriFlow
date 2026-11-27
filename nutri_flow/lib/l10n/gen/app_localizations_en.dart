// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get brandName => 'NutriFlow';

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
  String get adminErrorEmailTaken =>
      'This email is already registered to another account.';

  @override
  String get adminErrorPackageInUse =>
      'This package has been used in subscriptions, so it cannot be deleted. Deactivate it instead.';

  @override
  String get adminErrorPackageInactive =>
      'This package is no longer active. Choose another one.';

  @override
  String get adminErrorNotFound => 'Account not found.';

  @override
  String get adminErrorInvalidRequest =>
      'The server rejected some of the data. Check the fields, then try again.';

  @override
  String get adminErrorRateLimited =>
      'Too many attempts in a short time. Wait a minute, then try again.';

  @override
  String get adminErrorForbidden => 'Only an administrator can do this.';

  @override
  String get adminErrorTimeout =>
      'The server took too long to answer. Try again.';

  @override
  String get adminErrorUnknown =>
      'Something went wrong on the server. Saved data was not affected.';

  @override
  String get adminListReloadFailed =>
      'Could not refresh the list; pull it down to refresh.';

  @override
  String adminDoneListStale(String done) {
    return '$done Could not refresh the list; pull it down to refresh.';
  }

  @override
  String get adminTabOverview => 'Overview';

  @override
  String get adminTabDietitians => 'Dietitians';

  @override
  String get adminTabPackages => 'Packages';

  @override
  String get adminTabSharedFoods => 'Shared foods';

  @override
  String get adminTabSettings => 'Settings';

  @override
  String get adminBarOverview => 'Home';

  @override
  String get adminBarFoods => 'Foods';

  @override
  String get adminSettingsSupportSection => 'Support contact';

  @override
  String get adminSettingsSupportLead =>
      'Printed in the footer of every exported PDF, next to the app\'s logo and name. Leave the number empty to print only the logo and name.';

  @override
  String get adminSettingsPhoneLabel => 'Support phone number';

  @override
  String get adminSettingsEmailLabel => 'Support email (optional)';

  @override
  String get adminSettingsWebsiteLabel => 'Website (optional)';

  @override
  String get adminSettingsWebsiteHelper => 'Starts with http:// or https://';

  @override
  String get adminSettingsPhoneInvalid =>
      'Use 3 to 40 characters, at least 3 of them digits: digits, spaces and + ( ) - . only.';

  @override
  String get adminSettingsEmailInvalid =>
      'Enter an email such as support@example.com.';

  @override
  String get adminSettingsWebsiteInvalid =>
      'Enter a full address that starts with http:// or https://, without spaces.';

  @override
  String adminSettingsTooLong(int max) {
    String _temp0 = intl.Intl.pluralLogic(
      max,
      locale: localeName,
      other: '$max characters',
      one: '1 character',
    );
    return 'Use at most $_temp0.';
  }

  @override
  String get adminSettingsSaved => 'Settings saved.';

  @override
  String get adminSettingsLoadFailed => 'Could not load the app settings';

  @override
  String adminStandingActive(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days',
      one: '1 day',
    );
    return 'Active · $_temp0 left';
  }

  @override
  String adminStandingExpiring(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days',
      one: '1 day',
    );
    return 'Ends in $_temp0';
  }

  @override
  String get adminStandingExpired => 'Expired';

  @override
  String adminStandingExpiredOn(String date) {
    return 'Expired $date';
  }

  @override
  String get adminStandingNone => 'No subscription';

  @override
  String get adminStandingDisabled => 'Disabled';

  @override
  String get adminFilterActive => 'Active';

  @override
  String get adminFilterExpiring => 'Ending soon';

  @override
  String get adminNewShort => 'New';

  @override
  String get adminDietitianSearchHint => 'Search by name or email';

  @override
  String get adminDietitiansLoadFailed => 'Could not load the dietitians';

  @override
  String get adminDietitiansEmpty => 'No dietitians yet.';

  @override
  String get adminDietitiansCreateFirst => 'Create the first account';

  @override
  String get adminDietitiansEmptyFilter => 'No one in this group.';

  @override
  String adminNoResults(String query) {
    return 'No results for “$query”.';
  }

  @override
  String get adminPickDietitian =>
      'Choose a dietitian to see their account and subscriptions.';

  @override
  String get adminResetPasswordTitle => 'Reset the password?';

  @override
  String adminResetPasswordBody(String name) {
    return '$name\'s current password stops working at once. They sign in with a new temporary password, shown to you only once.';
  }

  @override
  String get adminResetPasswordConfirm => 'Reset';

  @override
  String get adminResetPasswordAction => 'Reset password';

  @override
  String adminDisableTitle(String name) {
    return 'Disable $name\'s account?';
  }

  @override
  String get adminDisableBody =>
      'They are signed out on every device and cannot sign in until you re-enable the account. Their data and subscription stay as they are.';

  @override
  String get adminDisableAction => 'Disable account';

  @override
  String get adminDisabled => 'Account disabled.';

  @override
  String get adminEnabled => 'Account re-enabled.';

  @override
  String get adminEnableAction => 'Re-enable';

  @override
  String adminActivatedUntil(String date) {
    return 'Active until $date.';
  }

  @override
  String get adminMustChangePassword =>
      'Has not changed the temporary password yet.';

  @override
  String get adminRenew => 'Renew';

  @override
  String get adminActivate => 'Activate a subscription';

  @override
  String get adminHistorySection => 'Subscription history';

  @override
  String get adminHistoryLoadFailed => 'Could not load the history';

  @override
  String get adminHistoryEmpty => 'No subscriptions yet.';

  @override
  String get adminPeriodRunning => 'Running';

  @override
  String get adminPeriodUpcoming => 'Upcoming';

  @override
  String get adminNewDietitianTitle => 'New dietitian';

  @override
  String get adminNewDietitianLead =>
      'They get their email and a temporary password from you, and change it at first sign-in.';

  @override
  String get adminCreateAccount => 'Create account';

  @override
  String get adminFullName => 'Full name';

  @override
  String get adminPhoneInvalid => 'Enter a valid phone number.';

  @override
  String get adminTempPasswordTitle => 'Temporary password';

  @override
  String adminTempPasswordLead(String name) {
    return 'Shown only once. Copy it and give it to $name; they will be asked to change it at first sign-in.';
  }

  @override
  String get adminTempPasswordDone => 'Done, I\'ve handed it over';

  @override
  String get adminCopied => 'Copied';

  @override
  String get adminCopyFailed => 'Could not copy; copy it by hand';

  @override
  String get adminCopy => 'Copy';

  @override
  String adminSubscriptionActivated(String name, String date) {
    return '$name\'s subscription is active until $date.';
  }

  @override
  String get adminRenewTitle => 'Renew subscription';

  @override
  String adminRenewLead(String date) {
    return 'Extends from the end of the current subscription ($date), so no day is lost.';
  }

  @override
  String get adminActivateLead => 'Starts today.';

  @override
  String get adminChoosePackage => 'Choose a package';

  @override
  String adminActivateUntil(String date) {
    return 'Activate until $date';
  }

  @override
  String get adminPackagesLoadFailed => 'Could not load the packages';

  @override
  String get adminNoActivePackages =>
      'No active packages. Create one under “Packages” first.';

  @override
  String get adminSelected => 'selected';

  @override
  String get adminNewPackage => 'New package';

  @override
  String get adminPackagesEmpty => 'No packages yet.';

  @override
  String get adminPackagesCreateFirst => 'Create the first package';

  @override
  String get adminPackageAllFeatures => 'All features';

  @override
  String get adminPackageInactive => 'Inactive';

  @override
  String adminDeletePackageTitle(String name) {
    return 'Delete “$name”?';
  }

  @override
  String get adminDeletePackageBody =>
      'The package is deleted for good. If it was used in a subscription it will not be deleted; deactivate it instead.';

  @override
  String get adminDeletePackage => 'Delete package';

  @override
  String get adminEditPackage => 'Edit package';

  @override
  String get adminPackageLead =>
      'Every package unlocks all of the app\'s features.';

  @override
  String get adminCreatePackage => 'Create package';

  @override
  String get adminPackageDuration => 'Duration';

  @override
  String get adminPackageDays => 'days';

  @override
  String get adminPackagePrice => 'Price';

  @override
  String get adminPackagePriceTooHigh =>
      'The price is too high (it must be under 100000000).';

  @override
  String get adminPackageCurrency => 'Currency';

  @override
  String get adminPackageActive => 'Active';

  @override
  String get adminPackageActiveHint =>
      'Inactive packages are not offered when activating a subscription, and stay in the history of whoever bought them.';

  @override
  String get adminOverviewLoadFailed => 'Could not load the overview';

  @override
  String get adminFigureActive => 'Active subscriptions';

  @override
  String get adminFigureExpiring => 'Ending within 7 days';

  @override
  String get adminOtherAccounts => 'Other accounts';

  @override
  String get adminNoSubscriptionYet => 'No subscription yet';

  @override
  String get adminDisabledAccounts => 'Disabled';

  @override
  String adminFigureSemantics(String label, int value) {
    return '$label: $value';
  }

  @override
  String adminFoodShown(String name) {
    return '“$name” is visible again.';
  }

  @override
  String adminFoodHidden(String name) {
    return '“$name” is hidden.';
  }

  @override
  String adminDeleteFoodTitle(String name) {
    return 'Delete “$name” for good?';
  }

  @override
  String adminDeleteFoodBody(String owner) {
    return 'It is removed from $owner\'s food bank and from shared search. Plans that used it keep their own copy.';
  }

  @override
  String get adminDeleteFoodBodyNoOwner =>
      'It is removed from its owner\'s food bank and from shared search. Plans that used it keep their own copy.';

  @override
  String get adminDeleteFood => 'Delete food';

  @override
  String adminFoodDeleted(String name) {
    return '“$name” deleted.';
  }

  @override
  String get adminFoodSearchHint => 'Search by food name';

  @override
  String get adminFoodsLoadFailed => 'Could not load the foods';

  @override
  String get adminFoodsEmpty => 'No shared foods yet.';

  @override
  String get adminFoodHiddenTag => 'Hidden';

  @override
  String get adminShowFood => 'Show';

  @override
  String get adminHideFood => 'Hide';

  @override
  String authCallFailed(String phone) {
    return 'Could not open the phone app. Number: $phone';
  }

  @override
  String authEmailFailed(String email) {
    return 'Could not open the email app. Address: $email';
  }

  @override
  String get calculatorTitle => 'Quick calculation';

  @override
  String calculatorForPatient(String name) {
    return 'For $name';
  }

  @override
  String get calculatorMethodLabel => 'Calculation method';

  @override
  String get calculatorMethodAmerican => 'American reference · IOM';

  @override
  String get calculatorMethodBritish => 'British reference · SACN';

  @override
  String calculatorMethodCaption(String source, int grams) {
    return '$source · carb exchange $grams g';
  }

  @override
  String get calculatorMacrosHeader => 'Macros';

  @override
  String get calculatorExchangesHeader => 'Daily exchanges';

  @override
  String get calculatorExchangesNeedBody =>
      'The exchanges appear once age, height and weight are entered.';

  @override
  String get calculatorExchangesNeedTarget =>
      'Enter a calorie target above zero.';

  @override
  String get calculatorExchangesNeedSplit =>
      'Fix the macro split so it adds up to 100%.';

  @override
  String get calculatorCompareHeader => 'Both methods compared';

  @override
  String get calculatorShowWorking => 'Show the working';

  @override
  String get calculatorHideWorking => 'Hide the working';

  @override
  String calculatorKcalOutOfRange(int min, int max) {
    return 'The calorie target must be between $min and $max to be saved in a plan.';
  }

  @override
  String calculatorMacroTooHigh(int max) {
    return 'Each macro must be at most $max g a day to be saved in a plan.';
  }

  @override
  String get calculatorYearsUnit => 'years';

  @override
  String get calculatorChildBritish =>
      'Child: the Henry equation for the matching age band.';

  @override
  String get calculatorChildIom =>
      'Child: the IOM EER equation, which gives total energy directly (activity and growth included).';

  @override
  String get calculatorChildUnder3 =>
      'Under 3: there is no American equation using weight and height, so Henry is used.';

  @override
  String get calculatorActivityChildTitle => 'Activity level (PA coefficient)';

  @override
  String get calculatorActivityChildSemantic => 'Child\'s activity level';

  @override
  String get calculatorActivityTitle => 'Activity level';

  @override
  String get calculatorCustomTargetEnter => 'Enter a custom number';

  @override
  String get calculatorCustomTarget => 'Custom number';

  @override
  String get calculatorTargetKcal => 'Calorie target';

  @override
  String calculatorDeficitLine(int kcal, String kg) {
    return 'Deficit of $kcal kcal a day ≈ $kg kg a week (estimate)';
  }

  @override
  String calculatorSurplusLine(int kcal, String kg) {
    return 'Surplus of $kcal kcal a day ≈ $kg kg a week (estimate)';
  }

  @override
  String get calculatorAnchorMilk => 'Milk';

  @override
  String get calculatorAnchorVegetable => 'Vegetables';

  @override
  String get calculatorAnchorFruit => 'Fruit';

  @override
  String get calculatorAnchorsHint =>
      'Set milk, vegetables and fruit; starch, protein and fat are worked out from what is left.';

  @override
  String get calculatorMilkType => 'Milk type';

  @override
  String get calculatorProteinType => 'Protein type';

  @override
  String get calculatorStarchPortionTitle => 'Carb grams per starch exchange';

  @override
  String calculatorPortionByMethod(int grams) {
    return 'By method ($grams g)';
  }

  @override
  String calculatorGrams(int grams) {
    return '$grams g';
  }

  @override
  String get calculatorFigureMaintenance => 'Maintenance';

  @override
  String get calculatorFigureResting => 'Basal metabolism';

  @override
  String get calculatorRingEmptySemantic =>
      'No result yet. Enter age, height and weight';

  @override
  String calculatorRingSemantic(
    int kcal,
    String protein,
    String carb,
    String fat,
  ) {
    return 'Calorie target $kcal kcal a day. Protein $protein%, carbs $carb%, fat $fat%';
  }

  @override
  String get calculatorEnterBody => 'Enter age, height and weight';

  @override
  String get calculatorChildBmiNote =>
      '* For children, BMI is read on growth charts, not adult bands';

  @override
  String calculatorDecrease(String macro) {
    return 'Decrease $macro';
  }

  @override
  String calculatorIncrease(String macro) {
    return 'Increase $macro';
  }

  @override
  String get calculatorSplitTotalOk => 'Total 100%';

  @override
  String calculatorSplitTotalBad(String total) {
    return 'Total $total% — must be 100%';
  }

  @override
  String get calculatorExchangeSet => 'Set';

  @override
  String get calculatorExchangeComputed => 'Worked out';

  @override
  String calculatorExchangeTileSemantic(
    String group,
    String count,
    String state,
  ) {
    return '$group: $count exchanges, $state';
  }

  @override
  String calculatorExchangeTileSemanticOver(
    String group,
    String count,
    String state,
  ) {
    return '$group: $count exchanges, $state, over the target';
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
    return 'What they actually deliver: carbs $carb g ($carbDelta) · protein $protein g ($proteinDelta) · fat $fat g ($fatDelta). Rounding to half exchanges cannot hit the target exactly.';
  }

  @override
  String calculatorCarbPortions(String portions, String grams) {
    return 'Carbs = $portions exchanges ($grams g each)';
  }

  @override
  String get calculatorAndSeparator => ' and ';

  @override
  String calculatorOvershot(String groups) {
    return 'The set exchanges used up the target before $groups. Lower milk, vegetables or fruit, or raise the calories.';
  }

  @override
  String calculatorMethodsClose(int kcal) {
    return 'The two methods are close ($kcal kcal apart).';
  }

  @override
  String calculatorMethodsApart(int kcal) {
    return 'The two methods are $kcal kcal apart — use the one you usually work with.';
  }

  @override
  String calculatorSource(String source) {
    return 'Source: $source';
  }

  @override
  String calculatorMacroGramsCompact(String macro, int grams) {
    return '$macro ${grams}g';
  }

  @override
  String get calculatorUseInPlan => 'Use in a plan';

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
  String get corePdfThemeNutriflow => 'Brand green';

  @override
  String get corePdfThemeTerracotta => 'Terracotta';

  @override
  String get corePdfThemeAmber => 'Amber';

  @override
  String get corePdfThemeBerry => 'Berry';

  @override
  String get corePdfThemeGraphite => 'Graphite';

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
  String get foodMacroCarbsShort => 'Carbs';

  @override
  String foodMacroDotsSemantics(String protein, String carb, String fat) {
    return 'Protein $protein g, carbs $carb g, fat $fat g';
  }

  @override
  String get foodSaveToMyBank => 'Save to my bank';

  @override
  String get foodSavedInMyBank => 'Saved to my bank';

  @override
  String foodSavedToYourBank(String name) {
    return '“$name” was saved to your bank.';
  }

  @override
  String foodNoLongerShared(String name) {
    return 'Could not save. “$name” is no longer available: its owner stopped sharing it, or an admin hid it.';
  }

  @override
  String foodDeleteTitle(String name) {
    return 'Delete “$name”?';
  }

  @override
  String get foodDeleteBody =>
      'It will be removed from the food bank. This can\'t be undone.';

  @override
  String get foodDeleteConfirm => 'Delete food';

  @override
  String foodDeleted(String name) {
    return '$name was deleted.';
  }

  @override
  String foodDeleteNamed(String name) {
    return 'Delete $name';
  }

  @override
  String foodGramsAmount(String grams) {
    return '$grams g';
  }

  @override
  String foodKcalAmount(int kcal) {
    return '$kcal kcal';
  }

  @override
  String foodOwnedBy(String name) {
    return 'By $name';
  }

  @override
  String get foodHiddenByAdminLong =>
      'Hidden by an admin: no one else sees it until they restore it.';

  @override
  String get foodPublicLong =>
      'Public: every dietitian sees it, under your name';

  @override
  String get foodPrivateLong => 'Private: only in your bank';

  @override
  String foodPortionMeasure(String measure) {
    return 'Portion: $measure';
  }

  @override
  String get foodEdit => 'Edit food';

  @override
  String get foodKcalInOnePortion => 'kcal in 1 portion';

  @override
  String foodKcalInPortions(String portions) {
    return 'kcal in $portions portions';
  }

  @override
  String get foodPortionCount => 'Number of portions';

  @override
  String get foodOnePortion => '1 portion';

  @override
  String foodPortionsValue(String portions) {
    return '$portions portions';
  }

  @override
  String get foodExchangesPerPortion => 'Exchanges in one portion';

  @override
  String foodAdded(String name) {
    return '$name was added.';
  }

  @override
  String foodSaved(String name) {
    return '$name was saved.';
  }

  @override
  String get foodSaveFailed => 'Could not save the food.';

  @override
  String get foodFormSubtitle =>
      'For the food bank, with its household measure and exchanges.';

  @override
  String get foodAddAction => 'Add food';

  @override
  String get foodSaveAction => 'Save food';

  @override
  String get foodNameLabel => 'Food name';

  @override
  String get foodNameHint => 'e.g. Pita bread';

  @override
  String get foodMeasureLabel => 'Household measure';

  @override
  String get foodMeasureHint => 'e.g. 2 pieces';

  @override
  String get foodWeightInvalid => 'Enter a weight above zero.';

  @override
  String get foodExchangesQuestion => 'How many exchanges is it?';

  @override
  String get foodExchangeRequired => 'Set at least one exchange.';

  @override
  String get foodWhoSees => 'Who can see it?';

  @override
  String get foodWhoSeesSemantics => 'Who can see the food';

  @override
  String get foodCopyNote =>
      'A saved copy of a public food: it stays in your bank and is not shared again.';

  @override
  String get foodHiddenNote =>
      'An admin hid it from Public: no one else sees it until they restore it.';

  @override
  String get foodPublicNote =>
      'Every dietitian sees it in the Public search, under your name, and can save a copy. Only you can edit it.';

  @override
  String get foodPrivateNote => 'Only in your bank. You can share it later.';

  @override
  String get foodBankTitle => 'Food bank';

  @override
  String foodBankLoadMoreFailed(String reason) {
    return 'Could not load more. $reason';
  }

  @override
  String get foodBankTabsSemantics => 'Which foods';

  @override
  String get foodBankMine => 'My bank';

  @override
  String get foodBankSearchByOwner => 'Search by dietitian\'s name';

  @override
  String get foodBankSearchByFood => 'Search by food name';

  @override
  String get foodBankSearchIn => 'Search in';

  @override
  String get foodBankLoadFailed => 'Could not load the foods';

  @override
  String foodBankNoResults(String query) {
    return 'No results for “$query”.';
  }

  @override
  String get foodBankNothingShared => 'No one has shared any foods yet.';

  @override
  String get foodBankEmpty =>
      'Your bank is empty. Add a food, or save foods from Public.';

  @override
  String get foodBankAddFirst => 'Add your first food';

  @override
  String get foodBankNothingHere => 'No foods here.';

  @override
  String foodBankCardSemantics(String name, int kcal) {
    return '$name. $kcal kcal per portion';
  }

  @override
  String get foodBankHiddenByAdmin => 'Hidden by an admin';

  @override
  String get foodBankSavedInYourBank => 'Saved in your bank';

  @override
  String get foodBankKcalPerPortion => 'kcal/portion';

  @override
  String foodBankKcalPer(String measure) {
    return 'kcal/$measure';
  }

  @override
  String foodBankLibrarySemantics(String library, int count) {
    return '$library, $count';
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

  @override
  String get homeTitle => 'Today at a glance';

  @override
  String homeEyebrowDate(String weekday, String date) {
    return '$weekday $date';
  }

  @override
  String get homeSettings => 'Settings';

  @override
  String get homeRefreshPlansFailed => 'Could not refresh the plans';

  @override
  String get homeLoadPlansFailed => 'Could not load the plans';

  @override
  String homeGreetingNamed(String greeting, String name) {
    return '$greeting, $name';
  }

  @override
  String homeRunningTodayLabel(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'plans running today',
      one: 'plan running today',
    );
    return '$_temp0';
  }

  @override
  String homeRunningTodaySemantics(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count plans running today',
      one: '1 plan running today',
    );
    return '$_temp0';
  }

  @override
  String get homeNoPlansYet => 'No plans yet.';

  @override
  String get homeCreateFirstPlan => 'Create your first plan';

  @override
  String get homeNoPlansCreatedToday => 'No new plans created today';

  @override
  String homeCreatedToday(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'You created $count plans today',
      one: 'You created 1 plan today',
    );
    return '$_temp0';
  }

  @override
  String get homeInProgress => 'In progress';

  @override
  String homeInProgressSemantics(int count) {
    return 'In progress: $count. All plans';
  }

  @override
  String get homeNoRunningPlans => 'No running plans';

  @override
  String homePlanDayOf(int day, int total) {
    return 'Day $day of $total';
  }

  @override
  String homeRunningPlanSemantics(String name, String day) {
    return '$name\'s plan, $day. Open';
  }

  @override
  String get homeLoadPatientsFailed => 'Could not load patients';

  @override
  String get homeNoPatientsYet => 'No patients yet';

  @override
  String homePatientsTileSemantics(String summary) {
    return '$summary. Open patients';
  }

  @override
  String homeLatestPatient(String name) {
    return 'Latest: $name';
  }

  @override
  String get homeLastSevenDays => 'Last 7 days';

  @override
  String get homeCalculator => 'Calculator';

  @override
  String get homeCalculatorLine =>
      'Calories, macros and exchanges for anyone, no plan needed';

  @override
  String get homeCalculatorSemantics =>
      'Calculator: calories, macros and exchanges for anyone';

  @override
  String libraryEyebrow(int count, String line) {
    return '$count · $line';
  }

  @override
  String librarySearchHint(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'recipes': 'Search recipes',
      'drinks': 'Search drinks',
      'supplements': 'Search supplements',
      'tips': 'Search tips',
      'messages': 'Search messages',
      'other': 'Search the food lists',
    });
    return '$_temp0';
  }

  @override
  String libraryLoadFailed(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'recipes': 'Could not load the recipes',
      'drinks': 'Could not load the drinks',
      'supplements': 'Could not load the supplements',
      'tips': 'Could not load the tips',
      'messages': 'Could not load the messages',
      'other': 'Could not load the food lists',
    });
    return '$_temp0';
  }

  @override
  String libraryEmpty(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'recipes': 'No recipes yet.',
      'drinks': 'No drinks yet.',
      'supplements': 'No supplements yet.',
      'tips': 'No tips yet.',
      'messages': 'No messages yet.',
      'other': 'No items yet.',
    });
    return '$_temp0';
  }

  @override
  String libraryAddItem(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'recipes': 'Add a recipe',
      'drinks': 'Add a drink',
      'supplements': 'Add a supplement',
      'tips': 'Add a tip',
      'messages': 'Add a message',
      'other': 'Add an item',
    });
    return '$_temp0';
  }

  @override
  String libraryFoodListEmpty(String list) {
    String _temp0 = intl.Intl.selectLogic(list, {
      'allowed': 'The allowed list is empty.',
      'other': 'The avoid list is empty.',
    });
    return '$_temp0';
  }

  @override
  String libraryAddToList(String list) {
    String _temp0 = intl.Intl.selectLogic(list, {
      'allowed': 'Add to the allowed list',
      'other': 'Add to the avoid list',
    });
    return '$_temp0';
  }

  @override
  String get libraryNoResults => 'No results.';

  @override
  String libraryQuoted(String text) {
    return '“$text”';
  }

  @override
  String get librarySaved => 'Saved.';

  @override
  String libraryDeleteTitle(String name) {
    return 'Delete “$name”?';
  }

  @override
  String libraryDeleted(String name) {
    return '“$name” was deleted.';
  }

  @override
  String libraryDeleteNamed(String name) {
    return 'Delete “$name”';
  }

  @override
  String get libraryDeleteNote => 'It will be removed from the library.';

  @override
  String get libraryRemovedFromPlansNote =>
      'It will be removed from the library and from every plan that chose it.';

  @override
  String get libraryRecipeNew => 'New recipe';

  @override
  String get libraryRecipeEdit => 'Edit recipe';

  @override
  String get libraryRecipeAdd => 'Add recipe';

  @override
  String get libraryRecipeSave => 'Save recipe';

  @override
  String get libraryRecipeDeleteNote =>
      'It will be removed from the library. Plans that used it keep a copy.';

  @override
  String get libraryRecipeName => 'Recipe name';

  @override
  String get libraryRecipeNameHint => 'e.g. Oats with milk and banana';

  @override
  String get libraryMealType => 'Meal type';

  @override
  String get libraryPhotoChange => 'Change photo';

  @override
  String get libraryPhotoAdd => 'Add a photo';

  @override
  String get libraryPhotoFailed =>
      'Could not open the photo. Check that the app may access your photos.';

  @override
  String get libraryIngredients => 'Ingredients';

  @override
  String get libraryMethod => 'Method';

  @override
  String get libraryRecipeTip => 'Recipe tip';

  @override
  String get libraryRecipeTipHelper =>
      'Shown under the meal in the plan\'s PDF.';

  @override
  String get libraryTags => 'Tags';

  @override
  String get libraryTagsHint => 'e.g. High protein, vegetarian';

  @override
  String get libraryTagsHelper =>
      'Separate them with commas. Recipe search uses them.';

  @override
  String get libraryDrinkNew => 'New drink';

  @override
  String get libraryDrinkEdit => 'Edit drink';

  @override
  String get libraryDrinkAdd => 'Add drink';

  @override
  String get libraryDrinkSave => 'Save drink';

  @override
  String get libraryDrinkName => 'Drink name';

  @override
  String get libraryDrinkNameHint => 'e.g. Water with lemon and mint';

  @override
  String get libraryTiming => 'Timing';

  @override
  String get libraryTimingHint => 'e.g. Once a day, an hour after lunch';

  @override
  String get librarySupplementNew => 'New supplement';

  @override
  String get librarySupplementEdit => 'Edit supplement';

  @override
  String get librarySupplementAdd => 'Add supplement';

  @override
  String get librarySupplementSave => 'Save supplement';

  @override
  String get librarySupplementDeleteNote =>
      'It will be removed from the library. Plans that included it keep its dose and timing, without its name.';

  @override
  String get librarySupplementName => 'Supplement name';

  @override
  String get librarySupplementNameHint => 'e.g. Vitamin D';

  @override
  String get libraryDefaultDose => 'Default dose';

  @override
  String get libraryDefaultDoseHint => 'e.g. 1000 IU';

  @override
  String get libraryDefaultTiming => 'Default timing';

  @override
  String get libraryDefaultTimingHint => 'e.g. After breakfast';

  @override
  String get libraryTipNew => 'New tip';

  @override
  String get libraryTipEdit => 'Edit tip';

  @override
  String get libraryTipAdd => 'Add tip';

  @override
  String get libraryTipSave => 'Save tip';

  @override
  String get libraryTipText => 'Tip text';

  @override
  String get libraryTipTextHint =>
      'e.g. Enough sleep helps keep appetite in check.';

  @override
  String get libraryCategory => 'Category';

  @override
  String get libraryMessageNew => 'New message';

  @override
  String get libraryMessageEdit => 'Edit message';

  @override
  String get libraryMessageAdd => 'Add message';

  @override
  String get libraryMessageSave => 'Save message';

  @override
  String get libraryMessageText => 'Message text';

  @override
  String get libraryMessageTextHelper =>
      'Printed as the day\'s heading in the plan\'s PDF.';

  @override
  String get libraryListItemNew => 'New item';

  @override
  String get libraryListItemEdit => 'Edit item';

  @override
  String get libraryListItemAdd => 'Add item';

  @override
  String get libraryListItemSave => 'Save item';

  @override
  String get libraryListItemName => 'Item name';

  @override
  String get libraryListItemNameHint => 'e.g. Brown bread';

  @override
  String get libraryCategoryHint => 'e.g. Starches';

  @override
  String get libraryUsedCategories => 'Categories in use';

  @override
  String get onboardingSetupTitle => 'Setup is not finished.';

  @override
  String get onboardingSetupNoDatabase =>
      'This build is not connected to the database yet.';

  @override
  String get onboardingSetupContact =>
      'Contact whoever installed the app to finish the setup.';

  @override
  String get onboardingSetupDetails => 'Details for the developer';

  @override
  String get onboardingSetupRunWith => 'Run the app with:';

  @override
  String get patientsFilterRunning => 'Running plan';

  @override
  String get patientsLoadMoreFailed => 'Could not load more.';

  @override
  String get patientsSearchHint => 'Search by patient name';

  @override
  String get patientsRefreshFailed => 'Could not refresh patients';

  @override
  String get patientsLoadFailed => 'Could not load patients';

  @override
  String get patientsEmpty => 'No patients yet.';

  @override
  String get patientsAddFirst => 'Add your first patient';

  @override
  String patientsNoneInFilter(String filter) {
    return 'No patients in “$filter”.';
  }

  @override
  String patientsNoResults(String query) {
    return 'No results for “$query”.';
  }

  @override
  String get patientsNoPlansYet => 'No plans yet';

  @override
  String patientsLastPlan(String date) {
    return 'Last plan $date';
  }

  @override
  String patientsRunningUntil(String date) {
    return 'Plan running until $date';
  }

  @override
  String get patientsNoRunningPlan => 'No running plan';

  @override
  String get patientsScrubber => 'Letter index';

  @override
  String patientsScrubberJump(String letter) {
    return 'Go to $letter';
  }

  @override
  String patientsAdded(String name) {
    return '$name was added.';
  }

  @override
  String patientsRecordSaved(String name) {
    return '$name\'s record was saved.';
  }

  @override
  String get patientsSaveFailed => 'Could not save the patient.';

  @override
  String get patientsBirthDate => 'Date of birth';

  @override
  String patientsBirthDateWithAge(String date, int age) {
    String _temp0 = intl.Intl.pluralLogic(
      age,
      locale: localeName,
      other: '$age years old',
      one: '1 year old',
    );
    return '$date · $_temp0';
  }

  @override
  String get patientsRecordTitle => 'Patient record';

  @override
  String get patientsAddPatient => 'Add patient';

  @override
  String get patientsSaveRecord => 'Save record';

  @override
  String get patientsNameHint => 'e.g. Sarah Ahmed';

  @override
  String get patientsNameTooLong => 'The name is longer than 120 characters.';

  @override
  String get patientsSexUnspecified => 'Not set';

  @override
  String get patientsClearBirthDate => 'Clear date of birth';

  @override
  String get patientsHeightUnit => 'cm · optional';

  @override
  String get patientsPhoneTooLong => 'The number is longer than allowed.';

  @override
  String get patientsPlanAfterSave =>
      'You can create their plan from the record once it is saved.';

  @override
  String get patientsLoadOneFailed => 'Could not load the patient';

  @override
  String get patientsGone => 'This patient no longer exists.';

  @override
  String patientsAgeYears(int age) {
    String _temp0 = intl.Intl.pluralLogic(
      age,
      locale: localeName,
      other: '$age years old',
      one: '1 year old',
    );
    return '$_temp0';
  }

  @override
  String patientsHeightCm(String height) {
    return '$height cm';
  }

  @override
  String get patientsAddDetails => 'Add age, height and goal';

  @override
  String get patientsNeeds => 'Needs';

  @override
  String get patientsCalculate => 'Calculate';

  @override
  String get patientsRecalculate => 'Recalculate';

  @override
  String get patientsNeedsEmpty =>
      'Their needs have not been calculated yet. Calculate them, then use them in a plan to see them here.';

  @override
  String get patientsMeasurements => 'Measurements';

  @override
  String get patientsAddMeasurement => 'Add';

  @override
  String get patientsMeasurementsEmpty =>
      'No measurements yet. Record them at each visit to follow how they change.';

  @override
  String get patientsMeasurementsLoadFailed => 'Could not load measurements';

  @override
  String get patientsNotes => 'Notes';

  @override
  String patientsWeightTrend(String from, String to, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Weight from $from to $to kg over $count measurements',
    );
    return '$_temp0';
  }

  @override
  String get patientsMeasurementDeleted => 'Measurement deleted.';

  @override
  String get patientsMeasurementSaved => 'Measurement recorded.';

  @override
  String get patientsMeasurementSaveFailed => 'Could not save the measurement.';

  @override
  String get patientsNewMeasurement => 'New measurement';

  @override
  String get patientsSaveMeasurement => 'Save measurement';

  @override
  String patientsMeasuredOn(String weekday, String date) {
    return '$weekday $date';
  }

  @override
  String get patientsPercentUnit => '%';

  @override
  String get patientsMeasurementEmpty =>
      'Enter at least one measurement to save.';

  @override
  String patientsStatPlans(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'plans made',
      one: 'plan made',
    );
    return '$_temp0';
  }

  @override
  String patientsStatPlannedDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'days planned',
      one: 'day planned',
    );
    return '$_temp0';
  }

  @override
  String get patientsStatCurrentDay => 'Current day';

  @override
  String patientsStatDaysSinceLastPlan(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'days since the last plan',
      one: 'day since the last plan',
    );
    return '$_temp0';
  }

  @override
  String get patientsEditRecord => 'Edit patient record';

  @override
  String patientsNeedsSemantics(int kcal) {
    return 'Needs $kcal kcal a day';
  }

  @override
  String get patientsMacroCarbs => 'Carbs';

  @override
  String patientsGrams(int value) {
    return '$value g';
  }

  @override
  String get patientsKcalOnly => 'Calories only; the macros were not saved.';

  @override
  String patientsFromPlan(String date) {
    return 'From the $date plan';
  }

  @override
  String get patientsFromPlanUndated => 'From the plan';

  @override
  String patientsPlanDayOf(int day, int total) {
    return 'Day $day of $total';
  }

  @override
  String get patientsPlanFinished => 'Finished';

  @override
  String patientsPlanCardSemantics(String date, String status) {
    return 'Plan of $date, $status. Open';
  }

  @override
  String patientsPlanCardSemanticsUndated(String status) {
    return 'Plan, $status. Open';
  }

  @override
  String get patientsPlan => 'Plan';

  @override
  String patientsFastingHours(int hours) {
    return 'Fasting $hours h';
  }

  @override
  String patientsNewPlanFor(String name) {
    return 'New plan for $name';
  }

  @override
  String get patientsAboutPatient => 'About the patient';

  @override
  String get patientsFastingNotes => 'Fasting';

  @override
  String get patientsNoNotes => 'No notes yet.';

  @override
  String pdfShareFailed(String reason) {
    return 'Could not share the file. $reason';
  }

  @override
  String get pdfShareText => 'Meal plan';

  @override
  String pdfShareTextNamed(String name) {
    return 'Meal plan — $name';
  }

  @override
  String get pdfTryAgain => 'Try again.';

  @override
  String get pdfUpdating => 'Updating the preview';

  @override
  String get pdfEyebrow => 'Plan PDF';

  @override
  String get pdfPlanLoadFailed => 'Could not load the plan\'s details';

  @override
  String get pdfNotConfigured =>
      'Creating PDFs is not available in this version. The plan is saved, and can be previewed once the service is on.';

  @override
  String get pdfPrepareFailed => 'Could not prepare the file';

  @override
  String get pdfDesign => 'Design';

  @override
  String get pdfPreparing => 'Preparing…';

  @override
  String get pdfShare => 'Share the file';

  @override
  String pdfPageSemantic(int page, int count) {
    return 'Page $page of $count';
  }

  @override
  String get pdfPreparingFile => 'Preparing the file…';

  @override
  String get pdfPreparingHint =>
      'Usually a few seconds, and up to a minute for the day\'s first file.';

  @override
  String get pdfDesignSaveFailed => 'Could not save the design.';

  @override
  String get pdfSelected => 'Selected';

  @override
  String get pdfFreshInkFixedColours =>
      'The Fresh Ink design has its own fixed colours: dark green and the macro colours.';

  @override
  String get pdfWatermark => 'Logo as a watermark';

  @override
  String get pdfWatermarkSubtitle =>
      'Shown faintly behind the page content; it stays on the cover either way.';

  @override
  String get pdfExportTitle => 'Export the PDF';

  @override
  String get pdfExportSubtitle =>
      'Choose a design and a colour, then generate the file.';

  @override
  String get pdfTemplateHeading => 'Design';

  @override
  String get pdfColourHeading => 'Colour';

  @override
  String get pdfPlanOptionsHeading => 'For this plan';

  @override
  String get pdfGenerate => 'Generate';

  @override
  String get pdfExport => 'PDF';

  @override
  String get pdfLayoutFreshInk => 'Fresh Ink';

  @override
  String get pdfLayoutFreshInkDescription =>
      'The app\'s own look: dark green cover, bold numbers and the macro colours';

  @override
  String get pdfLayoutAurora => 'Aurora';

  @override
  String get pdfLayoutAuroraDescription =>
      'Soft colour gradients and rounded cards — modern and bright';

  @override
  String get pdfLayoutEditorial => 'Magazine';

  @override
  String get pdfLayoutEditorialDescription =>
      'Bold type and thin rules, magazine style';

  @override
  String get pdfLayoutMinimal => 'Minimal';

  @override
  String get pdfLayoutMinimalDescription =>
      'Generous white space and quiet detail — ideal for printing';

  @override
  String get pdfLayoutBloom => 'Bloom';

  @override
  String get pdfLayoutBloomDescription =>
      'Pastel colours and warm round shapes with a wellness feel';

  @override
  String get pdfLayoutNoir => 'Noir';

  @override
  String get pdfLayoutNoirDescription =>
      'A luxurious dark cover with colour accents and an elegant frame';

  @override
  String get planBuilderLoadMoreFailed => 'Could not load more.';

  @override
  String planBuilderFoodAdded(String food, String meal) {
    return 'Added $food to $meal.';
  }

  @override
  String get planBuilderAddFailed => 'Could not add.';

  @override
  String planBuilderFoodPickerTitle(String meal) {
    return 'A food for $meal';
  }

  @override
  String get planBuilderWhichFoods => 'Which foods';

  @override
  String get planBuilderMyBank => 'My bank';

  @override
  String get planBuilderSearchByDietitian => 'Search by dietitian\'s name';

  @override
  String get planBuilderSearchByFood => 'Search by food name';

  @override
  String get planBuilderSearchIn => 'Search in';

  @override
  String get planBuilderFoodName => 'Food name';

  @override
  String get planBuilderFoodsLoadFailed => 'Could not load the foods';

  @override
  String planBuilderNoResults(String query) {
    return 'No results for “$query”.';
  }

  @override
  String get planBuilderNoPublicFoods => 'No one has shared any foods yet.';

  @override
  String get planBuilderMyBankEmpty =>
      'Your bank is empty. Search “Public” and save what you need.';

  @override
  String planBuilderKcalValue(int kcal) {
    return '$kcal kcal';
  }

  @override
  String planBuilderPortionMeasure(String measure) {
    return 'Portion: $measure';
  }

  @override
  String planBuilderFromOwner(String name) {
    return 'From $name';
  }

  @override
  String planBuilderAddTo(String meal) {
    return 'Add to $meal';
  }

  @override
  String get planBuilderPortionsLabel => 'Portions';

  @override
  String get planBuilderPortionUnit => 'portions';

  @override
  String get planBuilderSnapshotNote =>
      'The plan keeps a copy of the food with its current values, so the plan does not change if the food is edited later.';

  @override
  String get planBuilderPhotoPickFailed =>
      'Could not open your photos. Check that the app may access them.';

  @override
  String get planBuilderPickRecipeError =>
      'Choose a recipe from the list, or switch to “Manual”.';

  @override
  String get planBuilderMealNameRequired => 'Enter the meal\'s name.';

  @override
  String get planBuilderMealSaveFailed => 'Could not save the meal.';

  @override
  String get planBuilderMealDeleted => 'Meal deleted.';

  @override
  String get planBuilderEditMeal => 'Edit meal';

  @override
  String planBuilderAddMealOf(String meal) {
    return 'Add $meal';
  }

  @override
  String planBuilderDayN(int day) {
    return 'Day $day';
  }

  @override
  String get planBuilderDeleteMeal => 'Delete meal';

  @override
  String get planBuilderSaveMeal => 'Save meal';

  @override
  String get planBuilderAddMeal => 'Add meal';

  @override
  String get planBuilderMealSource => 'Meal source';

  @override
  String get planBuilderFromRecipeBank => 'From the recipe bank';

  @override
  String get planBuilderManual => 'Manual';

  @override
  String get planBuilderMealTime => 'Meal time';

  @override
  String get planBuilderRecipeSearchHint => 'Search recipes by name or tag';

  @override
  String get planBuilderRecipesLoadFailed => 'Could not load the recipes';

  @override
  String get planBuilderAdjustQuantities =>
      'Adjust the quantities for this patient';

  @override
  String get planBuilderAdjustQuantitiesHint =>
      'The original recipe stays in the bank as it is.';

  @override
  String get planBuilderMealName => 'Meal name';

  @override
  String get planBuilderMealNameHint => 'e.g. Oats with milk and banana';

  @override
  String get planBuilderMealPhoto => 'Meal photo (optional)';

  @override
  String get planBuilderChangePhoto => 'Change photo';

  @override
  String get planBuilderChoosePhoto => 'Choose a photo';

  @override
  String get planBuilderSaveCopyToBank => 'Save a copy to the recipe bank';

  @override
  String get planBuilderSaveCopyHint =>
      'To use it in other plans. Editing it later does not change this plan.';

  @override
  String get planBuilderIngredients => 'Ingredients';

  @override
  String get planBuilderMethod => 'Method';

  @override
  String get planBuilderRecipeBankEmpty =>
      'The recipe bank is empty. Write the meal under “Manual” and save a copy of it to the bank.';

  @override
  String planBuilderNoRecipesMatch(String query) {
    return 'No recipes match “$query”.';
  }

  @override
  String planBuilderRecipesOf(String meal) {
    return '$meal recipes';
  }

  @override
  String get planBuilderOtherRecipes => 'Other recipes';

  @override
  String planBuilderShowMoreLeft(int count) {
    return 'Show more ($count left)';
  }

  @override
  String get planBuilderMessageSaveFailed => 'Could not save the message.';

  @override
  String planBuilderDayMessageTitle(int day) {
    return 'Day $day message';
  }

  @override
  String get planBuilderDayMessageSubtitle =>
      'Printed as this day\'s heading in the plan PDF.';

  @override
  String get planBuilderSaveMessage => 'Save message';

  @override
  String get planBuilderMessageText => 'Text';

  @override
  String get planBuilderDayMessageHint =>
      'Write a message, or choose one from the bank below';

  @override
  String get planBuilderFromMessageBank => 'From the message bank';

  @override
  String get planBuilderNoMessages => 'No messages in the bank yet.';

  @override
  String get planBuilderMessagesLoadFailed => 'Could not load the messages';

  @override
  String get planBuilderHelperDrinks => 'Helper drinks';

  @override
  String get planBuilderHelperDrinksSubtitle =>
      'Shown with their timing on the drinks page of the plan PDF.';

  @override
  String planBuilderSaveCount(int count) {
    return 'Save ($count)';
  }

  @override
  String get planBuilderNoDrinks =>
      'No drinks in the bank yet. Add them in the drinks library.';

  @override
  String get planBuilderDrinksLoadFailed => 'Could not load the drinks';

  @override
  String get planBuilderSupplementFallback => 'Supplement';

  @override
  String get planBuilderSupplements => 'Supplements';

  @override
  String get planBuilderSupplementsSubtitle =>
      'Shown in the plan PDF with the dose and timing written here.';

  @override
  String get planBuilderAddSupplementTitle => 'Add a supplement';

  @override
  String get planBuilderNoSupplements => 'No supplements in this plan.';

  @override
  String planBuilderRemoveNamed(String name) {
    return 'Remove $name';
  }

  @override
  String planBuilderRemovedNamed(String name) {
    return 'Removed $name.';
  }

  @override
  String get planBuilderRemoveFailed => 'Could not remove.';

  @override
  String get planBuilderSupplementSaveFailed =>
      'Could not save the supplement.';

  @override
  String get planBuilderEditSupplement => 'Edit supplement';

  @override
  String get planBuilderAddSupplement => 'Add supplement';

  @override
  String get planBuilderSaveSupplement => 'Save supplement';

  @override
  String get planBuilderSupplementLabel => 'Supplement';

  @override
  String get planBuilderRequired => 'required';

  @override
  String get planBuilderSupplementBankEmpty =>
      'The supplement bank is empty. Add supplements in the library first.';

  @override
  String get planBuilderSupplementsLoadFailed =>
      'Could not load the supplements';

  @override
  String get planBuilderPickSupplement => 'Choose a supplement from the bank.';

  @override
  String get planBuilderDose => 'Dose';

  @override
  String get planBuilderDoseHint => 'e.g. 1000 IU';

  @override
  String get planBuilderTiming => 'Timing';

  @override
  String get planBuilderTimingHint => 'e.g. after breakfast';

  @override
  String get planBuilderFoodListsSaved => 'Saved the allowed and avoid lists.';

  @override
  String get planBuilderFoodLists => 'Allowed and avoid';

  @override
  String planBuilderLabelCount(String label, int count) {
    return '$label ($count)';
  }

  @override
  String get planBuilderNothingChosenAllowed =>
      'Nothing is chosen, so the allowed page will not appear in the PDF.';

  @override
  String get planBuilderNothingChosenForbidden =>
      'Nothing is chosen, so the avoid page will not appear in the PDF.';

  @override
  String planBuilderChosenOf(int chosen, int total) {
    return '$chosen of $total chosen.';
  }

  @override
  String get planBuilderSelectAll => 'Select all';

  @override
  String get planBuilderClearSelection => 'Clear selection';

  @override
  String get planBuilderListsLoadFailed => 'Could not load the lists';

  @override
  String get planBuilderNoAllowedItems =>
      'No allowed items in the library yet.';

  @override
  String get planBuilderNoForbiddenItems =>
      'No items to avoid in the library yet.';

  @override
  String get planBuilderClosingMessage => 'Closing message';

  @override
  String get planBuilderClosingSubtitle =>
      'Shown on the last page of the plan PDF.';

  @override
  String get planBuilderClosingStandard => 'Default';

  @override
  String get planBuilderClosingFromTips => 'From tips';

  @override
  String get planBuilderClosingCustom => 'Custom';

  @override
  String get planBuilderClosingDefaultNote =>
      'Printed in Arabic, as the rest of the PDF.';

  @override
  String get planBuilderClosingText => 'Closing message text';

  @override
  String get planBuilderNoTips => 'No tips in the bank yet.';

  @override
  String get planBuilderTipsLoadFailed => 'Could not load the tips';

  @override
  String planBuilderTemplateCopied(String name) {
    return 'Copied the days of $name\'s plan.';
  }

  @override
  String get planBuilderCopyFailed => 'Could not copy.';

  @override
  String get planBuilderStartFromTemplate => 'Start from a template';

  @override
  String get planBuilderTemplateSubtitle =>
      'Each day\'s meals and message are copied from an earlier plan to the matching day here. Edit the copy freely; the original plan does not change.';

  @override
  String get planBuilderPlansLoadFailed => 'Could not load the plans';

  @override
  String get planBuilderNoTemplatePlans => 'No earlier plans to copy from.';

  @override
  String get planBuilderCopy => 'Copy';

  @override
  String planBuilderMovedTo(String meal) {
    return 'Moved to $meal';
  }

  @override
  String planBuilderMoveFailed(String reason) {
    return 'Could not move the meal. $reason';
  }

  @override
  String planBuilderBlockMoved(String meal, int position) {
    return 'Moved $meal to position $position';
  }

  @override
  String planBuilderOrderSaveFailed(String reason) {
    return 'Could not save the order. $reason';
  }

  @override
  String get planBuilderSnackAdded => 'Snack added.';

  @override
  String get planBuilderSnackAddFailed => 'Could not add the snack.';

  @override
  String get planBuilderRenameReset => 'The name is back to “Snack”.';

  @override
  String planBuilderRenamed(String name) {
    return 'Named “$name”.';
  }

  @override
  String get planBuilderRenameFailed => 'Could not rename.';

  @override
  String planBuilderDeleteBlockTitle(String meal) {
    return 'Delete “$meal”?';
  }

  @override
  String planBuilderDeleteBlockBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items',
      one: '1 item',
    );
    return 'It is deleted from this day with the $_temp0 in it.';
  }

  @override
  String planBuilderDeleteNamed(String name) {
    return 'Delete $name';
  }

  @override
  String planBuilderDeletedNamed(String name) {
    return 'Deleted $name.';
  }

  @override
  String planBuilderMealDeletedNamed(String name) {
    return 'Deleted $name.';
  }

  @override
  String planBuilderMealOfDay(String meal, int day) {
    return '$meal · Day $day';
  }

  @override
  String get planBuilderMoveTo => 'Move to';

  @override
  String planBuilderServeBefore(String name) {
    return 'Serve it before $name';
  }

  @override
  String planBuilderServeAfter(String name) {
    return 'Serve it after $name';
  }

  @override
  String planBuilderBefore(String meal) {
    return 'Before $meal';
  }

  @override
  String planBuilderAfter(String meal) {
    return 'After $meal';
  }

  @override
  String get planBuilderRenameSnack => 'Name the snack';

  @override
  String planBuilderApplyOrderTitle(int day) {
    return 'Apply day $day\'s order to every day?';
  }

  @override
  String get planBuilderApplyOrderBody =>
      'The other days take its meal order and snack names. Nothing is deleted: a meal a day lacks is added empty, and extra ones stay at its end.';

  @override
  String planBuilderApplyTo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days',
      one: '1 day',
    );
    return 'Apply to $_temp0';
  }

  @override
  String get planBuilderOrderApplied => 'Applied the order to every day.';

  @override
  String get planBuilderApplyFailed => 'Could not apply.';

  @override
  String planBuilderDeletePlanTitle(String name) {
    return 'Delete $name\'s plan?';
  }

  @override
  String get planBuilderDeletePlanBody =>
      'Its days, meals and supplements are deleted with it. This cannot be undone.';

  @override
  String get planBuilderDeletePlan => 'Delete plan';

  @override
  String planBuilderPlanDeleted(String name) {
    return 'Deleted $name\'s plan.';
  }

  @override
  String get planBuilderStartFromTemplateHint =>
      'Copy the days of an earlier plan';

  @override
  String get planBuilderPreviewPdf => 'Export the PDF';

  @override
  String get planBuilderOpenFailed => 'Could not open the plan';

  @override
  String get planBuilderNoDays =>
      'This plan has no days. Days are created with the plan.';

  @override
  String planBuilderCompleteOf(int done, int total) {
    return '$done of $total complete';
  }

  @override
  String planBuilderFasting(int hours) {
    return 'Fasting $hours h';
  }

  @override
  String planBuilderCreatedOn(String date) {
    return 'Created $date';
  }

  @override
  String get planBuilderPlanOptions => 'Plan options';

  @override
  String get planBuilderPlanEyebrow => 'Plan';

  @override
  String planBuilderCopyToEmptyDays(int day, int count) {
    return 'Copy day $day to the empty days ($count)';
  }

  @override
  String planBuilderCopiedToEmptyDays(int day) {
    return 'Copied day $day to the empty days.';
  }

  @override
  String planBuilderDayMealsCopied(int day) {
    return 'Copied day $day\'s meals.';
  }

  @override
  String get planBuilderApplyOrderAction => 'Apply this order to every day';

  @override
  String get planBuilderMealFallback => 'Meal';

  @override
  String get planBuilderRecipeDeleted => 'Recipe deleted from the bank';

  @override
  String get planBuilderDrinks => 'Drinks';

  @override
  String get planBuilderNone => 'None';

  @override
  String planBuilderChosenCount(int count) {
    return '$count chosen';
  }

  @override
  String planBuilderDayChipSemantics(int day, int filled, int total) {
    return 'Day $day, $filled of $total meal times filled';
  }

  @override
  String planBuilderDayMessageEmptySemantics(int day) {
    return 'Day $day message: none chosen. Add a message';
  }

  @override
  String planBuilderDayMessageSemantics(int day, String message) {
    return 'Day $day message: $message. Edit';
  }

  @override
  String planBuilderDayMessageAdd(int day) {
    return 'A message for day $day';
  }

  @override
  String get planBuilderEmptyPlan => 'Empty plan';

  @override
  String get planBuilderEmptyPlanTitle => 'Start from a template, then adjust';

  @override
  String get planBuilderEmptyPlanBody =>
      'An earlier plan\'s days are copied into this plan as they are.';

  @override
  String get planBuilderOrAddFirstMeal => 'Or add the first meal';

  @override
  String planBuilderRepeatDay(int day) {
    return 'Repeat day $day\'s meals';
  }

  @override
  String planBuilderOptionsFor(String name) {
    return 'Options for $name';
  }

  @override
  String get planBuilderDropHere => 'Drop here';

  @override
  String get planBuilderNoMealYet => 'No meal yet';

  @override
  String get planBuilderAdjusted => 'Adjusted quantities';

  @override
  String planBuilderDragToMove(String name) {
    return 'Drag to move $name';
  }

  @override
  String get planBuilderTapToEdit => 'Tap to edit';

  @override
  String get planBuilderMoveOrDelete => 'Move or delete';

  @override
  String planBuilderTotalsSemantics(int day, int filled, int total, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count meals',
      one: '1 meal',
      zero: 'no meals',
    );
    return 'Day $day: $filled of $total meal times filled, $_temp0';
  }

  @override
  String planBuilderDayChip(int day) {
    return 'Day $day';
  }

  @override
  String planBuilderPortions(num count, String portions) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$portions portions',
      one: '$portions portion',
    );
    return '$_temp0';
  }

  @override
  String get planBuilderSnackHere => 'Snack here';

  @override
  String get planBuilderRenameSubtitle =>
      'The name shows in the plan and its PDF. Leave it empty to go back to “Snack”.';

  @override
  String get planBuilderRenameHint => 'e.g. Morning snack';

  @override
  String get plansLoadMoreFailed => 'Could not load more.';

  @override
  String plansDeleteTitle(String name) {
    return 'Delete $name\'s plan?';
  }

  @override
  String get plansDeleteBody =>
      'Its days, meals and supplements are deleted with it. This cannot be undone.';

  @override
  String get plansDeletePlan => 'Delete plan';

  @override
  String plansDeleted(String name) {
    return '$name\'s plan was deleted.';
  }

  @override
  String get plansOpenPlan => 'Open plan';

  @override
  String get plansPreviewPdf => 'Export the PDF';

  @override
  String get plansSearchHint => 'Search by patient name';

  @override
  String get plansRefreshFailed => 'Could not refresh the plans';

  @override
  String get plansLoadFailed => 'Could not load the plans';

  @override
  String get plansEmpty => 'No plans yet.';

  @override
  String get plansCreateFirst => 'Create the first plan';

  @override
  String plansNoResults(String query) {
    return 'No results for “$query”.';
  }

  @override
  String get plansRunningNow => 'Running now';

  @override
  String get plansNotRunning => 'Not running';

  @override
  String plansRunningSemantic(String name, int day, int total) {
    return '$name\'s plan, day $day of $total. Open';
  }

  @override
  String get plansDayWord => 'Day';

  @override
  String plansOfTotal(int total) {
    return 'of $total';
  }

  @override
  String plansFastingHours(int hours) {
    return '$hours-hour fast';
  }

  @override
  String plansPdfTooltip(String name) {
    return 'PDF of $name\'s plan';
  }

  @override
  String plansOptionsTooltip(String name) {
    return 'Options for $name\'s plan';
  }

  @override
  String get plansFinished => 'Finished';

  @override
  String get plansCreateFailed => 'Could not create the plan.';

  @override
  String get plansNewSubtitle =>
      'The days start empty; then you build them meal by meal.';

  @override
  String get plansCreate => 'Create plan';

  @override
  String get plansFromCalculator =>
      'From the quick calculation · saved in the plan and printed in its PDF';

  @override
  String plansKcalPerDay(int kcal) {
    return '$kcal kcal a day';
  }

  @override
  String plansMacroLine(int protein, int carb, int fat) {
    return 'Protein $protein g · carbs $carb g · fat $fat g';
  }

  @override
  String get plansWhoFor => 'Who is the plan for?';

  @override
  String get plansSearchPatient => 'Search for a patient';

  @override
  String get plansPickPatient => 'Choose a patient or add a new name.';

  @override
  String get plansPatientName => 'Patient\'s name';

  @override
  String get plansPatientNameHint => 'e.g. Sara Ahmed';

  @override
  String get plansDuration => 'Plan length';

  @override
  String get plansOtherDuration => 'Other length';

  @override
  String get plansDayCount => 'Number of days';

  @override
  String get plansDayCountUnit => 'days · 1 to 31';

  @override
  String get plansDurationMin => 'The plan must last at least one day.';

  @override
  String get plansFasting => 'Intermittent fasting';

  @override
  String get plansFastingSubtitle =>
      'The hours and their notes appear in the plan PDF.';

  @override
  String get plansFastingHoursLabel => 'Fasting hours';

  @override
  String get plansHoursUnit => 'hours';

  @override
  String get plansFastingHoursMin => 'Fasting must last at least one hour.';

  @override
  String get plansFastingNotes => 'Fasting notes';

  @override
  String get plansFastingNotesHint => 'e.g. eat from 12 noon to 8 pm';

  @override
  String get plansGeneralNotes => 'General notes';

  @override
  String get plansGeneralNotesHelper =>
      'Shown on the notes page of the plan PDF.';

  @override
  String get plansDietitianPrefix => 'Dietitian: ';

  @override
  String get routingCreate => 'Create';

  @override
  String get routingCreateSemantics =>
      'Create: a patient, a plan, a quick calculation or a food';

  @override
  String get routingCreateSheetTitle => 'Start';

  @override
  String get routingCreatePatientLine => 'Their record, measurements and plans';

  @override
  String get routingCreatePlanLine => 'For a current or new patient';

  @override
  String get routingCreateQuickCalc => 'Quick calculation';

  @override
  String get routingCreateQuickCalcLine => 'Calories, macros and exchanges';

  @override
  String get routingCreateFoodLine => 'Into the food bank';

  @override
  String routingCreateEntrySemantics(String title, String line) {
    return '$title. $line';
  }

  @override
  String get routingLibraryRecipes => 'Recipes';

  @override
  String get routingLibraryRecipe => 'recipe';

  @override
  String get routingLibraryRecipesLine =>
      'Meals the plan\'s days are picked from';

  @override
  String get routingLibraryDrinks => 'Drinks';

  @override
  String get routingLibraryDrink => 'drink';

  @override
  String get routingLibraryDrinksLine => 'Helper drinks and when to have them';

  @override
  String get routingLibrarySupplements => 'Supplements';

  @override
  String get routingLibrarySupplement => 'supplement';

  @override
  String get routingLibrarySupplementsLine =>
      'With their doses and default timing';

  @override
  String get routingLibraryTips => 'Tips';

  @override
  String get routingLibraryTip => 'tip';

  @override
  String get routingLibraryTipsLine =>
      'The closing message at the end of a plan';

  @override
  String get routingLibraryMessages => 'Messages';

  @override
  String get routingLibraryMessage => 'message';

  @override
  String get routingLibraryMessagesLine => 'The heading of each day in a plan';

  @override
  String get routingLibraryFoodLists => 'Allowed and avoid';

  @override
  String get routingLibraryFoodListItem => 'item';

  @override
  String get routingLibraryFoodListsLine => 'Food lists for each plan';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get settingsClinicSection => 'Clinic';

  @override
  String get settingsPreferencesSection => 'Preferences';

  @override
  String get settingsHaptics => 'Light vibration on save';

  @override
  String get settingsHapticsHint =>
      'Only when saving, adding, deleting and sharing. It turns back on when the app is reopened.';

  @override
  String get settingsAboutSection => 'About';

  @override
  String get settingsLicenses => 'Licences';

  @override
  String get settingsLicensesHint => 'Fonts, icons and libraries';

  @override
  String settingsAppearancePreview(String mode) {
    return 'Preview: $mode';
  }

  @override
  String get settingsSignOutFailed => 'Could not sign out.';

  @override
  String get settingsHistoryLoadFailed =>
      'Could not load the subscription history';

  @override
  String get widgetsFieldRequired => 'required';

  @override
  String widgetsStepperValue(String label, String value, String unit) {
    return '$label, $value $unit';
  }

  @override
  String get widgetsStepperHint => 'Type';

  @override
  String widgetsStepperDecrease(String label) {
    return 'Decrease $label';
  }

  @override
  String widgetsStepperIncrease(String label) {
    return 'Increase $label';
  }

  @override
  String get widgetsMacroCarbs => 'Carbs';

  @override
  String widgetsWeekdayCount(String day, int count) {
    return '$day $count';
  }

  @override
  String widgetsWeekBarsSummary(String plans, String days) {
    return 'Last seven days: $plans. $days';
  }

  @override
  String get widgetsActionFailed => 'Could not complete that.';

  @override
  String widgetsFailureWithReason(String failure, String reason) {
    return '$failure $reason';
  }

  @override
  String get widgetsErrorPdfNotConfigured =>
      'This build is not connected to the file service.';

  @override
  String get widgetsErrorSubscriptionExpired =>
      'Your subscription has ended. Your data is kept; renew it with the administrator.';

  @override
  String get widgetsErrorAccountDisabled =>
      'This account is suspended. Contact the administrator.';

  @override
  String get widgetsErrorPasswordChangeRequired =>
      'Change your temporary password first.';

  @override
  String get widgetsErrorNoAccount => 'This user has no account in the app.';

  @override
  String get widgetsErrorTimeout => 'The server took too long to answer.';

  @override
  String get widgetsErrorServer =>
      'Something went wrong on the server. Saved data is not affected.';

  @override
  String get widgetsErrorFoodNoLongerShared =>
      'This food is no longer shared: its owner stopped sharing it or an administrator hid it.';

  @override
  String get widgetsErrorImageTooLarge =>
      'This image is over 2 MB, even after compressing it. Choose a smaller image.';

  @override
  String get widgetsErrorNotAnImage =>
      'This file is not a JPEG, PNG or WebP image. Choose another image.';

  @override
  String get widgetsProfilePhotosFailed =>
      'Could not open your photos. Check the app\'s photo access, then try again.';

  @override
  String get widgetsProfileEmailInvalid => 'Invalid email.';

  @override
  String get widgetsProfileSaved => 'Clinic profile saved.';

  @override
  String get widgetsProfileLoadFailed => 'Couldn\'t load the clinic profile';

  @override
  String get widgetsProfileLogo => 'Clinic logo';

  @override
  String get widgetsProfileNoLogo => 'No logo';

  @override
  String get widgetsProfileChangeLogo => 'Change logo';

  @override
  String get widgetsProfileAddLogo => 'Add logo';

  @override
  String get widgetsProfileContactSection =>
      'Contact (printed in the PDF footer)';

  @override
  String get widgetsProfilePhoneTooLong => 'The number is too long.';

  @override
  String get widgetsProfileAddress => 'Address';

  @override
  String get widgetsProfileAddressTooLong => 'The address is too long.';

  @override
  String get widgetsIngredientFallback => 'Ingredient';

  @override
  String get widgetsSubRecipeAdd => '+ Preparation for this ingredient';

  @override
  String widgetsSubRecipeSummary(int ingredients, int steps) {
    String _temp0 = intl.Intl.pluralLogic(
      ingredients,
      locale: localeName,
      other: '$ingredients ingredients',
      one: '1 ingredient',
    );
    String _temp1 = intl.Intl.pluralLogic(
      steps,
      locale: localeName,
      other: '$steps steps',
      one: '1 step',
    );
    return 'Preparation: $_temp0 · $_temp1 — edit';
  }

  @override
  String widgetsIngredientHint(int number) {
    return 'Ingredient $number';
  }

  @override
  String get widgetsAmountHint => 'Amount';

  @override
  String get widgetsUnitHint => 'Unit';

  @override
  String widgetsIngredientDelete(int number) {
    return 'Delete ingredient $number';
  }

  @override
  String get widgetsIngredientAdd => 'Add ingredient';

  @override
  String widgetsStepHint(int number) {
    return 'Step $number';
  }

  @override
  String widgetsStepDelete(int number) {
    return 'Delete step $number';
  }

  @override
  String get widgetsStepAdd => 'Add step';

  @override
  String widgetsSubRecipeTitle(String name) {
    return 'Preparation: $name';
  }

  @override
  String get widgetsSubRecipeSubtitle =>
      'Shown under the ingredient in the plan\'s PDF.';

  @override
  String get widgetsSubRecipeSave => 'Save preparation';

  @override
  String get widgetsIngredients => 'Ingredients';

  @override
  String get widgetsSteps => 'Steps';

  @override
  String get corePdfExportTooLarge =>
      'This plan is too large to turn into a PDF. Shorten long notes or remove some meals, then try again.';

  @override
  String get corePdfExportAlreadyExporting =>
      'A PDF of yours is still being made. Wait for it to finish, then try again.';

  @override
  String get profileManagedByAdmin =>
      'Your administrator manages these details.';

  @override
  String get profileClinicNameLabel => 'Clinic name';

  @override
  String get profilePhoto => 'Dietitian\'s photo';

  @override
  String get profileNoPhoto => 'No photo';

  @override
  String get profileAddPhoto => 'Add photo';

  @override
  String get profileChangePhoto => 'Change photo';

  @override
  String get profileNotSet => 'not set';

  @override
  String get settingsChangePassword => 'Change password';

  @override
  String get settingsChangePasswordLead =>
      'Enter your current password, then the new one. You stay signed in on this device.';

  @override
  String get settingsPasswordChanged => 'Password changed.';

  @override
  String get settingsPasswordSameAsCurrent =>
      'Choose a password different from your current one.';

  @override
  String get currentPasswordLabel => 'Current password';

  @override
  String get authCurrentPasswordWrong => 'The current password is not correct.';

  @override
  String get adminProfileSection => 'Clinic profile';

  @override
  String get adminProfileEdit => 'Edit clinic profile';

  @override
  String get adminProfileEditTitle => 'Clinic profile';

  @override
  String get adminProfileRemoveLogo => 'Remove logo';

  @override
  String get adminProfileRemovePhoto => 'Remove photo';

  @override
  String get adminProfileNameHelper => 'The signature on every plan.';

  @override
  String get adminProfileClinicHelper =>
      'On the cover and in the footer of every plan.';

  @override
  String adminProfileEditLead(String name) {
    return 'What $name\'s plans print: the cover, the signature and the footer.';
  }

  @override
  String get planStyleLabel => 'Plan style';

  @override
  String get planStyleRecipes => 'Recipes';

  @override
  String get planStylePortions => 'Portions';

  @override
  String get planStyleMixed => 'Mixed';

  @override
  String get planStyleRecipesHint =>
      'Meals are dishes: recipes from your bank or written by hand.';

  @override
  String get planStylePortionsHint =>
      'Meals are exchange portions: a number of servings from a food group, or a specific food.';

  @override
  String get planStyleMixedHint =>
      'Meals hold dishes and portions together, in the order you add them.';

  @override
  String get planStyleSheetSubtitle =>
      'Sets what Add puts in a meal and how the PDF lays out each day. Nothing already in the plan changes.';

  @override
  String planStyleSaved(String style) {
    return 'Plan style: $style.';
  }

  @override
  String planBuilderAddPortionTo(String meal) {
    return 'Add a portion to $meal';
  }

  @override
  String planBuilderAddDishTo(String meal) {
    return 'Add a dish to $meal';
  }

  @override
  String planBuilderAddKindTitle(String meal) {
    return 'What to add to $meal';
  }

  @override
  String get planBuilderKindDish => 'A dish';

  @override
  String get planBuilderKindDishHint =>
      'A recipe from your bank, or one you write';

  @override
  String get planBuilderKindPortion => 'A portion';

  @override
  String get planBuilderKindPortionHint =>
      'A number of servings from a food group, or a specific food';

  @override
  String planBuilderBlockExchanges(String list) {
    return 'Exchanges: $list';
  }

  @override
  String planBuilderDayExchanges(String list) {
    return 'Day exchanges: $list';
  }

  @override
  String planBuilderGroupOnly(String group) {
    return 'Only $group';
  }

  @override
  String planBuilderNoGroupFoods(String group) {
    return 'No foods from $group here.';
  }

  @override
  String portionSheetTitle(String meal) {
    return 'A portion for $meal';
  }

  @override
  String get portionSheetEditTitle => 'Edit portion';

  @override
  String get portionSheetGroup => 'Food group';

  @override
  String get portionSheetPickGroup =>
      'Pick a food group, or choose a specific food below.';

  @override
  String get portionSheetNote => 'Note (optional)';

  @override
  String get portionSheetNoteHint => 'For example: bread, rice or pasta';

  @override
  String get portionSheetSpecificFood => 'Choose a specific food instead';

  @override
  String get portionSheetSaved => 'Portion saved.';

  @override
  String get measureWeight => 'Weight';

  @override
  String get measureHeight => 'Height';

  @override
  String get measureTargetWeight => 'Target weight';

  @override
  String get measureWaist => 'Waist';

  @override
  String get measureHip => 'Hips';

  @override
  String get measureNeck => 'Neck';

  @override
  String get measureChest => 'Chest';

  @override
  String get measureArm => 'Upper arm';

  @override
  String get measureThigh => 'Thigh';

  @override
  String get measureCalf => 'Calf';

  @override
  String get measureBodyFat => 'Body fat';

  @override
  String get measureFatMass => 'Fat mass';

  @override
  String get measureMuscleMass => 'Muscle mass';

  @override
  String get measureBodyWater => 'Body water';

  @override
  String get measureBoneMass => 'Bone mass';

  @override
  String get measureVisceralFat => 'Visceral fat level';

  @override
  String get measureBmr => 'BMR from the scale';

  @override
  String get measureSystolic => 'Systolic';

  @override
  String get measureDiastolic => 'Diastolic';

  @override
  String get measureRestingHr => 'Resting heart rate';

  @override
  String get measureBmi => 'BMI';

  @override
  String get measureWhr => 'Waist-to-hip ratio';

  @override
  String get measureBloodPressure => 'Blood pressure';

  @override
  String measureBloodPressureValue(String systolic, String diastolic) {
    return '$systolic/$diastolic';
  }

  @override
  String get measureGroupBasic => 'Basics';

  @override
  String get measureGroupCircumferences => 'Circumferences';

  @override
  String get measureGroupComposition => 'Body composition';

  @override
  String get measureGroupOther => 'Other';

  @override
  String get measureGroupCustom => 'Your fields';

  @override
  String get unitMmHg => 'mmHg';

  @override
  String get unitBpm => 'bpm';

  @override
  String get unitBmi => 'kg/m²';

  @override
  String measureWithUnit(String label, String unit) {
    return '$label ($unit)';
  }

  @override
  String get measureSheetEdit => 'Edit measurement';

  @override
  String get measureSaveChanges => 'Save changes';

  @override
  String get measureEdited => 'Measurement updated.';

  @override
  String get measureDeleteEntry => 'Delete this measurement';

  @override
  String get measureCalculated => 'Calculated';

  @override
  String get measureBmiNeeds => 'Enter the weight and height to see the BMI.';

  @override
  String measureBmiHeightFrom(String date) {
    return 'With the height measured on $date.';
  }

  @override
  String get measureBmiHeightRecord => 'With the height in the patient record.';

  @override
  String get measureWhrNeeds => 'Enter the waist and hips to see the ratio.';

  @override
  String get measureInvalidNumber => 'Enter a number, like 72.5';

  @override
  String get measureWholeNumber => 'Enter a whole number';

  @override
  String measureTooManyDecimals(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Use at most $count decimal places',
      one: 'Use at most 1 decimal place',
    );
    return '$_temp0';
  }

  @override
  String measureRange(String min, String max, String unit) {
    return 'Between $min and $max $unit';
  }

  @override
  String measureRangeNoUnit(String min, String max) {
    return 'Between $min and $max';
  }

  @override
  String measureAtLeast(String min) {
    return '$min or more';
  }

  @override
  String measureAtMost(String max) {
    return '$max or less';
  }

  @override
  String get measureBpBoth => 'Enter both blood pressure values, or neither.';

  @override
  String get measureBpOrder => 'Systolic must be higher than diastolic.';

  @override
  String get measureRejected =>
      'The record did not accept one of the values. Check them and try again.';

  @override
  String get measureDuplicateLabel =>
      'You already have a field with this name.';

  @override
  String get measureManageFields => 'Manage your fields';

  @override
  String get measureNoCustomFields =>
      'Add your own fields for anything else you measure.';

  @override
  String get measureFieldsLoadFailed => 'Could not load your fields';

  @override
  String measureArchivedLabel(String label) {
    return '$label (archived)';
  }

  @override
  String measureLatestVisit(String date) {
    return 'Latest visit $date';
  }

  @override
  String measureSincePrevious(String change) {
    return '$change since the last visit';
  }

  @override
  String measureSinceFirst(String change, String date) {
    return '$change since $date';
  }

  @override
  String get measureHistory => 'History';

  @override
  String get measureViewTable => 'Table';

  @override
  String get measureViewCharts => 'Charts';

  @override
  String get measureViewLabel => 'Show measurements as';

  @override
  String get measureColumnDate => 'Date';

  @override
  String measureRowSemantics(String date, String values) {
    return 'Visit $date: $values. Opens the measurement to edit.';
  }

  @override
  String measureShowOlder(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Show $count older visits',
      one: 'Show 1 older visit',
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
      other: '$label from $from to $to over $count visits',
      one: '$label: $to at one visit',
    );
    return '$_temp0';
  }

  @override
  String measureChartTarget(String value) {
    return 'Target $value';
  }

  @override
  String get measureAddVisit => 'Add a measurement';

  @override
  String get measureFieldsTitle => 'Your measurement fields';

  @override
  String get measureFieldsSubtitle =>
      'Fields you add appear in every patient\'s measurement sheet.';

  @override
  String get measureFieldsEmpty =>
      'No fields yet. Add one for anything the list does not cover.';

  @override
  String get measureFieldsArchived => 'Archived';

  @override
  String get measureFieldAdd => 'Add a field';

  @override
  String get measureFieldNew => 'New field';

  @override
  String get measureFieldEdit => 'Edit field';

  @override
  String get measureFieldName => 'Name';

  @override
  String get measureFieldNameHint => 'Grip strength';

  @override
  String get measureFieldUnit => 'Unit';

  @override
  String get measureFieldUnitHint => 'kg';

  @override
  String get measureFieldDecimals => 'Decimal places';

  @override
  String get measureFieldMin => 'Lowest accepted';

  @override
  String get measureFieldMax => 'Highest accepted';

  @override
  String get measureFieldRangeHelp =>
      'Optional. Values outside the range are refused.';

  @override
  String get measureFieldMinBelowMax => 'The lowest must be below the highest.';

  @override
  String get measureFieldSave => 'Save field';

  @override
  String get measureFieldSaveFailed => 'Could not save the field.';

  @override
  String measureFieldArchive(String label) {
    return 'Archive $label';
  }

  @override
  String get measureFieldArchivedDone =>
      'Field archived. Its past values stay in the history.';

  @override
  String get measureFieldArchiveFailed => 'Could not archive the field.';

  @override
  String measureFieldRestore(String label) {
    return 'Restore $label';
  }

  @override
  String get measureFieldRestored => 'Field restored.';

  @override
  String get measureFieldRestoreFailed => 'Could not restore the field.';

  @override
  String measureFieldRange(String min, String max) {
    return '$min to $max';
  }

  @override
  String get measureFieldNoUnit => 'No unit';

  @override
  String measureFieldLimit(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'You have $count fields in use, the most allowed. Archive one to add another.',
    );
    return '$_temp0';
  }

  @override
  String calculatorWeightFrom(String date) {
    return 'Weight measured on $date';
  }

  @override
  String calculatorHeightFrom(String date) {
    return 'Height measured on $date';
  }

  @override
  String get calculatorHeightFromRecord => 'Height from the patient record';

  @override
  String get pdfMeasurements => 'Include measurements summary';

  @override
  String get pdfMeasurementsSubtitle =>
      'The latest values and the last visits, after the cover.';

  @override
  String get pdfMeasurementsNoPatient =>
      'Link this plan to a patient record to include their measurements.';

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
      other: '$count decimal places',
      one: '1 decimal place',
      zero: 'Whole numbers',
    );
    return '$_temp0';
  }

  @override
  String measureSpokenValue(String label, String value) {
    return '$label $value';
  }

  @override
  String measureFieldKeptLimit(int count) {
    return 'You have kept $count fields, archived ones included: the most allowed.';
  }

  @override
  String get measureFieldsFull =>
      'You already have the most fields allowed. Archive one to add another.';

  @override
  String get measureEntriesFull =>
      'This patient has the most visits a record can hold. Delete an old visit to add a new one.';

  @override
  String get measureArchivedKept =>
      'Archived field: kept as recorded. It can be removed, not changed.';

  @override
  String get measureArchivedRemoved => 'Removed when you save.';

  @override
  String measureMeasuredOn(String date) {
    return 'Measured $date';
  }
}
