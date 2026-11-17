import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/core/models/exchange_food.dart';
import 'package:nutri_flow/core/models/meal_type.dart';
import 'package:nutri_flow/core/nutrition/exchange_math.dart';
import 'package:nutri_flow/data/providers/exchange_food_providers.dart';
import 'package:nutri_flow/data/repositories/exchange_food_repository.dart';
import 'package:nutri_flow/features/plan_builder/food_picker_sheet.dart';

import '../../support/app_harness.dart';
import '../../support/fake_data.dart' show FakeExchangeFoodRepository;

/// A public bank of [total] foods, served a page at a time.
class _BigPublicBank extends FakeExchangeFoodRepository {
  _BigPublicBank(this.total) : super(const FakeBehaviour());

  final int total;
  final pages = <int>[];

  static String nameOf(int i) => 'صنف ${i.toString().padLeft(3, '0')}';

  @override
  Future<FoodPage> search({
    FoodScope scope = FoodScope.public,
    String query = '',
    FoodSearchBy by = FoodSearchBy.food,
    int page = 0,
    int pageSize = 40,
    ExchangeGroup? group,
  }) async {
    pages.add(page);
    final from = page * pageSize;
    final to = (from + pageSize).clamp(0, total);
    return FoodPage([
      for (var i = from; i < to; i++)
        ExchangeFood(
          id: 'p$i',
          name: nameOf(i),
          visibility: FoodVisibility.public,
          ownerName: 'د. سارة',
          isMine: false,
        ),
    ], total);
  }
}

void main() {
  setUpAll(loadInkFonts);

  testWidgets('the public tab reaches foods past the first page', (
    tester,
  ) async {
    final bank = _BigPublicBank(45);
    setWindow(tester, phone);
    await tester.pumpWidget(
      inkApp(
        home: const Scaffold(body: SizedBox()),
        overrides: [exchangeFoodRepositoryProvider.overrideWithValue(bank)],
      ),
    );
    await settleInk(tester);
    unawaited(
      showFoodPicker(
        tester.element(find.byType(SizedBox).first),
        planId: samplePlanId,
        planDayId: 'day-1',
        slot: MealType.lunch,
        sortOrder: 0,
      ),
    );
    await settleInk(tester);
    await tester.tap(find.text('عام'));
    await settleInk(tester);
    expect(bank.pages, [0]);
    expect(
      find.text(_BigPublicBank.nameOf(44), skipOffstage: false),
      findsNothing,
    );

    final more = find.text('عرض المزيد', skipOffstage: false);
    expect(more, findsOneWidget);
    await tester.ensureVisible(more);
    await settleInk(tester);
    await tester.tap(more);
    await settleInk(tester);

    expect(bank.pages, [0, 1]);
    expect(
      find.text(_BigPublicBank.nameOf(44), skipOffstage: false),
      findsOneWidget,
    );
    expect(find.text('عرض المزيد', skipOffstage: false), findsNothing);
  });
}
