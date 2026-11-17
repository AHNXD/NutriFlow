import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/core/models/meal_food_item.dart';
import 'package:nutri_flow/core/models/meal_type.dart';
import 'package:nutri_flow/core/models/plan_meal.dart';
import 'package:nutri_flow/data/providers/plan_providers.dart';
import 'package:nutri_flow/features/plan_builder/plan_builder_screen.dart';

import '../../support/app_harness.dart';
import '../../support/fake_data.dart';

/// Deleting works; putting a meal back does not.
class _RestoreFails extends FakePlanRepository {
  _RestoreFails() : super(const FakeBehaviour());

  @override
  Future<PlanMeal> createMeal(PlanMeal meal) async =>
      throw Exception('SocketException: Failed host lookup');
}

/// A page that opens the builder, so the builder can be left again.
class _Opener extends StatelessWidget {
  const _Opener();

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: TextButton(
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => const PlanBuilderScreen(planId: samplePlanId),
          ),
        ),
        child: const Text('open'),
      ),
    ),
  );
}

ProviderContainer _container(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(MaterialApp)));

void main() {
  setUpAll(loadInkFonts);

  testWidgets('a failed Undo of a deleted meal says so', (tester) async {
    setWindow(tester, const Size(430, 1600));
    await tester.pumpWidget(
      inkApp(
        home: const PlanBuilderScreen(planId: samplePlanId),
        overrides: [planRepositoryProvider.overrideWithValue(_RestoreFails())],
      ),
    );
    await settleInk(tester);

    // Day 1's breakfast (recipe r1).
    await tester.tap(find.byTooltip('خيارات بيض مسلوق مع خبز أسمر'));
    await settleInk(tester);
    await tester.tap(find.text('حذف الوجبة'));
    await settleInk(tester);
    expect(find.text('حُذفت بيض مسلوق مع خبز أسمر.'), findsOneWidget);

    await tester.tap(find.text('تراجع'));
    await settleInk(tester);
    expect(find.textContaining('تعذّر التراجع.'), findsOneWidget);
  });

  testWidgets('Undo of a removed food works after leaving the plan', (
    tester,
  ) async {
    setWindow(tester, const Size(430, 1600));
    await tester.pumpWidget(inkApp(home: const _Opener()));
    await settleInk(tester);
    await tester.tap(find.text('open'));
    await settleInk(tester);

    final container = _container(tester);
    final repo = container.read(planRepositoryProvider) as FakePlanRepository;
    await container
        .read(planDetailProvider(samplePlanId).notifier)
        .addFood(
          const MealFoodItem(
            id: '',
            planDayId: 'day-1',
            mealType: MealType.breakfast,
            name: 'خبز أسمر',
          ),
        );
    await settleInk(tester);

    await tester.tap(find.byTooltip('إزالة خبز أسمر'));
    await settleInk(tester);
    expect(repo.foodItems, isEmpty);

    // Leave the builder while the Undo is still on screen.
    Navigator.of(tester.element(find.byType(PlanBuilderScreen))).pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byType(PlanBuilderScreen), findsNothing);

    await tester.tap(find.text('تراجع'));
    await settleInk(tester);
    expect(tester.takeException(), isNull);
    expect(repo.foodItems.map((f) => f.name), ['خبز أسمر']);
  });
}
