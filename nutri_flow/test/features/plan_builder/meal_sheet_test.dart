import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/core/models/meal_type.dart';
import 'package:nutri_flow/core/models/plan_meal.dart';
import 'package:nutri_flow/data/providers/plan_providers.dart';
import 'package:nutri_flow/features/plan_builder/meal_sheet.dart';
import 'package:nutri_flow/features/plan_builder/plan_builder_screen.dart';

import '../../support/app_harness.dart';

ProviderContainer _container(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(MaterialApp)));

Future<void> _pumpBuilder(WidgetTester tester) async {
  setWindow(tester, const Size(430, 1600));
  await tester.pumpWidget(
    inkApp(home: const PlanBuilderScreen(planId: samplePlanId)),
  );
  await settleInk(tester);
}

void _openSheet(WidgetTester tester, {PlanMeal? existing, String? block}) {
  unawaited(
    showMealSheet(
      tester.element(find.byType(PlanBuilderScreen)),
      planId: samplePlanId,
      planDayId: 'day-1',
      dayNumber: 1,
      slot: existing?.mealType ?? MealType.breakfast,
      dayMealId: block,
      existing: existing,
    ),
  );
}

void main() {
  setUpAll(loadInkFonts);

  testWidgets('Undo of a deleted meal puts it back in the same block', (
    tester,
  ) async {
    await _pumpBuilder(tester);
    final container = _container(tester);
    final notifier = container.read(planDetailProvider(samplePlanId).notifier);

    // A second snack before breakfast; day 1's snack dish moves into it.
    final snack = await notifier.addSnack('day-1', 0);
    final dish = container
        .read(planDetailProvider(samplePlanId))
        .requireValue
        .days
        .first
        .meals
        .firstWhere((m) => m.mealType == MealType.snack);
    final moved = PlanMeal(
      id: dish.id,
      planDayId: dish.planDayId,
      mealType: dish.mealType,
      recipeId: dish.recipeId,
      sortOrder: dish.sortOrder,
      dayMealId: snack.id,
    );
    await notifier.saveMeal(moved);
    await settleInk(tester);

    _openSheet(tester, existing: moved, block: snack.id);
    await settleInk(tester);
    await tester.tap(find.byTooltip('حذف الوجبة'));
    await settleInk(tester);
    await tester.tap(find.text('تراجع'));
    await settleInk(tester);

    final restored = container
        .read(planDetailProvider(samplePlanId))
        .requireValue
        .days
        .first
        .meals
        .where((m) => m.recipeId == dish.recipeId && m.id != dish.id)
        .single;
    expect(restored.dayMealId, snack.id);
  });

  testWidgets('a photo that cannot be picked says so', (tester) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/image_picker'),
      (call) async => throw PlatformException(code: 'photo_access_denied'),
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/image_picker'),
        null,
      ),
    );
    await _pumpBuilder(tester);
    _openSheet(tester);
    await settleInk(tester);
    await tester.tap(find.text('يدوي'));
    await settleInk(tester);
    await tester.ensureVisible(find.text('اختيار صورة'));
    await tester.tap(find.text('اختيار صورة'));
    await settleInk(tester);
    expect(find.textContaining('تعذّر فتح الصور'), findsOneWidget);
  });
}
