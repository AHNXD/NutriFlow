import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/core/models/meal_type.dart';
import 'package:nutri_flow/core/models/plan_meal.dart';
import 'package:nutri_flow/core/models/recipe.dart';
import 'package:nutri_flow/data/providers/plan_providers.dart';
import 'package:nutri_flow/data/providers/recipe_providers.dart';
import 'package:nutri_flow/features/plan_builder/meal_sheet.dart';
import 'package:nutri_flow/features/plan_builder/plan_builder_screen.dart';
import 'package:nutri_flow/widgets/controls.dart';

import '../../support/app_harness.dart';
import '../../support/fake_data.dart'
    show FakePlanRepository, FakeRecipeRepository;

/// The first copy into the recipe bank fails; later ones are saved.
class _FirstCopyFails extends FakeRecipeRepository {
  _FirstCopyFails() : super(const FakeBehaviour());

  var _failed = false;

  @override
  Future<Recipe> create(Recipe recipe) async {
    if (!_failed) {
      _failed = true;
      throw Exception('SocketException: Failed host lookup');
    }
    return await super.create(recipe);
  }
}

/// A bank of 60 recipes, all lunches.
class _BigBank extends FakeRecipeRepository {
  _BigBank() : super(const FakeBehaviour());

  @override
  Future<List<Recipe>> fetchAll() async => [
    for (var i = 1; i <= 60; i++)
      Recipe(id: 'big-$i', name: 'وصفة $i', mealType: MealType.lunch),
  ];
}

/// Meal deletes wait until the test lets them through.
class _SlowDelete extends FakePlanRepository {
  _SlowDelete() : super(const FakeBehaviour());

  final gate = Completer<void>();
  int deletes = 0;

  @override
  Future<void> deleteMeal(String id) async {
    deletes++;
    await gate.future;
    await super.deleteMeal(id);
  }
}

/// A page that opens the builder, so a stray pop of the builder shows.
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

/// Opens the builder over [_Opener] with [repo] behind it, then the meal
/// sheet of day 1's breakfast.
Future<PlanMeal> _openBreakfastOverOpener(
  WidgetTester tester,
  FakePlanRepository repo,
) async {
  setWindow(tester, const Size(430, 1600));
  await tester.pumpWidget(
    inkApp(
      home: const _Opener(),
      overrides: [planRepositoryProvider.overrideWithValue(repo)],
    ),
  );
  await settleInk(tester);
  await tester.tap(find.text('open'));
  await settleInk(tester);
  final breakfast = (await repo.fetchMealsForDay(
    'day-1',
  )).firstWhere((m) => m.mealType == MealType.breakfast);
  _openSheet(tester, existing: breakfast, block: breakfast.dayMealId);
  await settleInk(tester);
  return breakfast;
}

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

  testWidgets('a retry after the bank copy failed does not add the meal '
      'twice', (tester) async {
    setWindow(tester, const Size(430, 1600));
    await tester.pumpWidget(
      inkApp(
        home: const PlanBuilderScreen(planId: samplePlanId),
        overrides: [
          recipeRepositoryProvider.overrideWithValue(_FirstCopyFails()),
        ],
      ),
    );
    await settleInk(tester);
    final plans =
        _container(tester).read(planRepositoryProvider) as FakePlanRepository;
    _openSheet(tester);
    await settleInk(tester);
    await tester.tap(find.text('يدوي'));
    await settleInk(tester);
    await tester.enterText(
      find.descendant(
        of: find.ancestor(
          of: find.textContaining('اسم الوجبة'),
          matching: find.byType(InkField),
        ),
        matching: find.byType(EditableText),
      ),
      'شوفان بالتمر',
    );
    await tester.ensureVisible(find.text('حفظ نسخة في بنك الوصفات'));
    await tester.tap(find.text('حفظ نسخة في بنك الوصفات'));
    await settleInk(tester);

    await tester.tap(find.text('إضافة الوجبة'));
    await settleInk(tester);
    await tester.tap(find.text('إضافة الوجبة'), warnIfMissed: false);
    await settleInk(tester);

    final named = (await plans.fetchMealsForDay(
      'day-1',
    )).where((m) => m.customName == 'شوفان بالتمر');
    expect(named, hasLength(1));
  });

  testWidgets('a second tap on delete does not close the plan too', (
    tester,
  ) async {
    final repo = _SlowDelete();
    await _openBreakfastOverOpener(tester, repo);

    await tester.tap(find.byTooltip('حذف الوجبة'));
    await tester.pump();
    await tester.tap(find.byTooltip('حذف الوجبة'), warnIfMissed: false);
    await tester.pump();
    repo.gate.complete();
    await settleInk(tester);

    expect(repo.deletes, 1);
    expect(find.byType(PlanBuilderScreen), findsOneWidget);
    expect(find.text('حذف الوجبة'), findsNothing);
  });

  testWidgets('closing the sheet while a meal is deleted keeps the plan '
      'open', (tester) async {
    final repo = _SlowDelete();
    await _openBreakfastOverOpener(tester, repo);

    await tester.tap(find.byTooltip('حذف الوجبة'));
    await tester.pump();
    Navigator.of(tester.element(find.byTooltip('حذف الوجبة'))).pop();
    await settleInk(tester);
    repo.gate.complete();
    await settleInk(tester);

    expect(find.byType(PlanBuilderScreen), findsOneWidget);
  });

  testWidgets('a bank of more than 40 recipes can be browsed to the end', (
    tester,
  ) async {
    setWindow(tester, const Size(430, 1600));
    await tester.pumpWidget(
      inkApp(
        home: const PlanBuilderScreen(planId: samplePlanId),
        overrides: [recipeRepositoryProvider.overrideWithValue(_BigBank())],
      ),
    );
    await settleInk(tester);
    _openSheet(tester);
    await settleInk(tester);

    final rows = find.byWidgetPredicate(
      (w) => w is Text && RegExp(r'^وصفة \d+$').hasMatch(w.data ?? ''),
      skipOffstage: false,
    );
    expect(rows, findsNWidgets(40));
    final more = find.textContaining('عرض المزيد', skipOffstage: false);
    expect(more, findsOneWidget);
    await tester.ensureVisible(more);
    await settleInk(tester);
    await tester.tap(more);
    await settleInk(tester);
    expect(rows, findsNWidgets(60));
    expect(
      find.textContaining('عرض المزيد', skipOffstage: false),
      findsNothing,
    );
  });
}
