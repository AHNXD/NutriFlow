import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/core/models/exchange_food.dart';
import 'package:nutri_flow/core/models/meal_food_item.dart';
import 'package:nutri_flow/core/models/meal_type.dart';
import 'package:nutri_flow/core/nutrition/exchange_math.dart';
import 'package:nutri_flow/data/providers/exchange_food_providers.dart';
import 'package:nutri_flow/data/providers/plan_providers.dart';
import 'package:nutri_flow/features/plan_builder/portion_sheet.dart';
import 'package:nutri_flow/widgets/buttons.dart';

import '../../support/app_harness.dart';
import '../../support/fake_data.dart';

const _page = Key('page');

/// Opens the portion sheet for day 1's breakfast over a blank page, with
/// the plan loaded.
Future<(ProviderContainer, FakePlanRepository)> _open(
  WidgetTester tester, {
  MealFoodItem? existing,
}) async {
  setWindow(tester, phone);
  setLook(tester);
  await tester.pumpWidget(
    inkApp(
      home: const Scaffold(body: SizedBox(key: _page)),
    ),
  );
  final page = tester.element(find.byKey(_page));
  final container = ProviderScope.containerOf(page);
  await tester.runAsync(
    () => container.read(planDetailProvider(samplePlanId).future),
  );
  unawaited(
    showPortionSheet(
      page,
      planId: samplePlanId,
      planDayId: 'day-1',
      slot: MealType.breakfast,
      sortOrder: 4,
      dayMealId: 'b-day-1-0',
      existing: existing,
    ),
  );
  await settleInk(tester);
  return (
    container,
    container.read(planRepositoryProvider) as FakePlanRepository,
  );
}

InkButton _button(WidgetTester tester, String label) =>
    tester.widget<InkButton>(find.widgetWithText(InkButton, label));

void main() {
  setUpAll(loadInkFonts);

  testWidgets('adds so many exchanges of the chosen group, with a note', (
    tester,
  ) async {
    final (_, repo) = await _open(tester);
    expect(find.text('حصة في فطور'), findsOneWidget);
    expect(
      _button(tester, 'أضف إلى فطور').onPressed,
      isNull,
      reason: 'no group chosen yet',
    );
    expect(
      find.text('اختر مجموعة غذائية، أو صنفًا محددًا في الأسفل.'),
      findsOneWidget,
    );

    await tester.tap(find.text('نشويات'));
    await settleInk(tester);
    await tester.tap(find.byTooltip('زيادة عدد الحصص'));
    await tester.pump();
    await tester.enterText(find.byType(TextField).last, 'خبز أو أرز');
    await settleInk(tester);
    expect(find.text('122 سعرة'), findsOneWidget, reason: '1.5 starch');
    await tester.tap(find.text('أضف إلى فطور'));
    await settleInk(tester);

    expect(find.text('حصة في فطور'), findsNothing, reason: 'closed');
    final added = repo.foodItems.single;
    expect(added.exchangeGroup, ExchangeGroup.starch);
    expect(added.name, isNull);
    expect(added.foodId, isNull);
    expect(added.portions, 1.5);
    expect(
      [for (final a in added.allocations) (a.group, a.count)],
      [(ExchangeGroup.starch, 1.5)],
    );
    expect(added.note, 'خبز أو أرز');
    expect((added.sortOrder, added.dayMealId), (4, 'b-day-1-0'));
    expect(find.text('أُضيف 1.5 نشويات إلى فطور.'), findsOneWidget);
  });

  testWidgets('a note longer than the plan keeps is refused', (tester) async {
    final (_, repo) = await _open(tester);
    await tester.tap(find.text('حليب'));
    await tester.enterText(find.byType(TextField).last, 'أ' * 201);
    await settleInk(tester);
    await tester.tap(find.text('أضف إلى فطور'));
    await settleInk(tester);
    expect(repo.foodItems, isEmpty);
    expect(find.text('حصة في فطور'), findsOneWidget, reason: 'still open');
  });

  testWidgets('a specific food instead opens the picker limited to the '
      'group, which can be lifted', (tester) async {
    final (container, _) = await _open(tester);
    await tester.tap(find.text('نشويات'));
    await settleInk(tester);
    await tester.tap(find.text('اختر صنفًا محددًا بدلًا من ذلك'));
    await settleInk(tester);

    expect(find.text('صنف إلى فطور'), findsOneWidget);
    expect(find.text('نشويات فقط'), findsOneWidget);
    expect(
      container.read(foodQueryProvider('picker')).group,
      ExchangeGroup.starch,
    );
    await tester.tap(find.text('نشويات فقط'));
    await settleInk(tester);
    expect(find.text('نشويات فقط'), findsNothing);
    expect(container.read(foodQueryProvider('picker')).group, isNull);
  });

  testWidgets('a bank food already in the meal changes its count only', (
    tester,
  ) async {
    const bread = ExchangeFood(
      id: 'x1',
      name: 'خبز عربي',
      grams: 30,
      allocations: [ExchangeAllocation(group: ExchangeGroup.starch, count: 1)],
    );
    final (container, repo) = await _open(tester);
    Navigator.of(tester.element(find.text('حصة في فطور'))).pop();
    await settleInk(tester);
    final saved = await container
        .read(planDetailProvider(samplePlanId).notifier)
        .addFood(
          MealFoodItem.fromFood(
            bread,
            planDayId: 'day-1',
            mealType: MealType.breakfast,
            portions: 1,
          ),
        );
    unawaited(
      showPortionSheet(
        tester.element(find.byKey(_page)),
        planId: samplePlanId,
        planDayId: 'day-1',
        slot: MealType.breakfast,
        sortOrder: saved.sortOrder,
        existing: saved,
      ),
    );
    await settleInk(tester);

    expect(find.text('تعديل الحصة'), findsOneWidget);
    expect(find.text('خبز عربي'), findsOneWidget);
    expect(find.text('المجموعة الغذائية'), findsNothing);
    expect(find.text('اختر صنفًا محددًا بدلًا من ذلك'), findsNothing);
    await tester.tap(find.byTooltip('زيادة عدد الحصص'));
    await tester.pump();
    await tester.tap(find.text('حفظ'));
    await settleInk(tester);

    final item = repo.foodItems.single;
    expect(
      (item.name, item.foodId, item.exchangeGroup),
      ('خبز عربي', 'x1', null),
    );
    expect(item.portions, 1.5);
    expect(item.grams, 45);
    expect(item.allocations.single.count, 1.5);
    expect(find.text('حُفظت الحصة.'), findsOneWidget);
  });
}
