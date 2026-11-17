import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/core/models/exchange_food.dart';
import 'package:nutri_flow/core/nutrition/exchange_math.dart';
import 'package:nutri_flow/data/providers/exchange_food_providers.dart';
import 'package:nutri_flow/widgets/food/food_sheets.dart';

import '../../support/app_harness.dart';
import '../../support/fake_data.dart'
    show FakeExchangeFoodRepository, sampleExchangeFoods;

/// My bank, whose delete waits until [finishDelete] is called.
class _SlowDelete extends FakeExchangeFoodRepository {
  _SlowDelete() : super(const FakeBehaviour());

  final _gate = Completer<void>();

  void finishDelete() => _gate.complete();

  @override
  Future<void> delete(String id) async {
    await _gate.future;
    await super.delete(id);
  }
}

void main() {
  setUpAll(loadInkFonts);

  testWidgets('a food being deleted cannot be opened for editing', (
    tester,
  ) async {
    final foods = _SlowDelete();
    final food = sampleExchangeFoods.first;
    setWindow(tester, phone);
    await tester.pumpWidget(
      inkApp(
        home: const Scaffold(body: SizedBox()),
        overrides: [exchangeFoodRepositoryProvider.overrideWithValue(foods)],
      ),
    );
    await settleInk(tester);
    unawaited(showFoodSheet(tester.element(find.byType(SizedBox).first), food));
    await settleInk(tester);

    await tester.tap(find.byTooltip('حذف ${food.name}'));
    await settleInk(tester);
    await tester.tap(find.text('حذف الصنف'));
    await settleInk(tester);

    // The delete is still running: editing now would reopen the food in a
    // form that saves a row that is about to be gone.
    await tester.tap(find.text('تعديل الصنف'));
    await settleInk(tester);
    expect(find.text('حفظ الصنف'), findsNothing);

    foods.finishDelete();
    await settleInk(tester);
    expect(find.text('حُذف ${food.name}.'), findsOneWidget);
    expect(find.text('تعديل الصنف'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  group('food form', () {
    /// My bank holding [food]; every update is kept.
    Future<List<ExchangeFood>> openForm(
      WidgetTester tester, {
      ExchangeFood? existing,
    }) async {
      final updates = <ExchangeFood>[];
      setWindow(tester, phone);
      await tester.pumpWidget(
        inkApp(
          home: const Scaffold(body: SizedBox()),
          overrides: [
            exchangeFoodRepositoryProvider.overrideWithValue(
              _Recording(updates, existing),
            ),
          ],
        ),
      );
      await settleInk(tester);
      unawaited(
        showFoodFormSheet(
          tester.element(find.byType(SizedBox).first),
          existing: existing,
        ),
      );
      await settleInk(tester);
      return updates;
    }

    Finder field(String label) => find
        .descendant(
          of: find
              .ancestor(
                of: find.textContaining(label, findRichText: true),
                matching: find.byType(Column),
              )
              .first,
          matching: find.byType(TextFormField),
        )
        .first;

    testWidgets('a saved copy is not offered to everyone again, and saves '
        'private', (tester) async {
      const copy = ExchangeFood(
        id: 'copy-pub1',
        name: 'منقوشة زعتر',
        allocations: [
          ExchangeAllocation(group: ExchangeGroup.starch, count: 2),
        ],
        // Shared before the database refused it.
        visibility: FoodVisibility.public,
        sourceFoodId: 'pub1',
      );
      final updates = await openForm(tester, existing: copy);

      expect(find.text('عام'), findsNothing);
      expect(
        find.text('نسخة محفوظة من صنف عام؛ تبقى في بنكك ولا تُعاد مشاركتها.'),
        findsOneWidget,
      );
      await tester.tap(find.text('حفظ الصنف'));
      await settleInk(tester);
      expect(updates.single.visibility, FoodVisibility.private);
    });

    for (final weight in ['-50', 'NaN', 'Infinity', '1e999', '0']) {
      testWidgets('a weight of "$weight" is refused before saving', (
        tester,
      ) async {
        final updates = await openForm(tester);
        await tester.enterText(field('اسم الصنف'), 'كعك');
        await tester.enterText(field('الوزن'), weight);
        await tester.tap(find.byTooltip('زيادة نشويات'));
        await tester.pump();
        await tester.tap(find.text('إضافة الصنف'));
        await settleInk(tester);

        expect(find.text('وزن أكبر من صفر.'), findsOneWidget);
        expect(updates, isEmpty);
        expect(find.text('إضافة الصنف'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('a name keeps to what a plan accepts (200 letters)', (
      tester,
    ) async {
      await openForm(tester);
      await tester.enterText(field('اسم الصنف'), 'ك' * 250);
      await tester.pump();
      final name = tester.widget<TextFormField>(field('اسم الصنف'));
      expect(name.controller!.text.length, 200);
    });
  });
}

/// My bank that records what is created and updated.
class _Recording extends FakeExchangeFoodRepository {
  _Recording(this.writes, this.existing) : super(const FakeBehaviour());

  final List<ExchangeFood> writes;
  final ExchangeFood? existing;

  @override
  Future<List<ExchangeFood>> fetchAll() async => [?existing];

  @override
  Future<ExchangeFood> create(ExchangeFood food) async {
    writes.add(food);
    return food;
  }

  @override
  Future<ExchangeFood> update(ExchangeFood food) async {
    writes.add(food);
    return food;
  }
}
