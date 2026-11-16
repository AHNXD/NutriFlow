// Ported from the removed legacy UI's tests: the contracts still apply to
// the only UI the app ships now.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/ui/ink_app.dart';
import 'package:nutri_flow/ui/screens/onboarding/setup_screen.dart';
import 'package:nutri_flow/ui/util/format.dart';

void main() {
  // With no --dart-define values (the default under `flutter test`) the
  // app must explain that it is not configured instead of trying to reach
  // Supabase and crashing.
  testWidgets('an unconfigured build opens on the setup screen', (
    tester,
  ) async {
    await tester.pumpWidget(const ProviderScope(child: NutriFlowInkApp()));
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
}
