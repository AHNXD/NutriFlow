import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/data/providers/exchange_food_providers.dart';
import 'package:nutri_flow/data/repositories/exchange_food_repository.dart';
import 'package:nutri_flow/features/food_bank/food_bank_screen.dart';
import 'package:nutri_flow/widgets/food/food_tab.dart';

import '../../support/app_harness.dart';
import '../../support/fake_data.dart' show FakeExchangeFoodRepository;

/// Public foods that say there are more pages than there are, and fail on
/// demand: every next page, and the next search when [failNext] is set.
class _FlakyFoods extends FakeExchangeFoodRepository {
  _FlakyFoods() : super(const FakeBehaviour());

  bool failNext = false;

  @override
  Future<FoodPage> search({
    FoodScope scope = FoodScope.public,
    String query = '',
    FoodSearchBy by = FoodSearchBy.food,
    int page = 0,
    int pageSize = 40,
  }) async {
    if (failNext || page > 0) {
      failNext = false;
      throw const SocketException('offline');
    }
    final first = await super.search(scope: scope, query: query, by: by);
    return FoodPage(first.items, first.items.length + pageSize);
  }
}

void main() {
  setUpAll(loadInkFonts);

  Future<void> pumpBank(
    WidgetTester tester, {
    FoodTab tab = FoodTab.public,
    ExchangeFoodRepository? foods,
  }) async {
    setWindow(tester, phone);
    await tester.pumpWidget(
      inkApp(
        home: Scaffold(body: FoodBankScreen(initialTab: tab)),
        overrides: [
          if (foods != null)
            exchangeFoodRepositoryProvider.overrideWithValue(foods),
        ],
      ),
    );
    await settleInk(tester);
  }

  testWidgets('"show all" in my bank also clears the public search', (
    tester,
  ) async {
    await pumpBank(tester, tab: FoodTab.mine);
    await tester.enterText(find.byType(TextField).first, 'لا شيء');
    await tester.pump(const Duration(milliseconds: 400));
    await settleInk(tester);
    expect(find.text('لا أصناف هنا.'), findsOneWidget);

    await tester.tap(find.text('عرض الكل'));
    await settleInk(tester);
    await tester.tap(find.text('عام'));
    await settleInk(tester);

    expect(find.textContaining('لا نتائج'), findsNothing);
    expect(find.text('منقوشة زعتر'), findsOneWidget);
    expect(find.text('فول مدمس'), findsOneWidget);
  });

  testWidgets('a failed "show more" is said, and the list stays', (
    tester,
  ) async {
    await pumpBank(tester, foods: _FlakyFoods());
    final more = find.text('عرض المزيد');
    await tester.scrollUntilVisible(
      more,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(more);
    await settleInk(tester);

    expect(find.textContaining('تعذّر تحميل المزيد.'), findsOneWidget);
    expect(tester.takeException(), isNull);
    expect(find.text('عرض المزيد'), findsOneWidget);
  });

  testWidgets('a failed pull to refresh on the public tab is said', (
    tester,
  ) async {
    final foods = _FlakyFoods();
    await pumpBank(tester, foods: foods);
    foods.failNext = true;

    await tester.fling(
      find.byType(Scrollable).first,
      const Offset(0, 400),
      1000,
    );
    await settleInk(tester);

    expect(tester.takeException(), isNull);
    expect(find.text('تعذّر تحميل الأصناف'), findsOneWidget);
    await tester.tap(find.text('إعادة المحاولة'));
    await settleInk(tester);
    expect(find.text('منقوشة زعتر'), findsOneWidget);
  });
}
