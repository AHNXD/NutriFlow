import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:nutri_flow/services/debug_log.dart';

/// The one gate every haptic passes through. The design fires exactly one
/// kind: a light impact on a commit (save, add, delete, share, drop).
/// Selection, navigation and errors are declared silences.
///
/// Session-scoped: the app has no local settings store to persist it in.
final inkHapticsEnabled = ValueNotifier<bool>(true);

/// Fires the commit haptic once, on the frame the state changed.
///
/// Fire-and-forget: a device without a vibration motor, or a platform with
/// no haptics handler, must never turn a successful commit into an error.
void commitHaptic() {
  if (!inkHapticsEnabled.value) return;
  unawaited(_lightImpact());
}

Future<void> _lightImpact() async {
  try {
    await HapticFeedback.lightImpact();
  } on Exception catch (e) {
    // Haptics are decoration: the commit itself succeeded, so the user is
    // not told; the failure is only recorded for debugging.
    debugLog('commitHaptic: $e');
  }
}
