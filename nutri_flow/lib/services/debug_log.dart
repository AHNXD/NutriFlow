import 'package:flutter/foundation.dart';

/// Writes a diagnostic line in debug builds only. Release builds log
/// nothing: `debugPrint` alone still prints in release, and a message may
/// name a file or a record.
void debugLog(String message) {
  if (kDebugMode) debugPrint(message);
}
