import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/core/models/helper_drink.dart';
import 'package:nutri_flow/data/providers/drink_supplement_providers.dart';
import 'package:nutri_flow/features/library/library_screen.dart';
import 'package:nutri_flow/routing/library_kind.dart';

import '../../support/app_harness.dart';
import '../../support/fake_data.dart' show FakeDrinkRepository;

/// One drink with nothing but its name.
class _BareDrinks extends FakeDrinkRepository {
  _BareDrinks() : super(const FakeBehaviour());

  @override
  Future<List<HelperDrink>> fetchAll() async => const [
    HelperDrink(id: 'd9', name: 'ماء'),
  ];
}

void main() {
  setUpAll(loadInkFonts);

  testWidgets('a row with no details reads its name, not an empty part', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    setWindow(tester, phone);
    await tester.pumpWidget(
      inkApp(
        home: const LibraryScreen(kind: LibraryKind.drinks),
        overrides: [
          helperDrinkRepositoryProvider.overrideWithValue(_BareDrinks()),
        ],
      ),
    );
    await settleInk(tester);

    expect(find.bySemanticsLabel('ماء. تعديل'), findsOneWidget);
    semantics.dispose();
  });
}
