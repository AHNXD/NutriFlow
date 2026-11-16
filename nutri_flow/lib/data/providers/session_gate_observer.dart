import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:nutri_flow/data/providers/session_providers.dart';

/// The database request gate's refusals (see check_request()): the
/// session itself changed, not the data.
const gateCodes = {
  'subscription_expired',
  'account_disabled',
  'password_change_required',
  'no_account',
};

String? gateCodeOf(Object error) =>
    error is PostgrestException && gateCodes.contains(error.code)
    ? error.code
    : null;

/// Any provider that fails with a gate refusal makes the session look
/// again, so a subscription that ran out mid-session (or an account
/// disabled meanwhile) moves the app to the right screen at once.
class SessionGateObserver extends ProviderObserver {
  bool _checking = false;

  @override
  void providerDidFail(
    ProviderBase<Object?> provider,
    Object error,
    StackTrace stackTrace,
    ProviderContainer container,
  ) {
    if (gateCodeOf(error) == null || _checking) return;
    _checking = true;
    container
        .read(sessionProvider.notifier)
        .recheck()
        .whenComplete(() => _checking = false);
  }
}

/// The same for a write that failed outside a provider.
void recheckOnGateError(ProviderContainer container, Object error) {
  if (gateCodeOf(error) != null) {
    container.read(sessionProvider.notifier).recheck();
  }
}
