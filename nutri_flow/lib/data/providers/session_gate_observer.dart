import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nutri_flow/data/providers/session_providers.dart';
import 'package:nutri_flow/services/debug_log.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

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
///
/// The refused providers are remembered: once the session opens an area
/// again (the subscription renewed, the password changed), they load
/// again, instead of keeping the refusal on screen until each is retried
/// by hand.
class SessionGateObserver extends ProviderObserver {
  bool _checking = false;
  final _refused = <ProviderBase<Object?>>{};

  @override
  void providerDidFail(
    ProviderBase<Object?> provider,
    Object error,
    StackTrace stackTrace,
    ProviderContainer container,
  ) {
    if (gateCodeOf(error) == null) return;
    _refused.add(provider);
    if (_checking) return;
    _checking = true;
    unawaited(_recheck(container).whenComplete(() => _checking = false));
  }

  @override
  void didUpdateProvider(
    ProviderBase<Object?> provider,
    Object? previousValue,
    Object? newValue,
    ProviderContainer container,
  ) {
    if (provider != sessionProvider || _refused.isEmpty) return;
    if (newValue is! AsyncData<SessionState>) return;
    final open = switch (destinationFor(newValue)) {
      SessionDestination.dietitian || SessionDestination.admin => true,
      _ => false,
    };
    if (!open) return;
    final stale = {..._refused};
    _refused.clear();
    stale.forEach(container.invalidate);
  }
}

/// The same for a write that failed outside a provider.
///
/// Storage has no request gate: its write policies require an active
/// dietitian (is_active_dietitian), so a photo upload after the
/// subscription ran out is refused as a row-level-security 403. That may
/// be the session or a real permission problem; looking again tells.
void recheckOnGateError(ProviderContainer container, Object error) {
  if (gateCodeOf(error) != null || _storageRefusal(error)) {
    unawaited(_recheck(container));
  }
}

bool _storageRefusal(Object error) =>
    error is StorageException && error.statusCode == '403';

/// Never throws: the session's own state carries any failure.
Future<void> _recheck(ProviderContainer container) async {
  try {
    await container.read(sessionProvider.notifier).recheck();
  } on Exception catch (e) {
    debugLog('session recheck failed: ${e.runtimeType}');
  }
}
