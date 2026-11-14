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
  String get paletteTitle => 'Palette (temporary)';

  @override
  String get paletteHint =>
      'For comparison only; removed once one palette is chosen.';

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
}
