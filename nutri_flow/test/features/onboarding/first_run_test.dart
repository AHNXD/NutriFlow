// The first-run path of a brand-new dietitian: no clinic name, patients,
// plans, foods, recipes or library entries. Onboarding, then home, then
// every tab and every library: each one must say it is empty and offer
// the action that fills it, never a blank page or an error. (The screen
// matrix renders each screen's empty state on its own; this walks them
// in the order a new user meets them.)

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/app.dart';
import 'package:nutri_flow/features/food_bank/food_bank_screen.dart';
import 'package:nutri_flow/features/onboarding/onboarding_screen.dart';
import 'package:nutri_flow/l10n/gen/app_localizations.dart';
import 'package:nutri_flow/routing/app_shell.dart';
import 'package:nutri_flow/routing/library_kind.dart';
import 'package:nutri_flow/theme/appearance.dart';
import 'package:nutri_flow/widgets/buttons.dart';
import 'package:nutri_flow/widgets/states.dart';
import 'package:nutri_flow/widgets/surfaces.dart';

import '../../support/app_harness.dart';

/// A button labelled [label] that can be pressed.
Finder _enabledButton(String label) => find.byWidgetPredicate(
  (w) => w is InkButton && w.label == label && w.onPressed != null,
);

void _expectClean(List<FlutterErrorDetails> errors, String where) {
  expect(
    errors.map((e) => e.exceptionAsString()),
    isEmpty,
    reason: 'framework errors on $where',
  );
  expect(find.byType(InkErrorInline), findsNothing, reason: where);
}

Future<void> _openTab(
  WidgetTester tester,
  AppLocalizations l10n,
  AppTab tab,
) async {
  await tester.tap(
    find.descendant(
      of: find.byType(FrostedBar),
      matching: find.text(tab.label(l10n)),
    ),
  );
  await settleInk(tester);
}

/// Back from a pushed page to the shell.
Future<void> _back(WidgetTester tester) async {
  tester.state<NavigatorState>(find.byType(Navigator).first).pop();
  await settleInk(tester);
}

void main() {
  setUpAll(loadInkFonts);

  for (final language in AppLanguage.values) {
    testWidgets('a new dietitian meets a helpful empty state everywhere '
        '(${language.code})', (tester) async {
      setWindow(tester, phone);
      setLook(tester);
      final l10n = lookupAppLocalizations(language.locale);
      // Every framework error (an overflow included) fails the walk. The
      // handler is put back before the test ends, as the binding requires.
      final errors = <FlutterErrorDetails>[];
      final previous = FlutterError.onError;
      FlutterError.onError = errors.add;
      try {
        await _walk(tester, l10n, language, errors);
      } finally {
        FlutterError.onError = previous;
      }
    });
  }
}

Future<void> _walk(
  WidgetTester tester,
  AppLocalizations l10n,
  AppLanguage language,
  List<FlutterErrorDetails> errors,
) async {
  await tester.pumpWidget(
    inkApp(
      home: const AppEntrance(),
      fakes: FakeBehaviour.nothing,
      overrides: [
        initialAppearanceProvider.overrideWithValue(
          Appearance(language: language),
        ),
      ],
    ),
  );
  await settleInk(tester);

  // 1. Onboarding: the clinic has no name yet. Continue waits for a
  // name; Later goes straight in.
  expect(find.byType(OnboardingScreen), findsOneWidget);
  expect(find.text(l10n.onboardingTitle), findsOneWidget);
  expect(_enabledButton(l10n.onboardingContinue), findsNothing);
  await tester.tap(find.text(l10n.onboardingLater));
  await settleInk(tester);
  _expectClean(errors, 'onboarding');

  // 2. Home: no plans, no patients; the hero offers the first plan.
  expect(find.byType(AppShell), findsOneWidget);
  expect(find.text(l10n.homeNoPlansYet), findsOneWidget);
  expect(_enabledButton(l10n.homeCreateFirstPlan), findsOneWidget);
  expect(find.text(l10n.homeNoPatientsYet), findsOneWidget);
  expect(find.text(l10n.homeNoRunningPlans), findsOneWidget);
  _expectClean(errors, 'home');

  // 3. Patients: empty, with "add the first patient".
  await _openTab(tester, l10n, AppTab.patients);
  expect(find.text(l10n.patientsEmpty), findsOneWidget);
  expect(_enabledButton(l10n.patientsAddFirst), findsOneWidget);
  _expectClean(errors, 'patients');

  // 4. Foods: the dietitian's own bank, then the public one; both
  // offer adding a food.
  await _openTab(tester, l10n, AppTab.food);
  expect(find.text(l10n.foodBankEmpty), findsOneWidget);
  expect(_enabledButton(l10n.foodBankAddFirst), findsOneWidget);
  _expectClean(errors, 'food bank (mine)');
  await tester.tap(find.text(l10n.labelPublic).first);
  await settleInk(tester);
  expect(find.text(l10n.foodBankNothingShared), findsOneWidget);
  expect(_enabledButton(l10n.foodBankAddFirst), findsOneWidget);
  _expectClean(errors, 'food bank (public)');

  // 5. Every library, opened from the food bank's strip: empty, with
  // its add button.
  for (final kind in LibraryKind.values) {
    final tile = find.descendant(
      of: find.byType(FoodBankScreen),
      matching: find.text(kind.label(l10n)),
    );
    await tester.ensureVisible(tile);
    await settleInk(tester);
    await tester.tap(tile);
    await settleInk(tester);
    final empty = find.byType(InkEmpty);
    expect(empty, findsOneWidget, reason: kind.name);
    final add = kind == LibraryKind.foodLists
        ? l10n.libraryAddToList('allowed')
        : l10n.libraryAddItem(kind.name);
    expect(_enabledButton(add), findsOneWidget, reason: kind.name);
    _expectClean(errors, 'library ${kind.name}');
    await _back(tester);
  }

  // 6. Plans: empty, with "create the first plan".
  await _openTab(tester, l10n, AppTab.plans);
  expect(find.text(l10n.plansEmpty), findsOneWidget);
  expect(_enabledButton(l10n.plansCreateFirst), findsOneWidget);
  _expectClean(errors, 'plans');

  // The actions lead somewhere: the first-plan action opens the new
  // plan form.
  await tester.tap(find.text(l10n.plansCreateFirst));
  await settleInk(tester);
  expect(find.text(l10n.plansNewSubtitle), findsOneWidget);
  _expectClean(errors, 'new plan');
}
