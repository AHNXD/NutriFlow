import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/services/haptics.dart';

void main() {
  testWidgets('a platform without haptics never surfaces an error', (
    tester,
  ) async {
    var calls = 0;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'HapticFeedback.vibrate') {
          calls++;
          throw PlatformException(code: 'unavailable');
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );

    commitHaptic();
    await tester.pump();
    // Reaching here without an uncaught async error is the assertion.
    expect(calls, 1);
  });

  testWidgets('switched off, no haptic is requested', (tester) async {
    var calls = 0;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'HapticFeedback.vibrate') calls++;
        return null;
      },
    );
    inkHapticsEnabled.value = false;
    addTearDown(() {
      inkHapticsEnabled.value = true;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      );
    });
    commitHaptic();
    await tester.pump();
    expect(calls, 0);
  });
}
