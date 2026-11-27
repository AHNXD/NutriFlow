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

  /// The app's name, read by screen readers for the NutriFlow logo. Arabic: the name written in Arabic letters, as in the logo.
  ///
  /// In en, this message translates to:
  /// **'NutriFlow'**
  String get brandName;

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

  /// Admin call failed: the email is taken.
  ///
  /// In en, this message translates to:
  /// **'This email is already registered to another account.'**
  String get adminErrorEmailTaken;

  /// Admin call failed: package in use.
  ///
  /// In en, this message translates to:
  /// **'This package has been used in subscriptions, so it cannot be deleted. Deactivate it instead.'**
  String get adminErrorPackageInUse;

  /// Admin call failed: package was deactivated.
  ///
  /// In en, this message translates to:
  /// **'This package is no longer active. Choose another one.'**
  String get adminErrorPackageInactive;

  /// Admin call failed: account not found.
  ///
  /// In en, this message translates to:
  /// **'Account not found.'**
  String get adminErrorNotFound;

  /// Admin call failed: invalid request.
  ///
  /// In en, this message translates to:
  /// **'The server rejected some of the data. Check the fields, then try again.'**
  String get adminErrorInvalidRequest;

  /// Admin call failed: rate limited.
  ///
  /// In en, this message translates to:
  /// **'Too many attempts in a short time. Wait a minute, then try again.'**
  String get adminErrorRateLimited;

  /// Admin call failed: not an admin.
  ///
  /// In en, this message translates to:
  /// **'Only an administrator can do this.'**
  String get adminErrorForbidden;

  /// Admin call failed: timeout.
  ///
  /// In en, this message translates to:
  /// **'The server took too long to answer. Try again.'**
  String get adminErrorTimeout;

  /// Admin call failed for an unknown reason.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong on the server. Saved data was not affected.'**
  String get adminErrorUnknown;

  /// Snackbar: an action worked but the list reload failed.
  ///
  /// In en, this message translates to:
  /// **'Could not refresh the list; pull it down to refresh.'**
  String get adminListReloadFailed;

  /// Snackbar: {done} is the success sentence of an action; the list reload after it failed.
  ///
  /// In en, this message translates to:
  /// **'{done} Could not refresh the list; pull it down to refresh.'**
  String adminDoneListStale(String done);

  /// Admin tab.
  ///
  /// In en, this message translates to:
  /// **'Overview'**
  String get adminTabOverview;

  /// Admin tab / page title.
  ///
  /// In en, this message translates to:
  /// **'Dietitians'**
  String get adminTabDietitians;

  /// Admin tab / page title.
  ///
  /// In en, this message translates to:
  /// **'Packages'**
  String get adminTabPackages;

  /// Admin tab / page title: foods every dietitian can see.
  ///
  /// In en, this message translates to:
  /// **'Shared foods'**
  String get adminTabSharedFoods;

  /// Admin tab / page title: the app-wide settings (support contact, language, appearance).
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get adminTabSettings;

  /// Admin bottom bar on phones: short label of the Overview tab (five tabs share the width; the page title stays 'Overview').
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get adminBarOverview;

  /// Admin bottom bar on phones: short label of the Shared foods tab (the page title stays 'Shared foods').
  ///
  /// In en, this message translates to:
  /// **'Foods'**
  String get adminBarFoods;

  /// Section header on the admin settings page: the contact printed on every exported PDF.
  ///
  /// In en, this message translates to:
  /// **'Support contact'**
  String get adminSettingsSupportSection;

  /// Help line under the support contact header on the admin settings page.
  ///
  /// In en, this message translates to:
  /// **'Printed in the footer of every exported PDF, next to the app\'s logo and name. Leave the number empty to print only the logo and name.'**
  String get adminSettingsSupportLead;

  /// Label of the support phone field on the admin settings page.
  ///
  /// In en, this message translates to:
  /// **'Support phone number'**
  String get adminSettingsPhoneLabel;

  /// Label of the support email field on the admin settings page.
  ///
  /// In en, this message translates to:
  /// **'Support email (optional)'**
  String get adminSettingsEmailLabel;

  /// Label of the website field on the admin settings page.
  ///
  /// In en, this message translates to:
  /// **'Website (optional)'**
  String get adminSettingsWebsiteLabel;

  /// Helper under the website field on the admin settings page.
  ///
  /// In en, this message translates to:
  /// **'Starts with http:// or https://'**
  String get adminSettingsWebsiteHelper;

  /// Validation message: the support phone has characters the database does not accept, or is too short or long.
  ///
  /// In en, this message translates to:
  /// **'Use 3 to 40 characters, at least 3 of them digits: digits, spaces and + ( ) - . only.'**
  String get adminSettingsPhoneInvalid;

  /// Validation message: the support email is not an email address.
  ///
  /// In en, this message translates to:
  /// **'Enter an email such as support@example.com.'**
  String get adminSettingsEmailInvalid;

  /// Validation message: the website does not start with http:// or https://, or has spaces.
  ///
  /// In en, this message translates to:
  /// **'Enter a full address that starts with http:// or https://, without spaces.'**
  String get adminSettingsWebsiteInvalid;

  /// Validation message: the support email or website is longer than the PDF footer allows.
  ///
  /// In en, this message translates to:
  /// **'Use at most {max, plural, =1{1 character} other{{max} characters}}.'**
  String adminSettingsTooLong(int max);

  /// Snackbar after the admin saves the app settings.
  ///
  /// In en, this message translates to:
  /// **'Settings saved.'**
  String get adminSettingsSaved;

  /// Error title when the app settings could not be loaded.
  ///
  /// In en, this message translates to:
  /// **'Could not load the app settings'**
  String get adminSettingsLoadFailed;

  /// Dietitian's standing: subscription running, days left.
  ///
  /// In en, this message translates to:
  /// **'Active · {days, plural, =1{1 day} other{{days} days}} left'**
  String adminStandingActive(int days);

  /// Dietitian's standing: subscription ending soon.
  ///
  /// In en, this message translates to:
  /// **'Ends in {days, plural, =1{1 day} other{{days} days}}'**
  String adminStandingExpiring(int days);

  /// Dietitian's standing / filter: subscription ended.
  ///
  /// In en, this message translates to:
  /// **'Expired'**
  String get adminStandingExpired;

  /// Dietitian's standing: subscription ended on a date.
  ///
  /// In en, this message translates to:
  /// **'Expired {date}'**
  String adminStandingExpiredOn(String date);

  /// Dietitian's standing / filter: never subscribed.
  ///
  /// In en, this message translates to:
  /// **'No subscription'**
  String get adminStandingNone;

  /// Dietitian's standing / filter: account disabled.
  ///
  /// In en, this message translates to:
  /// **'Disabled'**
  String get adminStandingDisabled;

  /// Filter chip: running subscriptions.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get adminFilterActive;

  /// Filter chip: subscriptions ending soon.
  ///
  /// In en, this message translates to:
  /// **'Ending soon'**
  String get adminFilterExpiring;

  /// Button: create a dietitian account.
  ///
  /// In en, this message translates to:
  /// **'New'**
  String get adminNewShort;

  /// Search field hint.
  ///
  /// In en, this message translates to:
  /// **'Search by name or email'**
  String get adminDietitianSearchHint;

  /// Error title.
  ///
  /// In en, this message translates to:
  /// **'Could not load the dietitians'**
  String get adminDietitiansLoadFailed;

  /// Empty list.
  ///
  /// In en, this message translates to:
  /// **'No dietitians yet.'**
  String get adminDietitiansEmpty;

  /// Empty-list action.
  ///
  /// In en, this message translates to:
  /// **'Create the first account'**
  String get adminDietitiansCreateFirst;

  /// Empty filtered list.
  ///
  /// In en, this message translates to:
  /// **'No one in this group.'**
  String get adminDietitiansEmptyFilter;

  /// Empty search result.
  ///
  /// In en, this message translates to:
  /// **'No results for “{query}”.'**
  String adminNoResults(String query);

  /// Empty detail pane.
  ///
  /// In en, this message translates to:
  /// **'Choose a dietitian to see their account and subscriptions.'**
  String get adminPickDietitian;

  /// Confirm dialog title.
  ///
  /// In en, this message translates to:
  /// **'Reset the password?'**
  String get adminResetPasswordTitle;

  /// Confirm dialog body.
  ///
  /// In en, this message translates to:
  /// **'{name}\'s current password stops working at once. They sign in with a new temporary password, shown to you only once.'**
  String adminResetPasswordBody(String name);

  /// Confirm dialog button.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get adminResetPasswordConfirm;

  /// Button.
  ///
  /// In en, this message translates to:
  /// **'Reset password'**
  String get adminResetPasswordAction;

  /// Confirm dialog title.
  ///
  /// In en, this message translates to:
  /// **'Disable {name}\'s account?'**
  String adminDisableTitle(String name);

  /// Confirm dialog body.
  ///
  /// In en, this message translates to:
  /// **'They are signed out on every device and cannot sign in until you re-enable the account. Their data and subscription stay as they are.'**
  String get adminDisableBody;

  /// Button / confirm.
  ///
  /// In en, this message translates to:
  /// **'Disable account'**
  String get adminDisableAction;

  /// Snackbar.
  ///
  /// In en, this message translates to:
  /// **'Account disabled.'**
  String get adminDisabled;

  /// Snackbar.
  ///
  /// In en, this message translates to:
  /// **'Account re-enabled.'**
  String get adminEnabled;

  /// Button.
  ///
  /// In en, this message translates to:
  /// **'Re-enable'**
  String get adminEnableAction;

  /// Snackbar after activating a subscription.
  ///
  /// In en, this message translates to:
  /// **'Active until {date}.'**
  String adminActivatedUntil(String date);

  /// Note in the dietitian detail.
  ///
  /// In en, this message translates to:
  /// **'Has not changed the temporary password yet.'**
  String get adminMustChangePassword;

  /// Button.
  ///
  /// In en, this message translates to:
  /// **'Renew'**
  String get adminRenew;

  /// Button / sheet title.
  ///
  /// In en, this message translates to:
  /// **'Activate a subscription'**
  String get adminActivate;

  /// Section header.
  ///
  /// In en, this message translates to:
  /// **'Subscription history'**
  String get adminHistorySection;

  /// Error title.
  ///
  /// In en, this message translates to:
  /// **'Could not load the history'**
  String get adminHistoryLoadFailed;

  /// Empty history.
  ///
  /// In en, this message translates to:
  /// **'No subscriptions yet.'**
  String get adminHistoryEmpty;

  /// Subscription period in progress.
  ///
  /// In en, this message translates to:
  /// **'Running'**
  String get adminPeriodRunning;

  /// Subscription period not started yet.
  ///
  /// In en, this message translates to:
  /// **'Upcoming'**
  String get adminPeriodUpcoming;

  /// Sheet title.
  ///
  /// In en, this message translates to:
  /// **'New dietitian'**
  String get adminNewDietitianTitle;

  /// Sheet subtitle.
  ///
  /// In en, this message translates to:
  /// **'They get their email and a temporary password from you, and change it at first sign-in.'**
  String get adminNewDietitianLead;

  /// Button.
  ///
  /// In en, this message translates to:
  /// **'Create account'**
  String get adminCreateAccount;

  /// Field label.
  ///
  /// In en, this message translates to:
  /// **'Full name'**
  String get adminFullName;

  /// Validator.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid phone number.'**
  String get adminPhoneInvalid;

  /// Sheet title.
  ///
  /// In en, this message translates to:
  /// **'Temporary password'**
  String get adminTempPasswordTitle;

  /// Sheet subtitle.
  ///
  /// In en, this message translates to:
  /// **'Shown only once. Copy it and give it to {name}; they will be asked to change it at first sign-in.'**
  String adminTempPasswordLead(String name);

  /// Button closing the temporary-password sheet.
  ///
  /// In en, this message translates to:
  /// **'Done, I\'ve handed it over'**
  String get adminTempPasswordDone;

  /// Button after copying the password.
  ///
  /// In en, this message translates to:
  /// **'Copied'**
  String get adminCopied;

  /// Button after the clipboard refused.
  ///
  /// In en, this message translates to:
  /// **'Could not copy; copy it by hand'**
  String get adminCopyFailed;

  /// Button.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get adminCopy;

  /// Snackbar.
  ///
  /// In en, this message translates to:
  /// **'{name}\'s subscription is active until {date}.'**
  String adminSubscriptionActivated(String name, String date);

  /// Sheet title.
  ///
  /// In en, this message translates to:
  /// **'Renew subscription'**
  String get adminRenewTitle;

  /// Sheet subtitle.
  ///
  /// In en, this message translates to:
  /// **'Extends from the end of the current subscription ({date}), so no day is lost.'**
  String adminRenewLead(String date);

  /// Sheet subtitle.
  ///
  /// In en, this message translates to:
  /// **'Starts today.'**
  String get adminActivateLead;

  /// Disabled button until a package is chosen.
  ///
  /// In en, this message translates to:
  /// **'Choose a package'**
  String get adminChoosePackage;

  /// Button.
  ///
  /// In en, this message translates to:
  /// **'Activate until {date}'**
  String adminActivateUntil(String date);

  /// Error title.
  ///
  /// In en, this message translates to:
  /// **'Could not load the packages'**
  String get adminPackagesLoadFailed;

  /// Empty package picker.
  ///
  /// In en, this message translates to:
  /// **'No active packages. Create one under “Packages” first.'**
  String get adminNoActivePackages;

  /// Screen-reader state of the chosen package.
  ///
  /// In en, this message translates to:
  /// **'selected'**
  String get adminSelected;

  /// Button / sheet title.
  ///
  /// In en, this message translates to:
  /// **'New package'**
  String get adminNewPackage;

  /// Empty list.
  ///
  /// In en, this message translates to:
  /// **'No packages yet.'**
  String get adminPackagesEmpty;

  /// Empty-list action.
  ///
  /// In en, this message translates to:
  /// **'Create the first package'**
  String get adminPackagesCreateFirst;

  /// Package unlocks every feature.
  ///
  /// In en, this message translates to:
  /// **'All features'**
  String get adminPackageAllFeatures;

  /// Package is deactivated.
  ///
  /// In en, this message translates to:
  /// **'Inactive'**
  String get adminPackageInactive;

  /// Confirm dialog title.
  ///
  /// In en, this message translates to:
  /// **'Delete “{name}”?'**
  String adminDeletePackageTitle(String name);

  /// Confirm dialog body.
  ///
  /// In en, this message translates to:
  /// **'The package is deleted for good. If it was used in a subscription it will not be deleted; deactivate it instead.'**
  String get adminDeletePackageBody;

  /// Confirm button.
  ///
  /// In en, this message translates to:
  /// **'Delete package'**
  String get adminDeletePackage;

  /// Sheet title.
  ///
  /// In en, this message translates to:
  /// **'Edit package'**
  String get adminEditPackage;

  /// Sheet subtitle.
  ///
  /// In en, this message translates to:
  /// **'Every package unlocks all of the app\'s features.'**
  String get adminPackageLead;

  /// Button.
  ///
  /// In en, this message translates to:
  /// **'Create package'**
  String get adminCreatePackage;

  /// Field label.
  ///
  /// In en, this message translates to:
  /// **'Duration'**
  String get adminPackageDuration;

  /// Suffix after the duration field.
  ///
  /// In en, this message translates to:
  /// **'days'**
  String get adminPackageDays;

  /// Field label.
  ///
  /// In en, this message translates to:
  /// **'Price'**
  String get adminPackagePrice;

  /// Validator.
  ///
  /// In en, this message translates to:
  /// **'The price is too high (it must be under 100000000).'**
  String get adminPackagePriceTooHigh;

  /// Field label.
  ///
  /// In en, this message translates to:
  /// **'Currency'**
  String get adminPackageCurrency;

  /// Switch: the package is offered.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get adminPackageActive;

  /// Switch subtitle.
  ///
  /// In en, this message translates to:
  /// **'Inactive packages are not offered when activating a subscription, and stay in the history of whoever bought them.'**
  String get adminPackageActiveHint;

  /// Error title.
  ///
  /// In en, this message translates to:
  /// **'Could not load the overview'**
  String get adminOverviewLoadFailed;

  /// Overview figure label.
  ///
  /// In en, this message translates to:
  /// **'Active subscriptions'**
  String get adminFigureActive;

  /// Overview figure label.
  ///
  /// In en, this message translates to:
  /// **'Ending within 7 days'**
  String get adminFigureExpiring;

  /// Section header.
  ///
  /// In en, this message translates to:
  /// **'Other accounts'**
  String get adminOtherAccounts;

  /// Overview row.
  ///
  /// In en, this message translates to:
  /// **'No subscription yet'**
  String get adminNoSubscriptionYet;

  /// Overview row: disabled accounts.
  ///
  /// In en, this message translates to:
  /// **'Disabled'**
  String get adminDisabledAccounts;

  /// Screen-reader label of an overview figure.
  ///
  /// In en, this message translates to:
  /// **'{label}: {value}'**
  String adminFigureSemantics(String label, int value);

  /// Snackbar.
  ///
  /// In en, this message translates to:
  /// **'“{name}” is visible again.'**
  String adminFoodShown(String name);

  /// Snackbar.
  ///
  /// In en, this message translates to:
  /// **'“{name}” is hidden.'**
  String adminFoodHidden(String name);

  /// Confirm dialog title.
  ///
  /// In en, this message translates to:
  /// **'Delete “{name}” for good?'**
  String adminDeleteFoodTitle(String name);

  /// Confirm dialog body.
  ///
  /// In en, this message translates to:
  /// **'It is removed from {owner}\'s food bank and from shared search. Plans that used it keep their own copy.'**
  String adminDeleteFoodBody(String owner);

  /// Confirm dialog body when the owner is unknown.
  ///
  /// In en, this message translates to:
  /// **'It is removed from its owner\'s food bank and from shared search. Plans that used it keep their own copy.'**
  String get adminDeleteFoodBodyNoOwner;

  /// Confirm button.
  ///
  /// In en, this message translates to:
  /// **'Delete food'**
  String get adminDeleteFood;

  /// Snackbar.
  ///
  /// In en, this message translates to:
  /// **'“{name}” deleted.'**
  String adminFoodDeleted(String name);

  /// Search field hint.
  ///
  /// In en, this message translates to:
  /// **'Search by food name'**
  String get adminFoodSearchHint;

  /// Error title.
  ///
  /// In en, this message translates to:
  /// **'Could not load the foods'**
  String get adminFoodsLoadFailed;

  /// Empty list.
  ///
  /// In en, this message translates to:
  /// **'No shared foods yet.'**
  String get adminFoodsEmpty;

  /// Tag on a hidden food.
  ///
  /// In en, this message translates to:
  /// **'Hidden'**
  String get adminFoodHiddenTag;

  /// Tooltip: un-hide a food.
  ///
  /// In en, this message translates to:
  /// **'Show'**
  String get adminShowFood;

  /// Tooltip: hide a food.
  ///
  /// In en, this message translates to:
  /// **'Hide'**
  String get adminHideFood;

  /// Snackbar when tel: cannot open.
  ///
  /// In en, this message translates to:
  /// **'Could not open the phone app. Number: {phone}'**
  String authCallFailed(String phone);

  /// Snackbar when mailto: cannot open.
  ///
  /// In en, this message translates to:
  /// **'Could not open the email app. Address: {email}'**
  String authEmailFailed(String email);

  /// Calculator screen title.
  ///
  /// In en, this message translates to:
  /// **'Quick calculation'**
  String get calculatorTitle;

  /// Under the title when opened from a patient.
  ///
  /// In en, this message translates to:
  /// **'For {name}'**
  String calculatorForPatient(String name);

  /// Semantics label of the method switch.
  ///
  /// In en, this message translates to:
  /// **'Calculation method'**
  String get calculatorMethodLabel;

  /// Method segment.
  ///
  /// In en, this message translates to:
  /// **'American reference · IOM'**
  String get calculatorMethodAmerican;

  /// Method segment.
  ///
  /// In en, this message translates to:
  /// **'British reference · SACN'**
  String get calculatorMethodBritish;

  /// Under the method switch: the method's citation and its starch exchange size.
  ///
  /// In en, this message translates to:
  /// **'{source} · carb exchange {grams} g'**
  String calculatorMethodCaption(String source, int grams);

  /// Section header.
  ///
  /// In en, this message translates to:
  /// **'Macros'**
  String get calculatorMacrosHeader;

  /// Section header.
  ///
  /// In en, this message translates to:
  /// **'Daily exchanges'**
  String get calculatorExchangesHeader;

  /// Exchanges section before body inputs exist.
  ///
  /// In en, this message translates to:
  /// **'The exchanges appear once age, height and weight are entered.'**
  String get calculatorExchangesNeedBody;

  /// Exchanges section when the target is zero.
  ///
  /// In en, this message translates to:
  /// **'Enter a calorie target above zero.'**
  String get calculatorExchangesNeedTarget;

  /// Exchanges section when the macro split is invalid.
  ///
  /// In en, this message translates to:
  /// **'Fix the macro split so it adds up to 100%.'**
  String get calculatorExchangesNeedSplit;

  /// Section header.
  ///
  /// In en, this message translates to:
  /// **'Both methods compared'**
  String get calculatorCompareHeader;

  /// Button that reveals every calculation step.
  ///
  /// In en, this message translates to:
  /// **'Show the working'**
  String get calculatorShowWorking;

  /// Button that hides the calculation steps.
  ///
  /// In en, this message translates to:
  /// **'Hide the working'**
  String get calculatorHideWorking;

  /// Why the targets cannot be used in a plan.
  ///
  /// In en, this message translates to:
  /// **'The calorie target must be between {min} and {max} to be saved in a plan.'**
  String calculatorKcalOutOfRange(int min, int max);

  /// Why the targets cannot be used in a plan.
  ///
  /// In en, this message translates to:
  /// **'Each macro must be at most {max} g a day to be saved in a plan.'**
  String calculatorMacroTooHigh(int max);

  /// Unit after the age stepper.
  ///
  /// In en, this message translates to:
  /// **'years'**
  String get calculatorYearsUnit;

  /// Note under the body inputs for a child, British method.
  ///
  /// In en, this message translates to:
  /// **'Child: the Henry equation for the matching age band.'**
  String get calculatorChildBritish;

  /// Note under the body inputs for a child aged 3–18, American method.
  ///
  /// In en, this message translates to:
  /// **'Child: the IOM EER equation, which gives total energy directly (activity and growth included).'**
  String get calculatorChildIom;

  /// Note under the body inputs for a child under three, American method.
  ///
  /// In en, this message translates to:
  /// **'Under 3: there is no American equation using weight and height, so Henry is used.'**
  String get calculatorChildUnder3;

  /// Label above the child activity scale.
  ///
  /// In en, this message translates to:
  /// **'Activity level (PA coefficient)'**
  String get calculatorActivityChildTitle;

  /// Semantics label of the child activity scale.
  ///
  /// In en, this message translates to:
  /// **'Child\'s activity level'**
  String get calculatorActivityChildSemantic;

  /// Label above the adult activity scale.
  ///
  /// In en, this message translates to:
  /// **'Activity level'**
  String get calculatorActivityTitle;

  /// Button that switches the goal to a typed calorie target.
  ///
  /// In en, this message translates to:
  /// **'Enter a custom number'**
  String get calculatorCustomTargetEnter;

  /// The same button once a custom target is in use.
  ///
  /// In en, this message translates to:
  /// **'Custom number'**
  String get calculatorCustomTarget;

  /// Stepper label for the typed calorie target.
  ///
  /// In en, this message translates to:
  /// **'Calorie target'**
  String get calculatorTargetKcal;

  /// Below the goal: the daily deficit and the expected weekly weight change.
  ///
  /// In en, this message translates to:
  /// **'Deficit of {kcal} kcal a day ≈ {kg} kg a week (estimate)'**
  String calculatorDeficitLine(int kcal, String kg);

  /// Below the goal: the daily surplus and the expected weekly weight change.
  ///
  /// In en, this message translates to:
  /// **'Surplus of {kcal} kcal a day ≈ {kg} kg a week (estimate)'**
  String calculatorSurplusLine(int kcal, String kg);

  /// Stepper label: milk exchanges.
  ///
  /// In en, this message translates to:
  /// **'Milk'**
  String get calculatorAnchorMilk;

  /// Stepper label: vegetable exchanges.
  ///
  /// In en, this message translates to:
  /// **'Vegetables'**
  String get calculatorAnchorVegetable;

  /// Stepper label: fruit exchanges.
  ///
  /// In en, this message translates to:
  /// **'Fruit'**
  String get calculatorAnchorFruit;

  /// Hint above the exchange inputs.
  ///
  /// In en, this message translates to:
  /// **'Set milk, vegetables and fruit; starch, protein and fat are worked out from what is left.'**
  String get calculatorAnchorsHint;

  /// Label above the milk fat chips.
  ///
  /// In en, this message translates to:
  /// **'Milk type'**
  String get calculatorMilkType;

  /// Label above the meat fat chips.
  ///
  /// In en, this message translates to:
  /// **'Protein type'**
  String get calculatorProteinType;

  /// Label above the starch exchange size chips.
  ///
  /// In en, this message translates to:
  /// **'Carb grams per starch exchange'**
  String get calculatorStarchPortionTitle;

  /// Chip: the method's own starch exchange size.
  ///
  /// In en, this message translates to:
  /// **'By method ({grams} g)'**
  String calculatorPortionByMethod(int grams);

  /// A gram amount.
  ///
  /// In en, this message translates to:
  /// **'{grams} g'**
  String calculatorGrams(int grams);

  /// Label under the maintenance calories figure.
  ///
  /// In en, this message translates to:
  /// **'Maintenance'**
  String get calculatorFigureMaintenance;

  /// Label under the resting energy figure when the equation has no name for it.
  ///
  /// In en, this message translates to:
  /// **'Basal metabolism'**
  String get calculatorFigureResting;

  /// Semantics label of the result ring before any input.
  ///
  /// In en, this message translates to:
  /// **'No result yet. Enter age, height and weight'**
  String get calculatorRingEmptySemantic;

  /// Semantics label of the result ring.
  ///
  /// In en, this message translates to:
  /// **'Calorie target {kcal} kcal a day. Protein {protein}%, carbs {carb}%, fat {fat}%'**
  String calculatorRingSemantic(
    int kcal,
    String protein,
    String carb,
    String fat,
  );

  /// Inside the result ring before any input.
  ///
  /// In en, this message translates to:
  /// **'Enter age, height and weight'**
  String get calculatorEnterBody;

  /// Under the BMI figure for a child.
  ///
  /// In en, this message translates to:
  /// **'* For children, BMI is read on growth charts, not adult bands'**
  String get calculatorChildBmiNote;

  /// Tooltip of the minus button of a macro percentage.
  ///
  /// In en, this message translates to:
  /// **'Decrease {macro}'**
  String calculatorDecrease(String macro);

  /// Tooltip of the plus button of a macro percentage.
  ///
  /// In en, this message translates to:
  /// **'Increase {macro}'**
  String calculatorIncrease(String macro);

  /// The macro percentages add up.
  ///
  /// In en, this message translates to:
  /// **'Total 100%'**
  String get calculatorSplitTotalOk;

  /// The macro percentages do not add up.
  ///
  /// In en, this message translates to:
  /// **'Total {total}% — must be 100%'**
  String calculatorSplitTotalBad(String total);

  /// Under an exchange count the dietitian set.
  ///
  /// In en, this message translates to:
  /// **'Set'**
  String get calculatorExchangeSet;

  /// Under an exchange count the calculator worked out.
  ///
  /// In en, this message translates to:
  /// **'Worked out'**
  String get calculatorExchangeComputed;

  /// Semantics label of an exchange tile; state is Set or Worked out.
  ///
  /// In en, this message translates to:
  /// **'{group}: {count} exchanges, {state}'**
  String calculatorExchangeTileSemantic(
    String group,
    String count,
    String state,
  );

  /// Semantics label of an exchange tile that overshoots the target.
  ///
  /// In en, this message translates to:
  /// **'{group}: {count} exchanges, {state}, over the target'**
  String calculatorExchangeTileSemanticOver(
    String group,
    String count,
    String state,
  );

  /// Under the exchange tiles: grams achieved and the signed difference from the target.
  ///
  /// In en, this message translates to:
  /// **'What they actually deliver: carbs {carb} g ({carbDelta}) · protein {protein} g ({proteinDelta}) · fat {fat} g ({fatDelta}). Rounding to half exchanges cannot hit the target exactly.'**
  String calculatorAchievedLine(
    int carb,
    String carbDelta,
    int protein,
    String proteinDelta,
    int fat,
    String fatDelta,
  );

  /// Under the exchange tiles: carbs in starch exchanges.
  ///
  /// In en, this message translates to:
  /// **'Carbs = {portions} exchanges ({grams} g each)'**
  String calculatorCarbPortions(String portions, String grams);

  /// Joins the last items of a short list of exchange groups.
  ///
  /// In en, this message translates to:
  /// **' and '**
  String get calculatorAndSeparator;

  /// Warning when the anchor groups leave nothing for the computed groups.
  ///
  /// In en, this message translates to:
  /// **'The set exchanges used up the target before {groups}. Lower milk, vegetables or fruit, or raise the calories.'**
  String calculatorOvershot(String groups);

  /// Under the method comparison.
  ///
  /// In en, this message translates to:
  /// **'The two methods are close ({kcal} kcal apart).'**
  String calculatorMethodsClose(int kcal);

  /// Under the method comparison.
  ///
  /// In en, this message translates to:
  /// **'The two methods are {kcal} kcal apart — use the one you usually work with.'**
  String calculatorMethodsApart(int kcal);

  /// Citation under a calculation step.
  ///
  /// In en, this message translates to:
  /// **'Source: {source}'**
  String calculatorSource(String source);

  /// Compact macro amount in the bottom bar.
  ///
  /// In en, this message translates to:
  /// **'{macro} {grams}g'**
  String calculatorMacroGramsCompact(String macro, int grams);

  /// Primary button: start a plan with these targets.
  ///
  /// In en, this message translates to:
  /// **'Use in a plan'**
  String get calculatorUseInPlan;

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

  /// PDF colour theme: the app's own green (the default).
  ///
  /// In en, this message translates to:
  /// **'Brand green'**
  String get corePdfThemeNutriflow;

  /// PDF colour theme: a warm brick red.
  ///
  /// In en, this message translates to:
  /// **'Terracotta'**
  String get corePdfThemeTerracotta;

  /// PDF colour theme: a deep golden brown.
  ///
  /// In en, this message translates to:
  /// **'Amber'**
  String get corePdfThemeAmber;

  /// PDF colour theme: a deep berry pink.
  ///
  /// In en, this message translates to:
  /// **'Berry'**
  String get corePdfThemeBerry;

  /// PDF colour theme: a dark green-tinted grey.
  ///
  /// In en, this message translates to:
  /// **'Graphite'**
  String get corePdfThemeGraphite;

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

  /// Short macro name under a food's carb grams.
  ///
  /// In en, this message translates to:
  /// **'Carbs'**
  String get foodMacroCarbsShort;

  /// Screen-reader label of a food's three macro dots; values are formatted numbers.
  ///
  /// In en, this message translates to:
  /// **'Protein {protein} g, carbs {carb} g, fat {fat} g'**
  String foodMacroDotsSemantics(String protein, String carb, String fat);

  /// Button / tooltip: copy a public food into my bank.
  ///
  /// In en, this message translates to:
  /// **'Save to my bank'**
  String get foodSaveToMyBank;

  /// Button / tooltip state: the public food is already in my bank.
  ///
  /// In en, this message translates to:
  /// **'Saved to my bank'**
  String get foodSavedInMyBank;

  /// Snackbar after saving a public food.
  ///
  /// In en, this message translates to:
  /// **'“{name}” was saved to your bank.'**
  String foodSavedToYourBank(String name);

  /// Snackbar: the public food was withdrawn before it could be saved.
  ///
  /// In en, this message translates to:
  /// **'Could not save. “{name}” is no longer available: its owner stopped sharing it, or an admin hid it.'**
  String foodNoLongerShared(String name);

  /// Confirm dialog title.
  ///
  /// In en, this message translates to:
  /// **'Delete “{name}”?'**
  String foodDeleteTitle(String name);

  /// Confirm dialog body for deleting a food.
  ///
  /// In en, this message translates to:
  /// **'It will be removed from the food bank. This can\'t be undone.'**
  String get foodDeleteBody;

  /// Confirm button for deleting a food.
  ///
  /// In en, this message translates to:
  /// **'Delete food'**
  String get foodDeleteConfirm;

  /// Snackbar after deleting a food.
  ///
  /// In en, this message translates to:
  /// **'{name} was deleted.'**
  String foodDeleted(String name);

  /// Tooltip of the delete button on a food.
  ///
  /// In en, this message translates to:
  /// **'Delete {name}'**
  String foodDeleteNamed(String name);

  /// A weight in grams; grams is a formatted number.
  ///
  /// In en, this message translates to:
  /// **'{grams} g'**
  String foodGramsAmount(String grams);

  /// Calories of a food.
  ///
  /// In en, this message translates to:
  /// **'{kcal} kcal'**
  String foodKcalAmount(int kcal);

  /// The dietitian who shared a public food.
  ///
  /// In en, this message translates to:
  /// **'By {name}'**
  String foodOwnedBy(String name);

  /// Food sheet subtitle: my public food that an admin hid.
  ///
  /// In en, this message translates to:
  /// **'Hidden by an admin: no one else sees it until they restore it.'**
  String get foodHiddenByAdminLong;

  /// Food sheet subtitle: my public food.
  ///
  /// In en, this message translates to:
  /// **'Public: every dietitian sees it, under your name'**
  String get foodPublicLong;

  /// Food sheet subtitle: my private food.
  ///
  /// In en, this message translates to:
  /// **'Private: only in your bank'**
  String get foodPrivateLong;

  /// Food sheet subtitle: household measure and weight of one portion.
  ///
  /// In en, this message translates to:
  /// **'Portion: {measure}'**
  String foodPortionMeasure(String measure);

  /// Button / form title.
  ///
  /// In en, this message translates to:
  /// **'Edit food'**
  String get foodEdit;

  /// After the big calorie number, when the slider is at one portion.
  ///
  /// In en, this message translates to:
  /// **'kcal in 1 portion'**
  String get foodKcalInOnePortion;

  /// After the big calorie number; portions is a formatted number such as 1.5.
  ///
  /// In en, this message translates to:
  /// **'kcal in {portions} portions'**
  String foodKcalInPortions(String portions);

  /// Label of the portions slider.
  ///
  /// In en, this message translates to:
  /// **'Number of portions'**
  String get foodPortionCount;

  /// Screen-reader value of the portions slider at one.
  ///
  /// In en, this message translates to:
  /// **'1 portion'**
  String get foodOnePortion;

  /// Screen-reader value of the portions slider; portions is a formatted number.
  ///
  /// In en, this message translates to:
  /// **'{portions} portions'**
  String foodPortionsValue(String portions);

  /// Heading above a food's exchange groups.
  ///
  /// In en, this message translates to:
  /// **'Exchanges in one portion'**
  String get foodExchangesPerPortion;

  /// Snackbar after adding a food.
  ///
  /// In en, this message translates to:
  /// **'{name} was added.'**
  String foodAdded(String name);

  /// Snackbar after editing a food.
  ///
  /// In en, this message translates to:
  /// **'{name} was saved.'**
  String foodSaved(String name);

  /// Snackbar.
  ///
  /// In en, this message translates to:
  /// **'Could not save the food.'**
  String get foodSaveFailed;

  /// Food form subtitle.
  ///
  /// In en, this message translates to:
  /// **'For the food bank, with its household measure and exchanges.'**
  String get foodFormSubtitle;

  /// Food form primary button (new).
  ///
  /// In en, this message translates to:
  /// **'Add food'**
  String get foodAddAction;

  /// Food form primary button (edit).
  ///
  /// In en, this message translates to:
  /// **'Save food'**
  String get foodSaveAction;

  /// Field label / search option.
  ///
  /// In en, this message translates to:
  /// **'Food name'**
  String get foodNameLabel;

  /// Field hint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Pita bread'**
  String get foodNameHint;

  /// Field label: cups, pieces, spoons…
  ///
  /// In en, this message translates to:
  /// **'Household measure'**
  String get foodMeasureLabel;

  /// Field hint.
  ///
  /// In en, this message translates to:
  /// **'e.g. 2 pieces'**
  String get foodMeasureHint;

  /// Validator message.
  ///
  /// In en, this message translates to:
  /// **'Enter a weight above zero.'**
  String get foodWeightInvalid;

  /// Food form section heading.
  ///
  /// In en, this message translates to:
  /// **'How many exchanges is it?'**
  String get foodExchangesQuestion;

  /// Food form error.
  ///
  /// In en, this message translates to:
  /// **'Set at least one exchange.'**
  String get foodExchangeRequired;

  /// Food form section heading.
  ///
  /// In en, this message translates to:
  /// **'Who can see it?'**
  String get foodWhoSees;

  /// Screen-reader label of the visibility switch.
  ///
  /// In en, this message translates to:
  /// **'Who can see the food'**
  String get foodWhoSeesSemantics;

  /// Visibility note on a copied food.
  ///
  /// In en, this message translates to:
  /// **'A saved copy of a public food: it stays in your bank and is not shared again.'**
  String get foodCopyNote;

  /// Visibility note on a hidden public food.
  ///
  /// In en, this message translates to:
  /// **'An admin hid it from Public: no one else sees it until they restore it.'**
  String get foodHiddenNote;

  /// Visibility note on a public food.
  ///
  /// In en, this message translates to:
  /// **'Every dietitian sees it in the Public search, under your name, and can save a copy. Only you can edit it.'**
  String get foodPublicNote;

  /// Visibility note on a private food.
  ///
  /// In en, this message translates to:
  /// **'Only in your bank. You can share it later.'**
  String get foodPrivateNote;

  /// Food bank screen title.
  ///
  /// In en, this message translates to:
  /// **'Food bank'**
  String get foodBankTitle;

  /// Snackbar; reason is the error description.
  ///
  /// In en, this message translates to:
  /// **'Could not load more. {reason}'**
  String foodBankLoadMoreFailed(String reason);

  /// Screen-reader label of the Public / My bank switch.
  ///
  /// In en, this message translates to:
  /// **'Which foods'**
  String get foodBankTabsSemantics;

  /// Tab: my own foods.
  ///
  /// In en, this message translates to:
  /// **'My bank'**
  String get foodBankMine;

  /// Search hint.
  ///
  /// In en, this message translates to:
  /// **'Search by dietitian\'s name'**
  String get foodBankSearchByOwner;

  /// Search hint.
  ///
  /// In en, this message translates to:
  /// **'Search by food name'**
  String get foodBankSearchByFood;

  /// Screen-reader label of the search-by switch.
  ///
  /// In en, this message translates to:
  /// **'Search in'**
  String get foodBankSearchIn;

  /// Error title.
  ///
  /// In en, this message translates to:
  /// **'Could not load the foods'**
  String get foodBankLoadFailed;

  /// Empty state of a search.
  ///
  /// In en, this message translates to:
  /// **'No results for “{query}”.'**
  String foodBankNoResults(String query);

  /// Empty Public tab.
  ///
  /// In en, this message translates to:
  /// **'No one has shared any foods yet.'**
  String get foodBankNothingShared;

  /// Empty My bank tab.
  ///
  /// In en, this message translates to:
  /// **'Your bank is empty. Add a food, or save foods from Public.'**
  String get foodBankEmpty;

  /// Empty-state action.
  ///
  /// In en, this message translates to:
  /// **'Add your first food'**
  String get foodBankAddFirst;

  /// Empty state under a filter.
  ///
  /// In en, this message translates to:
  /// **'No foods here.'**
  String get foodBankNothingHere;

  /// Screen-reader label of a food card.
  ///
  /// In en, this message translates to:
  /// **'{name}. {kcal} kcal per portion'**
  String foodBankCardSemantics(String name, int kcal);

  /// Badge on my public food that an admin hid.
  ///
  /// In en, this message translates to:
  /// **'Hidden by an admin'**
  String get foodBankHiddenByAdmin;

  /// Screen-reader note on a public food already saved.
  ///
  /// In en, this message translates to:
  /// **'Saved in your bank'**
  String get foodBankSavedInYourBank;

  /// After a food's calories on its card.
  ///
  /// In en, this message translates to:
  /// **'kcal/portion'**
  String get foodBankKcalPerPortion;

  /// After a food's calories on its card; measure is its household measure.
  ///
  /// In en, this message translates to:
  /// **'kcal/{measure}'**
  String foodBankKcalPer(String measure);

  /// Screen-reader label of a library shortcut with its item count.
  ///
  /// In en, this message translates to:
  /// **'{library}, {count}'**
  String foodBankLibrarySemantics(String library, int count);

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

  /// Title of the home dashboard.
  ///
  /// In en, this message translates to:
  /// **'Today at a glance'**
  String get homeTitle;

  /// Today's date above the home title: weekday, then day and month.
  ///
  /// In en, this message translates to:
  /// **'{weekday} {date}'**
  String homeEyebrowDate(String weekday, String date);

  /// Tooltip of the settings button on home.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get homeSettings;

  /// Error above the stale dashboard after a failed refresh.
  ///
  /// In en, this message translates to:
  /// **'Could not refresh the plans'**
  String get homeRefreshPlansFailed;

  /// Error when the dashboard could not load.
  ///
  /// In en, this message translates to:
  /// **'Could not load the plans'**
  String get homeLoadPlansFailed;

  /// Greeting with the dietitian's name, e.g. 'Good morning, Sara'.
  ///
  /// In en, this message translates to:
  /// **'{greeting}, {name}'**
  String homeGreetingNamed(String greeting, String name);

  /// Words beside the big number of plans running today (the number is shown separately).
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{plan running today} other{plans running today}}'**
  String homeRunningTodayLabel(int count);

  /// Screen-reader label of the big number of plans running today.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 plan running today} other{{count} plans running today}}'**
  String homeRunningTodaySemantics(int count);

  /// Hero tile when no plan was ever made.
  ///
  /// In en, this message translates to:
  /// **'No plans yet.'**
  String get homeNoPlansYet;

  /// Button in the hero tile when there are no plans.
  ///
  /// In en, this message translates to:
  /// **'Create your first plan'**
  String get homeCreateFirstPlan;

  /// Hero tile line.
  ///
  /// In en, this message translates to:
  /// **'No new plans created today'**
  String get homeNoPlansCreatedToday;

  /// Hero tile line: plans created today (at least one).
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{You created 1 plan today} other{You created {count} plans today}}'**
  String homeCreatedToday(int count);

  /// Tile heading: plans running now.
  ///
  /// In en, this message translates to:
  /// **'In progress'**
  String get homeInProgress;

  /// Screen-reader label of the in-progress heading, which opens the plans tab.
  ///
  /// In en, this message translates to:
  /// **'In progress: {count}. All plans'**
  String homeInProgressSemantics(int count);

  /// In-progress tile when nothing is running.
  ///
  /// In en, this message translates to:
  /// **'No running plans'**
  String get homeNoRunningPlans;

  /// Where a running plan is: day N of its length.
  ///
  /// In en, this message translates to:
  /// **'Day {day} of {total}'**
  String homePlanDayOf(int day, int total);

  /// Screen-reader label of a running plan row; day is 'Day N of M'.
  ///
  /// In en, this message translates to:
  /// **'{name}\'s plan, {day}. Open'**
  String homeRunningPlanSemantics(String name, String day);

  /// Patients tile when loading failed.
  ///
  /// In en, this message translates to:
  /// **'Could not load patients'**
  String get homeLoadPatientsFailed;

  /// Patients tile when there are none.
  ///
  /// In en, this message translates to:
  /// **'No patients yet'**
  String get homeNoPatientsYet;

  /// Screen-reader label of the patients tile; summary is the count or the tile's state.
  ///
  /// In en, this message translates to:
  /// **'{summary}. Open patients'**
  String homePatientsTileSemantics(String summary);

  /// The most recently seen patient.
  ///
  /// In en, this message translates to:
  /// **'Latest: {name}'**
  String homeLatestPatient(String name);

  /// Heading of the week chart.
  ///
  /// In en, this message translates to:
  /// **'Last 7 days'**
  String get homeLastSevenDays;

  /// Home tile that opens the calculator.
  ///
  /// In en, this message translates to:
  /// **'Calculator'**
  String get homeCalculator;

  /// Line under the calculator tile.
  ///
  /// In en, this message translates to:
  /// **'Calories, macros and exchanges for anyone, no plan needed'**
  String get homeCalculatorLine;

  /// Screen-reader label of the calculator tile.
  ///
  /// In en, this message translates to:
  /// **'Calculator: calories, macros and exchanges for anyone'**
  String get homeCalculatorSemantics;

  /// Library eyebrow: item count, then what the library is for.
  ///
  /// In en, this message translates to:
  /// **'{count} · {line}'**
  String libraryEyebrow(int count, String line);

  /// Search hint of a library. kind is the LibraryKind name.
  ///
  /// In en, this message translates to:
  /// **'{kind, select, recipes{Search recipes} drinks{Search drinks} supplements{Search supplements} tips{Search tips} messages{Search messages} other{Search the food lists}}'**
  String librarySearchHint(String kind);

  /// Error title of a library. kind is the LibraryKind name.
  ///
  /// In en, this message translates to:
  /// **'{kind, select, recipes{Could not load the recipes} drinks{Could not load the drinks} supplements{Could not load the supplements} tips{Could not load the tips} messages{Could not load the messages} other{Could not load the food lists}}'**
  String libraryLoadFailed(String kind);

  /// Empty library. kind is the LibraryKind name.
  ///
  /// In en, this message translates to:
  /// **'{kind, select, recipes{No recipes yet.} drinks{No drinks yet.} supplements{No supplements yet.} tips{No tips yet.} messages{No messages yet.} other{No items yet.}}'**
  String libraryEmpty(String kind);

  /// Library add button. kind is the LibraryKind name.
  ///
  /// In en, this message translates to:
  /// **'{kind, select, recipes{Add a recipe} drinks{Add a drink} supplements{Add a supplement} tips{Add a tip} messages{Add a message} other{Add an item}}'**
  String libraryAddItem(String kind);

  /// Empty allowed / avoid list. list is allowed or forbidden.
  ///
  /// In en, this message translates to:
  /// **'{list, select, allowed{The allowed list is empty.} other{The avoid list is empty.}}'**
  String libraryFoodListEmpty(String list);

  /// Add button of the allowed / avoid list. list is allowed or forbidden.
  ///
  /// In en, this message translates to:
  /// **'{list, select, allowed{Add to the allowed list} other{Add to the avoid list}}'**
  String libraryAddToList(String list);

  /// Library search found nothing.
  ///
  /// In en, this message translates to:
  /// **'No results.'**
  String get libraryNoResults;

  /// A tip or message shown in quotation marks.
  ///
  /// In en, this message translates to:
  /// **'“{text}”'**
  String libraryQuoted(String text);

  /// Snackbar after saving a library entry.
  ///
  /// In en, this message translates to:
  /// **'Saved.'**
  String get librarySaved;

  /// Confirm dialog title.
  ///
  /// In en, this message translates to:
  /// **'Delete “{name}”?'**
  String libraryDeleteTitle(String name);

  /// Snackbar after deleting a library entry.
  ///
  /// In en, this message translates to:
  /// **'“{name}” was deleted.'**
  String libraryDeleted(String name);

  /// Tooltip of the delete button.
  ///
  /// In en, this message translates to:
  /// **'Delete “{name}”'**
  String libraryDeleteNamed(String name);

  /// Confirm body for deleting a library entry.
  ///
  /// In en, this message translates to:
  /// **'It will be removed from the library.'**
  String get libraryDeleteNote;

  /// Confirm body: deleting also removes it from plans.
  ///
  /// In en, this message translates to:
  /// **'It will be removed from the library and from every plan that chose it.'**
  String get libraryRemovedFromPlansNote;

  /// Form title.
  ///
  /// In en, this message translates to:
  /// **'New recipe'**
  String get libraryRecipeNew;

  /// Form title.
  ///
  /// In en, this message translates to:
  /// **'Edit recipe'**
  String get libraryRecipeEdit;

  /// Form button.
  ///
  /// In en, this message translates to:
  /// **'Add recipe'**
  String get libraryRecipeAdd;

  /// Form button.
  ///
  /// In en, this message translates to:
  /// **'Save recipe'**
  String get libraryRecipeSave;

  /// Confirm body for deleting a recipe.
  ///
  /// In en, this message translates to:
  /// **'It will be removed from the library. Plans that used it keep a copy.'**
  String get libraryRecipeDeleteNote;

  /// Field label.
  ///
  /// In en, this message translates to:
  /// **'Recipe name'**
  String get libraryRecipeName;

  /// Field hint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Oats with milk and banana'**
  String get libraryRecipeNameHint;

  /// Field label.
  ///
  /// In en, this message translates to:
  /// **'Meal type'**
  String get libraryMealType;

  /// Button.
  ///
  /// In en, this message translates to:
  /// **'Change photo'**
  String get libraryPhotoChange;

  /// Button.
  ///
  /// In en, this message translates to:
  /// **'Add a photo'**
  String get libraryPhotoAdd;

  /// Snackbar when picking a photo fails.
  ///
  /// In en, this message translates to:
  /// **'Could not open the photo. Check that the app may access your photos.'**
  String get libraryPhotoFailed;

  /// Section heading.
  ///
  /// In en, this message translates to:
  /// **'Ingredients'**
  String get libraryIngredients;

  /// Section heading: preparation steps.
  ///
  /// In en, this message translates to:
  /// **'Method'**
  String get libraryMethod;

  /// Field label.
  ///
  /// In en, this message translates to:
  /// **'Recipe tip'**
  String get libraryRecipeTip;

  /// Field helper.
  ///
  /// In en, this message translates to:
  /// **'Shown under the meal in the plan\'s PDF.'**
  String get libraryRecipeTipHelper;

  /// Field label.
  ///
  /// In en, this message translates to:
  /// **'Tags'**
  String get libraryTags;

  /// Field hint.
  ///
  /// In en, this message translates to:
  /// **'e.g. High protein, vegetarian'**
  String get libraryTagsHint;

  /// Field helper.
  ///
  /// In en, this message translates to:
  /// **'Separate them with commas. Recipe search uses them.'**
  String get libraryTagsHelper;

  /// Form title.
  ///
  /// In en, this message translates to:
  /// **'New drink'**
  String get libraryDrinkNew;

  /// Form title.
  ///
  /// In en, this message translates to:
  /// **'Edit drink'**
  String get libraryDrinkEdit;

  /// Form button.
  ///
  /// In en, this message translates to:
  /// **'Add drink'**
  String get libraryDrinkAdd;

  /// Form button.
  ///
  /// In en, this message translates to:
  /// **'Save drink'**
  String get libraryDrinkSave;

  /// Field label.
  ///
  /// In en, this message translates to:
  /// **'Drink name'**
  String get libraryDrinkName;

  /// Field hint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Water with lemon and mint'**
  String get libraryDrinkNameHint;

  /// Field label.
  ///
  /// In en, this message translates to:
  /// **'Timing'**
  String get libraryTiming;

  /// Field hint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Once a day, an hour after lunch'**
  String get libraryTimingHint;

  /// Form title.
  ///
  /// In en, this message translates to:
  /// **'New supplement'**
  String get librarySupplementNew;

  /// Form title.
  ///
  /// In en, this message translates to:
  /// **'Edit supplement'**
  String get librarySupplementEdit;

  /// Form button.
  ///
  /// In en, this message translates to:
  /// **'Add supplement'**
  String get librarySupplementAdd;

  /// Form button.
  ///
  /// In en, this message translates to:
  /// **'Save supplement'**
  String get librarySupplementSave;

  /// Confirm body for deleting a supplement.
  ///
  /// In en, this message translates to:
  /// **'It will be removed from the library. Plans that included it keep its dose and timing, without its name.'**
  String get librarySupplementDeleteNote;

  /// Field label.
  ///
  /// In en, this message translates to:
  /// **'Supplement name'**
  String get librarySupplementName;

  /// Field hint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Vitamin D'**
  String get librarySupplementNameHint;

  /// Field label.
  ///
  /// In en, this message translates to:
  /// **'Default dose'**
  String get libraryDefaultDose;

  /// Field hint.
  ///
  /// In en, this message translates to:
  /// **'e.g. 1000 IU'**
  String get libraryDefaultDoseHint;

  /// Field label.
  ///
  /// In en, this message translates to:
  /// **'Default timing'**
  String get libraryDefaultTiming;

  /// Field hint.
  ///
  /// In en, this message translates to:
  /// **'e.g. After breakfast'**
  String get libraryDefaultTimingHint;

  /// Form title.
  ///
  /// In en, this message translates to:
  /// **'New tip'**
  String get libraryTipNew;

  /// Form title.
  ///
  /// In en, this message translates to:
  /// **'Edit tip'**
  String get libraryTipEdit;

  /// Form button.
  ///
  /// In en, this message translates to:
  /// **'Add tip'**
  String get libraryTipAdd;

  /// Form button.
  ///
  /// In en, this message translates to:
  /// **'Save tip'**
  String get libraryTipSave;

  /// Field label.
  ///
  /// In en, this message translates to:
  /// **'Tip text'**
  String get libraryTipText;

  /// Field hint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Enough sleep helps keep appetite in check.'**
  String get libraryTipTextHint;

  /// Field label / switch label.
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get libraryCategory;

  /// Form title.
  ///
  /// In en, this message translates to:
  /// **'New message'**
  String get libraryMessageNew;

  /// Form title.
  ///
  /// In en, this message translates to:
  /// **'Edit message'**
  String get libraryMessageEdit;

  /// Form button.
  ///
  /// In en, this message translates to:
  /// **'Add message'**
  String get libraryMessageAdd;

  /// Form button.
  ///
  /// In en, this message translates to:
  /// **'Save message'**
  String get libraryMessageSave;

  /// Field label.
  ///
  /// In en, this message translates to:
  /// **'Message text'**
  String get libraryMessageText;

  /// Field helper.
  ///
  /// In en, this message translates to:
  /// **'Printed as the day\'s heading in the plan\'s PDF.'**
  String get libraryMessageTextHelper;

  /// Allowed / avoid form title.
  ///
  /// In en, this message translates to:
  /// **'New item'**
  String get libraryListItemNew;

  /// Allowed / avoid form title.
  ///
  /// In en, this message translates to:
  /// **'Edit item'**
  String get libraryListItemEdit;

  /// Form button.
  ///
  /// In en, this message translates to:
  /// **'Add item'**
  String get libraryListItemAdd;

  /// Form button.
  ///
  /// In en, this message translates to:
  /// **'Save item'**
  String get libraryListItemSave;

  /// Field label.
  ///
  /// In en, this message translates to:
  /// **'Item name'**
  String get libraryListItemName;

  /// Field hint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Brown bread'**
  String get libraryListItemNameHint;

  /// Field hint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Starches'**
  String get libraryCategoryHint;

  /// Caption above category chips.
  ///
  /// In en, this message translates to:
  /// **'Categories in use'**
  String get libraryUsedCategories;

  /// Setup screen title.
  ///
  /// In en, this message translates to:
  /// **'Setup is not finished.'**
  String get onboardingSetupTitle;

  /// Setup screen.
  ///
  /// In en, this message translates to:
  /// **'This build is not connected to the database yet.'**
  String get onboardingSetupNoDatabase;

  /// Setup screen.
  ///
  /// In en, this message translates to:
  /// **'Contact whoever installed the app to finish the setup.'**
  String get onboardingSetupContact;

  /// Expandable section title.
  ///
  /// In en, this message translates to:
  /// **'Details for the developer'**
  String get onboardingSetupDetails;

  /// Before the build flags.
  ///
  /// In en, this message translates to:
  /// **'Run the app with:'**
  String get onboardingSetupRunWith;

  /// Filter chip: patients with a plan running now.
  ///
  /// In en, this message translates to:
  /// **'Running plan'**
  String get patientsFilterRunning;

  /// Snackbar when the next page of patients failed.
  ///
  /// In en, this message translates to:
  /// **'Could not load more.'**
  String get patientsLoadMoreFailed;

  /// Hint of the patients search field.
  ///
  /// In en, this message translates to:
  /// **'Search by patient name'**
  String get patientsSearchHint;

  /// Error above the stale list after a failed refresh.
  ///
  /// In en, this message translates to:
  /// **'Could not refresh patients'**
  String get patientsRefreshFailed;

  /// Error when the patients list could not load.
  ///
  /// In en, this message translates to:
  /// **'Could not load patients'**
  String get patientsLoadFailed;

  /// Empty patients list.
  ///
  /// In en, this message translates to:
  /// **'No patients yet.'**
  String get patientsEmpty;

  /// Action on the empty patients list.
  ///
  /// In en, this message translates to:
  /// **'Add your first patient'**
  String get patientsAddFirst;

  /// Empty list for a filter chip; filter is the chip's label.
  ///
  /// In en, this message translates to:
  /// **'No patients in “{filter}”.'**
  String patientsNoneInFilter(String filter);

  /// Empty search result.
  ///
  /// In en, this message translates to:
  /// **'No results for “{query}”.'**
  String patientsNoResults(String query);

  /// Patient row: no plan made for them.
  ///
  /// In en, this message translates to:
  /// **'No plans yet'**
  String get patientsNoPlansYet;

  /// Patient row: date of their latest plan.
  ///
  /// In en, this message translates to:
  /// **'Last plan {date}'**
  String patientsLastPlan(String date);

  /// Patient row status.
  ///
  /// In en, this message translates to:
  /// **'Plan running until {date}'**
  String patientsRunningUntil(String date);

  /// Patient row status.
  ///
  /// In en, this message translates to:
  /// **'No running plan'**
  String get patientsNoRunningPlan;

  /// Screen-reader label of the letter scrubber along the list edge.
  ///
  /// In en, this message translates to:
  /// **'Letter index'**
  String get patientsScrubber;

  /// Screen-reader label of one scrubber letter.
  ///
  /// In en, this message translates to:
  /// **'Go to {letter}'**
  String patientsScrubberJump(String letter);

  /// Snackbar after adding a patient.
  ///
  /// In en, this message translates to:
  /// **'{name} was added.'**
  String patientsAdded(String name);

  /// Snackbar after editing a patient.
  ///
  /// In en, this message translates to:
  /// **'{name}\'s record was saved.'**
  String patientsRecordSaved(String name);

  /// Snackbar when saving a patient failed.
  ///
  /// In en, this message translates to:
  /// **'Could not save the patient.'**
  String get patientsSaveFailed;

  /// Button that picks the date of birth.
  ///
  /// In en, this message translates to:
  /// **'Date of birth'**
  String get patientsBirthDate;

  /// The picked date of birth and the age it gives.
  ///
  /// In en, this message translates to:
  /// **'{date} · {age, plural, =1{1 year old} other{{age} years old}}'**
  String patientsBirthDateWithAge(String date, int age);

  /// Title of the edit-patient sheet.
  ///
  /// In en, this message translates to:
  /// **'Patient record'**
  String get patientsRecordTitle;

  /// Primary button of the new-patient sheet.
  ///
  /// In en, this message translates to:
  /// **'Add patient'**
  String get patientsAddPatient;

  /// Primary button of the edit-patient sheet.
  ///
  /// In en, this message translates to:
  /// **'Save record'**
  String get patientsSaveRecord;

  /// Hint of the patient name field.
  ///
  /// In en, this message translates to:
  /// **'e.g. Sarah Ahmed'**
  String get patientsNameHint;

  /// Validator message.
  ///
  /// In en, this message translates to:
  /// **'The name is longer than 120 characters.'**
  String get patientsNameTooLong;

  /// Sex segment: not given.
  ///
  /// In en, this message translates to:
  /// **'Not set'**
  String get patientsSexUnspecified;

  /// Tooltip.
  ///
  /// In en, this message translates to:
  /// **'Clear date of birth'**
  String get patientsClearBirthDate;

  /// Unit line of the height stepper.
  ///
  /// In en, this message translates to:
  /// **'cm · optional'**
  String get patientsHeightUnit;

  /// Validator message for the phone field.
  ///
  /// In en, this message translates to:
  /// **'The number is longer than allowed.'**
  String get patientsPhoneTooLong;

  /// Note at the end of the new-patient sheet.
  ///
  /// In en, this message translates to:
  /// **'You can create their plan from the record once it is saved.'**
  String get patientsPlanAfterSave;

  /// Error on the patient profile.
  ///
  /// In en, this message translates to:
  /// **'Could not load the patient'**
  String get patientsLoadOneFailed;

  /// Profile of a deleted patient.
  ///
  /// In en, this message translates to:
  /// **'This patient no longer exists.'**
  String get patientsGone;

  /// Patient's age in the profile details line.
  ///
  /// In en, this message translates to:
  /// **'{age, plural, =1{1 year old} other{{age} years old}}'**
  String patientsAgeYears(int age);

  /// Patient's height; height is an already formatted number.
  ///
  /// In en, this message translates to:
  /// **'{height} cm'**
  String patientsHeightCm(String height);

  /// Button when the profile has no details.
  ///
  /// In en, this message translates to:
  /// **'Add age, height and goal'**
  String get patientsAddDetails;

  /// Profile section: energy and macro needs.
  ///
  /// In en, this message translates to:
  /// **'Needs'**
  String get patientsNeeds;

  /// Opens the calculator for this patient.
  ///
  /// In en, this message translates to:
  /// **'Calculate'**
  String get patientsCalculate;

  /// Opens the calculator again for this patient.
  ///
  /// In en, this message translates to:
  /// **'Recalculate'**
  String get patientsRecalculate;

  /// Needs section before any calculation.
  ///
  /// In en, this message translates to:
  /// **'Their needs have not been calculated yet. Calculate them, then use them in a plan to see them here.'**
  String get patientsNeedsEmpty;

  /// Profile section.
  ///
  /// In en, this message translates to:
  /// **'Measurements'**
  String get patientsMeasurements;

  /// Button beside the Measurements heading (kept short so the heading does not wrap): adds a measurement.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get patientsAddMeasurement;

  /// Empty state of a patient's measurements (profile and history).
  ///
  /// In en, this message translates to:
  /// **'No measurements yet. Record them at each visit to follow how they change.'**
  String get patientsMeasurementsEmpty;

  /// Error in the measurements section.
  ///
  /// In en, this message translates to:
  /// **'Could not load measurements'**
  String get patientsMeasurementsLoadFailed;

  /// Profile section heading.
  ///
  /// In en, this message translates to:
  /// **'Notes'**
  String get patientsNotes;

  /// Screen-reader label of the weight chart (two or more measurements).
  ///
  /// In en, this message translates to:
  /// **'{count, plural, other{Weight from {from} to {to} kg over {count} measurements}}'**
  String patientsWeightTrend(String from, String to, int count);

  /// Snackbar with Undo.
  ///
  /// In en, this message translates to:
  /// **'Measurement deleted.'**
  String get patientsMeasurementDeleted;

  /// Snackbar after saving a measurement.
  ///
  /// In en, this message translates to:
  /// **'Measurement recorded.'**
  String get patientsMeasurementSaved;

  /// Snackbar when saving a measurement failed.
  ///
  /// In en, this message translates to:
  /// **'Could not save the measurement.'**
  String get patientsMeasurementSaveFailed;

  /// Title of the measurement sheet.
  ///
  /// In en, this message translates to:
  /// **'New measurement'**
  String get patientsNewMeasurement;

  /// Primary button of the measurement sheet.
  ///
  /// In en, this message translates to:
  /// **'Save measurement'**
  String get patientsSaveMeasurement;

  /// Date button of the measurement sheet: weekday, then day, month and year.
  ///
  /// In en, this message translates to:
  /// **'{weekday} {date}'**
  String patientsMeasuredOn(String weekday, String date);

  /// Percent unit after a number.
  ///
  /// In en, this message translates to:
  /// **'%'**
  String get patientsPercentUnit;

  /// Under the measurement sheet's fields while none is filled in (notes alone are not a measurement).
  ///
  /// In en, this message translates to:
  /// **'Enter at least one measurement to save.'**
  String get patientsMeasurementEmpty;

  /// Under the number of plans in the profile header (the number is shown separately).
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{plan made} other{plans made}}'**
  String patientsStatPlans(int count);

  /// Under the number of planned days in the profile header.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{day planned} other{days planned}}'**
  String patientsStatPlannedDays(int count);

  /// Under 'N/M', the running plan's day, in the profile header.
  ///
  /// In en, this message translates to:
  /// **'Current day'**
  String get patientsStatCurrentDay;

  /// Under a number of days in the profile header.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{day since the last plan} other{days since the last plan}}'**
  String patientsStatDaysSinceLastPlan(int count);

  /// Tooltip in the profile header.
  ///
  /// In en, this message translates to:
  /// **'Edit patient record'**
  String get patientsEditRecord;

  /// Screen-reader label of the needs ring.
  ///
  /// In en, this message translates to:
  /// **'Needs {kcal} kcal a day'**
  String patientsNeedsSemantics(int kcal);

  /// Short macronutrient name in the needs card.
  ///
  /// In en, this message translates to:
  /// **'Carbs'**
  String get patientsMacroCarbs;

  /// Grams of a macronutrient.
  ///
  /// In en, this message translates to:
  /// **'{value} g'**
  String patientsGrams(int value);

  /// Needs card without macros.
  ///
  /// In en, this message translates to:
  /// **'Calories only; the macros were not saved.'**
  String get patientsKcalOnly;

  /// Where the needs or notes come from: the plan made on date.
  ///
  /// In en, this message translates to:
  /// **'From the {date} plan'**
  String patientsFromPlan(String date);

  /// Where the notes come from, when the plan has no date.
  ///
  /// In en, this message translates to:
  /// **'From the plan'**
  String get patientsFromPlanUndated;

  /// Where a running plan is: day N of its length.
  ///
  /// In en, this message translates to:
  /// **'Day {day} of {total}'**
  String patientsPlanDayOf(int day, int total);

  /// Status of a plan that ended.
  ///
  /// In en, this message translates to:
  /// **'Finished'**
  String get patientsPlanFinished;

  /// Screen-reader label of a plan card.
  ///
  /// In en, this message translates to:
  /// **'Plan of {date}, {status}. Open'**
  String patientsPlanCardSemantics(String date, String status);

  /// Screen-reader label of a plan card without a date.
  ///
  /// In en, this message translates to:
  /// **'Plan, {status}. Open'**
  String patientsPlanCardSemanticsUndated(String status);

  /// Plan card heading when it has no date.
  ///
  /// In en, this message translates to:
  /// **'Plan'**
  String get patientsPlan;

  /// Plan card: the fasting window in hours.
  ///
  /// In en, this message translates to:
  /// **'Fasting {hours} h'**
  String patientsFastingHours(int hours);

  /// Screen-reader label of the new-plan card.
  ///
  /// In en, this message translates to:
  /// **'New plan for {name}'**
  String patientsNewPlanFor(String name);

  /// Notes group: the patient record's notes.
  ///
  /// In en, this message translates to:
  /// **'About the patient'**
  String get patientsAboutPatient;

  /// Notes group: the plan's fasting notes.
  ///
  /// In en, this message translates to:
  /// **'Fasting'**
  String get patientsFastingNotes;

  /// Empty notes section.
  ///
  /// In en, this message translates to:
  /// **'No notes yet.'**
  String get patientsNoNotes;

  /// Snackbar after a failed share; reason is a full sentence.
  ///
  /// In en, this message translates to:
  /// **'Could not share the file. {reason}'**
  String pdfShareFailed(String reason);

  /// Message sent with the shared PDF.
  ///
  /// In en, this message translates to:
  /// **'Meal plan'**
  String get pdfShareText;

  /// Message sent with the shared PDF.
  ///
  /// In en, this message translates to:
  /// **'Meal plan — {name}'**
  String pdfShareTextNamed(String name);

  /// Reason after an unexpected share failure.
  ///
  /// In en, this message translates to:
  /// **'Try again.'**
  String get pdfTryAgain;

  /// Semantics label of the progress indicator.
  ///
  /// In en, this message translates to:
  /// **'Updating the preview'**
  String get pdfUpdating;

  /// Above the patient's name on the PDF preview.
  ///
  /// In en, this message translates to:
  /// **'Plan PDF'**
  String get pdfEyebrow;

  /// Inline error.
  ///
  /// In en, this message translates to:
  /// **'Could not load the plan\'s details'**
  String get pdfPlanLoadFailed;

  /// Empty state when the PDF service is not configured.
  ///
  /// In en, this message translates to:
  /// **'Creating PDFs is not available in this version. The plan is saved, and can be previewed once the service is on.'**
  String get pdfNotConfigured;

  /// Inline error.
  ///
  /// In en, this message translates to:
  /// **'Could not prepare the file'**
  String get pdfPrepareFailed;

  /// PDF preview button that reopens the export sheet to change the design.
  ///
  /// In en, this message translates to:
  /// **'Design'**
  String get pdfDesign;

  /// Share button label while the PDF is built.
  ///
  /// In en, this message translates to:
  /// **'Preparing…'**
  String get pdfPreparing;

  /// Primary button.
  ///
  /// In en, this message translates to:
  /// **'Share the file'**
  String get pdfShare;

  /// Semantics label of a page image.
  ///
  /// In en, this message translates to:
  /// **'Page {page} of {count}'**
  String pdfPageSemantic(int page, int count);

  /// First build in progress.
  ///
  /// In en, this message translates to:
  /// **'Preparing the file…'**
  String get pdfPreparingFile;

  /// Under the first-build message.
  ///
  /// In en, this message translates to:
  /// **'Usually a few seconds, and up to a minute for the day\'s first file.'**
  String get pdfPreparingHint;

  /// Inline error in the PDF export sheet when Generate could not save the chosen design and colour; shown with a retry.
  ///
  /// In en, this message translates to:
  /// **'Could not save the design.'**
  String get pdfDesignSaveFailed;

  /// Semantics: the current design.
  ///
  /// In en, this message translates to:
  /// **'Selected'**
  String get pdfSelected;

  /// Instead of the palette for the Fresh Ink design.
  ///
  /// In en, this message translates to:
  /// **'The Fresh Ink design has its own fixed colours: dark green and the macro colours.'**
  String get pdfFreshInkFixedColours;

  /// Switch title.
  ///
  /// In en, this message translates to:
  /// **'Logo as a watermark'**
  String get pdfWatermark;

  /// Switch subtitle.
  ///
  /// In en, this message translates to:
  /// **'Shown faintly behind the page content; it stays on the cover either way.'**
  String get pdfWatermarkSubtitle;

  /// Export sheet title, shown before the PDF is generated.
  ///
  /// In en, this message translates to:
  /// **'Export the PDF'**
  String get pdfExportTitle;

  /// Export sheet subtitle.
  ///
  /// In en, this message translates to:
  /// **'Choose a design and a colour, then generate the file.'**
  String get pdfExportSubtitle;

  /// Export sheet: heading above the design thumbnails.
  ///
  /// In en, this message translates to:
  /// **'Design'**
  String get pdfTemplateHeading;

  /// Export sheet: heading above the colour swatches.
  ///
  /// In en, this message translates to:
  /// **'Colour'**
  String get pdfColourHeading;

  /// Export sheet: heading above the per-plan options (the watermark switch).
  ///
  /// In en, this message translates to:
  /// **'For this plan'**
  String get pdfPlanOptionsHeading;

  /// Export sheet primary button: saves the design and colour, then builds the PDF.
  ///
  /// In en, this message translates to:
  /// **'Generate'**
  String get pdfGenerate;

  /// Plan builder bottom bar button that opens the PDF export sheet. The file type, the same word in every language, and kept that short: it shares one line with the day's totals on the smallest phones at large text ("Export" overflows there).
  ///
  /// In en, this message translates to:
  /// **'PDF'**
  String get pdfExport;

  /// PDF design name.
  ///
  /// In en, this message translates to:
  /// **'Fresh Ink'**
  String get pdfLayoutFreshInk;

  /// PDF design description.
  ///
  /// In en, this message translates to:
  /// **'The app\'s own look: dark green cover, bold numbers and the macro colours'**
  String get pdfLayoutFreshInkDescription;

  /// PDF design name.
  ///
  /// In en, this message translates to:
  /// **'Aurora'**
  String get pdfLayoutAurora;

  /// PDF design description.
  ///
  /// In en, this message translates to:
  /// **'Soft colour gradients and rounded cards — modern and bright'**
  String get pdfLayoutAuroraDescription;

  /// PDF design name.
  ///
  /// In en, this message translates to:
  /// **'Magazine'**
  String get pdfLayoutEditorial;

  /// PDF design description.
  ///
  /// In en, this message translates to:
  /// **'Bold type and thin rules, magazine style'**
  String get pdfLayoutEditorialDescription;

  /// PDF design name.
  ///
  /// In en, this message translates to:
  /// **'Minimal'**
  String get pdfLayoutMinimal;

  /// PDF design description.
  ///
  /// In en, this message translates to:
  /// **'Generous white space and quiet detail — ideal for printing'**
  String get pdfLayoutMinimalDescription;

  /// PDF design name.
  ///
  /// In en, this message translates to:
  /// **'Bloom'**
  String get pdfLayoutBloom;

  /// PDF design description.
  ///
  /// In en, this message translates to:
  /// **'Pastel colours and warm round shapes with a wellness feel'**
  String get pdfLayoutBloomDescription;

  /// PDF design name.
  ///
  /// In en, this message translates to:
  /// **'Noir'**
  String get pdfLayoutNoir;

  /// PDF design description.
  ///
  /// In en, this message translates to:
  /// **'A luxurious dark cover with colour accents and an elegant frame'**
  String get pdfLayoutNoirDescription;

  /// Snackbar when the next page of public foods fails.
  ///
  /// In en, this message translates to:
  /// **'Could not load more.'**
  String get planBuilderLoadMoreFailed;

  /// Snackbar after a bank food is added to a meal.
  ///
  /// In en, this message translates to:
  /// **'Added {food} to {meal}.'**
  String planBuilderFoodAdded(String food, String meal);

  /// Snackbar when adding a food fails.
  ///
  /// In en, this message translates to:
  /// **'Could not add.'**
  String get planBuilderAddFailed;

  /// Title of the food picker sheet.
  ///
  /// In en, this message translates to:
  /// **'A food for {meal}'**
  String planBuilderFoodPickerTitle(String meal);

  /// Screen-reader label of the Public / My bank switch.
  ///
  /// In en, this message translates to:
  /// **'Which foods'**
  String get planBuilderWhichFoods;

  /// Segment: the dietitian's own food bank.
  ///
  /// In en, this message translates to:
  /// **'My bank'**
  String get planBuilderMyBank;

  /// Search hint when searching public foods by owner.
  ///
  /// In en, this message translates to:
  /// **'Search by dietitian\'s name'**
  String get planBuilderSearchByDietitian;

  /// Search hint when searching foods by name.
  ///
  /// In en, this message translates to:
  /// **'Search by food name'**
  String get planBuilderSearchByFood;

  /// Screen-reader label of the search-by switch.
  ///
  /// In en, this message translates to:
  /// **'Search in'**
  String get planBuilderSearchIn;

  /// Segment: search public foods by food name.
  ///
  /// In en, this message translates to:
  /// **'Food name'**
  String get planBuilderFoodName;

  /// Error title in the food picker.
  ///
  /// In en, this message translates to:
  /// **'Could not load the foods'**
  String get planBuilderFoodsLoadFailed;

  /// Empty search result.
  ///
  /// In en, this message translates to:
  /// **'No results for “{query}”.'**
  String planBuilderNoResults(String query);

  /// Empty public food bank.
  ///
  /// In en, this message translates to:
  /// **'No one has shared any foods yet.'**
  String get planBuilderNoPublicFoods;

  /// Empty own food bank in the picker.
  ///
  /// In en, this message translates to:
  /// **'Your bank is empty. Search “Public” and save what you need.'**
  String get planBuilderMyBankEmpty;

  /// Calories of a food.
  ///
  /// In en, this message translates to:
  /// **'{kcal} kcal'**
  String planBuilderKcalValue(int kcal);

  /// A food's household measure.
  ///
  /// In en, this message translates to:
  /// **'Portion: {measure}'**
  String planBuilderPortionMeasure(String measure);

  /// Who shared a public food.
  ///
  /// In en, this message translates to:
  /// **'From {name}'**
  String planBuilderFromOwner(String name);

  /// Button that adds the chosen food to a meal.
  ///
  /// In en, this message translates to:
  /// **'Add to {meal}'**
  String planBuilderAddTo(String meal);

  /// Stepper label: how many portions.
  ///
  /// In en, this message translates to:
  /// **'Portions'**
  String get planBuilderPortionsLabel;

  /// Stepper unit after the number of portions.
  ///
  /// In en, this message translates to:
  /// **'portions'**
  String get planBuilderPortionUnit;

  /// Note under the portions stepper.
  ///
  /// In en, this message translates to:
  /// **'The plan keeps a copy of the food with its current values, so the plan does not change if the food is edited later.'**
  String get planBuilderSnapshotNote;

  /// Error when the photo library cannot be opened.
  ///
  /// In en, this message translates to:
  /// **'Could not open your photos. Check that the app may access them.'**
  String get planBuilderPhotoPickFailed;

  /// Error when saving a bank meal with no recipe.
  ///
  /// In en, this message translates to:
  /// **'Choose a recipe from the list, or switch to “Manual”.'**
  String get planBuilderPickRecipeError;

  /// Error when a manual meal has no name.
  ///
  /// In en, this message translates to:
  /// **'Enter the meal\'s name.'**
  String get planBuilderMealNameRequired;

  /// Snackbar when saving a meal fails.
  ///
  /// In en, this message translates to:
  /// **'Could not save the meal.'**
  String get planBuilderMealSaveFailed;

  /// Snackbar after the open meal is deleted.
  ///
  /// In en, this message translates to:
  /// **'Meal deleted.'**
  String get planBuilderMealDeleted;

  /// Title and menu row: edit a meal.
  ///
  /// In en, this message translates to:
  /// **'Edit meal'**
  String get planBuilderEditMeal;

  /// Title / tooltip: add a dish to a meal, e.g. Add Breakfast.
  ///
  /// In en, this message translates to:
  /// **'Add {meal}'**
  String planBuilderAddMealOf(String meal);

  /// A plan day, e.g. as a sheet subtitle.
  ///
  /// In en, this message translates to:
  /// **'Day {day}'**
  String planBuilderDayN(int day);

  /// Button / menu row: delete a meal.
  ///
  /// In en, this message translates to:
  /// **'Delete meal'**
  String get planBuilderDeleteMeal;

  /// Primary button when editing a meal.
  ///
  /// In en, this message translates to:
  /// **'Save meal'**
  String get planBuilderSaveMeal;

  /// Primary button when adding a meal.
  ///
  /// In en, this message translates to:
  /// **'Add meal'**
  String get planBuilderAddMeal;

  /// Screen-reader label of the recipe bank / manual switch.
  ///
  /// In en, this message translates to:
  /// **'Meal source'**
  String get planBuilderMealSource;

  /// Segment: pick a recipe from the bank.
  ///
  /// In en, this message translates to:
  /// **'From the recipe bank'**
  String get planBuilderFromRecipeBank;

  /// Segment / tag: a meal written by hand.
  ///
  /// In en, this message translates to:
  /// **'Manual'**
  String get planBuilderManual;

  /// Label of the meal-time (breakfast, lunch…) picker.
  ///
  /// In en, this message translates to:
  /// **'Meal time'**
  String get planBuilderMealTime;

  /// Search hint in the meal sheet.
  ///
  /// In en, this message translates to:
  /// **'Search recipes by name or tag'**
  String get planBuilderRecipeSearchHint;

  /// Error title in the meal sheet.
  ///
  /// In en, this message translates to:
  /// **'Could not load the recipes'**
  String get planBuilderRecipesLoadFailed;

  /// Switch: adjust a bank recipe's quantities.
  ///
  /// In en, this message translates to:
  /// **'Adjust the quantities for this patient'**
  String get planBuilderAdjustQuantities;

  /// Hint under the adjust-quantities switch.
  ///
  /// In en, this message translates to:
  /// **'The original recipe stays in the bank as it is.'**
  String get planBuilderAdjustQuantitiesHint;

  /// Field label.
  ///
  /// In en, this message translates to:
  /// **'Meal name'**
  String get planBuilderMealName;

  /// Field hint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Oats with milk and banana'**
  String get planBuilderMealNameHint;

  /// Label above the photo picker.
  ///
  /// In en, this message translates to:
  /// **'Meal photo (optional)'**
  String get planBuilderMealPhoto;

  /// Button.
  ///
  /// In en, this message translates to:
  /// **'Change photo'**
  String get planBuilderChangePhoto;

  /// Button.
  ///
  /// In en, this message translates to:
  /// **'Choose a photo'**
  String get planBuilderChoosePhoto;

  /// Switch in the manual meal form.
  ///
  /// In en, this message translates to:
  /// **'Save a copy to the recipe bank'**
  String get planBuilderSaveCopyToBank;

  /// Hint under the save-copy switch.
  ///
  /// In en, this message translates to:
  /// **'To use it in other plans. Editing it later does not change this plan.'**
  String get planBuilderSaveCopyHint;

  /// Section title.
  ///
  /// In en, this message translates to:
  /// **'Ingredients'**
  String get planBuilderIngredients;

  /// Section title: preparation steps.
  ///
  /// In en, this message translates to:
  /// **'Method'**
  String get planBuilderMethod;

  /// Empty recipe bank in the meal sheet.
  ///
  /// In en, this message translates to:
  /// **'The recipe bank is empty. Write the meal under “Manual” and save a copy of it to the bank.'**
  String get planBuilderRecipeBankEmpty;

  /// Empty recipe search.
  ///
  /// In en, this message translates to:
  /// **'No recipes match “{query}”.'**
  String planBuilderNoRecipesMatch(String query);

  /// Group header: recipes of the meal's own type.
  ///
  /// In en, this message translates to:
  /// **'{meal} recipes'**
  String planBuilderRecipesOf(String meal);

  /// Group header: recipes of other types.
  ///
  /// In en, this message translates to:
  /// **'Other recipes'**
  String get planBuilderOtherRecipes;

  /// Button under a cut recipe list.
  ///
  /// In en, this message translates to:
  /// **'Show more ({count} left)'**
  String planBuilderShowMoreLeft(int count);

  /// Snackbar.
  ///
  /// In en, this message translates to:
  /// **'Could not save the message.'**
  String get planBuilderMessageSaveFailed;

  /// Title of the day message sheet.
  ///
  /// In en, this message translates to:
  /// **'Day {day} message'**
  String planBuilderDayMessageTitle(int day);

  /// Subtitle of the day message sheet.
  ///
  /// In en, this message translates to:
  /// **'Printed as this day\'s heading in the plan PDF.'**
  String get planBuilderDayMessageSubtitle;

  /// Button.
  ///
  /// In en, this message translates to:
  /// **'Save message'**
  String get planBuilderSaveMessage;

  /// Field label: the message text.
  ///
  /// In en, this message translates to:
  /// **'Text'**
  String get planBuilderMessageText;

  /// Field hint.
  ///
  /// In en, this message translates to:
  /// **'Write a message, or choose one from the bank below'**
  String get planBuilderDayMessageHint;

  /// Label above the message bank.
  ///
  /// In en, this message translates to:
  /// **'From the message bank'**
  String get planBuilderFromMessageBank;

  /// Empty message bank.
  ///
  /// In en, this message translates to:
  /// **'No messages in the bank yet.'**
  String get planBuilderNoMessages;

  /// Error title.
  ///
  /// In en, this message translates to:
  /// **'Could not load the messages'**
  String get planBuilderMessagesLoadFailed;

  /// Title of the drinks sheet.
  ///
  /// In en, this message translates to:
  /// **'Helper drinks'**
  String get planBuilderHelperDrinks;

  /// Subtitle of the drinks sheet.
  ///
  /// In en, this message translates to:
  /// **'Shown with their timing on the drinks page of the plan PDF.'**
  String get planBuilderHelperDrinksSubtitle;

  /// Save button with the number chosen.
  ///
  /// In en, this message translates to:
  /// **'Save ({count})'**
  String planBuilderSaveCount(int count);

  /// Empty drinks bank.
  ///
  /// In en, this message translates to:
  /// **'No drinks in the bank yet. Add them in the drinks library.'**
  String get planBuilderNoDrinks;

  /// Error title.
  ///
  /// In en, this message translates to:
  /// **'Could not load the drinks'**
  String get planBuilderDrinksLoadFailed;

  /// Name shown for a supplement no longer in the bank.
  ///
  /// In en, this message translates to:
  /// **'Supplement'**
  String get planBuilderSupplementFallback;

  /// Sheet title and extras tile.
  ///
  /// In en, this message translates to:
  /// **'Supplements'**
  String get planBuilderSupplements;

  /// Subtitle of the supplements sheet.
  ///
  /// In en, this message translates to:
  /// **'Shown in the plan PDF with the dose and timing written here.'**
  String get planBuilderSupplementsSubtitle;

  /// Button and sheet title.
  ///
  /// In en, this message translates to:
  /// **'Add a supplement'**
  String get planBuilderAddSupplementTitle;

  /// Empty supplements list.
  ///
  /// In en, this message translates to:
  /// **'No supplements in this plan.'**
  String get planBuilderNoSupplements;

  /// Tooltip of a remove button.
  ///
  /// In en, this message translates to:
  /// **'Remove {name}'**
  String planBuilderRemoveNamed(String name);

  /// Snackbar after a supplement is removed.
  ///
  /// In en, this message translates to:
  /// **'Removed {name}.'**
  String planBuilderRemovedNamed(String name);

  /// Snackbar.
  ///
  /// In en, this message translates to:
  /// **'Could not remove.'**
  String get planBuilderRemoveFailed;

  /// Snackbar.
  ///
  /// In en, this message translates to:
  /// **'Could not save the supplement.'**
  String get planBuilderSupplementSaveFailed;

  /// Sheet title.
  ///
  /// In en, this message translates to:
  /// **'Edit supplement'**
  String get planBuilderEditSupplement;

  /// Primary button of a new supplement.
  ///
  /// In en, this message translates to:
  /// **'Add supplement'**
  String get planBuilderAddSupplement;

  /// Primary button when editing a supplement.
  ///
  /// In en, this message translates to:
  /// **'Save supplement'**
  String get planBuilderSaveSupplement;

  /// Label above the supplement chips.
  ///
  /// In en, this message translates to:
  /// **'Supplement'**
  String get planBuilderSupplementLabel;

  /// Marker after a required field's label.
  ///
  /// In en, this message translates to:
  /// **'required'**
  String get planBuilderRequired;

  /// Empty supplement bank.
  ///
  /// In en, this message translates to:
  /// **'The supplement bank is empty. Add supplements in the library first.'**
  String get planBuilderSupplementBankEmpty;

  /// Error title.
  ///
  /// In en, this message translates to:
  /// **'Could not load the supplements'**
  String get planBuilderSupplementsLoadFailed;

  /// Validation message.
  ///
  /// In en, this message translates to:
  /// **'Choose a supplement from the bank.'**
  String get planBuilderPickSupplement;

  /// Field label.
  ///
  /// In en, this message translates to:
  /// **'Dose'**
  String get planBuilderDose;

  /// Field hint.
  ///
  /// In en, this message translates to:
  /// **'e.g. 1000 IU'**
  String get planBuilderDoseHint;

  /// Field label.
  ///
  /// In en, this message translates to:
  /// **'Timing'**
  String get planBuilderTiming;

  /// Field hint.
  ///
  /// In en, this message translates to:
  /// **'e.g. after breakfast'**
  String get planBuilderTimingHint;

  /// Snackbar.
  ///
  /// In en, this message translates to:
  /// **'Saved the allowed and avoid lists.'**
  String get planBuilderFoodListsSaved;

  /// Sheet title and extras tile: allowed and forbidden foods.
  ///
  /// In en, this message translates to:
  /// **'Allowed and avoid'**
  String get planBuilderFoodLists;

  /// A segment with the number chosen in it.
  ///
  /// In en, this message translates to:
  /// **'{label} ({count})'**
  String planBuilderLabelCount(String label, int count);

  /// Hint when no allowed item is ticked.
  ///
  /// In en, this message translates to:
  /// **'Nothing is chosen, so the allowed page will not appear in the PDF.'**
  String get planBuilderNothingChosenAllowed;

  /// Hint when no forbidden item is ticked.
  ///
  /// In en, this message translates to:
  /// **'Nothing is chosen, so the avoid page will not appear in the PDF.'**
  String get planBuilderNothingChosenForbidden;

  /// How many items of the open list are ticked.
  ///
  /// In en, this message translates to:
  /// **'{chosen} of {total} chosen.'**
  String planBuilderChosenOf(int chosen, int total);

  /// Button.
  ///
  /// In en, this message translates to:
  /// **'Select all'**
  String get planBuilderSelectAll;

  /// Button.
  ///
  /// In en, this message translates to:
  /// **'Clear selection'**
  String get planBuilderClearSelection;

  /// Error title.
  ///
  /// In en, this message translates to:
  /// **'Could not load the lists'**
  String get planBuilderListsLoadFailed;

  /// Empty allowed-items library.
  ///
  /// In en, this message translates to:
  /// **'No allowed items in the library yet.'**
  String get planBuilderNoAllowedItems;

  /// Empty forbidden-items library.
  ///
  /// In en, this message translates to:
  /// **'No items to avoid in the library yet.'**
  String get planBuilderNoForbiddenItems;

  /// Sheet title and extras tile.
  ///
  /// In en, this message translates to:
  /// **'Closing message'**
  String get planBuilderClosingMessage;

  /// Subtitle of the closing sheet.
  ///
  /// In en, this message translates to:
  /// **'Shown on the last page of the plan PDF.'**
  String get planBuilderClosingSubtitle;

  /// Closing message: the default one.
  ///
  /// In en, this message translates to:
  /// **'Default'**
  String get planBuilderClosingStandard;

  /// Closing message: chosen from the tips.
  ///
  /// In en, this message translates to:
  /// **'From tips'**
  String get planBuilderClosingFromTips;

  /// Closing message: written by hand.
  ///
  /// In en, this message translates to:
  /// **'Custom'**
  String get planBuilderClosingCustom;

  /// Note under the default closing message, which is shown as printed.
  ///
  /// In en, this message translates to:
  /// **'Printed in Arabic, as the rest of the PDF.'**
  String get planBuilderClosingDefaultNote;

  /// Field label.
  ///
  /// In en, this message translates to:
  /// **'Closing message text'**
  String get planBuilderClosingText;

  /// Empty tips bank.
  ///
  /// In en, this message translates to:
  /// **'No tips in the bank yet.'**
  String get planBuilderNoTips;

  /// Error title.
  ///
  /// In en, this message translates to:
  /// **'Could not load the tips'**
  String get planBuilderTipsLoadFailed;

  /// Snackbar after copying a template.
  ///
  /// In en, this message translates to:
  /// **'Copied the days of {name}\'s plan.'**
  String planBuilderTemplateCopied(String name);

  /// Snackbar.
  ///
  /// In en, this message translates to:
  /// **'Could not copy.'**
  String get planBuilderCopyFailed;

  /// Title / button.
  ///
  /// In en, this message translates to:
  /// **'Start from a template'**
  String get planBuilderStartFromTemplate;

  /// Subtitle of the template sheet.
  ///
  /// In en, this message translates to:
  /// **'Each day\'s meals and message are copied from an earlier plan to the matching day here. Edit the copy freely; the original plan does not change.'**
  String get planBuilderTemplateSubtitle;

  /// Error title.
  ///
  /// In en, this message translates to:
  /// **'Could not load the plans'**
  String get planBuilderPlansLoadFailed;

  /// Empty template list.
  ///
  /// In en, this message translates to:
  /// **'No earlier plans to copy from.'**
  String get planBuilderNoTemplatePlans;

  /// Trailing action on a template plan row.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get planBuilderCopy;

  /// Screen-reader announcement after a dish is moved.
  ///
  /// In en, this message translates to:
  /// **'Moved to {meal}'**
  String planBuilderMovedTo(String meal);

  /// Snackbar; reason is the error description.
  ///
  /// In en, this message translates to:
  /// **'Could not move the meal. {reason}'**
  String planBuilderMoveFailed(String reason);

  /// Screen-reader announcement after a meal block is moved.
  ///
  /// In en, this message translates to:
  /// **'Moved {meal} to position {position}'**
  String planBuilderBlockMoved(String meal, int position);

  /// Snackbar; reason is the error description.
  ///
  /// In en, this message translates to:
  /// **'Could not save the order. {reason}'**
  String planBuilderOrderSaveFailed(String reason);

  /// Snackbar.
  ///
  /// In en, this message translates to:
  /// **'Snack added.'**
  String get planBuilderSnackAdded;

  /// Snackbar.
  ///
  /// In en, this message translates to:
  /// **'Could not add the snack.'**
  String get planBuilderSnackAddFailed;

  /// Snackbar after clearing a snack's name.
  ///
  /// In en, this message translates to:
  /// **'The name is back to “Snack”.'**
  String get planBuilderRenameReset;

  /// Snackbar after naming a snack.
  ///
  /// In en, this message translates to:
  /// **'Named “{name}”.'**
  String planBuilderRenamed(String name);

  /// Snackbar.
  ///
  /// In en, this message translates to:
  /// **'Could not rename.'**
  String get planBuilderRenameFailed;

  /// Confirm title.
  ///
  /// In en, this message translates to:
  /// **'Delete “{meal}”?'**
  String planBuilderDeleteBlockTitle(String meal);

  /// Confirm body: deleting a meal block with its dishes.
  ///
  /// In en, this message translates to:
  /// **'It is deleted from this day with the {count, plural, =1{1 item} other{{count} items}} in it.'**
  String planBuilderDeleteBlockBody(int count);

  /// Button / menu row.
  ///
  /// In en, this message translates to:
  /// **'Delete {name}'**
  String planBuilderDeleteNamed(String name);

  /// Snackbar (masculine noun in Arabic: a snack, a food).
  ///
  /// In en, this message translates to:
  /// **'Deleted {name}.'**
  String planBuilderDeletedNamed(String name);

  /// Snackbar after a dish is deleted (feminine in Arabic).
  ///
  /// In en, this message translates to:
  /// **'Deleted {name}.'**
  String planBuilderMealDeletedNamed(String name);

  /// Subtitle of a dish's menu: its meal and day.
  ///
  /// In en, this message translates to:
  /// **'{meal} · Day {day}'**
  String planBuilderMealOfDay(String meal, int day);

  /// Label above the meal blocks a dish can move to.
  ///
  /// In en, this message translates to:
  /// **'Move to'**
  String get planBuilderMoveTo;

  /// Menu row: move a dish before another dish.
  ///
  /// In en, this message translates to:
  /// **'Serve it before {name}'**
  String planBuilderServeBefore(String name);

  /// Menu row: move a dish after another dish.
  ///
  /// In en, this message translates to:
  /// **'Serve it after {name}'**
  String planBuilderServeAfter(String name);

  /// Menu row: move a block before another.
  ///
  /// In en, this message translates to:
  /// **'Before {meal}'**
  String planBuilderBefore(String meal);

  /// Menu row: move a block after another.
  ///
  /// In en, this message translates to:
  /// **'After {meal}'**
  String planBuilderAfter(String meal);

  /// Menu row and sheet title.
  ///
  /// In en, this message translates to:
  /// **'Name the snack'**
  String get planBuilderRenameSnack;

  /// Confirm title.
  ///
  /// In en, this message translates to:
  /// **'Apply day {day}\'s order to every day?'**
  String planBuilderApplyOrderTitle(int day);

  /// Confirm body.
  ///
  /// In en, this message translates to:
  /// **'The other days take its meal order and snack names. Nothing is deleted: a meal a day lacks is added empty, and extra ones stay at its end.'**
  String get planBuilderApplyOrderBody;

  /// Confirm button.
  ///
  /// In en, this message translates to:
  /// **'Apply to {count, plural, =1{1 day} other{{count} days}}'**
  String planBuilderApplyTo(int count);

  /// Snackbar.
  ///
  /// In en, this message translates to:
  /// **'Applied the order to every day.'**
  String get planBuilderOrderApplied;

  /// Snackbar.
  ///
  /// In en, this message translates to:
  /// **'Could not apply.'**
  String get planBuilderApplyFailed;

  /// Confirm title.
  ///
  /// In en, this message translates to:
  /// **'Delete {name}\'s plan?'**
  String planBuilderDeletePlanTitle(String name);

  /// Confirm body.
  ///
  /// In en, this message translates to:
  /// **'Its days, meals and supplements are deleted with it. This cannot be undone.'**
  String get planBuilderDeletePlanBody;

  /// Menu row and confirm button.
  ///
  /// In en, this message translates to:
  /// **'Delete plan'**
  String get planBuilderDeletePlan;

  /// Snackbar.
  ///
  /// In en, this message translates to:
  /// **'Deleted {name}\'s plan.'**
  String planBuilderPlanDeleted(String name);

  /// Menu row subtitle.
  ///
  /// In en, this message translates to:
  /// **'Copy the days of an earlier plan'**
  String get planBuilderStartFromTemplateHint;

  /// Plan menu row that opens the PDF export sheet (choose the design and colour, then generate).
  ///
  /// In en, this message translates to:
  /// **'Export the PDF'**
  String get planBuilderPreviewPdf;

  /// Error title.
  ///
  /// In en, this message translates to:
  /// **'Could not open the plan'**
  String get planBuilderOpenFailed;

  /// Empty state.
  ///
  /// In en, this message translates to:
  /// **'This plan has no days. Days are created with the plan.'**
  String get planBuilderNoDays;

  /// Plan facts: complete days.
  ///
  /// In en, this message translates to:
  /// **'{done} of {total} complete'**
  String planBuilderCompleteOf(int done, int total);

  /// Plan facts: fasting hours.
  ///
  /// In en, this message translates to:
  /// **'Fasting {hours} h'**
  String planBuilderFasting(int hours);

  /// Plan facts: creation date.
  ///
  /// In en, this message translates to:
  /// **'Created {date}'**
  String planBuilderCreatedOn(String date);

  /// Tooltip.
  ///
  /// In en, this message translates to:
  /// **'Plan options'**
  String get planBuilderPlanOptions;

  /// Small label above the patient's name.
  ///
  /// In en, this message translates to:
  /// **'Plan'**
  String get planBuilderPlanEyebrow;

  /// Button.
  ///
  /// In en, this message translates to:
  /// **'Copy day {day} to the empty days ({count})'**
  String planBuilderCopyToEmptyDays(int day, int count);

  /// Snackbar.
  ///
  /// In en, this message translates to:
  /// **'Copied day {day} to the empty days.'**
  String planBuilderCopiedToEmptyDays(int day);

  /// Snackbar.
  ///
  /// In en, this message translates to:
  /// **'Copied day {day}\'s meals.'**
  String planBuilderDayMealsCopied(int day);

  /// Button.
  ///
  /// In en, this message translates to:
  /// **'Apply this order to every day'**
  String get planBuilderApplyOrderAction;

  /// Name of a meal with no name.
  ///
  /// In en, this message translates to:
  /// **'Meal'**
  String get planBuilderMealFallback;

  /// Name of a meal whose recipe is gone.
  ///
  /// In en, this message translates to:
  /// **'Recipe deleted from the bank'**
  String get planBuilderRecipeDeleted;

  /// Extras tile.
  ///
  /// In en, this message translates to:
  /// **'Drinks'**
  String get planBuilderDrinks;

  /// Extras tile value: nothing chosen.
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get planBuilderNone;

  /// Extras tile value.
  ///
  /// In en, this message translates to:
  /// **'{count} chosen'**
  String planBuilderChosenCount(int count);

  /// Screen-reader label of a day chip.
  ///
  /// In en, this message translates to:
  /// **'Day {day}, {filled} of {total} meal times filled'**
  String planBuilderDayChipSemantics(int day, int filled, int total);

  /// Screen-reader label.
  ///
  /// In en, this message translates to:
  /// **'Day {day} message: none chosen. Add a message'**
  String planBuilderDayMessageEmptySemantics(int day);

  /// Screen-reader label.
  ///
  /// In en, this message translates to:
  /// **'Day {day} message: {message}. Edit'**
  String planBuilderDayMessageSemantics(int day, String message);

  /// Button text when a day has no message.
  ///
  /// In en, this message translates to:
  /// **'A message for day {day}'**
  String planBuilderDayMessageAdd(int day);

  /// Eyebrow of the start card.
  ///
  /// In en, this message translates to:
  /// **'Empty plan'**
  String get planBuilderEmptyPlan;

  /// Start card title.
  ///
  /// In en, this message translates to:
  /// **'Start from a template, then adjust'**
  String get planBuilderEmptyPlanTitle;

  /// Start card body.
  ///
  /// In en, this message translates to:
  /// **'An earlier plan\'s days are copied into this plan as they are.'**
  String get planBuilderEmptyPlanBody;

  /// Button.
  ///
  /// In en, this message translates to:
  /// **'Or add the first meal'**
  String get planBuilderOrAddFirstMeal;

  /// Button.
  ///
  /// In en, this message translates to:
  /// **'Repeat day {day}\'s meals'**
  String planBuilderRepeatDay(int day);

  /// Tooltip of a more button.
  ///
  /// In en, this message translates to:
  /// **'Options for {name}'**
  String planBuilderOptionsFor(String name);

  /// Shown while dragging over a target.
  ///
  /// In en, this message translates to:
  /// **'Drop here'**
  String get planBuilderDropHere;

  /// Empty meal block.
  ///
  /// In en, this message translates to:
  /// **'No meal yet'**
  String get planBuilderNoMealYet;

  /// Tag on a dish whose quantities were adjusted.
  ///
  /// In en, this message translates to:
  /// **'Adjusted quantities'**
  String get planBuilderAdjusted;

  /// Tooltip / screen-reader label of a grip.
  ///
  /// In en, this message translates to:
  /// **'Drag to move {name}'**
  String planBuilderDragToMove(String name);

  /// Screen-reader hint.
  ///
  /// In en, this message translates to:
  /// **'Tap to edit'**
  String get planBuilderTapToEdit;

  /// Screen-reader custom action.
  ///
  /// In en, this message translates to:
  /// **'Move or delete'**
  String get planBuilderMoveOrDelete;

  /// Screen-reader label of the totals bar.
  ///
  /// In en, this message translates to:
  /// **'Day {day}: {filled} of {total} meal times filled, {count, plural, =0{no meals} =1{1 meal} other{{count} meals}}'**
  String planBuilderTotalsSemantics(int day, int filled, int total, int count);

  /// Day chip and totals bar.
  ///
  /// In en, this message translates to:
  /// **'Day {day}'**
  String planBuilderDayChip(int day);

  /// Portions of a food or a food group in a meal; count picks the plural form, portions is the same number formatted ('1', '2.5').
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{{portions} portion} other{{portions} portions}}'**
  String planBuilderPortions(num count, String portions);

  /// Button between meal blocks.
  ///
  /// In en, this message translates to:
  /// **'Snack here'**
  String get planBuilderSnackHere;

  /// Rename sheet subtitle.
  ///
  /// In en, this message translates to:
  /// **'The name shows in the plan and its PDF. Leave it empty to go back to “Snack”.'**
  String get planBuilderRenameSubtitle;

  /// Field hint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Morning snack'**
  String get planBuilderRenameHint;

  /// Snackbar after loading the next page failed.
  ///
  /// In en, this message translates to:
  /// **'Could not load more.'**
  String get plansLoadMoreFailed;

  /// Confirm dialog title.
  ///
  /// In en, this message translates to:
  /// **'Delete {name}\'s plan?'**
  String plansDeleteTitle(String name);

  /// Confirm dialog body.
  ///
  /// In en, this message translates to:
  /// **'Its days, meals and supplements are deleted with it. This cannot be undone.'**
  String get plansDeleteBody;

  /// Destructive button / menu row.
  ///
  /// In en, this message translates to:
  /// **'Delete plan'**
  String get plansDeletePlan;

  /// Snackbar after a delete.
  ///
  /// In en, this message translates to:
  /// **'{name}\'s plan was deleted.'**
  String plansDeleted(String name);

  /// Menu row.
  ///
  /// In en, this message translates to:
  /// **'Open plan'**
  String get plansOpenPlan;

  /// Plan card menu row that opens the PDF export sheet (choose the design and colour, then generate).
  ///
  /// In en, this message translates to:
  /// **'Export the PDF'**
  String get plansPreviewPdf;

  /// Search field hint.
  ///
  /// In en, this message translates to:
  /// **'Search by patient name'**
  String get plansSearchHint;

  /// Inline error above a list that failed to refresh.
  ///
  /// In en, this message translates to:
  /// **'Could not refresh the plans'**
  String get plansRefreshFailed;

  /// Inline error when the list failed to load.
  ///
  /// In en, this message translates to:
  /// **'Could not load the plans'**
  String get plansLoadFailed;

  /// Empty state.
  ///
  /// In en, this message translates to:
  /// **'No plans yet.'**
  String get plansEmpty;

  /// Empty state action.
  ///
  /// In en, this message translates to:
  /// **'Create the first plan'**
  String get plansCreateFirst;

  /// Empty search result.
  ///
  /// In en, this message translates to:
  /// **'No results for “{query}”.'**
  String plansNoResults(String query);

  /// Section header: plans in progress today.
  ///
  /// In en, this message translates to:
  /// **'Running now'**
  String get plansRunningNow;

  /// Section header: plans not in progress.
  ///
  /// In en, this message translates to:
  /// **'Not running'**
  String get plansNotRunning;

  /// Semantics label of a running plan card.
  ///
  /// In en, this message translates to:
  /// **'{name}\'s plan, day {day} of {total}. Open'**
  String plansRunningSemantic(String name, int day, int total);

  /// Before the large day number on a running plan card: Day 3 of 7.
  ///
  /// In en, this message translates to:
  /// **'Day'**
  String get plansDayWord;

  /// After the large day number on a running plan card: Day 3 of 7.
  ///
  /// In en, this message translates to:
  /// **'of {total}'**
  String plansOfTotal(int total);

  /// A plan's fasting window.
  ///
  /// In en, this message translates to:
  /// **'{hours}-hour fast'**
  String plansFastingHours(int hours);

  /// Tooltip of the PDF button on a plan card.
  ///
  /// In en, this message translates to:
  /// **'PDF of {name}\'s plan'**
  String plansPdfTooltip(String name);

  /// Tooltip of the menu button on a plan.
  ///
  /// In en, this message translates to:
  /// **'Options for {name}\'s plan'**
  String plansOptionsTooltip(String name);

  /// A plan whose last day has passed.
  ///
  /// In en, this message translates to:
  /// **'Finished'**
  String get plansFinished;

  /// Snackbar after a failed create.
  ///
  /// In en, this message translates to:
  /// **'Could not create the plan.'**
  String get plansCreateFailed;

  /// New plan sheet subtitle.
  ///
  /// In en, this message translates to:
  /// **'The days start empty; then you build them meal by meal.'**
  String get plansNewSubtitle;

  /// New plan sheet primary button.
  ///
  /// In en, this message translates to:
  /// **'Create plan'**
  String get plansCreate;

  /// Above the targets carried over from the calculator.
  ///
  /// In en, this message translates to:
  /// **'From the quick calculation · saved in the plan and printed in its PDF'**
  String get plansFromCalculator;

  /// Daily calorie target.
  ///
  /// In en, this message translates to:
  /// **'{kcal} kcal a day'**
  String plansKcalPerDay(int kcal);

  /// Daily macro targets.
  ///
  /// In en, this message translates to:
  /// **'Protein {protein} g · carbs {carb} g · fat {fat} g'**
  String plansMacroLine(int protein, int carb, int fat);

  /// Label above the patient chips.
  ///
  /// In en, this message translates to:
  /// **'Who is the plan for?'**
  String get plansWhoFor;

  /// Search field hint in the new plan sheet.
  ///
  /// In en, this message translates to:
  /// **'Search for a patient'**
  String get plansSearchPatient;

  /// Hint while no patient is chosen.
  ///
  /// In en, this message translates to:
  /// **'Choose a patient or add a new name.'**
  String get plansPickPatient;

  /// Field label.
  ///
  /// In en, this message translates to:
  /// **'Patient\'s name'**
  String get plansPatientName;

  /// Field hint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Sara Ahmed'**
  String get plansPatientNameHint;

  /// Label above the length chips.
  ///
  /// In en, this message translates to:
  /// **'Plan length'**
  String get plansDuration;

  /// Chip that reveals a day count stepper.
  ///
  /// In en, this message translates to:
  /// **'Other length'**
  String get plansOtherDuration;

  /// Stepper label.
  ///
  /// In en, this message translates to:
  /// **'Number of days'**
  String get plansDayCount;

  /// Unit and range under the day count stepper.
  ///
  /// In en, this message translates to:
  /// **'days · 1 to 31'**
  String get plansDayCountUnit;

  /// Validation message.
  ///
  /// In en, this message translates to:
  /// **'The plan must last at least one day.'**
  String get plansDurationMin;

  /// Switch title.
  ///
  /// In en, this message translates to:
  /// **'Intermittent fasting'**
  String get plansFasting;

  /// Switch subtitle.
  ///
  /// In en, this message translates to:
  /// **'The hours and their notes appear in the plan PDF.'**
  String get plansFastingSubtitle;

  /// Stepper label.
  ///
  /// In en, this message translates to:
  /// **'Fasting hours'**
  String get plansFastingHoursLabel;

  /// Unit after the fasting hours stepper.
  ///
  /// In en, this message translates to:
  /// **'hours'**
  String get plansHoursUnit;

  /// Validation message.
  ///
  /// In en, this message translates to:
  /// **'Fasting must last at least one hour.'**
  String get plansFastingHoursMin;

  /// Field label.
  ///
  /// In en, this message translates to:
  /// **'Fasting notes'**
  String get plansFastingNotes;

  /// Field hint.
  ///
  /// In en, this message translates to:
  /// **'e.g. eat from 12 noon to 8 pm'**
  String get plansFastingNotesHint;

  /// Field label.
  ///
  /// In en, this message translates to:
  /// **'General notes'**
  String get plansGeneralNotes;

  /// Field helper.
  ///
  /// In en, this message translates to:
  /// **'Shown on the notes page of the plan PDF.'**
  String get plansGeneralNotesHelper;

  /// Before the dietitian's name (shown in bold).
  ///
  /// In en, this message translates to:
  /// **'Dietitian: '**
  String get plansDietitianPrefix;

  /// Tooltip on the + button in the bottom navigation.
  ///
  /// In en, this message translates to:
  /// **'Create'**
  String get routingCreate;

  /// Screen-reader label of the + button in the bottom navigation.
  ///
  /// In en, this message translates to:
  /// **'Create: a patient, a plan, a quick calculation or a food'**
  String get routingCreateSemantics;

  /// Title of the + sheet: four ways to start something.
  ///
  /// In en, this message translates to:
  /// **'Start'**
  String get routingCreateSheetTitle;

  /// Line under 'New patient' in the + sheet.
  ///
  /// In en, this message translates to:
  /// **'Their record, measurements and plans'**
  String get routingCreatePatientLine;

  /// Line under 'New plan' in the + sheet.
  ///
  /// In en, this message translates to:
  /// **'For a current or new patient'**
  String get routingCreatePlanLine;

  /// + sheet entry that opens the calculator.
  ///
  /// In en, this message translates to:
  /// **'Quick calculation'**
  String get routingCreateQuickCalc;

  /// Line under 'Quick calculation' in the + sheet.
  ///
  /// In en, this message translates to:
  /// **'Calories, macros and exchanges'**
  String get routingCreateQuickCalcLine;

  /// Line under 'New food' in the + sheet.
  ///
  /// In en, this message translates to:
  /// **'Into the food bank'**
  String get routingCreateFoodLine;

  /// Screen-reader label of one + sheet entry: its title, then its line.
  ///
  /// In en, this message translates to:
  /// **'{title}. {line}'**
  String routingCreateEntrySemantics(String title, String line);

  /// Library name.
  ///
  /// In en, this message translates to:
  /// **'Recipes'**
  String get routingLibraryRecipes;

  /// One item of the recipes library (lower case).
  ///
  /// In en, this message translates to:
  /// **'recipe'**
  String get routingLibraryRecipe;

  /// What the recipes library is for.
  ///
  /// In en, this message translates to:
  /// **'Meals the plan\'s days are picked from'**
  String get routingLibraryRecipesLine;

  /// Library name.
  ///
  /// In en, this message translates to:
  /// **'Drinks'**
  String get routingLibraryDrinks;

  /// One item of the drinks library (lower case).
  ///
  /// In en, this message translates to:
  /// **'drink'**
  String get routingLibraryDrink;

  /// What the drinks library is for.
  ///
  /// In en, this message translates to:
  /// **'Helper drinks and when to have them'**
  String get routingLibraryDrinksLine;

  /// Library name.
  ///
  /// In en, this message translates to:
  /// **'Supplements'**
  String get routingLibrarySupplements;

  /// One item of the supplements library (lower case).
  ///
  /// In en, this message translates to:
  /// **'supplement'**
  String get routingLibrarySupplement;

  /// What the supplements library is for.
  ///
  /// In en, this message translates to:
  /// **'With their doses and default timing'**
  String get routingLibrarySupplementsLine;

  /// Library name.
  ///
  /// In en, this message translates to:
  /// **'Tips'**
  String get routingLibraryTips;

  /// One item of the tips library (lower case).
  ///
  /// In en, this message translates to:
  /// **'tip'**
  String get routingLibraryTip;

  /// What the tips library is for.
  ///
  /// In en, this message translates to:
  /// **'The closing message at the end of a plan'**
  String get routingLibraryTipsLine;

  /// Library name: the motivational messages.
  ///
  /// In en, this message translates to:
  /// **'Messages'**
  String get routingLibraryMessages;

  /// One item of the messages library (lower case).
  ///
  /// In en, this message translates to:
  /// **'message'**
  String get routingLibraryMessage;

  /// What the messages library is for.
  ///
  /// In en, this message translates to:
  /// **'The heading of each day in a plan'**
  String get routingLibraryMessagesLine;

  /// Library name: the allowed / avoid food lists.
  ///
  /// In en, this message translates to:
  /// **'Allowed and avoid'**
  String get routingLibraryFoodLists;

  /// One item of the allowed / avoid lists (lower case).
  ///
  /// In en, this message translates to:
  /// **'item'**
  String get routingLibraryFoodListItem;

  /// What the allowed / avoid library is for.
  ///
  /// In en, this message translates to:
  /// **'Food lists for each plan'**
  String get routingLibraryFoodListsLine;

  /// Page title.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsTitle;

  /// Section header.
  ///
  /// In en, this message translates to:
  /// **'Clinic'**
  String get settingsClinicSection;

  /// Section header.
  ///
  /// In en, this message translates to:
  /// **'Preferences'**
  String get settingsPreferencesSection;

  /// Switch.
  ///
  /// In en, this message translates to:
  /// **'Light vibration on save'**
  String get settingsHaptics;

  /// Switch subtitle.
  ///
  /// In en, this message translates to:
  /// **'Only when saving, adding, deleting and sharing. It turns back on when the app is reopened.'**
  String get settingsHapticsHint;

  /// Section header.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get settingsAboutSection;

  /// Row: open the licences page.
  ///
  /// In en, this message translates to:
  /// **'Licences'**
  String get settingsLicenses;

  /// Row subtitle.
  ///
  /// In en, this message translates to:
  /// **'Fonts, icons and libraries'**
  String get settingsLicensesHint;

  /// Screen-reader label of the theme preview.
  ///
  /// In en, this message translates to:
  /// **'Preview: {mode}'**
  String settingsAppearancePreview(String mode);

  /// Snackbar.
  ///
  /// In en, this message translates to:
  /// **'Could not sign out.'**
  String get settingsSignOutFailed;

  /// Error title.
  ///
  /// In en, this message translates to:
  /// **'Could not load the subscription history'**
  String get settingsHistoryLoadFailed;

  /// Marker after a required field's label.
  ///
  /// In en, this message translates to:
  /// **'required'**
  String get widgetsFieldRequired;

  /// Screen-reader label of a number stepper: its label, value and unit.
  ///
  /// In en, this message translates to:
  /// **'{label}, {value} {unit}'**
  String widgetsStepperValue(String label, String value, String unit);

  /// Hint in an empty compact number field.
  ///
  /// In en, this message translates to:
  /// **'Type'**
  String get widgetsStepperHint;

  /// Tooltip on a stepper's minus button.
  ///
  /// In en, this message translates to:
  /// **'Decrease {label}'**
  String widgetsStepperDecrease(String label);

  /// Tooltip on a stepper's plus button.
  ///
  /// In en, this message translates to:
  /// **'Increase {label}'**
  String widgetsStepperIncrease(String label);

  /// Short carbohydrate label in charts and chips.
  ///
  /// In en, this message translates to:
  /// **'Carbs'**
  String get widgetsMacroCarbs;

  /// One day in the screen-reader summary of the week chart.
  ///
  /// In en, this message translates to:
  /// **'{day} {count}'**
  String widgetsWeekdayCount(String day, int count);

  /// Screen-reader summary of the week chart. {plans} is a counted phrase ('3 plans'); {days} lists each day with its count.
  ///
  /// In en, this message translates to:
  /// **'Last seven days: {plans}. {days}'**
  String widgetsWeekBarsSummary(String plans, String days);

  /// Snackbar when an action fails and the caller gave no message.
  ///
  /// In en, this message translates to:
  /// **'Could not complete that.'**
  String get widgetsActionFailed;

  /// Snackbar: what failed, then why.
  ///
  /// In en, this message translates to:
  /// **'{failure} {reason}'**
  String widgetsFailureWithReason(String failure, String reason);

  /// Error: the PDF service is not configured in this build.
  ///
  /// In en, this message translates to:
  /// **'This build is not connected to the file service.'**
  String get widgetsErrorPdfNotConfigured;

  /// Error: the server refused because the subscription ended.
  ///
  /// In en, this message translates to:
  /// **'Your subscription has ended. Your data is kept; renew it with the administrator.'**
  String get widgetsErrorSubscriptionExpired;

  /// Error: the account is disabled.
  ///
  /// In en, this message translates to:
  /// **'This account is suspended. Contact the administrator.'**
  String get widgetsErrorAccountDisabled;

  /// Error: a password change is required before anything else.
  ///
  /// In en, this message translates to:
  /// **'Change your temporary password first.'**
  String get widgetsErrorPasswordChangeRequired;

  /// Error: the signed-in user has no app account.
  ///
  /// In en, this message translates to:
  /// **'This user has no account in the app.'**
  String get widgetsErrorNoAccount;

  /// Error: a request timed out.
  ///
  /// In en, this message translates to:
  /// **'The server took too long to answer.'**
  String get widgetsErrorTimeout;

  /// Error: any other failure.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong on the server. Saved data is not affected.'**
  String get widgetsErrorServer;

  /// Error: a public food was made private, deleted or hidden since the list loaded.
  ///
  /// In en, this message translates to:
  /// **'This food is no longer shared: its owner stopped sharing it or an administrator hid it.'**
  String get widgetsErrorFoodNoLongerShared;

  /// Error: a recipe photo or clinic logo is over the 2 MB upload limit after compression.
  ///
  /// In en, this message translates to:
  /// **'This image is over 2 MB, even after compressing it. Choose a smaller image.'**
  String get widgetsErrorImageTooLarge;

  /// Error: the picked file for a recipe photo or clinic logo is not a supported image.
  ///
  /// In en, this message translates to:
  /// **'This file is not a JPEG, PNG or WebP image. Choose another image.'**
  String get widgetsErrorNotAnImage;

  /// Snackbar when the photo library cannot be opened.
  ///
  /// In en, this message translates to:
  /// **'Could not open your photos. Check the app\'s photo access, then try again.'**
  String get widgetsProfilePhotosFailed;

  /// Validator on the clinic email field.
  ///
  /// In en, this message translates to:
  /// **'Invalid email.'**
  String get widgetsProfileEmailInvalid;

  /// Snackbar after saving the clinic profile.
  ///
  /// In en, this message translates to:
  /// **'Clinic profile saved.'**
  String get widgetsProfileSaved;

  /// Error title when the clinic profile fails to load.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load the clinic profile'**
  String get widgetsProfileLoadFailed;

  /// Screen-reader label of the logo preview.
  ///
  /// In en, this message translates to:
  /// **'Clinic logo'**
  String get widgetsProfileLogo;

  /// Screen-reader label when there is no logo.
  ///
  /// In en, this message translates to:
  /// **'No logo'**
  String get widgetsProfileNoLogo;

  /// Button.
  ///
  /// In en, this message translates to:
  /// **'Change logo'**
  String get widgetsProfileChangeLogo;

  /// Button.
  ///
  /// In en, this message translates to:
  /// **'Add logo'**
  String get widgetsProfileAddLogo;

  /// Heading above the contact fields.
  ///
  /// In en, this message translates to:
  /// **'Contact (printed in the PDF footer)'**
  String get widgetsProfileContactSection;

  /// Validator on the phone field.
  ///
  /// In en, this message translates to:
  /// **'The number is too long.'**
  String get widgetsProfilePhoneTooLong;

  /// Field label.
  ///
  /// In en, this message translates to:
  /// **'Address'**
  String get widgetsProfileAddress;

  /// Validator on the address field.
  ///
  /// In en, this message translates to:
  /// **'The address is too long.'**
  String get widgetsProfileAddressTooLong;

  /// Name used for an unnamed ingredient in the preparation sheet's title.
  ///
  /// In en, this message translates to:
  /// **'Ingredient'**
  String get widgetsIngredientFallback;

  /// Link under an ingredient that opens its preparation.
  ///
  /// In en, this message translates to:
  /// **'+ Preparation for this ingredient'**
  String get widgetsSubRecipeAdd;

  /// Link under an ingredient that has a preparation.
  ///
  /// In en, this message translates to:
  /// **'Preparation: {ingredients, plural, =1{1 ingredient} other{{ingredients} ingredients}} · {steps, plural, =1{1 step} other{{steps} steps}} — edit'**
  String widgetsSubRecipeSummary(int ingredients, int steps);

  /// Hint in an ingredient line.
  ///
  /// In en, this message translates to:
  /// **'Ingredient {number}'**
  String widgetsIngredientHint(int number);

  /// Hint in the amount field of an ingredient line.
  ///
  /// In en, this message translates to:
  /// **'Amount'**
  String get widgetsAmountHint;

  /// Hint in the unit field of an ingredient line.
  ///
  /// In en, this message translates to:
  /// **'Unit'**
  String get widgetsUnitHint;

  /// Tooltip.
  ///
  /// In en, this message translates to:
  /// **'Delete ingredient {number}'**
  String widgetsIngredientDelete(int number);

  /// Button.
  ///
  /// In en, this message translates to:
  /// **'Add ingredient'**
  String get widgetsIngredientAdd;

  /// Hint in a preparation step.
  ///
  /// In en, this message translates to:
  /// **'Step {number}'**
  String widgetsStepHint(int number);

  /// Tooltip.
  ///
  /// In en, this message translates to:
  /// **'Delete step {number}'**
  String widgetsStepDelete(int number);

  /// Button.
  ///
  /// In en, this message translates to:
  /// **'Add step'**
  String get widgetsStepAdd;

  /// Title of an ingredient's preparation sheet.
  ///
  /// In en, this message translates to:
  /// **'Preparation: {name}'**
  String widgetsSubRecipeTitle(String name);

  /// Subtitle of the preparation sheet.
  ///
  /// In en, this message translates to:
  /// **'Shown under the ingredient in the plan\'s PDF.'**
  String get widgetsSubRecipeSubtitle;

  /// Button.
  ///
  /// In en, this message translates to:
  /// **'Save preparation'**
  String get widgetsSubRecipeSave;

  /// Section heading.
  ///
  /// In en, this message translates to:
  /// **'Ingredients'**
  String get widgetsIngredients;

  /// Section heading.
  ///
  /// In en, this message translates to:
  /// **'Steps'**
  String get widgetsSteps;

  /// Why a plan PDF could not be made.
  ///
  /// In en, this message translates to:
  /// **'This plan is too large to turn into a PDF. Shorten long notes or remove some meals, then try again.'**
  String get corePdfExportTooLarge;

  /// Why a plan PDF could not be made.
  ///
  /// In en, this message translates to:
  /// **'A PDF of yours is still being made. Wait for it to finish, then try again.'**
  String get corePdfExportAlreadyExporting;

  /// Settings: note under the read-only clinic profile; the dietitian cannot edit it.
  ///
  /// In en, this message translates to:
  /// **'Your administrator manages these details.'**
  String get profileManagedByAdmin;

  /// Clinic profile field: the clinic's name printed on every plan.
  ///
  /// In en, this message translates to:
  /// **'Clinic name'**
  String get profileClinicNameLabel;

  /// Clinic profile: the dietitian's photo (also its screen-reader label).
  ///
  /// In en, this message translates to:
  /// **'Dietitian\'s photo'**
  String get profilePhoto;

  /// Screen-reader label of the photo placeholder when no photo is set.
  ///
  /// In en, this message translates to:
  /// **'No photo'**
  String get profileNoPhoto;

  /// Admin profile sheet: button that picks a photo when none is set.
  ///
  /// In en, this message translates to:
  /// **'Add photo'**
  String get profileAddPhoto;

  /// Admin profile sheet: button that picks a new photo.
  ///
  /// In en, this message translates to:
  /// **'Change photo'**
  String get profileChangePhoto;

  /// Screen-reader text for a clinic profile value that is empty (shown as a dash).
  ///
  /// In en, this message translates to:
  /// **'not set'**
  String get profileNotSet;

  /// Settings row, sheet title and button that change the account's password.
  ///
  /// In en, this message translates to:
  /// **'Change password'**
  String get settingsChangePassword;

  /// Change password sheet: lead under the title.
  ///
  /// In en, this message translates to:
  /// **'Enter your current password, then the new one. You stay signed in on this device.'**
  String get settingsChangePasswordLead;

  /// Snackbar after the password was changed from Settings.
  ///
  /// In en, this message translates to:
  /// **'Password changed.'**
  String get settingsPasswordChanged;

  /// Change password sheet: the new password is the same as the current one.
  ///
  /// In en, this message translates to:
  /// **'Choose a password different from your current one.'**
  String get settingsPasswordSameAsCurrent;

  /// Change password sheet: field for the password in use now.
  ///
  /// In en, this message translates to:
  /// **'Current password'**
  String get currentPasswordLabel;

  /// Change password: the server refused the current password given.
  ///
  /// In en, this message translates to:
  /// **'The current password is not correct.'**
  String get authCurrentPasswordWrong;

  /// Admin dietitian detail: section header of the clinic profile.
  ///
  /// In en, this message translates to:
  /// **'Clinic profile'**
  String get adminProfileSection;

  /// Admin dietitian detail: button that opens the clinic profile sheet.
  ///
  /// In en, this message translates to:
  /// **'Edit clinic profile'**
  String get adminProfileEdit;

  /// Admin clinic profile sheet: title.
  ///
  /// In en, this message translates to:
  /// **'Clinic profile'**
  String get adminProfileEditTitle;

  /// Admin profile sheet: button that removes the clinic logo.
  ///
  /// In en, this message translates to:
  /// **'Remove logo'**
  String get adminProfileRemoveLogo;

  /// Admin profile sheet: button that removes the dietitian's photo.
  ///
  /// In en, this message translates to:
  /// **'Remove photo'**
  String get adminProfileRemovePhoto;

  /// Admin profile sheet: helper under the dietitian's name field.
  ///
  /// In en, this message translates to:
  /// **'The signature on every plan.'**
  String get adminProfileNameHelper;

  /// Admin profile sheet: helper under the clinic name field.
  ///
  /// In en, this message translates to:
  /// **'On the cover and in the footer of every plan.'**
  String get adminProfileClinicHelper;

  /// Admin profile sheet: lead under the title; name is the dietitian's full name.
  ///
  /// In en, this message translates to:
  /// **'What {name}\'s plans print: the cover, the signature and the footer.'**
  String adminProfileEditLead(String name);

  /// Heading for the plan's style (recipes, portions or mixed) in the new-plan sheet, the plan's settings strip and the style sheet's title.
  ///
  /// In en, this message translates to:
  /// **'Plan style'**
  String get planStyleLabel;

  /// Plan style: meals are dishes (recipes or hand-written). A short segment label.
  ///
  /// In en, this message translates to:
  /// **'Recipes'**
  String get planStyleRecipes;

  /// Plan style: meals are exchange-list portions. A short segment label.
  ///
  /// In en, this message translates to:
  /// **'Portions'**
  String get planStylePortions;

  /// Plan style: meals mix dishes and portions. A short segment label.
  ///
  /// In en, this message translates to:
  /// **'Mixed'**
  String get planStyleMixed;

  /// One-line explanation under the style switch when Recipes is chosen.
  ///
  /// In en, this message translates to:
  /// **'Meals are dishes: recipes from your bank or written by hand.'**
  String get planStyleRecipesHint;

  /// One-line explanation under the style switch when Portions is chosen.
  ///
  /// In en, this message translates to:
  /// **'Meals are exchange portions: a number of servings from a food group, or a specific food.'**
  String get planStylePortionsHint;

  /// One-line explanation under the style switch when Mixed is chosen.
  ///
  /// In en, this message translates to:
  /// **'Meals hold dishes and portions together, in the order you add them.'**
  String get planStyleMixedHint;

  /// Subtitle of the sheet that changes an existing plan's style.
  ///
  /// In en, this message translates to:
  /// **'Sets what Add puts in a meal and how the PDF lays out each day. Nothing already in the plan changes.'**
  String get planStyleSheetSubtitle;

  /// Snackbar after the plan's style is changed; style is the style's name (Recipes, Portions or Mixed).
  ///
  /// In en, this message translates to:
  /// **'Plan style: {style}.'**
  String planStyleSaved(String style);

  /// Tooltip of a meal block's button that adds a portion (a food group count or a specific food); meal is the meal's name.
  ///
  /// In en, this message translates to:
  /// **'Add a portion to {meal}'**
  String planBuilderAddPortionTo(String meal);

  /// Tooltip of a meal block's button that adds a dish (a recipe or a hand-written meal); meal is the meal's name.
  ///
  /// In en, this message translates to:
  /// **'Add a dish to {meal}'**
  String planBuilderAddDishTo(String meal);

  /// Title of the small sheet in a mixed plan that asks whether to add a dish or a portion; meal is the meal's name.
  ///
  /// In en, this message translates to:
  /// **'What to add to {meal}'**
  String planBuilderAddKindTitle(String meal);

  /// Choice in the add sheet: add a dish.
  ///
  /// In en, this message translates to:
  /// **'A dish'**
  String get planBuilderKindDish;

  /// Line under 'A dish' in the add sheet.
  ///
  /// In en, this message translates to:
  /// **'A recipe from your bank, or one you write'**
  String get planBuilderKindDishHint;

  /// Choice in the add sheet: add a portion.
  ///
  /// In en, this message translates to:
  /// **'A portion'**
  String get planBuilderKindPortion;

  /// Line under 'A portion' in the add sheet.
  ///
  /// In en, this message translates to:
  /// **'A number of servings from a food group, or a specific food'**
  String get planBuilderKindPortionHint;

  /// Line at the end of a meal block in a portions or mixed plan; list is like '2 Starch · 1 Protein'.
  ///
  /// In en, this message translates to:
  /// **'Exchanges: {list}'**
  String planBuilderBlockExchanges(String list);

  /// Day totals in the bar at the bottom of the builder in a portions or mixed plan; list is like '2 Milk · 6 Starch · 5 Protein'.
  ///
  /// In en, this message translates to:
  /// **'Day exchanges: {list}'**
  String planBuilderDayExchanges(String list);

  /// Selected chip in the food picker when it is limited to one food group; tap to show every food. group is the group's name.
  ///
  /// In en, this message translates to:
  /// **'Only {group}'**
  String planBuilderGroupOnly(String group);

  /// Empty state in the food picker limited to one food group; group is the group's name.
  ///
  /// In en, this message translates to:
  /// **'No foods from {group} here.'**
  String planBuilderNoGroupFoods(String group);

  /// Title of the sheet that adds a portion; meal is the meal's name.
  ///
  /// In en, this message translates to:
  /// **'A portion for {meal}'**
  String portionSheetTitle(String meal);

  /// Title of the sheet that edits a portion already in a meal.
  ///
  /// In en, this message translates to:
  /// **'Edit portion'**
  String get portionSheetEditTitle;

  /// Label above the six food groups in the portion sheet.
  ///
  /// In en, this message translates to:
  /// **'Food group'**
  String get portionSheetGroup;

  /// Hint in the portion sheet while no food group is chosen.
  ///
  /// In en, this message translates to:
  /// **'Pick a food group, or choose a specific food below.'**
  String get portionSheetPickGroup;

  /// Label of the portion's optional note for the patient.
  ///
  /// In en, this message translates to:
  /// **'Note (optional)'**
  String get portionSheetNote;

  /// Hint in the portion note field.
  ///
  /// In en, this message translates to:
  /// **'For example: bread, rice or pasta'**
  String get portionSheetNoteHint;

  /// Button in the portion sheet that opens the food bank picker (limited to the chosen group).
  ///
  /// In en, this message translates to:
  /// **'Choose a specific food instead'**
  String get portionSheetSpecificFood;

  /// Snackbar after a portion is edited.
  ///
  /// In en, this message translates to:
  /// **'Portion saved.'**
  String get portionSheetSaved;

  /// Measurement name: body weight.
  ///
  /// In en, this message translates to:
  /// **'Weight'**
  String get measureWeight;

  /// Measurement name: height.
  ///
  /// In en, this message translates to:
  /// **'Height'**
  String get measureHeight;

  /// Measurement name: the weight the patient aims for.
  ///
  /// In en, this message translates to:
  /// **'Target weight'**
  String get measureTargetWeight;

  /// Measurement name: waist circumference.
  ///
  /// In en, this message translates to:
  /// **'Waist'**
  String get measureWaist;

  /// Measurement name: hip circumference.
  ///
  /// In en, this message translates to:
  /// **'Hips'**
  String get measureHip;

  /// Measurement name: neck circumference.
  ///
  /// In en, this message translates to:
  /// **'Neck'**
  String get measureNeck;

  /// Measurement name: chest circumference.
  ///
  /// In en, this message translates to:
  /// **'Chest'**
  String get measureChest;

  /// Measurement name: mid upper arm circumference.
  ///
  /// In en, this message translates to:
  /// **'Upper arm'**
  String get measureArm;

  /// Measurement name: thigh circumference.
  ///
  /// In en, this message translates to:
  /// **'Thigh'**
  String get measureThigh;

  /// Measurement name: calf circumference.
  ///
  /// In en, this message translates to:
  /// **'Calf'**
  String get measureCalf;

  /// Measurement name: body fat percentage.
  ///
  /// In en, this message translates to:
  /// **'Body fat'**
  String get measureBodyFat;

  /// Measurement name: fat mass in kilograms (from a body composition scale).
  ///
  /// In en, this message translates to:
  /// **'Fat mass'**
  String get measureFatMass;

  /// Measurement name: muscle mass in kilograms (from a body composition scale).
  ///
  /// In en, this message translates to:
  /// **'Muscle mass'**
  String get measureMuscleMass;

  /// Measurement name: total body water percentage.
  ///
  /// In en, this message translates to:
  /// **'Body water'**
  String get measureBodyWater;

  /// Measurement name: bone mass in kilograms.
  ///
  /// In en, this message translates to:
  /// **'Bone mass'**
  String get measureBoneMass;

  /// Measurement name: the visceral fat rating a body composition scale shows (a level, no unit).
  ///
  /// In en, this message translates to:
  /// **'Visceral fat level'**
  String get measureVisceralFat;

  /// Measurement name: basal metabolic rate as the body composition scale reports it.
  ///
  /// In en, this message translates to:
  /// **'BMR from the scale'**
  String get measureBmr;

  /// Measurement name: the upper blood pressure number.
  ///
  /// In en, this message translates to:
  /// **'Systolic'**
  String get measureSystolic;

  /// Measurement name: the lower blood pressure number.
  ///
  /// In en, this message translates to:
  /// **'Diastolic'**
  String get measureDiastolic;

  /// Measurement name: resting heart rate.
  ///
  /// In en, this message translates to:
  /// **'Resting heart rate'**
  String get measureRestingHr;

  /// Calculated value: body mass index.
  ///
  /// In en, this message translates to:
  /// **'BMI'**
  String get measureBmi;

  /// Calculated value: waist divided by hips.
  ///
  /// In en, this message translates to:
  /// **'Waist-to-hip ratio'**
  String get measureWhr;

  /// Heading of the systolic/diastolic pair.
  ///
  /// In en, this message translates to:
  /// **'Blood pressure'**
  String get measureBloodPressure;

  /// A blood pressure reading, systolic over diastolic; both are formatted numbers.
  ///
  /// In en, this message translates to:
  /// **'{systolic}/{diastolic}'**
  String measureBloodPressureValue(String systolic, String diastolic);

  /// Section of the measurement sheet: weight, height, target weight, BMI.
  ///
  /// In en, this message translates to:
  /// **'Basics'**
  String get measureGroupBasic;

  /// Section of the measurement sheet: waist, hips and other circumferences.
  ///
  /// In en, this message translates to:
  /// **'Circumferences'**
  String get measureGroupCircumferences;

  /// Section of the measurement sheet: values from a body composition scale such as InBody.
  ///
  /// In en, this message translates to:
  /// **'Body composition'**
  String get measureGroupComposition;

  /// Section of the measurement sheet: blood pressure, heart rate and notes.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get measureGroupOther;

  /// Section of the measurement sheet with the fields the dietitian added.
  ///
  /// In en, this message translates to:
  /// **'Your fields'**
  String get measureGroupCustom;

  /// Millimetres of mercury, the blood pressure unit, after a number.
  ///
  /// In en, this message translates to:
  /// **'mmHg'**
  String get unitMmHg;

  /// Beats per minute, after a number.
  ///
  /// In en, this message translates to:
  /// **'bpm'**
  String get unitBpm;

  /// Body mass index unit, after a number.
  ///
  /// In en, this message translates to:
  /// **'kg/m²'**
  String get unitBmi;

  /// A measurement name with its unit, as in a table heading or a chart title.
  ///
  /// In en, this message translates to:
  /// **'{label} ({unit})'**
  String measureWithUnit(String label, String unit);

  /// Title of the measurement sheet when editing a saved entry.
  ///
  /// In en, this message translates to:
  /// **'Edit measurement'**
  String get measureSheetEdit;

  /// Primary button of the measurement sheet when editing.
  ///
  /// In en, this message translates to:
  /// **'Save changes'**
  String get measureSaveChanges;

  /// Snackbar after an edited measurement is saved.
  ///
  /// In en, this message translates to:
  /// **'Measurement updated.'**
  String get measureEdited;

  /// Tooltip of the delete button in the measurement sheet when editing.
  ///
  /// In en, this message translates to:
  /// **'Delete this measurement'**
  String get measureDeleteEntry;

  /// Caption of a read-only calculated value (BMI, waist-to-hip ratio).
  ///
  /// In en, this message translates to:
  /// **'Calculated'**
  String get measureCalculated;

  /// In place of the BMI until it can be calculated.
  ///
  /// In en, this message translates to:
  /// **'Enter the weight and height to see the BMI.'**
  String get measureBmiNeeds;

  /// Under the BMI when it uses an earlier visit's height.
  ///
  /// In en, this message translates to:
  /// **'With the height measured on {date}.'**
  String measureBmiHeightFrom(String date);

  /// Under the BMI when it uses the patient record's height.
  ///
  /// In en, this message translates to:
  /// **'With the height in the patient record.'**
  String get measureBmiHeightRecord;

  /// In place of the waist-to-hip ratio until it can be calculated.
  ///
  /// In en, this message translates to:
  /// **'Enter the waist and hips to see the ratio.'**
  String get measureWhrNeeds;

  /// Validation: the text is not a number.
  ///
  /// In en, this message translates to:
  /// **'Enter a number, like 72.5'**
  String get measureInvalidNumber;

  /// Validation: this value takes no decimals.
  ///
  /// In en, this message translates to:
  /// **'Enter a whole number'**
  String get measureWholeNumber;

  /// Validation: the value has more decimal places than allowed.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{Use at most 1 decimal place} other{Use at most {count} decimal places}}'**
  String measureTooManyDecimals(int count);

  /// Validation: the value is outside the realistic range; min and max are formatted numbers, unit is the unit.
  ///
  /// In en, this message translates to:
  /// **'Between {min} and {max} {unit}'**
  String measureRange(String min, String max, String unit);

  /// Validation: the value is outside the range (a value with no unit).
  ///
  /// In en, this message translates to:
  /// **'Between {min} and {max}'**
  String measureRangeNoUnit(String min, String max);

  /// Validation: the value is below the field's lowest accepted value.
  ///
  /// In en, this message translates to:
  /// **'{min} or more'**
  String measureAtLeast(String min);

  /// Validation: the value is above the field's highest accepted value.
  ///
  /// In en, this message translates to:
  /// **'{max} or less'**
  String measureAtMost(String max);

  /// Validation: only one of systolic and diastolic is entered.
  ///
  /// In en, this message translates to:
  /// **'Enter both blood pressure values, or neither.'**
  String get measureBpBoth;

  /// Validation: systolic is not above diastolic.
  ///
  /// In en, this message translates to:
  /// **'Systolic must be higher than diastolic.'**
  String get measureBpOrder;

  /// The server refused a measurement or a field (a value outside its range, a limit reached).
  ///
  /// In en, this message translates to:
  /// **'The record did not accept one of the values. Check them and try again.'**
  String get measureRejected;

  /// A new or renamed field takes the name of another live field.
  ///
  /// In en, this message translates to:
  /// **'You already have a field with this name.'**
  String get measureDuplicateLabel;

  /// Button that opens the dietitian's custom measurement fields.
  ///
  /// In en, this message translates to:
  /// **'Manage your fields'**
  String get measureManageFields;

  /// Custom fields section of the measurement sheet while there are none.
  ///
  /// In en, this message translates to:
  /// **'Add your own fields for anything else you measure.'**
  String get measureNoCustomFields;

  /// Error loading the dietitian's custom measurement fields.
  ///
  /// In en, this message translates to:
  /// **'Could not load your fields'**
  String get measureFieldsLoadFailed;

  /// An archived custom field's name, where a past value still shows it.
  ///
  /// In en, this message translates to:
  /// **'{label} (archived)'**
  String measureArchivedLabel(String label);

  /// Over the measurements summary on the patient profile.
  ///
  /// In en, this message translates to:
  /// **'Latest visit {date}'**
  String measureLatestVisit(String date);

  /// Change of a measurement since the previous visit that measured it; change is a signed number with its unit.
  ///
  /// In en, this message translates to:
  /// **'{change} since the last visit'**
  String measureSincePrevious(String change);

  /// Change of a measurement since the first visit that measured it, on date.
  ///
  /// In en, this message translates to:
  /// **'{change} since {date}'**
  String measureSinceFirst(String change, String date);

  /// Button on the patient profile that opens every measurement as a table and charts.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get measureHistory;

  /// Segment of the measurements screen: the visits as a table.
  ///
  /// In en, this message translates to:
  /// **'Table'**
  String get measureViewTable;

  /// Segment of the measurements screen: one chart per measurement.
  ///
  /// In en, this message translates to:
  /// **'Charts'**
  String get measureViewCharts;

  /// Screen-reader label of the table/charts switch.
  ///
  /// In en, this message translates to:
  /// **'Show measurements as'**
  String get measureViewLabel;

  /// First column of the measurements table.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get measureColumnDate;

  /// Screen-reader label of a row of the measurements table; values lists the visit's measurements.
  ///
  /// In en, this message translates to:
  /// **'Visit {date}: {values}. Opens the measurement to edit.'**
  String measureRowSemantics(String date, String values);

  /// Button under the measurements table when older visits are not shown yet.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{Show 1 older visit} other{Show {count} older visits}}'**
  String measureShowOlder(int count);

  /// Screen-reader label of a measurement's chart; from and to are values with their unit.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{{label}: {to} at one visit} other{{label} from {from} to {to} over {count} visits}}'**
  String measureChartSemantics(int count, String label, String to, String from);

  /// Legend of the dashed target-weight line on the weight chart; value has its unit.
  ///
  /// In en, this message translates to:
  /// **'Target {value}'**
  String measureChartTarget(String value);

  /// Bottom button of the measurements screen.
  ///
  /// In en, this message translates to:
  /// **'Add a measurement'**
  String get measureAddVisit;

  /// Title of the custom fields sheet.
  ///
  /// In en, this message translates to:
  /// **'Your measurement fields'**
  String get measureFieldsTitle;

  /// Subtitle of the custom fields sheet.
  ///
  /// In en, this message translates to:
  /// **'Fields you add appear in every patient\'s measurement sheet.'**
  String get measureFieldsSubtitle;

  /// Empty custom fields sheet.
  ///
  /// In en, this message translates to:
  /// **'No fields yet. Add one for anything the list does not cover.'**
  String get measureFieldsEmpty;

  /// Heading of the archived fields in the custom fields sheet.
  ///
  /// In en, this message translates to:
  /// **'Archived'**
  String get measureFieldsArchived;

  /// Button of the custom fields sheet.
  ///
  /// In en, this message translates to:
  /// **'Add a field'**
  String get measureFieldAdd;

  /// Title of the field sheet when adding.
  ///
  /// In en, this message translates to:
  /// **'New field'**
  String get measureFieldNew;

  /// Title of the field sheet when editing.
  ///
  /// In en, this message translates to:
  /// **'Edit field'**
  String get measureFieldEdit;

  /// Field sheet: the field's name.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get measureFieldName;

  /// Example name in the field sheet.
  ///
  /// In en, this message translates to:
  /// **'Grip strength'**
  String get measureFieldNameHint;

  /// Field sheet: the field's unit (optional).
  ///
  /// In en, this message translates to:
  /// **'Unit'**
  String get measureFieldUnit;

  /// Example unit in the field sheet.
  ///
  /// In en, this message translates to:
  /// **'kg'**
  String get measureFieldUnitHint;

  /// Field sheet: how many decimals a value may have.
  ///
  /// In en, this message translates to:
  /// **'Decimal places'**
  String get measureFieldDecimals;

  /// Field sheet: the lowest value the field accepts (optional).
  ///
  /// In en, this message translates to:
  /// **'Lowest accepted'**
  String get measureFieldMin;

  /// Field sheet: the highest value the field accepts (optional).
  ///
  /// In en, this message translates to:
  /// **'Highest accepted'**
  String get measureFieldMax;

  /// Helper under the field's range.
  ///
  /// In en, this message translates to:
  /// **'Optional. Values outside the range are refused.'**
  String get measureFieldRangeHelp;

  /// Validation: the field's range is empty or reversed.
  ///
  /// In en, this message translates to:
  /// **'The lowest must be below the highest.'**
  String get measureFieldMinBelowMax;

  /// Primary button of the field sheet.
  ///
  /// In en, this message translates to:
  /// **'Save field'**
  String get measureFieldSave;

  /// Title of the error when saving a field failed.
  ///
  /// In en, this message translates to:
  /// **'Could not save the field.'**
  String get measureFieldSaveFailed;

  /// Tooltip of a field's archive button.
  ///
  /// In en, this message translates to:
  /// **'Archive {label}'**
  String measureFieldArchive(String label);

  /// Snackbar with Undo after a field is archived.
  ///
  /// In en, this message translates to:
  /// **'Field archived. Its past values stay in the history.'**
  String get measureFieldArchivedDone;

  /// Snackbar when archiving a field failed.
  ///
  /// In en, this message translates to:
  /// **'Could not archive the field.'**
  String get measureFieldArchiveFailed;

  /// Tooltip of an archived field's restore button.
  ///
  /// In en, this message translates to:
  /// **'Restore {label}'**
  String measureFieldRestore(String label);

  /// Snackbar after an archived field is offered again.
  ///
  /// In en, this message translates to:
  /// **'Field restored.'**
  String get measureFieldRestored;

  /// Snackbar when restoring a field failed.
  ///
  /// In en, this message translates to:
  /// **'Could not restore the field.'**
  String get measureFieldRestoreFailed;

  /// A field's accepted range in its row; min and max are formatted numbers.
  ///
  /// In en, this message translates to:
  /// **'{min} to {max}'**
  String measureFieldRange(String min, String max);

  /// A field's row when it has no unit.
  ///
  /// In en, this message translates to:
  /// **'No unit'**
  String get measureFieldNoUnit;

  /// In place of Add when the dietitian has the most active fields allowed (archived ones do not count).
  ///
  /// In en, this message translates to:
  /// **'{count, plural, other{You have {count} fields in use, the most allowed. Archive one to add another.}}'**
  String measureFieldLimit(int count);

  /// Under the calculator's inputs: where the starting weight came from.
  ///
  /// In en, this message translates to:
  /// **'Weight measured on {date}'**
  String calculatorWeightFrom(String date);

  /// Under the calculator's inputs: where the starting height came from.
  ///
  /// In en, this message translates to:
  /// **'Height measured on {date}'**
  String calculatorHeightFrom(String date);

  /// Under the calculator's inputs: the starting height is the record's.
  ///
  /// In en, this message translates to:
  /// **'Height from the patient record'**
  String get calculatorHeightFromRecord;

  /// Switch in the export sheet: print the patient's measurements after the cover.
  ///
  /// In en, this message translates to:
  /// **'Include measurements summary'**
  String get pdfMeasurements;

  /// Under the measurements switch of the export sheet.
  ///
  /// In en, this message translates to:
  /// **'The latest values and the last visits, after the cover.'**
  String get pdfMeasurementsSubtitle;

  /// Under the measurements switch when the plan has no patient record.
  ///
  /// In en, this message translates to:
  /// **'Link this plan to a patient record to include their measurements.'**
  String get pdfMeasurementsNoPatient;

  /// A measured value followed by its unit, e.g. '81 kg' or '+0.8 kg'.
  ///
  /// In en, this message translates to:
  /// **'{value} {unit}'**
  String measureValueWithUnit(String value, String unit);

  /// A calculated value with its band in the measurement sheet, e.g. 'BMI: 24.1 kg/m² · Normal weight'.
  ///
  /// In en, this message translates to:
  /// **'{label}: {value} · {band}'**
  String measureCalculatedValue(String label, String value, String band);

  /// A calculated value in the measurement sheet, e.g. 'Waist-to-hip ratio: 0.85'.
  ///
  /// In en, this message translates to:
  /// **'{label}: {value}'**
  String measureCalculatedPlain(String label, String value);

  /// How many decimal places a custom measurement field takes, in its summary line.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{Whole numbers} one{1 decimal place} other{{count} decimal places}}'**
  String measureFieldDecimalsCount(int count);

  /// One measurement in a table row read by a screen reader, e.g. 'Weight 81 kg'.
  ///
  /// In en, this message translates to:
  /// **'{label} {value}'**
  String measureSpokenValue(String label, String value);

  /// In place of Add when the dietitian has kept the most fields allowed in all, archived ones included.
  ///
  /// In en, this message translates to:
  /// **'You have kept {count} fields, archived ones included: the most allowed.'**
  String measureFieldKeptLimit(int count);

  /// The database refused a new or restored custom field: the dietitian has the most fields allowed.
  ///
  /// In en, this message translates to:
  /// **'You already have the most fields allowed. Archive one to add another.'**
  String get measureFieldsFull;

  /// The database refused a new visit: the patient already has the most entries allowed (1000).
  ///
  /// In en, this message translates to:
  /// **'This patient has the most visits a record can hold. Delete an old visit to add a new one.'**
  String get measureEntriesFull;

  /// Under an archived custom field's value in the edit sheet: the value stays unless removed.
  ///
  /// In en, this message translates to:
  /// **'Archived field: kept as recorded. It can be removed, not changed.'**
  String get measureArchivedKept;

  /// Under an archived custom field's value the dietitian chose to remove; Undo keeps it.
  ///
  /// In en, this message translates to:
  /// **'Removed when you save.'**
  String get measureArchivedRemoved;

  /// Under a latest value on the patient profile when it was measured before the latest visit.
  ///
  /// In en, this message translates to:
  /// **'Measured {date}'**
  String measureMeasuredOn(String date);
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
