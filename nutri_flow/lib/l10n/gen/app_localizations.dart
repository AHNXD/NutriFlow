import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_ar.dart';
import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'gen/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('ar'),
    Locale('en'),
  ];

  /// Settings section heading for light/dark mode.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get appearanceTitle;

  /// Theme mode option: follow the device setting.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get appearanceSystem;

  /// Theme mode option: always light.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get appearanceLight;

  /// Theme mode option: always dark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get appearanceDark;

  /// Explains the System option, under the control.
  ///
  /// In en, this message translates to:
  /// **'System follows your device\'s light or dark setting.'**
  String get appearanceHint;

  /// Accessible label for the small live preview of the chosen look.
  ///
  /// In en, this message translates to:
  /// **'Preview'**
  String get appearancePreview;

  /// No description provided for @signInTitle.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get signInTitle;

  /// No description provided for @signInLead.
  ///
  /// In en, this message translates to:
  /// **'Accounts are created by the administrator. There is no sign-up.'**
  String get signInLead;

  /// No description provided for @emailLabel.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get emailLabel;

  /// No description provided for @passwordLabel.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get passwordLabel;

  /// No description provided for @showPassword.
  ///
  /// In en, this message translates to:
  /// **'Show password'**
  String get showPassword;

  /// No description provided for @hidePassword.
  ///
  /// In en, this message translates to:
  /// **'Hide password'**
  String get hidePassword;

  /// No description provided for @signInAction.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get signInAction;

  /// No description provided for @fieldRequired.
  ///
  /// In en, this message translates to:
  /// **'This field is required.'**
  String get fieldRequired;

  /// No description provided for @emailInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid email address.'**
  String get emailInvalid;

  /// No description provided for @authInvalidCredentials.
  ///
  /// In en, this message translates to:
  /// **'The email or password is incorrect.'**
  String get authInvalidCredentials;

  /// No description provided for @authRateLimited.
  ///
  /// In en, this message translates to:
  /// **'Too many attempts. Wait a few minutes, then try again.'**
  String get authRateLimited;

  /// No description provided for @authNetwork.
  ///
  /// In en, this message translates to:
  /// **'No internet connection. Check the network and try again.'**
  String get authNetwork;

  /// No description provided for @authSessionExpired.
  ///
  /// In en, this message translates to:
  /// **'Your session ended. Sign in again.'**
  String get authSessionExpired;

  /// No description provided for @authAccountDisabled.
  ///
  /// In en, this message translates to:
  /// **'This account is disabled. Contact the administrator.'**
  String get authAccountDisabled;

  /// No description provided for @authNoAccount.
  ///
  /// In en, this message translates to:
  /// **'This user has no account in the app. Contact the administrator.'**
  String get authNoAccount;

  /// No description provided for @authWeakPassword.
  ///
  /// In en, this message translates to:
  /// **'That password is too weak. Choose a longer, more varied one.'**
  String get authWeakPassword;

  /// No description provided for @authServiceNotConfigured.
  ///
  /// In en, this message translates to:
  /// **'This build is not connected to the accounts service.'**
  String get authServiceNotConfigured;

  /// No description provided for @authUnknown.
  ///
  /// In en, this message translates to:
  /// **'That did not work. Try again in a moment.'**
  String get authUnknown;

  /// No description provided for @changePasswordTitle.
  ///
  /// In en, this message translates to:
  /// **'Choose a new password'**
  String get changePasswordTitle;

  /// No description provided for @changePasswordLead.
  ///
  /// In en, this message translates to:
  /// **'You signed in with a temporary password from the administrator. Choose your own before you continue.'**
  String get changePasswordLead;

  /// No description provided for @newPasswordLabel.
  ///
  /// In en, this message translates to:
  /// **'New password'**
  String get newPasswordLabel;

  /// No description provided for @confirmPasswordLabel.
  ///
  /// In en, this message translates to:
  /// **'Confirm password'**
  String get confirmPasswordLabel;

  /// No description provided for @passwordRules.
  ///
  /// In en, this message translates to:
  /// **'At least ten characters, not digits only.'**
  String get passwordRules;

  /// No description provided for @passwordTooShort.
  ///
  /// In en, this message translates to:
  /// **'At least ten characters.'**
  String get passwordTooShort;

  /// No description provided for @passwordTooLong.
  ///
  /// In en, this message translates to:
  /// **'Longer than allowed.'**
  String get passwordTooLong;

  /// No description provided for @passwordTooSimple.
  ///
  /// In en, this message translates to:
  /// **'Easy to guess. Mix more characters.'**
  String get passwordTooSimple;

  /// No description provided for @passwordMismatch.
  ///
  /// In en, this message translates to:
  /// **'The passwords do not match.'**
  String get passwordMismatch;

  /// No description provided for @changePasswordAction.
  ///
  /// In en, this message translates to:
  /// **'Save and continue'**
  String get changePasswordAction;

  /// No description provided for @signOutAction.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get signOutAction;

  /// No description provided for @sessionErrorTitle.
  ///
  /// In en, this message translates to:
  /// **'Could not load your account'**
  String get sessionErrorTitle;

  /// No description provided for @accountSection.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get accountSection;

  /// No description provided for @adminAreaTitle.
  ///
  /// In en, this message translates to:
  /// **'Administration'**
  String get adminAreaTitle;

  /// No description provided for @fieldRequiredNamed.
  ///
  /// In en, this message translates to:
  /// **'Enter {field}.'**
  String fieldRequiredNamed(String field);

  /// No description provided for @subscriptionExpiredTitle.
  ///
  /// In en, this message translates to:
  /// **'Your subscription has ended'**
  String get subscriptionExpiredTitle;

  /// No description provided for @subscriptionExpiredLead.
  ///
  /// In en, this message translates to:
  /// **'It ended on {date}. Renew it with the administrator to keep working.'**
  String subscriptionExpiredLead(String date);

  /// No description provided for @subscriptionExpiredLeadNever.
  ///
  /// In en, this message translates to:
  /// **'This account has no subscription yet. The administrator activates one.'**
  String get subscriptionExpiredLeadNever;

  /// No description provided for @subscriptionDataKept.
  ///
  /// In en, this message translates to:
  /// **'Your patients, plans and foods are kept as they are. They open again as soon as the subscription is renewed.'**
  String get subscriptionDataKept;

  /// No description provided for @subscriptionCheckAgain.
  ///
  /// In en, this message translates to:
  /// **'Check again'**
  String get subscriptionCheckAgain;

  /// No description provided for @subscriptionContactAdmin.
  ///
  /// In en, this message translates to:
  /// **'Contact the administrator'**
  String get subscriptionContactAdmin;

  /// No description provided for @contactCall.
  ///
  /// In en, this message translates to:
  /// **'Call'**
  String get contactCall;

  /// No description provided for @contactEmail.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get contactEmail;

  /// No description provided for @subscriptionEndsIn.
  ///
  /// In en, this message translates to:
  /// **'{days, plural, =0{Your subscription ends today.} =1{Your subscription ends tomorrow.} other{Your subscription ends in {days} days.}}'**
  String subscriptionEndsIn(int days);

  /// No description provided for @subscriptionRenewWith.
  ///
  /// In en, this message translates to:
  /// **'Renew with {name}.'**
  String subscriptionRenewWith(String name);

  /// No description provided for @subscriptionSection.
  ///
  /// In en, this message translates to:
  /// **'Subscription'**
  String get subscriptionSection;

  /// No description provided for @subscriptionActiveUntil.
  ///
  /// In en, this message translates to:
  /// **'Active until {date}'**
  String subscriptionActiveUntil(String date);

  /// No description provided for @subscriptionDaysLeft.
  ///
  /// In en, this message translates to:
  /// **'{days, plural, =0{ends today} =1{one day left} other{{days} days left}}'**
  String subscriptionDaysLeft(int days);

  /// No description provided for @subscriptionPeriod.
  ///
  /// In en, this message translates to:
  /// **'{from} – {to}'**
  String subscriptionPeriod(String from, String to);

  /// No description provided for @fieldTooLong.
  ///
  /// In en, this message translates to:
  /// **'Too long.'**
  String get fieldTooLong;

  /// No description provided for @durationInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a number of days between 1 and 3660.'**
  String get durationInvalid;

  /// No description provided for @priceInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a price of 0 or more.'**
  String get priceInvalid;

  /// No description provided for @currencyInvalid.
  ///
  /// In en, this message translates to:
  /// **'Three capital letters, e.g. USD.'**
  String get currencyInvalid;

  /// No description provided for @authPasswordUnchanged.
  ///
  /// In en, this message translates to:
  /// **'Choose a password different from the temporary one.'**
  String get authPasswordUnchanged;

  /// Settings section: the app language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get languageTitle;

  /// The Arabic language, named in Arabic in every locale.
  ///
  /// In en, this message translates to:
  /// **'العربية'**
  String get languageArabic;

  /// The English language, named in English in every locale.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get languageEnglish;

  /// Under the language choice.
  ///
  /// In en, this message translates to:
  /// **'Exported PDFs stay in Arabic.'**
  String get languageHint;

  /// Kilocalories unit, after a number.
  ///
  /// In en, this message translates to:
  /// **'kcal'**
  String get unitKcal;

  /// Daily kilocalories, after a number.
  ///
  /// In en, this message translates to:
  /// **'kcal a day'**
  String get unitKcalPerDay;

  /// Grams unit, after a number.
  ///
  /// In en, this message translates to:
  /// **'g'**
  String get unitGrams;

  /// Kilograms unit, after a number.
  ///
  /// In en, this message translates to:
  /// **'kg'**
  String get unitKg;

  /// Centimetres unit, after a number.
  ///
  /// In en, this message translates to:
  /// **'cm'**
  String get unitCm;

  /// Macronutrient.
  ///
  /// In en, this message translates to:
  /// **'Protein'**
  String get macroProtein;

  /// Macronutrient.
  ///
  /// In en, this message translates to:
  /// **'Carbs'**
  String get macroCarbs;

  /// Macronutrient.
  ///
  /// In en, this message translates to:
  /// **'Fat'**
  String get macroFat;

  /// Dietary fibre.
  ///
  /// In en, this message translates to:
  /// **'Fibre'**
  String get macroFiber;

  /// Separator between items of an inline list.
  ///
  /// In en, this message translates to:
  /// **', '**
  String get listSeparator;

  /// Button.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get actionSave;

  /// Button.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get actionCancel;

  /// Button.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get actionDelete;

  /// Button.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get actionRemove;

  /// Button.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get actionEdit;

  /// Button.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get actionAdd;

  /// Button after a failure.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get actionRetry;

  /// Button.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get actionClose;

  /// Button / tooltip.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get actionBack;

  /// Snackbar action.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get actionUndo;

  /// Link to the full list.
  ///
  /// In en, this message translates to:
  /// **'Show all'**
  String get actionShowAll;

  /// Loads the next page of a list.
  ///
  /// In en, this message translates to:
  /// **'Show more'**
  String get actionShowMore;

  /// Tooltip on a search field.
  ///
  /// In en, this message translates to:
  /// **'Clear search'**
  String get actionClearSearch;

  /// Button / title.
  ///
  /// In en, this message translates to:
  /// **'New patient'**
  String get actionNewPatient;

  /// Button / title.
  ///
  /// In en, this message translates to:
  /// **'New plan'**
  String get actionNewPlan;

  /// Button / title.
  ///
  /// In en, this message translates to:
  /// **'New food'**
  String get actionNewFood;

  /// Snackbar after a failed save.
  ///
  /// In en, this message translates to:
  /// **'Could not save.'**
  String get failedSave;

  /// Snackbar after a failed delete.
  ///
  /// In en, this message translates to:
  /// **'Could not delete.'**
  String get failedDelete;

  /// Snackbar after a failed undo.
  ///
  /// In en, this message translates to:
  /// **'Could not undo.'**
  String get failedUndo;

  /// Filter chip that shows everything.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get labelAll;

  /// Field label.
  ///
  /// In en, this message translates to:
  /// **'Notes'**
  String get labelNotes;

  /// Field label.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get labelName;

  /// Field label.
  ///
  /// In en, this message translates to:
  /// **'Phone'**
  String get labelPhone;

  /// Field label.
  ///
  /// In en, this message translates to:
  /// **'Weight'**
  String get labelWeight;

  /// Field label.
  ///
  /// In en, this message translates to:
  /// **'Height'**
  String get labelHeight;

  /// Field label.
  ///
  /// In en, this message translates to:
  /// **'Age'**
  String get labelAge;

  /// Field label.
  ///
  /// In en, this message translates to:
  /// **'Sex'**
  String get labelSex;

  /// Field label.
  ///
  /// In en, this message translates to:
  /// **'Goal'**
  String get labelGoal;

  /// After an optional field's label.
  ///
  /// In en, this message translates to:
  /// **'(optional)'**
  String get labelOptional;

  /// Visible to every dietitian.
  ///
  /// In en, this message translates to:
  /// **'Public'**
  String get labelPublic;

  /// Visible only to its owner.
  ///
  /// In en, this message translates to:
  /// **'Private'**
  String get labelPrivate;

  /// Field label.
  ///
  /// In en, this message translates to:
  /// **'Dietitian\'s name'**
  String get labelDietitianName;

  /// Tab / section.
  ///
  /// In en, this message translates to:
  /// **'Patients'**
  String get navPatients;

  /// Tab / section.
  ///
  /// In en, this message translates to:
  /// **'Plans'**
  String get navPlans;

  /// Tab.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get navHome;

  /// Tab.
  ///
  /// In en, this message translates to:
  /// **'Foods'**
  String get navFoods;

  /// Meal type.
  ///
  /// In en, this message translates to:
  /// **'Breakfast'**
  String get coreMealTypeBreakfast;

  /// Meal type.
  ///
  /// In en, this message translates to:
  /// **'Lunch'**
  String get coreMealTypeLunch;

  /// Meal type.
  ///
  /// In en, this message translates to:
  /// **'Dinner'**
  String get coreMealTypeDinner;

  /// Meal type.
  ///
  /// In en, this message translates to:
  /// **'Salad'**
  String get coreMealTypeSalad;

  /// Meal type.
  ///
  /// In en, this message translates to:
  /// **'Snack'**
  String get coreMealTypeSnack;

  /// Meal type.
  ///
  /// In en, this message translates to:
  /// **'Drink'**
  String get coreMealTypeDrink;

  /// An unnamed meal block numbered among several of its type, e.g. "Snack 2".
  ///
  /// In en, this message translates to:
  /// **'{meal} {number}'**
  String coreMealNumbered(String meal, int number);

  /// Category of a patient tip.
  ///
  /// In en, this message translates to:
  /// **'General'**
  String get coreTipCategoryGeneral;

  /// Category of a patient tip.
  ///
  /// In en, this message translates to:
  /// **'Hunger'**
  String get coreTipCategoryHunger;

  /// Category of a patient tip.
  ///
  /// In en, this message translates to:
  /// **'Hydration'**
  String get coreTipCategoryHydration;

  /// Category of a patient tip.
  ///
  /// In en, this message translates to:
  /// **'Motivation'**
  String get coreTipCategoryMotivation;

  /// Food list type: foods the patient may eat.
  ///
  /// In en, this message translates to:
  /// **'Allowed'**
  String get coreFoodListAllowed;

  /// Food list type: foods the patient should avoid.
  ///
  /// In en, this message translates to:
  /// **'Avoid'**
  String get coreFoodListForbidden;

  /// Sex.
  ///
  /// In en, this message translates to:
  /// **'Male'**
  String get coreSexMale;

  /// Sex.
  ///
  /// In en, this message translates to:
  /// **'Female'**
  String get coreSexFemale;

  /// A patient's goal, shown as their tag.
  ///
  /// In en, this message translates to:
  /// **'Lose weight'**
  String get corePatientGoalLose;

  /// A patient's goal, shown as their tag.
  ///
  /// In en, this message translates to:
  /// **'Maintain weight'**
  String get corePatientGoalMaintain;

  /// A patient's goal, shown as their tag.
  ///
  /// In en, this message translates to:
  /// **'Gain weight'**
  String get corePatientGoalGain;

  /// A patient's goal, shown as their tag.
  ///
  /// In en, this message translates to:
  /// **'Other goal'**
  String get corePatientGoalOther;

  /// Activity level (also names the matching child level).
  ///
  /// In en, this message translates to:
  /// **'Sedentary'**
  String get coreActivitySedentary;

  /// What the activity level means.
  ///
  /// In en, this message translates to:
  /// **'Desk job, little or no exercise'**
  String get coreActivitySedentaryDescription;

  /// Activity level (also names the matching child level).
  ///
  /// In en, this message translates to:
  /// **'Lightly active'**
  String get coreActivityLight;

  /// What the activity level means.
  ///
  /// In en, this message translates to:
  /// **'Light exercise 1–3 days a week'**
  String get coreActivityLightDescription;

  /// Activity level (also names the matching child level).
  ///
  /// In en, this message translates to:
  /// **'Moderately active'**
  String get coreActivityModerate;

  /// What the activity level means.
  ///
  /// In en, this message translates to:
  /// **'Moderate exercise 3–5 days a week'**
  String get coreActivityModerateDescription;

  /// Activity level (also names the matching child level).
  ///
  /// In en, this message translates to:
  /// **'Very active'**
  String get coreActivityVeryActive;

  /// What the activity level means.
  ///
  /// In en, this message translates to:
  /// **'Hard exercise 6–7 days a week'**
  String get coreActivityVeryActiveDescription;

  /// Activity level (also names the matching child level).
  ///
  /// In en, this message translates to:
  /// **'Extra active'**
  String get coreActivityExtraActive;

  /// What the activity level means.
  ///
  /// In en, this message translates to:
  /// **'Hard exercise every day, or physical work'**
  String get coreActivityExtraActiveDescription;

  /// WHO adult BMI band.
  ///
  /// In en, this message translates to:
  /// **'Underweight'**
  String get coreBmiUnderweight;

  /// WHO adult BMI band.
  ///
  /// In en, this message translates to:
  /// **'Healthy weight'**
  String get coreBmiNormal;

  /// WHO adult BMI band.
  ///
  /// In en, this message translates to:
  /// **'Overweight'**
  String get coreBmiOverweight;

  /// WHO adult BMI band.
  ///
  /// In en, this message translates to:
  /// **'Obesity, class I'**
  String get coreBmiObese1;

  /// WHO adult BMI band.
  ///
  /// In en, this message translates to:
  /// **'Obesity, class II'**
  String get coreBmiObese2;

  /// WHO adult BMI band.
  ///
  /// In en, this message translates to:
  /// **'Obesity, class III'**
  String get coreBmiObese3;

  /// Preset change to maintenance calories.
  ///
  /// In en, this message translates to:
  /// **'Faster loss'**
  String get coreCalorieGoalLoseFast;

  /// Preset change to maintenance calories.
  ///
  /// In en, this message translates to:
  /// **'Gradual loss'**
  String get coreCalorieGoalLoseSlow;

  /// Preset change to maintenance calories.
  ///
  /// In en, this message translates to:
  /// **'Maintain'**
  String get coreCalorieGoalMaintain;

  /// Preset change to maintenance calories.
  ///
  /// In en, this message translates to:
  /// **'Gradual gain'**
  String get coreCalorieGoalGainSlow;

  /// Preset change to maintenance calories.
  ///
  /// In en, this message translates to:
  /// **'Faster gain'**
  String get coreCalorieGoalGainFast;

  /// Calculation convention (Mifflin-St Jeor / IOM).
  ///
  /// In en, this message translates to:
  /// **'American'**
  String get coreCalcMethodAmerican;

  /// Calculation convention (Henry / SACN).
  ///
  /// In en, this message translates to:
  /// **'British'**
  String get coreCalcMethodBritish;

  /// Age band of a Henry (Oxford) equation.
  ///
  /// In en, this message translates to:
  /// **'0–3 years'**
  String get coreHenryBandUpTo3;

  /// Age band of a Henry (Oxford) equation.
  ///
  /// In en, this message translates to:
  /// **'3–10 years'**
  String get coreHenryBandFrom3To10;

  /// Age band of a Henry (Oxford) equation.
  ///
  /// In en, this message translates to:
  /// **'10–18 years'**
  String get coreHenryBandFrom10To18;

  /// Age band of a Henry (Oxford) equation.
  ///
  /// In en, this message translates to:
  /// **'18–30 years'**
  String get coreHenryBandFrom18To30;

  /// Age band of a Henry (Oxford) equation.
  ///
  /// In en, this message translates to:
  /// **'30–60 years'**
  String get coreHenryBandFrom30To60;

  /// Age band of a Henry (Oxford) equation.
  ///
  /// In en, this message translates to:
  /// **'60+ years'**
  String get coreHenryBandFrom60;

  /// Fat level of a milk exchange.
  ///
  /// In en, this message translates to:
  /// **'skim'**
  String get coreMilkFatSkim;

  /// Fat level of a milk exchange.
  ///
  /// In en, this message translates to:
  /// **'low-fat'**
  String get coreMilkFatLowFat;

  /// Fat level of a milk exchange.
  ///
  /// In en, this message translates to:
  /// **'whole'**
  String get coreMilkFatWhole;

  /// Fat level of a meat/protein exchange.
  ///
  /// In en, this message translates to:
  /// **'very lean'**
  String get coreMeatFatVeryLean;

  /// Fat level of a meat/protein exchange.
  ///
  /// In en, this message translates to:
  /// **'lean'**
  String get coreMeatFatLean;

  /// Fat level of a meat/protein exchange.
  ///
  /// In en, this message translates to:
  /// **'medium-fat'**
  String get coreMeatFatMediumFat;

  /// Fat level of a meat/protein exchange.
  ///
  /// In en, this message translates to:
  /// **'high-fat'**
  String get coreMeatFatHighFat;

  /// Exchange (portion) group.
  ///
  /// In en, this message translates to:
  /// **'Milk'**
  String get coreExchangeGroupMilk;

  /// Exchange (portion) group.
  ///
  /// In en, this message translates to:
  /// **'Vegetables'**
  String get coreExchangeGroupVegetable;

  /// Exchange (portion) group.
  ///
  /// In en, this message translates to:
  /// **'Fruit'**
  String get coreExchangeGroupFruit;

  /// Exchange (portion) group.
  ///
  /// In en, this message translates to:
  /// **'Starch'**
  String get coreExchangeGroupStarch;

  /// Exchange (portion) group.
  ///
  /// In en, this message translates to:
  /// **'Protein'**
  String get coreExchangeGroupMeat;

  /// Exchange (portion) group.
  ///
  /// In en, this message translates to:
  /// **'Fat'**
  String get coreExchangeGroupFat;

  /// Exchanges of one group in a food, e.g. "2 Protein".
  ///
  /// In en, this message translates to:
  /// **'{count} {group}'**
  String coreExchangeAllocation(String count, String group);

  /// A food with no exchanges.
  ///
  /// In en, this message translates to:
  /// **'No exchanges'**
  String get coreExchangeNone;

  /// PDF colour theme.
  ///
  /// In en, this message translates to:
  /// **'Emerald'**
  String get corePdfThemeEmerald;

  /// PDF colour theme.
  ///
  /// In en, this message translates to:
  /// **'Ocean'**
  String get corePdfThemeOcean;

  /// PDF colour theme.
  ///
  /// In en, this message translates to:
  /// **'Sunset'**
  String get corePdfThemeSunset;

  /// PDF colour theme.
  ///
  /// In en, this message translates to:
  /// **'Orchid'**
  String get corePdfThemeOrchid;

  /// PDF colour theme.
  ///
  /// In en, this message translates to:
  /// **'Rose'**
  String get corePdfThemeRose;

  /// PDF colour theme.
  ///
  /// In en, this message translates to:
  /// **'Gold'**
  String get corePdfThemeGold;

  /// PDF colour theme.
  ///
  /// In en, this message translates to:
  /// **'Sand'**
  String get corePdfThemeSand;

  /// PDF colour theme.
  ///
  /// In en, this message translates to:
  /// **'Charcoal'**
  String get corePdfThemeCharcoal;

  /// Pages in a PDF.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 page} other{{count} pages}}'**
  String corePageCount(int count);

  /// Why a plan PDF could not be made.
  ///
  /// In en, this message translates to:
  /// **'Could not reach the PDF service. Check the connection, then try again.'**
  String get corePdfExportNetwork;

  /// Why a plan PDF could not be made.
  ///
  /// In en, this message translates to:
  /// **'The PDF service took too long to answer. Try again in a moment.'**
  String get corePdfExportTimeout;

  /// Why a plan PDF could not be made.
  ///
  /// In en, this message translates to:
  /// **'This plan does not exist, or is no longer available to this account.'**
  String get corePdfExportNotFound;

  /// Why a plan PDF could not be made.
  ///
  /// In en, this message translates to:
  /// **'Your session has ended. Sign in again, then try again.'**
  String get corePdfExportNotSignedIn;

  /// Why a plan PDF could not be made.
  ///
  /// In en, this message translates to:
  /// **'This account is not allowed to create a PDF for this plan.'**
  String get corePdfExportForbidden;

  /// Why a plan PDF could not be made.
  ///
  /// In en, this message translates to:
  /// **'The PDF service is not available right now. Try again in a moment.'**
  String get corePdfExportServiceUnavailable;

  /// Why a plan PDF could not be made.
  ///
  /// In en, this message translates to:
  /// **'Could not create the PDF. The plan is saved and unaffected.'**
  String get corePdfExportUnknown;

  /// Why a plan PDF could not be shared.
  ///
  /// In en, this message translates to:
  /// **'Sharing files is not available on this device.'**
  String get corePdfShareUnsupported;

  /// Why a plan PDF could not be shared.
  ///
  /// In en, this message translates to:
  /// **'Could not prepare a copy of the file on this device. Check the free space, then try again.'**
  String get corePdfShareStorage;

  /// Why a plan PDF could not be shared.
  ///
  /// In en, this message translates to:
  /// **'Could not open the share sheet on this device. Try again.'**
  String get corePdfShareUnavailable;

  /// Calculator shown working: unit after an exchange count.
  ///
  /// In en, this message translates to:
  /// **'exchanges'**
  String get coreCalcUnitExchange;

  /// Calculator shown working: megajoules a day.
  ///
  /// In en, this message translates to:
  /// **'MJ/day'**
  String get coreCalcUnitMjPerDay;

  /// Calculator shown working: BMI unit.
  ///
  /// In en, this message translates to:
  /// **'kg/m²'**
  String get coreCalcUnitBmi;

  /// Calculator shown working: a percentage inside an expression.
  ///
  /// In en, this message translates to:
  /// **'{value}%'**
  String coreCalcPercent(String value);

  /// Calculator shown working: step label.
  ///
  /// In en, this message translates to:
  /// **'Body mass index (BMI)'**
  String get coreCalcBmiLabel;

  /// Calculator shown working: name of the resting figure.
  ///
  /// In en, this message translates to:
  /// **'BMR — Mifflin-St Jeor'**
  String get coreCalcMifflinResting;

  /// Calculator shown working: how the total was reached.
  ///
  /// In en, this message translates to:
  /// **'Mifflin-St Jeor × {factor} ({activity})'**
  String coreCalcMifflinBasis(String factor, String activity);

  /// Calculator shown working: step label.
  ///
  /// In en, this message translates to:
  /// **'Basal metabolic rate (BMR)'**
  String get coreCalcBmrLabel;

  /// Calculator shown working: note; term is a signed number like "+ 5".
  ///
  /// In en, this message translates to:
  /// **'Sex term {term} kcal ({sex}) — the two forms differ by 166 kcal'**
  String coreCalcMifflinSexNote(String term, String sex);

  /// Calculator shown working: step label.
  ///
  /// In en, this message translates to:
  /// **'Maintenance calories (TDEE)'**
  String get coreCalcTdeeLabel;

  /// Calculator shown working: note.
  ///
  /// In en, this message translates to:
  /// **'Activity factor: {activity}'**
  String coreCalcActivityFactorNote(String activity);

  /// Calculator shown working: how the total was reached.
  ///
  /// In en, this message translates to:
  /// **'Under 3: no American equation — Henry used'**
  String get coreCalcUnder3Basis;

  /// Calculator shown working: step label.
  ///
  /// In en, this message translates to:
  /// **'Choice of equation'**
  String get coreCalcEquationChoice;

  /// Calculator shown working: the condition that chose the equation.
  ///
  /// In en, this message translates to:
  /// **'Age < 3 years'**
  String get coreCalcUnder3Expression;

  /// Calculator shown working: note.
  ///
  /// In en, this message translates to:
  /// **'Mifflin was fitted on ages 19–78, so a child under three is outside its range. Henry was fitted on 0–3.'**
  String get coreCalcUnder3Note;

  /// Calculator shown working: name of the resting figure.
  ///
  /// In en, this message translates to:
  /// **'BMR — Henry {band}'**
  String coreCalcHenryResting(String band);

  /// Calculator shown working: how the total was reached.
  ///
  /// In en, this message translates to:
  /// **'Henry {band} × {factor}'**
  String coreCalcHenryBasis(String band, String factor);

  /// Calculator shown working: step label.
  ///
  /// In en, this message translates to:
  /// **'BMR in megajoules'**
  String get coreCalcHenryMjLabel;

  /// Calculator shown working: note.
  ///
  /// In en, this message translates to:
  /// **'This equation takes height in metres, not centimetres'**
  String get coreCalcHenryHeightNote;

  /// Calculator shown working: source.
  ///
  /// In en, this message translates to:
  /// **'Henry 2005 — Table 15 · {band} · {sex}'**
  String coreCalcHenrySource(String band, String sex);

  /// Calculator shown working: step label.
  ///
  /// In en, this message translates to:
  /// **'Conversion to kcal'**
  String get coreCalcToKcalLabel;

  /// Calculator shown working: note.
  ///
  /// In en, this message translates to:
  /// **'The coefficients are stored in megajoules, not kcal: the original paper\'s kcal column has a misprint (males 3–10). 1 kcal = 4.184 kJ by definition.'**
  String get coreCalcHenryKcalNote;

  /// Calculator shown working: step label.
  ///
  /// In en, this message translates to:
  /// **'Maintenance calories'**
  String get coreCalcMaintenanceLabel;

  /// Calculator shown working: how the total was reached.
  ///
  /// In en, this message translates to:
  /// **'IOM EER — {activity} (PA ×{pa}) + growth energy'**
  String coreCalcEerBasis(String activity, String pa);

  /// Calculator shown working: step label.
  ///
  /// In en, this message translates to:
  /// **'Age term'**
  String get coreCalcEerAgeTermLabel;

  /// Calculator shown working: source of the child equation.
  ///
  /// In en, this message translates to:
  /// **'IOM DRI 2002/2005 — boys 3–8 years'**
  String get coreCalcEerSourceBoysYounger;

  /// Calculator shown working: source of the child equation.
  ///
  /// In en, this message translates to:
  /// **'IOM DRI 2002/2005 — boys 9–18 years'**
  String get coreCalcEerSourceBoysOlder;

  /// Calculator shown working: source of the child equation.
  ///
  /// In en, this message translates to:
  /// **'IOM DRI 2002/2005 — girls 3–8 years'**
  String get coreCalcEerSourceGirlsYounger;

  /// Calculator shown working: source of the child equation.
  ///
  /// In en, this message translates to:
  /// **'IOM DRI 2002/2005 — girls 9–18 years'**
  String get coreCalcEerSourceGirlsOlder;

  /// Calculator shown working: step label.
  ///
  /// In en, this message translates to:
  /// **'Weight and height term'**
  String get coreCalcEerBodyTermLabel;

  /// Calculator shown working: note.
  ///
  /// In en, this message translates to:
  /// **'Height in metres'**
  String get coreCalcHeightInMetresNote;

  /// Calculator shown working: step label.
  ///
  /// In en, this message translates to:
  /// **'Times the activity coefficient (PA)'**
  String get coreCalcEerPaLabel;

  /// Calculator shown working: note.
  ///
  /// In en, this message translates to:
  /// **'PA multiplies this term only, not the whole equation — and it differs between boys and girls, so sex alone is not enough.'**
  String get coreCalcEerPaNote;

  /// Calculator shown working: step label.
  ///
  /// In en, this message translates to:
  /// **'Growth energy'**
  String get coreCalcGrowthLabel;

  /// Calculator shown working: note.
  ///
  /// In en, this message translates to:
  /// **'+20 at ages 3–8 and +25 at ages 9–18'**
  String get coreCalcGrowthNote;

  /// Calculator shown working: step label.
  ///
  /// In en, this message translates to:
  /// **'Total energy (EER)'**
  String get coreCalcEerTotalLabel;

  /// Calculator shown working: note.
  ///
  /// In en, this message translates to:
  /// **'EER is already a total — it includes activity and growth, so no further activity factor is applied.'**
  String get coreCalcEerTotalNote;

  /// Calculator shown working: source.
  ///
  /// In en, this message translates to:
  /// **'Atwater factors: protein and carbs 4 · fat 9 kcal/g'**
  String get coreCalcAtwaterSource;

  /// Calculator shown working: step label.
  ///
  /// In en, this message translates to:
  /// **'Starch portion unit'**
  String get coreCalcStarchUnitLabel;

  /// Calculator shown working: note.
  ///
  /// In en, this message translates to:
  /// **'One portion = carbs {carb} · protein {protein} · fat {fat} g. Protein and fat scale with the carbs, because a bigger portion is more of the same food.'**
  String coreCalcStarchUnitNote(String carb, String protein, String fat);

  /// Calculator shown working: source.
  ///
  /// In en, this message translates to:
  /// **'Derived from the published starch exchange (15 g carbs)'**
  String get coreCalcStarchUnitSource;

  /// Calculator shown working: step label.
  ///
  /// In en, this message translates to:
  /// **'Carbs from the groups you set'**
  String get coreCalcAnchorCarbLabel;

  /// Calculator shown working: note.
  ///
  /// In en, this message translates to:
  /// **'Milk · vegetables · fruit — the groups you set'**
  String get coreCalcAnchorCarbNote;

  /// Calculator shown working: step label.
  ///
  /// In en, this message translates to:
  /// **'Carbs left for starch'**
  String get coreCalcCarbLeftLabel;

  /// Calculator shown working: step label.
  ///
  /// In en, this message translates to:
  /// **'Starch exchanges'**
  String get coreCalcStarchCountLabel;

  /// Calculator shown working: step label.
  ///
  /// In en, this message translates to:
  /// **'Protein from the carb groups'**
  String get coreCalcCarbGroupProteinLabel;

  /// Calculator shown working: note.
  ///
  /// In en, this message translates to:
  /// **'Vegetables carry 2 g protein and starch 3 g per list exchange — leaving them out inflates the protein exchanges.'**
  String get coreCalcCarbGroupProteinNote;

  /// Calculator shown working: step label.
  ///
  /// In en, this message translates to:
  /// **'Protein left'**
  String get coreCalcProteinLeftLabel;

  /// Calculator shown working: step label.
  ///
  /// In en, this message translates to:
  /// **'Protein exchanges'**
  String get coreCalcMeatCountLabel;

  /// Calculator shown working: step label.
  ///
  /// In en, this message translates to:
  /// **'Fat from the groups above'**
  String get coreCalcOtherFatLabel;

  /// Calculator shown working: note; milk and meat are fat levels.
  ///
  /// In en, this message translates to:
  /// **'Milk: {milk} · protein: {meat} — changing either changes the fat exchanges left.'**
  String coreCalcOtherFatNote(String milk, String meat);

  /// Calculator shown working: step label.
  ///
  /// In en, this message translates to:
  /// **'Fat left'**
  String get coreCalcFatLeftLabel;

  /// Calculator shown working: step label.
  ///
  /// In en, this message translates to:
  /// **'Fat exchanges'**
  String get coreCalcFatCountLabel;

  /// Calculator shown working: step label.
  ///
  /// In en, this message translates to:
  /// **'What these exchanges actually deliver'**
  String get coreCalcAchievedLabel;

  /// Calculator shown working: grams per macro.
  ///
  /// In en, this message translates to:
  /// **'Carbs {carb} · protein {protein} · fat {fat}'**
  String coreCalcAchievedExpression(String carb, String protein, String fat);

  /// Calculator shown working: note; values are signed.
  ///
  /// In en, this message translates to:
  /// **'Difference from the target: carbs {carb} · protein {protein} · fat {fat} g. Rounding cannot hit the target exactly; this is the real difference.'**
  String coreCalcAchievedNote(String carb, String protein, String fat);

  /// Calculator shown working: note.
  ///
  /// In en, this message translates to:
  /// **'The result was negative ({value}), so it was held at zero — the groups above used up the target.'**
  String coreCalcClampedNote(String value);

  /// Calculator shown working: note.
  ///
  /// In en, this message translates to:
  /// **'The exact value {exact} was rounded to the nearest {step}'**
  String coreCalcRoundedNote(String exact, String step);

  /// A count with its noun, agreeing in number.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 day} other{{count} days}}'**
  String countDays(int count);

  /// A count with its noun, agreeing in number.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No plans} =1{1 plan} other{{count} plans}}'**
  String countPlans(int count);

  /// A count with its noun, agreeing in number.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No meals} =1{1 meal} other{{count} meals}}'**
  String countMeals(int count);

  /// A count with its noun, agreeing in number.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No patients} =1{1 patient} other{{count} patients}}'**
  String countPatients(int count);

  /// A count with its noun, agreeing in number.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No items} =1{1 item} other{{count} items}}'**
  String countItems(int count);

  /// A date without the year, e.g. 4 November.
  ///
  /// In en, this message translates to:
  /// **'{day} {month}'**
  String dateDayMonth(int day, String month);

  /// A full date, e.g. 4 November 2026.
  ///
  /// In en, this message translates to:
  /// **'{day} {month} {year}'**
  String dateDayMonthYear(int day, String month, int year);

  /// Home greeting before noon.
  ///
  /// In en, this message translates to:
  /// **'Good morning'**
  String get greetingMorning;

  /// Home greeting from noon to 6 pm.
  ///
  /// In en, this message translates to:
  /// **'Good afternoon'**
  String get greetingAfternoon;

  /// Home greeting after 6 pm.
  ///
  /// In en, this message translates to:
  /// **'Good evening'**
  String get greetingEvening;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['ar', 'en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar':
      return AppLocalizationsAr();
    case 'en':
      return AppLocalizationsEn();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
