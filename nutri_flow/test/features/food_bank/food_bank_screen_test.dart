import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/core/models/exchange_food.dart';
import 'package:nutri_flow/core/nutrition/exchange_math.dart';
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
    ExchangeGroup? group,
  }) async {
    if (failNext || page > 0) {
      failNext = false;
      throw const SocketException('offline');
    }
    final first = await super.search(scope: scope, query: query, by: by);
    return FoodPage(first.items, first.items.length + pageSize);
  }
}

/// Public foods whose owners withdrew every one after the list loaded.
class _WithdrawnFoods extends FakeExchangeFoodRepository {
  _WithdrawnFoods() : super(const FakeBehaviour());

  @override
  Future<String> saveToMyBank(String foodId) async =>
      throw FoodNoLongerSharedException(foodId);
}

/// 40 starch foods, then one fat food on the second page; filters by
/// group the way search_foods does, and records the groups asked for.
class _FatOnPageTwo extends FakeExchangeFoodRepository {
  _FatOnPageTwo() : super(const FakeBehaviour());

  final groups = <ExchangeGroup?>[];

  late final List<ExchangeFood> _all = [
    for (var i = 0; i < 40; i++)
      ExchangeFood(
        id: 's$i',
        name: 'أ نشوي ${i.toString().padLeft(2, '0')}',
        allocations: const [
          ExchangeAllocation(group: ExchangeGroup.starch, count: 1),
        ],
        visibility: FoodVisibility.public,
        ownerName: 'د. سارة',
        isMine: false,
      ),
    const ExchangeFood(
      id: 'oil',
      name: 'ي زيت زيتون',
      allocations: [ExchangeAllocation(group: ExchangeGroup.fat, count: 1)],
      visibility: FoodVisibility.public,
      ownerName: 'د. سارة',
      isMine: false,
    ),
  ];

  @override
  Future<FoodPage> search({
    FoodScope scope = FoodScope.public,
    String query = '',
    FoodSearchBy by = FoodSearchBy.food,
    int page = 0,
    int pageSize = 40,
    ExchangeGroup? group,
  }) async {
    groups.add(group);
    final rows = [
      for (final f in _all)
        if (group == null || f.allocations.any((a) => a.group == group)) f,
    ];
    final from = (page * pageSize).clamp(0, rows.length);
    final to = (from + pageSize).clamp(0, rows.length);
    return FoodPage(rows.sublist(from, to), rows.length);
  }
}

/// My bank: one public food that an admin has hidden.
class _HiddenByAdmin extends FakeExchangeFoodRepository {
  _HiddenByAdmin() : super(const FakeBehaviour());

  static const food = ExchangeFood(
    id: 'mine-hidden',
    name: 'كبة مشوية',
    allocations: [ExchangeAllocation(group: ExchangeGroup.meat, count: 1)],
    visibility: FoodVisibility.public,
    hidden: true,
  );

  @override
  Future<List<ExchangeFood>> fetchAll() async => [food];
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

  testWidgets('saving a food withdrawn since the list loaded says so and '
      'takes it off the list', (tester) async {
    await pumpBank(tester, foods: _WithdrawnFoods());
    expect(find.text('منقوشة زعتر'), findsOneWidget);

    await tester.tap(find.byTooltip('حفظ في بنكي').first);
    await settleInk(tester);

    expect(
      find.text(
        'تعذّر الحفظ. لم يعد «منقوشة زعتر» متاحًا: '
        'أوقف صاحبه مشاركته أو أخفاه المسؤول.',
      ),
      findsOneWidget,
    );
    expect(find.textContaining('حدث خطأ في الخادم'), findsNothing);
    expect(find.text('منقوشة زعتر'), findsNothing);
    expect(find.text('فول مدمس'), findsOneWidget);
  });

  testWidgets('a group chip on the public tab searches the whole bank, '
      'not only the loaded page', (tester) async {
    final foods = _FatOnPageTwo();
    await pumpBank(tester, foods: foods);
    expect(find.text('ي زيت زيتون'), findsNothing);

    final fat = find.text('دهون');
    await tester.ensureVisible(fat);
    await settleInk(tester);
    await tester.tap(fat);
    await settleInk(tester);

    expect(foods.groups.last, ExchangeGroup.fat);
    expect(find.text('ي زيت زيتون'), findsOneWidget);
    expect(find.text('لا أصناف هنا.'), findsNothing);
  });

  testWidgets('my public food hidden by an admin says so, on its card and '
      'in its sheet', (tester) async {
    await pumpBank(tester, tab: FoodTab.mine, foods: _HiddenByAdmin());
    expect(find.text('مخفي من المسؤول'), findsOneWidget);
    expect(find.text('عام'), findsOneWidget, reason: 'only the tab');

    await tester.tap(find.text(_HiddenByAdmin.food.name));
    await settleInk(tester);
    expect(
      find.textContaining('مخفي من المسؤول: لا يظهر لغيرك'),
      findsOneWidget,
    );
    expect(find.textContaining('يظهر لكل الأخصائيين'), findsNothing);
  });
}
