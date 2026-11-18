import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/features/food_bank/food_bank_screen.dart';
import 'package:nutri_flow/features/library/library_screen.dart';
import 'package:nutri_flow/routing/library_kind.dart';
import 'package:nutri_flow/theme/appearance.dart';

import '../../support/app_harness.dart';

/// The food bank, a food's sheet and form, and a library in English: they
/// read left to right and show English text.
void main() {
  setUpAll(loadInkFonts);

  final english = initialAppearanceProvider.overrideWithValue(
    const Appearance(language: AppLanguage.english),
  );

  testWidgets('the food bank, a food and its form read in English, LTR', (
    tester,
  ) async {
    setWindow(tester, phone);
    setLook(tester);
    await tester.pumpWidget(
      inkApp(
        home: const Scaffold(body: FoodBankScreen()),
        overrides: [english],
      ),
    );
    await settleInk(tester);
    expect(
      Directionality.of(tester.element(find.byType(FoodBankScreen))),
      TextDirection.ltr,
    );
    expect(find.text('Food bank'), findsOneWidget);
    expect(find.text('My bank'), findsOneWidget);
    expect(find.text('Public'), findsOneWidget);
    expect(find.text('Search by food name'), findsOneWidget);
    expect(find.text('All'), findsOneWidget);

    await tester.tap(find.text('خبز عربي'));
    await settleInk(tester);
    expect(find.text('Number of portions'), findsOneWidget);
    expect(find.text('Exchanges in one portion'), findsOneWidget);
    expect(find.text('kcal in 1 portion'), findsOneWidget);
    expect(find.textContaining('Portion: '), findsOneWidget);

    await tester.tap(find.text('Edit food'));
    await settleInk(tester);
    expect(find.text('Household measure'), findsOneWidget);
    expect(find.text('How many exchanges is it?'), findsOneWidget);
    expect(find.text('Who can see it?'), findsOneWidget);
    expect(find.text('Save food'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a library and its form read in English', (tester) async {
    setWindow(tester, phone);
    setLook(tester);
    await tester.pumpWidget(
      inkApp(
        home: const LibraryScreen(kind: LibraryKind.recipes),
        overrides: [english],
      ),
    );
    await settleInk(tester);
    expect(find.text('Recipes'), findsOneWidget);
    expect(find.text('Search recipes'), findsOneWidget);
    expect(find.text('Breakfast'), findsWidgets);

    await tester.tap(find.text('Add a recipe'));
    await settleInk(tester);
    expect(find.text('New recipe'), findsOneWidget);
    expect(
      find.textContaining('Recipe name', findRichText: true),
      findsWidgets,
    );
    expect(find.text('Meal type'), findsOneWidget);
    expect(find.text('Add recipe'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
