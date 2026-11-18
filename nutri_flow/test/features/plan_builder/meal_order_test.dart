import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/core/models/day_meal.dart';
import 'package:nutri_flow/core/models/meal_type.dart';
import 'package:nutri_flow/core/models/plan_meal.dart';
import 'package:nutri_flow/data/providers/plan_providers.dart';
import 'package:nutri_flow/features/plan_builder/plan_builder_screen.dart';
import 'package:nutri_flow/features/plan_builder/plan_sheets.dart';
import 'package:nutri_flow/l10n/app_labels.dart';
import 'package:nutri_flow/l10n/gen/app_localizations.dart';

import '../../support/app_harness.dart';
import '../../support/fake_data.dart' show FakePlanRepository, fakeOverrides;

final AppLocalizations _ar = lookupAppLocalizations(const Locale('ar'));

ProviderContainer containerOf(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(MaterialApp)));

Future<FakePlanRepository> pumpBuilder(WidgetTester tester) async {
  setWindow(tester, const Size(430, 1600));
  await tester.pumpWidget(
    inkApp(home: const PlanBuilderScreen(planId: samplePlanId)),
  );
  await settleInk(tester);
  return containerOf(tester).read(planRepositoryProvider) as FakePlanRepository;
}

List<String> order(WidgetTester tester) {
  final day = containerOf(
    tester,
  ).read(planDetailProvider(samplePlanId)).requireValue.days.first;
  final labels = dayMealLabels(day.orderedBlocks, _ar);
  return [for (final b in day.orderedBlocks) labels[b.id]!];
}

