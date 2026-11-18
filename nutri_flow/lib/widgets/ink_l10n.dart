import 'package:flutter/widgets.dart';
import 'package:nutri_flow/l10n/gen/app_localizations.dart';

/// The strings of Arabic, the app's default language. Used when no
/// [Localizations] for the app are in reach.
final AppLocalizations inkFallbackL10n = lookupAppLocalizations(
  const Locale('ar'),
);

/// The app's strings for the shared widgets and action helpers.
///
/// The app always provides [AppLocalizations]; a host without the app's
/// delegates (a bare `MaterialApp` around one widget) gets the default
/// language instead of a crash, so a shared widget or a snackbar never
/// fails for want of its strings.
AppLocalizations inkL10n(BuildContext context) =>
    Localizations.of<AppLocalizations>(context, AppLocalizations) ??
    inkFallbackL10n;
