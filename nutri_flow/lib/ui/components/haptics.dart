import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// The one gate every haptic passes through. The design fires exactly one
/// kind: a light impact on a commit (save, add, delete, share, drop).
/// Selection, navigation and errors are declared silences.
///
/// Session-scoped: the app has no local settings store to persist it in.
final inkHapticsEnabled = ValueNotifier<bool>(true);

/// Fires the commit haptic once, on the frame the state changed.
void commitHaptic() {
  if (!inkHapticsEnabled.value) return;
  HapticFeedback.lightImpact();
}
