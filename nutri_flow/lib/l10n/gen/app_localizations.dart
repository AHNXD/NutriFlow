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

  /// TEMPORARY settings section for comparing colour palettes.
  ///
  /// In en, this message translates to:
  /// **'Palette (temporary)'**
  String get paletteTitle;

  /// TEMPORARY note under the palette picker.
  ///
  /// In en, this message translates to:
  /// **'For comparison only; removed once one palette is chosen.'**
  String get paletteHint;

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

  /// No description provided for @subscriptionHistory.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get subscriptionHistory;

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
