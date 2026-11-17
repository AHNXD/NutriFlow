// Ported from the removed legacy UI's tests: the contracts still apply to
// the only UI the app ships now.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/app.dart';
import 'package:nutri_flow/core/text/fold.dart';
import 'package:nutri_flow/features/onboarding/onboarding_screen.dart';
import 'package:nutri_flow/features/onboarding/setup_screen.dart';
import 'package:nutri_flow/routing/app_shell.dart';

import 'support/app_harness.dart';

void main() {
  // With no --dart-define values (the default under `flutter test`) the
  // app must explain that it is not configured instead of trying to reach
  // Supabase and crashing.
  testWidgets('an unconfigured build opens on the setup screen', (
    tester,
  ) async {
    await tester.pumpWidget(const ProviderScope(child: NutriFlowApp()));
    await tester.pumpAndSettle();
    expect(find.byType(SetupScreen), findsOneWidget);
  });

  test('search folds common Arabic spelling variants', () {
    expect(Fold.matches('سلطة تبولة', 'سلطه'), isTrue);
    expect(Fold.matches('الأومليت', 'الاومليت'), isTrue);
    expect(Fold.matches('مستشفى', 'مستشفي'), isTrue);
    expect(Fold.matches('سَلَطَة', 'سلطة'), isTrue);
    expect(Fold.matches('Omega 3', 'omega'), isTrue);
    expect(Fold.matches('بيض', 'دجاج'), isFalse);
    expect(Fold.matches('أي شيء', ''), isTrue);
  });

  testWidgets('a new dietitian goes to onboarding without the home screen '
      'flashing first while the clinic profile loads', (tester) async {
    setWindow(tester, phone);
    await tester.pumpWidget(
      inkApp(
        home: const AppEntrance(),
        fakes: const FakeBehaviour(
          latency: Duration(seconds: 1),
          noProfile: true,
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    // Signed in; the profile is still loading.
    expect(find.byType(AppShell), findsNothing);
    await tester.pump(const Duration(seconds: 2));
    await settleInk(tester);
    expect(find.byType(OnboardingScreen), findsOneWidget);
    expect(find.byType(AppShell), findsNothing);
  });
}
