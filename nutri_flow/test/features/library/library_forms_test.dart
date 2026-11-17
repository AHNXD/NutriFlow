import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/core/models/meal_type.dart';
import 'package:nutri_flow/core/models/recipe.dart';
import 'package:nutri_flow/core/models/tip.dart';
import 'package:nutri_flow/data/providers/tips_providers.dart';
import 'package:nutri_flow/features/library/library_forms.dart';

import '../../support/app_harness.dart';
import '../../support/fake_data.dart'
    show FakeTipsRepository, sampleDrinks, sampleTips;

/// Tips whose delete waits until [finishDelete] is called, and which
/// count every update.
class _SlowDeleteTips extends FakeTipsRepository {
  _SlowDeleteTips() : super(const FakeBehaviour());

  final _gate = Completer<void>();
  int updates = 0;

  void finishDelete() => _gate.complete();

  @override
  Future<void> deleteTip(String id) async {
    await _gate.future;
    await super.deleteTip(id);
  }

  @override
  Future<Tip> updateTip(Tip tip) {
    updates++;
    return super.updateTip(tip);
  }
}

void main() {
  setUpAll(loadInkFonts);

  testWidgets('a refused photo permission is said, not dropped', (
    tester,
  ) async {
    const channel = MethodChannel('plugins.flutter.io/image_picker');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      channel,
      (call) async => throw PlatformException(code: 'photo_access_denied'),
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        null,
      ),
    );
    setWindow(tester, phone);
    await tester.pumpWidget(inkApp(home: const Scaffold(body: SizedBox())));
    await settleInk(tester);

    unawaited(showRecipeForm(tester.element(find.byType(SizedBox).first)));
    await settleInk(tester);
    await tester.tap(find.text('إضافة صورة'));
    await settleInk(tester);

    expect(tester.takeException(), isNull);
    expect(find.textContaining('تعذّر فتح الصورة.'), findsOneWidget);
    // The form stays open and usable.
    expect(find.text('إضافة الوصفة'), findsOneWidget);
  });

  testWidgets('a saved photo that no longer loads is a plain tile', (
    tester,
  ) async {
    setWindow(tester, phone);
    await tester.pumpWidget(inkApp(home: const Scaffold(body: SizedBox())));
    await settleInk(tester);

    unawaited(
      showRecipeForm(
        tester.element(find.byType(SizedBox).first),
        existing: const Recipe(
          id: 'r1',
          name: 'شوفان',
          mealType: MealType.breakfast,
          imageUrl: 'https://example.invalid/gone.jpg',
        ),
      ),
    );
    await settleInk(tester);

    expect(tester.takeException(), isNull);
    // It can still be changed or removed.
    expect(find.text('تغيير الصورة'), findsOneWidget);
    expect(find.text('إزالة'), findsOneWidget);
  });

  testWidgets('an entry being deleted cannot be saved', (tester) async {
    final tips = _SlowDeleteTips();
    final tip = sampleTips.first;
    setWindow(tester, phone);
    await tester.pumpWidget(
      inkApp(
        home: const Scaffold(body: SizedBox()),
        overrides: [tipsRepositoryProvider.overrideWithValue(tips)],
      ),
    );
    await settleInk(tester);
    unawaited(
      showTipForm(tester.element(find.byType(SizedBox).first), existing: tip),
    );
    await settleInk(tester);

    await tester.tap(find.byTooltip('حذف «${tip.text}»'));
    await settleInk(tester);
    await tester.tap(find.text('حذف'));
    // The save button now shows a running spinner: pump, not settle.
    await tester.pump(const Duration(seconds: 1));

    // While the delete runs, saving would write back the row being removed.
    await tester.tap(find.text('حفظ النصيحة'), warnIfMissed: false);
    await tester.pump(const Duration(seconds: 1));
    expect(tips.updates, 0);
    expect(find.text('حُفظ.'), findsNothing);

    tips.finishDelete();
    await settleInk(tester);
    expect(find.text('حُذف «${tip.text}».'), findsOneWidget);
    expect(find.text('حفظ النصيحة'), findsNothing);
  });

  testWidgets('deleting a drink says it leaves the plans that chose it', (
    tester,
  ) async {
    // plan_drinks.drink_id is on delete cascade: the confirm must not
    // promise that plans keep it.
    final drink = sampleDrinks.first;
    setWindow(tester, phone);
    await tester.pumpWidget(inkApp(home: const Scaffold(body: SizedBox())));
    await settleInk(tester);
    unawaited(
      showDrinkForm(
        tester.element(find.byType(SizedBox).first),
        existing: drink,
      ),
    );
    await settleInk(tester);

    await tester.tap(find.byTooltip('حذف «${drink.name}»'));
    await settleInk(tester);
    expect(find.textContaining('تبقى كما هي'), findsNothing);
    expect(
      find.text('يُحذف من المكتبة ويُزال من كل خطة اختارته.'),
      findsOneWidget,
    );
  });
}
