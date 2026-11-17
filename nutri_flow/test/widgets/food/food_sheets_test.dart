import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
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
}
