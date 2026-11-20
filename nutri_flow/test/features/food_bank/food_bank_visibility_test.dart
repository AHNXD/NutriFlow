import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/core/models/exchange_food.dart';
import 'package:nutri_flow/data/providers/exchange_food_providers.dart';
import 'package:nutri_flow/data/providers/plan_providers.dart';
import 'package:nutri_flow/features/food_bank/food_bank_screen.dart';
import 'package:nutri_flow/features/plan_builder/plan_builder_screen.dart';
import 'package:nutri_flow/widgets/food/food_sheets.dart';
import 'package:nutri_flow/widgets/food/food_tab.dart';

import '../../support/app_harness.dart';
import '../../support/fake_data.dart'
    show FakeExchangeFoodRepository, FakePlanRepository;

ProviderContainer containerOf(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(MaterialApp)));

void main() {
  setUpAll(loadInkFonts);

  Future<void> pumpBank(
    WidgetTester tester, {
    FoodTab tab = FoodTab.public,
  }) async {
    setWindow(tester, phone);
    await tester.pumpWidget(
      inkApp(
        home: Scaffold(body: FoodBankScreen(initialTab: tab)),
      ),
    );
    await settleInk(tester);
  }

  testWidgets(
    "public tab: other dietitians' foods with their names; save once",
    (tester) async {
      await pumpBank(tester);
      expect(find.text('منقوشة زعتر'), findsOneWidget);
      expect(find.text('د. عمر حداد'), findsOneWidget);
      expect(find.byTooltip('حفظ في بنكي'), findsNWidgets(2));

      await tester.tap(find.byTooltip('حفظ في بنكي').first);
      await settleInk(tester);
      expect(find.byTooltip('محفوظ في بنكي'), findsOneWidget);
      expect(find.text('حُفظ «منقوشة زعتر» في بنكك.'), findsOneWidget);

      await tester.tap(find.text('بنكي'));
      await settleInk(tester);
      await tester.scrollUntilVisible(
        find.text('منقوشة زعتر'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('منقوشة زعتر'), findsOneWidget); // the copy
      expect(find.text('د. عمر حداد'), findsNothing);
    },
  );

  testWidgets('one search, by food name or by dietitian name', (tester) async {
    await pumpBank(tester);
    final service =
        containerOf(tester).read(exchangeFoodRepositoryProvider)
            as FakeExchangeFoodRepository;
    await tester.tap(find.text('اسم الأخصائي'));
    await settleInk(tester);
    expect(
      find.widgetWithText(TextField, 'ابحث باسم الأخصائي'),
      findsOneWidget,
    );
    await tester.enterText(find.byType(TextField).first, 'رنا');
    await tester.pump(const Duration(milliseconds: 400));
    await settleInk(tester);
    expect(service.searches.last, 'public:owner:رنا');
    expect(find.text('فول مدمس'), findsOneWidget);
    expect(find.text('منقوشة زعتر'), findsNothing);

    // The same text filters my bank by food name.
    await tester.tap(find.text('بنكي'));
    await settleInk(tester);
    expect(find.text('لا أصناف هنا.'), findsOneWidget);
  });

  testWidgets('a public food opens read-only with its owner', (tester) async {
    await pumpBank(tester);
    await tester.tap(find.text('فول مدمس'));
    await settleInk(tester);
    expect(find.textContaining('من رنا سليمان'), findsOneWidget);
    expect(find.text('تعديل الصنف'), findsNothing);
    expect(find.byTooltip('حذف فول مدمس'), findsNothing);
    expect(find.text('حفظ في بنكي'), findsOneWidget);
  });

  testWidgets('new foods are private unless shared', (tester) async {
    await pumpBank(tester, tab: FoodTab.mine);
    unawaited(showFoodFormSheet(tester.element(find.byType(FoodBankScreen))));
    await settleInk(tester);
    expect(find.text('في بنكك وحدك. يمكنك مشاركته لاحقًا.'), findsOneWidget);
    await tester.enterText(
      find.descendant(
        of: find
            .ancestor(
              of: find.text('اسم الصنف  مطلوب', findRichText: true),
              matching: find.byType(Column),
            )
            .first,
        matching: find.byType(TextFormField),
      ),
      'كعك',
    );
    await tester.tap(find.byTooltip('زيادة نشويات'));
    await tester.pump();
    final share = find.text('عام').last;
    await tester.ensureVisible(share);
    await tester.tap(share);
    await settleInk(tester);
    expect(find.textContaining('يظهر لكل الأخصائيين'), findsOneWidget);
    await tester.tap(find.text('إضافة الصنف'));
    await settleInk(tester);
    final mine = containerOf(
      tester,
    ).read(exchangeFoodListProvider).requireValue;
    expect(
      mine.firstWhere((f) => f.name == 'كعك').visibility,
      FoodVisibility.public,
    );
  });

  testWidgets('plan builder: add a food from either bank without leaving', (
    tester,
  ) async {
    setWindow(tester, phone);
    await tester.pumpWidget(
      inkApp(home: const PlanBuilderScreen(planId: samplePlanId)),
    );
    await settleInk(tester);
    // A recipes plan offers a portion beside Add; a specific food is one
    // step on from the portion sheet.
    await tester.tap(find.byTooltip('إضافة حصة إلى فطور'));
    await settleInk(tester);
    await tester.tap(find.text('اختر صنفًا محددًا بدلًا من ذلك'));
    await settleInk(tester);
    expect(find.text('صنف إلى فطور'), findsOneWidget);

    // Public tab: save without leaving.
    await tester.tap(find.text('عام'));
    await settleInk(tester);
    await tester.tap(find.byTooltip('حفظ في بنكي').first);
    await settleInk(tester);
    expect(find.byTooltip('محفوظ في بنكي'), findsOneWidget);
    expect(find.text('صنف إلى فطور'), findsOneWidget);

    // My bank: pick, set portions, add.
    await tester.tap(find.text('بنكي'));
    await settleInk(tester);
    await tester.tap(find.text('خبز عربي'));
    await settleInk(tester);
    await tester.tap(find.byTooltip('زيادة عدد الحصص'));
    await tester.pump();
    await tester.tap(find.text('أضف إلى فطور'));
    await settleInk(tester);
    expect(find.byType(FoodItemRow), findsOneWidget);
    final plans =
        containerOf(tester).read(planRepositoryProvider) as FakePlanRepository;
    final item = plans.foodItems.single;
    expect(item.name, 'خبز عربي');
    expect(item.foodId, 'x1');
    expect(item.kcal, greaterThan(0));

    // Remove, then undo.
    await tester.tap(find.byTooltip('إزالة خبز عربي'));
    await settleInk(tester);
    expect(plans.foodItems, isEmpty);
    await tester.tap(find.text('تراجع'));
    await settleInk(tester);
    expect(plans.foodItems.single.name, 'خبز عربي');
  });
}
