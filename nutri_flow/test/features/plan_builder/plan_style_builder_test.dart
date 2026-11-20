import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/core/models/meal_food_item.dart';
import 'package:nutri_flow/core/models/meal_type.dart';
import 'package:nutri_flow/core/models/plan_style.dart';
import 'package:nutri_flow/core/nutrition/exchange_math.dart';
import 'package:nutri_flow/data/providers/plan_providers.dart';
import 'package:nutri_flow/features/plan_builder/plan_builder_screen.dart';
import 'package:nutri_flow/features/plan_builder/plan_sheets.dart';
import 'package:nutri_flow/theme/appearance.dart';

import '../../support/app_harness.dart';
import '../../support/fake_data.dart';

/// The builder in each plan style: what Add opens, how portions of a food
/// group read and edit, and that copies keep them.
void main() {
  setUpAll(loadInkFonts);

  Future<FakePlanRepository> open(
    WidgetTester tester, {
    PlanStyle style = PlanStyle.recipes,
    bool english = false,
  }) async {
    setWindow(tester, const Size(430, 1600));
    setLook(tester);
    await tester.pumpWidget(
      inkApp(
        home: const PlanBuilderScreen(planId: samplePlanId),
        fakes: FakeBehaviour(planStyle: style),
        overrides: [
          if (english)
            initialAppearanceProvider.overrideWithValue(
              const Appearance(language: AppLanguage.english),
            ),
        ],
      ),
    );
    await settleInk(tester);
    return ProviderScope.containerOf(
          tester.element(find.byType(PlanBuilderScreen)),
        ).read(planRepositoryProvider)
        as FakePlanRepository;
  }

  /// The block header's Add for a meal ("إضافة فطور").
  Finder addOf(String meal) => find.byTooltip('إضافة $meal');

  testWidgets('recipes: Add opens a dish; a portion is offered beside it', (
    tester,
  ) async {
    await open(tester);
    expect(find.byTooltip('إضافة طبق إلى فطور'), findsNothing);
    await tester.tap(addOf('فطور'));
    await settleInk(tester);
    expect(find.text('من بنك الوصفات'), findsOneWidget, reason: 'meal sheet');
    Navigator.of(tester.element(find.text('من بنك الوصفات'))).pop();
    await settleInk(tester);

    await tester.tap(find.byTooltip('إضافة حصة إلى فطور'));
    await settleInk(tester);
    expect(find.text('حصة في فطور'), findsOneWidget);
  });

  testWidgets('portions: Add opens a portion; a dish is offered beside it', (
    tester,
  ) async {
    await open(tester, style: PlanStyle.portions);
    expect(find.byTooltip('إضافة حصة إلى فطور'), findsNothing);
    await tester.tap(addOf('فطور'));
    await settleInk(tester);
    expect(find.text('حصة في فطور'), findsOneWidget);
    Navigator.of(tester.element(find.text('حصة في فطور'))).pop();
    await settleInk(tester);

    await tester.tap(find.byTooltip('إضافة طبق إلى فطور'));
    await settleInk(tester);
    expect(find.text('من بنك الوصفات'), findsOneWidget, reason: 'meal sheet');
  });

  testWidgets('mixed: Add asks which kind; closing it adds nothing', (
    tester,
  ) async {
    final repo = await open(tester, style: PlanStyle.mixed);
    expect(find.byTooltip('إضافة حصة إلى فطور'), findsNothing);
    expect(find.byTooltip('إضافة طبق إلى فطور'), findsNothing);
    final before = repo.foodItems.length;

    await tester.tap(addOf('غداء'));
    await settleInk(tester);
    expect(find.text('ماذا تضيف إلى غداء؟'), findsOneWidget);
    Navigator.of(tester.element(find.text('ماذا تضيف إلى غداء؟'))).pop();
    await settleInk(tester);
    expect(find.text('حصة في غداء'), findsNothing);
    expect(repo.foodItems, hasLength(before));

    await tester.tap(addOf('غداء'));
    await settleInk(tester);
    await tester.tap(find.text('حصة'));
    await settleInk(tester);
    expect(find.text('حصة في غداء'), findsOneWidget);
    await tester.tap(find.text('فواكه'));
    await settleInk(tester);
    await tester.tap(find.text('أضف إلى غداء'));
    await settleInk(tester);

    final added = repo.foodItems.last;
    expect(added.exchangeGroup, ExchangeGroup.fruit);
    expect(added.name, isNull);
    // One order shared with the block's dish and portion: it goes last.
    expect(added.sortOrder, 2);

    await tester.tap(addOf('غداء'));
    await settleInk(tester);
    await tester.tap(find.text('طبق'));
    await settleInk(tester);
    expect(find.text('من بنك الوصفات'), findsOneWidget, reason: 'meal sheet');
  });

  testWidgets('a mixed block lists dishes and portions in their shared order '
      'with its exchanges, and the day its totals', (tester) async {
    await open(tester, style: PlanStyle.mixed);
    final dish = tester.getTopLeft(find.text('بيض مسلوق مع خبز أسمر')).dy;
    final starch = tester.getTopLeft(find.text('نشويات')).dy;
    final milk = tester.getTopLeft(find.text('حليب')).dy;
    expect(dish, lessThan(starch));
    expect(starch, lessThan(milk));
    expect(find.text('البدائل: 1 حليب · 2 نشويات'), findsOneWidget);
    expect(
      // Each group kept together (no-break space) when the line wraps.
      find.text('بدائل اليوم: 1\u00a0حليب · 2\u00a0نشويات · 3\u00a0بروتين'),
      findsOneWidget,
    );
  });

  testWidgets('a dish dropped before another in a mixed block renumbers the '
      "block's portions with it", (tester) async {
    final repo = await open(tester, style: PlanStyle.mixed);
    final grip = find.byTooltip('اسحب لنقل بيض مسلوق مع خبز أسمر');
    final target = find.text('صدر دجاج مشوي مع أرز بني');
    final from = tester.getCenter(grip);
    final to = tester.getCenter(target);
    final gesture = await tester.startGesture(from);
    await tester.pump(const Duration(milliseconds: 50));
    for (var i = 1; i <= 10; i++) {
      await gesture.moveTo(Offset.lerp(from, to, i / 10)!);
      await tester.pump(const Duration(milliseconds: 16));
    }
    await gesture.up();
    await settleInk(tester);

    // Lunch now: the moved dish, the lunch dish, then its portion.
    final meat = repo.foodItems.singleWhere((f) => f.id == 'fg3');
    expect(meat.sortOrder, 2);
    double y(Finder f) => tester.getTopLeft(f).dy;
    expect(y(find.text('بيض مسلوق مع خبز أسمر')), lessThan(y(target)));
    expect(y(target), lessThan(y(find.text('بروتين'))));
  });

  testWidgets('a meal with one group portion does not repeat it as a sum', (
    tester,
  ) async {
    await open(tester, style: PlanStyle.portions);
    // Breakfast (starch and milk) sums them; lunch's 3 protein says it
    // once, on its own line, as the PDF prints it.
    expect(find.text('البدائل: 1 حليب · 2 نشويات'), findsOneWidget);
    expect(find.text('البدائل: 3 بروتين'), findsNothing);
    expect(find.text('بروتين'), findsOneWidget);
  });

  testWidgets('a recipes plan shows no exchange totals', (tester) async {
    await open(tester);
    expect(find.textContaining('بدائل اليوم'), findsNothing);
  });

  for (final english in [false, true]) {
    testWidgets('the day totals show all six groups on a small phone '
        '(english: $english)', (tester) async {
      final repo = await open(
        tester,
        style: PlanStyle.portions,
        english: english,
      );
      setWindow(tester, const Size(320, 900));
      await settleInk(tester);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(PlanBuilderScreen)),
      );
      final day = repo.foodItems.first.planDayId;
      for (final (g, n) in [
        (ExchangeGroup.vegetable, 3.0),
        (ExchangeGroup.fruit, 2.5),
        (ExchangeGroup.fat, 4.0),
      ]) {
        await container
            .read(planDetailProvider(samplePlanId).notifier)
            .addFood(
              MealFoodItem.fromGroup(
                g,
                planDayId: day,
                mealType: MealType.dinner,
                portions: n,
              ),
            );
      }
      await settleInk(tester);

      final line = find.textContaining(
        english ? 'Day exchanges' : 'بدائل اليوم',
      );
      expect(line, findsOneWidget);
      final text = tester.widget<Text>(line).data!;
      for (final g in ExchangeGroup.values) {
        expect(text, contains(english ? _en[g]! : _ar[g]!));
      }
      expect(
        tester.renderObject<RenderParagraph>(line).didExceedMaxLines,
        isFalse,
      );
      // A wrapped line breaks between groups, never inside "4 Fat".
      expect(text, contains(english ? '4\u00a0Fat' : '4\u00a0دهون'));
    });
  }

  testWidgets('portions of a food group are named by their group', (
    tester,
  ) async {
    await open(tester, style: PlanStyle.portions);
    expect(find.text('نشويات'), findsOneWidget);
    expect(find.text('2 حصة · 162 سعرة · خبز أو شوفان'), findsOneWidget);
  });

  testWidgets('in English too', (tester) async {
    await open(tester, style: PlanStyle.portions, english: true);
    expect(find.text('Starch'), findsOneWidget);
    expect(find.text('Milk'), findsOneWidget);
    expect(find.text('Protein'), findsOneWidget);
    expect(find.byTooltip('Add a dish to Breakfast'), findsOneWidget);
  });

  testWidgets('a portion is tapped to change its count', (tester) async {
    final repo = await open(tester, style: PlanStyle.portions);
    await tester.tap(find.text('نشويات'));
    await settleInk(tester);
    expect(find.text('تعديل الحصة'), findsOneWidget);
    await tester.tap(find.byTooltip('زيادة عدد الحصص'));
    await tester.pump();
    await tester.tap(find.text('حفظ'));
    await settleInk(tester);

    final saved = repo.foodItems.singleWhere((f) => f.id == 'fg1');
    expect(saved.portions, 2.5);
    expect(saved.allocations.single.count, 2.5);
    expect(saved.carbG, 37.5);
    expect(saved.note, 'خبز أو شوفان');
    expect(saved.sortOrder, 1, reason: 'it keeps its place');
    expect(find.text('2.5 حصة · 203 سعرة · خبز أو شوفان'), findsOneWidget);
  });

  testWidgets('copying a day keeps its group portions', (tester) async {
    final repo = await open(tester, style: PlanStyle.portions);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(PlanBuilderScreen)),
    );
    final notifier = container.read(planDetailProvider(samplePlanId).notifier);
    final days = container.read(planDetailProvider(samplePlanId)).requireValue;
    await copyDay(notifier, from: days.days[0], to: days.days[3]);

    final copied = [
      for (final f in repo.foodItems)
        if (f.planDayId == 'day-4') f,
    ];
    expect(
      [for (final f in copied) (f.exchangeGroup, f.portions, f.name, f.note)],
      [
        (ExchangeGroup.starch, 2.0, null, 'خبز أو شوفان'),
        (ExchangeGroup.milk, 1.0, null, null),
        (ExchangeGroup.meat, 3.0, null, null),
      ],
    );
    expect(copied.first.mealType, MealType.breakfast);
  });

  testWidgets('the plan style is changed from the plan settings', (
    tester,
  ) async {
    final repo = await open(tester);
    await tester.tap(find.text('نمط الخطة'));
    await settleInk(tester);
    await tester.tap(find.text('حصص').last);
    await settleInk(tester);
    await tester.tap(find.text('حفظ'));
    await settleInk(tester);
    expect(repo.plans.first.style, PlanStyle.portions);
    expect(find.text('نمط الخطة: حصص.'), findsOneWidget);

    // Add now opens a portion.
    await tester.tap(addOf('فطور'));
    await settleInk(tester);
    expect(find.text('حصة في فطور'), findsOneWidget);
  });

  testWidgets('a group portion removed and put back keeps its group', (
    tester,
  ) async {
    final repo = await open(tester, style: PlanStyle.portions);
    await tester.tap(find.byTooltip('إزالة حليب'));
    await settleInk(tester);
    expect(find.text('حُذف حليب.'), findsOneWidget);
    await tester.tap(find.text('تراجع'));
    await settleInk(tester);
    final back = repo.foodItems.where(
      (f) => f.exchangeGroup == ExchangeGroup.milk,
    );
    expect(back, hasLength(1));
    expect(back.single.mealType, MealType.breakfast);
    expect(back.single, isA<MealFoodItem>());
  });
}

const Map<ExchangeGroup, String> _en = {
  ExchangeGroup.milk: 'Milk',
  ExchangeGroup.vegetable: 'Vegetable',
  ExchangeGroup.fruit: 'Fruit',
  ExchangeGroup.starch: 'Starch',
  ExchangeGroup.meat: 'Protein',
  ExchangeGroup.fat: 'Fat',
};

const Map<ExchangeGroup, String> _ar = {
  ExchangeGroup.milk: 'حليب',
  ExchangeGroup.vegetable: 'خضار',
  ExchangeGroup.fruit: 'فواكه',
  ExchangeGroup.starch: 'نشويات',
  ExchangeGroup.meat: 'بروتين',
  ExchangeGroup.fat: 'دهون',
};