void main() {
  setUpAll(loadInkFonts);

  test('labels: own name, else type, numbered when repeated', () {
    DayMeal b(String id, MealType t, int p, [String? title]) =>
        DayMeal(id: id, planDayId: 'd', mealType: t, position: p, title: title);
    final labels = dayMealLabels([
      b('1', MealType.snack, 0),
      b('2', MealType.breakfast, 1),
      b('3', MealType.snack, 2, 'سناك العصر'),
      b('4', MealType.snack, 3),
    ], _ar);
    expect(labels.values, ['سناك 1', 'فطور', 'سناك العصر', 'سناك 3']);
  });

  testWidgets('a snack can be added anywhere', (tester) async {
    final plans = await pumpBuilder(tester);
    expect(order(tester), ['فطور', 'غداء', 'عشاء', 'سلطة', 'سناك']);
    // The second "snack here" sits between breakfast and lunch.
    await tester.tap(find.text('سناك هنا').at(1));
    await settleInk(tester);
    expect(order(tester), ['فطور', 'سناك 1', 'غداء', 'عشاء', 'سلطة', 'سناك 2']);
    expect(plans.blockCalls, contains('create:snack'));
    expect(plans.blockCalls.last, startsWith('order:'));
  });

  testWidgets('a snack is renamed from its menu', (tester) async {
    await pumpBuilder(tester);
    await tester.tap(find.byTooltip('خيارات سناك'));
    await settleInk(tester);
    await tester.tap(find.text('تسمية السناك'));
    await settleInk(tester);
    await tester.enterText(find.byType(TextFormField).last, 'سناك المساء');
    await tester.tap(find.text('حفظ'));
    await settleInk(tester);
    expect(order(tester).last, 'سناك المساء');
    expect(find.text('سناك المساء'), findsWidgets);
  });

  testWidgets("blocks move from their menu (the drag's equivalent)", (
    tester,
  ) async {
    await pumpBuilder(tester);
    await tester.tap(find.byTooltip('خيارات فطور'));
    await settleInk(tester);
    await tester.tap(find.text('بعد غداء'));
    await settleInk(tester);
    expect(order(tester).take(2), ['غداء', 'فطور']);
  });

  testWidgets('a block is dragged by its grip', (tester) async {
    await pumpBuilder(tester);
    final grip = find.byWidgetPredicate(
      (w) => w is Semantics && w.properties.label == 'اسحب لنقل سناك',
    );
    final target = find.text('سناك هنا').first; // before breakfast
    final from = tester.getCenter(grip);
    final to = tester.getCenter(target);
    final g = await tester.startGesture(from);
    await tester.pump(const Duration(milliseconds: 600)); // long press
    for (var i = 1; i <= 12; i++) {
      await g.moveTo(Offset.lerp(from, to, i / 12)!);
      await tester.pump(const Duration(milliseconds: 16));
    }
    await g.up();
    await settleInk(tester);
    expect(order(tester).first, 'سناك');
  });

  testWidgets('apply this order to all days asks, then applies', (
    tester,
  ) async {
    final plans = await pumpBuilder(tester);
    await tester.tap(find.text('طبّق هذا الترتيب على كل الأيام'));
    await settleInk(tester);
    expect(find.textContaining('لا يُحذف شيء'), findsOneWidget);
    await tester.tap(find.textContaining('تطبيق على'));
    await settleInk(tester);
    expect(plans.blockCalls.last, startsWith('apply:'));
  });

  testWidgets('deleting a snack with dishes says what goes', (tester) async {
    final plans = await pumpBuilder(tester);
    await tester.tap(find.byTooltip('خيارات سناك'));
    await settleInk(tester);
    await tester.tap(find.text('حذف سناك'));
    await settleInk(tester);
    expect(find.textContaining('يُحذف مع'), findsOneWidget);
    await tester.tap(find.text('حذف سناك').last);
    await settleInk(tester);
    expect(order(tester), ['فطور', 'غداء', 'عشاء', 'سلطة']);
    expect(plans.blockCalls.last, startsWith('delete:'));
  });

  test('copying a day maps the 2nd snack to the 2nd snack', () async {
    final c = ProviderContainer(overrides: fakeOverrides());
    addTearDown(c.dispose);
    final n = c.read(planDetailProvider(samplePlanId).notifier);
    var st = await c.read(planDetailProvider(samplePlanId).future);
    final d1 = st.days[0];
    final d2 = st.days[1];
    await n.addSnack(d1.id, 0);
    st = c.read(planDetailProvider(samplePlanId)).requireValue;
    final from = st.days[0];
    final map = await n.matchBlocks(from, st.days[1]);
    final snacks1 = [
      for (final b in from.orderedBlocks)
        if (b.isSnack) b.id,
    ];
    final after = c.read(planDetailProvider(samplePlanId)).requireValue.days[1];
    final snacks2 = [
      for (final b in after.orderedBlocks)
        if (b.isSnack) b.id,
    ];
    expect(snacks2, hasLength(2), reason: 'the missing snack is created');
    expect(map[snacks1[0]], isNotNull);
    expect(map.values.toSet(), hasLength(from.blocks.length));
    expect(d2.id, after.id);
    expect(d1.id, from.id);
  });

  test('a copied day keeps the order and names of its meals', () async {
    final c = ProviderContainer(overrides: fakeOverrides());
    addTearDown(c.dispose);
    final sub = c.listen(planDetailProvider(samplePlanId), (_, _) {});
    addTearDown(sub.close);
    final n = c.read(planDetailProvider(samplePlanId).notifier);
    var st = await c.read(planDetailProvider(samplePlanId).future);
    // Day 1: a named snack between breakfast and lunch, with a dish.
    final morning = await n.addSnack(st.days[0].id, 1, title: 'سناك الصباح');
    await n.saveMeal(
      PlanMeal(
        id: 'new-fruit',
        planDayId: st.days[0].id,
        mealType: MealType.snack,
        customName: 'فاكهة',
        dayMealId: morning.id,
      ),
    );
    st = c.read(planDetailProvider(samplePlanId)).requireValue;
    final from = st.days[0];
    final to = st.days[4]; // empty

    await copyDay(n, from: from, to: to);

    final repo = c.read(planRepositoryProvider) as FakePlanRepository;
    final copied = c
        .read(planDetailProvider(samplePlanId))
        .requireValue
        .days[4];
    List<(MealType, String?)> shape(Iterable<DayMeal> blocks) => [
      for (final b in blocks) (b.mealType, b.title),
    ];
    expect(shape(copied.orderedBlocks), shape(from.orderedBlocks));
    final stored = await repo.fetchBlocksForDay(to.id);
    expect(shape(stored), shape(from.orderedBlocks));
    expect(
      [for (final b in stored) b.position],
      List.generate(stored.length, (i) => i),
      reason: 'no two blocks share a place',
    );
    final fruit = copied.meals.singleWhere((m) => m.customName == 'فاكهة');
    expect(fruit.dayMealId, copied.orderedBlocks[1].id);
  });
}
