import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/app.dart';
import 'package:nutri_flow/core/models/account.dart';
import 'package:nutri_flow/core/models/dietitian_profile.dart';
import 'package:nutri_flow/core/models/meal_food_item.dart';
import 'package:nutri_flow/core/models/meal_type.dart';
import 'package:nutri_flow/core/models/measurement_kind.dart';
import 'package:nutri_flow/core/models/patient_measurement.dart';
import 'package:nutri_flow/core/models/plan.dart';
import 'package:nutri_flow/core/models/plan_day.dart';
import 'package:nutri_flow/core/models/plan_style.dart';
import 'package:nutri_flow/core/models/subscription.dart';
import 'package:nutri_flow/core/nutrition/exchange_math.dart';
import 'package:nutri_flow/data/providers/plan_providers.dart';
import 'package:nutri_flow/features/admin/admin_shell.dart';
import 'package:nutri_flow/features/admin/dietitian_sheets.dart';
import 'package:nutri_flow/features/admin/dietitians_screen.dart';
import 'package:nutri_flow/features/admin/packages_screen.dart';
import 'package:nutri_flow/features/admin/profile_sheet.dart';
import 'package:nutri_flow/features/calculator/calculator_screen.dart';
import 'package:nutri_flow/features/library/library_forms.dart';
import 'package:nutri_flow/features/library/library_screen.dart';
import 'package:nutri_flow/features/onboarding/setup_screen.dart';
import 'package:nutri_flow/features/patients/measurement_fields_sheet.dart';
import 'package:nutri_flow/features/patients/measurement_sheet.dart';
import 'package:nutri_flow/features/patients/measurements_screen.dart';
import 'package:nutri_flow/features/patients/patient_form_sheet.dart';
import 'package:nutri_flow/features/patients/patient_profile_screen.dart';
import 'package:nutri_flow/features/pdf_preview/pdf_export_sheet.dart';
import 'package:nutri_flow/features/pdf_preview/pdf_preview_screen.dart';
import 'package:nutri_flow/features/plan_builder/food_picker_sheet.dart';
import 'package:nutri_flow/features/plan_builder/meal_sheet.dart';
import 'package:nutri_flow/features/plan_builder/plan_builder_screen.dart';
import 'package:nutri_flow/features/plan_builder/plan_sheets.dart';
import 'package:nutri_flow/features/plan_builder/portion_sheet.dart';
import 'package:nutri_flow/features/plans/new_plan_sheet.dart';
import 'package:nutri_flow/features/settings/change_password_sheet.dart';
import 'package:nutri_flow/features/settings/settings_screen.dart';
import 'package:nutri_flow/l10n/gen/app_localizations.dart';
import 'package:nutri_flow/routing/app_shell.dart';
import 'package:nutri_flow/routing/library_kind.dart';
import 'package:nutri_flow/services/auth_service.dart';
import 'package:nutri_flow/theme/appearance.dart';
import 'package:nutri_flow/widgets/auth_notice.dart';
import 'package:nutri_flow/widgets/food/food_sheets.dart';
import 'package:nutri_flow/widgets/states.dart';
import 'package:nutri_flow/widgets/surfaces.dart';

import '../support/app_harness.dart';
import '../support/fake_data.dart'
    show
        FakeBehaviour,
        sampleExchangeFoods,
        sampleGripFieldId,
        sampleWristFieldId;

/// Every screen and sheet a dietitian or an admin can reach, in every
/// state it can be in (loading, empty, error, content), across languages
/// (Arabic RTL, English LTR), light and dark, a small and a normal phone,
/// and normal and doubled text. Any FlutterError (a RenderFlex overflow
/// above all) fails the case, and each case checks that its state is the
/// one on screen.
///
/// Every screen x state runs in the [_full] looks (which together cover
/// every pair of settings); the content state also runs in the [_extra]
/// looks.
void main() {
  setUpAll(loadInkFonts);

  for (final c in _cases) {
    for (final state in c.states) {
      for (final look in [..._full, if (state == Shot.content) ..._extra]) {
        testWidgets('${c.name} · ${state.name} · ${look.name}', (tester) async {
          await _run(tester, c, state, look);
        });
      }
    }
  }
}

/// The state a case is pumped in.
enum Shot { loading, empty, error, content }

const Set<Shot> _all = {Shot.loading, Shot.empty, Shot.error, Shot.content};
const Set<Shot> _contentOnly = {Shot.content};

const _small = Size(320, 568);

class _Look {
  const _Look(this.language, this.brightness, this.size, this.textScale);

  final AppLanguage language;
  final Brightness brightness;
  final Size size;
  final double textScale;

  String get name =>
      '${language.code}-${brightness.name}-'
      '${size == _small ? 'small' : 'phone'}-x$textScale';
}

/// Every screen x state runs here. The first three are required; with the
/// rest every pair of (language, brightness, size, text scale) values
/// meets at least once.
const _full = [
  _Look(AppLanguage.arabic, Brightness.light, _small, 2),
  _Look(AppLanguage.english, Brightness.dark, _small, 2),
  _Look(AppLanguage.arabic, Brightness.dark, phone, 1),
  _Look(AppLanguage.english, Brightness.light, phone, 1),
  _Look(AppLanguage.english, Brightness.light, _small, 1),
  _Look(AppLanguage.arabic, Brightness.dark, phone, 2),
];

/// The content state also runs in the remaining combinations.
const _extra = [
  _Look(AppLanguage.arabic, Brightness.light, _small, 1),
  _Look(AppLanguage.arabic, Brightness.light, phone, 1),
  _Look(AppLanguage.arabic, Brightness.light, phone, 2),
  _Look(AppLanguage.arabic, Brightness.dark, _small, 1),
  _Look(AppLanguage.arabic, Brightness.dark, _small, 2),
  _Look(AppLanguage.english, Brightness.light, _small, 2),
  _Look(AppLanguage.english, Brightness.light, phone, 2),
  _Look(AppLanguage.english, Brightness.dark, _small, 1),
  _Look(AppLanguage.english, Brightness.dark, phone, 1),
  _Look(AppLanguage.english, Brightness.dark, phone, 2),
];

typedef _Opener = void Function(BuildContext context);
typedef _Prepare =
    Future<void> Function(
      WidgetTester tester,
      AppLocalizations l10n,
      Shot state,
    );
typedef _Check = Finder Function(AppLocalizations l10n);

/// One screen or sheet.
class _Case {
  const _Case(
    this.name, {
    this.home,
    this.open,
    this.states = _all,
    this.fakes,
    this.adminArea = false,
    this.auth,
    this.prepare,
    this.checks = const {},
  });

  final String name;

  /// The screen; a blank page under [open]'s sheet when null.
  final Widget Function()? home;

  /// Opens the sheet under test over the blank page.
  final _Opener? open;

  final Set<Shot> states;

  /// The fakes for a state, when not the default for it.
  final FakeBehaviour? Function(Shot state)? fakes;

  /// Signed in as the admin, on the admin fakes.
  final bool adminArea;

  /// The auth service for a state, when not the default dietitian.
  final AuthService Function(Shot state)? auth;

  /// Steps taken once the screen is up (a tab, a field, a submit).
  final _Prepare? prepare;

  /// What shows the state, when not the shared widget for it.
  final Map<Shot, _Check> checks;
}

/// Every bank empty, but the sample plan and patients there: the empty
/// state of a sheet opened on a plan.
const _emptyBanks = FakeBehaviour(
  empty: true,
  noRecipes: true,
  noDrinks: true,
  noExchangeFoods: true,
  noSupplements: true,
  noFoodList: true,
  noTips: true,
  noMessages: true,
  noPublicFoods: true,
);

FakeBehaviour? _banksWhenEmpty(Shot state) =>
    state == Shot.empty ? _emptyBanks : null;

FakeBehaviour _defaultFakes(Shot state) => switch (state) {
  Shot.loading => const FakeBehaviour(hang: true),
  Shot.empty => FakeBehaviour.nothing,
  Shot.error => const FakeBehaviour(fail: true),
  Shot.content => const FakeBehaviour(),
};

const _page = Key('matrix-page');

Future<void> _run(WidgetTester tester, _Case c, Shot state, _Look look) async {
  setWindow(tester, look.size);
  setLook(tester, brightness: look.brightness, textScale: look.textScale);
  final l10n = lookupAppLocalizations(look.language.locale);
  final errors = <FlutterErrorDetails>[];
  final previous = FlutterError.onError;
  // Every error the framework reports (layout overflow included) is kept
  // and fails the case below; nothing is only logged.
  FlutterError.onError = errors.add;
  try {
    final fakes = c.fakes?.call(state) ?? _defaultFakes(state);
    await tester.pumpWidget(
      inkApp(
        home:
            c.home?.call() ?? const Scaffold(body: SizedBox.expand(key: _page)),
        fakes: fakes,
        auth:
            c.auth?.call(state) ??
            (c.adminArea ? FakeAuthService(account: sampleAdmin) : null),
        admin: c.adminArea
            ? FakeAdminService(behaviour: fakes, empty: state == Shot.empty)
            : null,
        overrides: [
          initialAppearanceProvider.overrideWithValue(
            Appearance(language: look.language),
          ),
        ],
      ),
    );
    if (c.open != null) {
      await _settle(tester, state);
      c.open!(tester.element(find.byKey(_page)));
    }
    await _settle(tester, state);
    if (c.prepare != null) {
      await c.prepare!(tester, l10n, state);
      await _settle(tester, state);
    }
    _expectNoErrors(errors, tester);
    await _expectState(tester, c, state, l10n);
    await capture(tester, 'matrix/${c.name}-${state.name}-${look.name}');
    // Lazy lists build rows only near the screen: scroll to the end so
    // every row is laid out (and any overflow in it reported).
    await _sweep(tester);
  } finally {
    FlutterError.onError = previous;
  }
  _expectNoErrors(errors, tester);
}

/// Lets the screen reach its state. A loading state never settles (the
/// skeleton pulses), so it gets a bounded time instead.
Future<void> _settle(WidgetTester tester, Shot state) async {
  if (state != Shot.loading) {
    await settleInk(tester);
    return;
  }
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 30)),
  );
  await tester.pump(const Duration(milliseconds: 100));
}

void _expectNoErrors(List<FlutterErrorDetails> errors, WidgetTester tester) {
  final pending = tester.takeException();
  expect(pending, isNull, reason: '$pending');
  expect(
    errors,
    isEmpty,
    reason: errors
        .map((e) => e.toString().split('\n').take(8).join('\n'))
        .join('\n---\n'),
  );
}

/// Scrolls the frontmost vertical scroll view down until [f] is built (a
/// tall header at large text puts a state below the fold, and lazy lists
/// build nothing there).
Future<void> _reveal(WidgetTester tester, Finder f, {int atLeast = 1}) async {
  for (var i = 0; i < 12 && f.evaluate().length < atLeast; i++) {
    final scrollables = find
        .byWidgetPredicate(
          (w) =>
              w is Scrollable &&
              axisDirectionToAxis(w.axisDirection) == Axis.vertical,
        )
        .hitTestable();
    if (scrollables.evaluate().isEmpty) return;
    await tester.drag(
      scrollables.last,
      const Offset(0, -240),
      warnIfMissed: false,
    );
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// Scrolls the frontmost vertical scroll view to its end, a screen at a
/// time.
Future<void> _sweep(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    final scrollables = find
        .byWidgetPredicate(
          (w) =>
              w is Scrollable &&
              axisDirectionToAxis(w.axisDirection) == Axis.vertical,
        )
        .hitTestable();
    if (scrollables.evaluate().isEmpty) return;
    final position = tester.state<ScrollableState>(scrollables.last).position;
    if (position.pixels >= position.maxScrollExtent) return;
    await tester.drag(
      scrollables.last,
      const Offset(0, -400),
      warnIfMissed: false,
    );
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));
  }
}

final Finder _busy = find.byWidgetPredicate(
  (w) =>
      w is Skeleton ||
      w is CircularProgressIndicator ||
      w is LinearProgressIndicator,
);

Future<void> _expectState(
  WidgetTester tester,
  _Case c,
  Shot state,
  AppLocalizations l10n,
) async {
  final custom = c.checks[state]?.call(l10n);
  final shown =
      custom ??
      switch (state) {
        Shot.loading => _busy,
        Shot.empty => find.byType(InkEmpty),
        Shot.error => find.descendant(
          of: find.byType(InkErrorInline),
          matching: find.text(l10n.actionRetry),
        ),
        Shot.content => null,
      };
  if (shown != null) {
    await _reveal(tester, shown);
    expect(shown, findsWidgets, reason: '${c.name}: ${state.name} not shown');
  }
  if (state != Shot.error) expect(find.byType(InkErrorInline), findsNothing);
  if (state == Shot.content) expect(find.byType(Skeleton), findsNothing);
}

/// Finds [text] (from the l10n of the look under test).
_Check _shows(String Function(AppLocalizations l10n) text) =>
    (l10n) => find.textContaining(text(l10n), findRichText: true);

/// A form is on screen.
_Check get _form =>
    (_) => find.byType(TextField);

/// A visit with a value in every group, blood pressure and a custom
/// value: the edit sheet at its fullest.
final _sampleVisit = PatientMeasurement(
  id: 'm-4',
  patientId: 'pt-sara',
  measuredOn: DateTime(2026, 11, 20),
  values: const {
    MeasurementKind.weight: 81,
    MeasurementKind.height: 164.5,
    MeasurementKind.targetWeight: 75,
    MeasurementKind.waist: 88,
    MeasurementKind.hip: 100,
    MeasurementKind.bodyFat: 27.5,
    MeasurementKind.visceralFat: 9,
    MeasurementKind.bmr: 1450,
    MeasurementKind.systolic: 118,
    MeasurementKind.diastolic: 76,
    MeasurementKind.restingHr: 64,
  },
  customValues: const {sampleGripFieldId: 26.5, sampleWristFieldId: 16},
  notes: 'تحسّن ملحوظ في النوم.',
);

const _lina = DietitianSummary(
  id: 'd1',
  email: 'lina@clinic.io',
  fullName: 'د. لينا مراد',
  daysLeft: 120,
  standing: Standing.active,
);

/// Every field set, the images included (they do not load in tests and
/// show their placeholder).
const _linaProfile = DietitianProfile(
  id: 'pr1',
  ownerId: 'd1',
  name: 'د. لينا مراد',
  clinicName: 'عيادة النخيل للتغذية والحمية العلاجية',
  logoUrl: 'https://example.test/dietitian-logo/d1/logo.png',
  photoUrl: 'https://example.test/dietitian-logo/d1/photo.png',
  phone: '+961 1 234 567',
  email: 'info@nakheel.clinic',
  address: 'بيروت، الحمرا، شارع المكحول، بناية النخيل، الطابق الثالث',
);

final _samplePlan = Plan(
  id: samplePlanId,
  patientName: 'سارة أحمد',
  dietitianName: 'د. لينا مراد',
  createdAt: fixtureDay(11, 9),
  patientId: 'pt-sara',
);

/// Another plan than the sample one, so the template sheet lists it.
const _emptyTarget = PlanDetailState(
  plan: Plan(
    id: 'plan-new',
    patientName: 'عمر يوسف',
    dietitianName: 'د. لينا مراد',
  ),
  days: [],
  drinkIds: [],
  supplements: [],
);

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f.first);
  await tester.pump();
  await tester.tap(f.first, warnIfMissed: false);
  await tester.pump();
}

/// Types into the [i]th form field.
Future<void> _type(WidgetTester tester, int i, String text) async {
  await tester.enterText(find.byType(TextFormField).at(i), text);
  await tester.pump();
}

/// An account read that never answers: the session gate's waiting state.
class _HangingAuth extends FakeAuthService {
  @override
  Future<Account> fetchAccount() => Completer<Account>().future;
}

FakeAuthService _signedOut(Shot state) =>
    FakeAuthService(signedIn: false)
      ..signInFailure = state == Shot.error ? AuthFailureCode.network : null;

FakeAuthService _mustChange(Shot state) =>
    FakeAuthService(account: sampleDietitian.copyWith(mustChangePassword: true))
      ..changeFailure = state == Shot.error ? AuthFailureCode.network : null;

final _cases = <_Case>[
  // ---------------------------------------------------------------- entrance
  _Case('setup', home: () => const SetupScreen(), states: _contentOnly),
  _Case(
    'session',
    home: () => const AppEntrance(),
    states: const {Shot.loading, Shot.error},
    auth: (s) => s == Shot.loading
        ? _HangingAuth()
        : (FakeAuthService()..fetchFailure = AuthFailureCode.network),
  ),
  _Case(
    'sign-in',
    home: () => const AppEntrance(),
    states: const {Shot.error, Shot.content},
    auth: _signedOut,
    // Error: a sign-in the network refused, said in the form.
    prepare: (tester, l10n, state) async {
      if (state != Shot.error) return;
      await _type(tester, 0, 'lina@clinic.io');
      await _type(tester, 1, 'correct-horse-9');
      await _tap(tester, find.text(l10n.signInAction).last);
    },
    checks: {
      Shot.error: (_) => find.byType(AuthNotice),
      Shot.content: _shows((l) => l.signInLead),
    },
  ),
  _Case(
    'change password',
    home: () => const AppEntrance(),
    states: const {Shot.error, Shot.content},
    auth: _mustChange,
    // Error: a change the network refused, said in the form.
    prepare: (tester, l10n, state) async {
      if (state != Shot.error) return;
      await _type(tester, 0, 'a-long-new-pass-9');
      await _type(tester, 1, 'a-long-new-pass-9');
      await _tap(tester, find.text(l10n.changePasswordAction).last);
    },
    checks: {
      Shot.error: (_) => find.byType(AuthNotice),
      Shot.content: _shows((l) => l.changePasswordTitle),
    },
  ),
  _Case(
    'subscription expired',
    home: () => const AppEntrance(),
    states: _contentOnly,
    auth: (_) => FakeAuthService()
      ..status = const SubscriptionStatus(
        active: false,
        adminContact: AdminContact(
          name: 'مسؤول النظام',
          email: 'admin@clinic.io',
          phone: '+961 1 234 567',
        ),
      ),
    checks: {Shot.content: _shows((l) => l.subscriptionCheckAgain)},
  ),
  // ------------------------------------------------------------- root tabs
  _Case(
    'home',
    home: () => const AppShell(),
    checks: {Shot.empty: _shows((l) => l.homeNoPlansYet)},
  ),
  _Case('patients', home: () => const AppShell(initial: AppTab.patients)),
  _Case('plans', home: () => const AppShell(initial: AppTab.plans)),
  _Case('food bank mine', home: () => const AppShell(initial: AppTab.food)),
  _Case(
    'food bank public',
    home: () => const AppShell(initial: AppTab.food),
    prepare: (tester, l10n, state) =>
        _tap(tester, find.text(l10n.labelPublic).hitTestable()),
  ),
  // ---------------------------------------------------------------- patients
  _Case(
    'patient profile',
    home: () => const PatientProfileScreen(patientId: 'pt-sara'),
  ),
  _Case(
    'new patient sheet',
    open: (c) => unawaited(showPatientFormSheet(c)),
    states: _contentOnly,
  ),
  // The history: loading, no visits yet, failed, and a wide table that
  // scrolls sideways (the sweep scrolls the page down past it).
  _Case(
    'measurements table',
    home: () => const MeasurementsScreen(patientId: 'pt-sara'),
  ),
  _Case(
    'measurements charts',
    home: () => const MeasurementsScreen(
      patientId: 'pt-sara',
      initialView: MeasurementsView.charts,
    ),
    states: _contentOnly,
  ),
  // The sheet's own fields need nothing loaded; its custom fields load
  // (skeleton), fail (retry) or are none yet (the line to add some).
  _Case(
    'measurement sheet',
    open: (c) => unawaited(
      showMeasurementSheet(c, patientId: 'pt-sara', recordHeightCm: 165),
    ),
    checks: {Shot.empty: _shows((l) => l.measureNoCustomFields)},
  ),
  _Case(
    'measurement edit sheet',
    open: (c) => unawaited(
      showMeasurementSheet(
        c,
        patientId: 'pt-sara',
        existing: _sampleVisit,
        recordHeightCm: 165,
      ),
    ),
    states: _contentOnly,
  ),
  _Case(
    'measurement fields sheet',
    open: (c) => unawaited(showMeasurementFieldsSheet(c)),
  ),
  _Case(
    'measurement field form',
    open: (c) => unawaited(showMeasurementFieldForm(c)),
    states: _contentOnly,
  ),
  // ---------------------------------------------------------------- plans
  _Case(
    'create sheet',
    open: (c) => unawaited(showCreateSheet(c)),
    states: _contentOnly,
  ),
  // The patient list only offers names to pick: while it loads, fails or
  // is empty the sheet asks for the name instead.
  _Case(
    'new plan sheet',
    open: (c) => unawaited(showNewPlanSheet(c)),
    checks: {
      Shot.loading: _shows((l) => l.plansPatientName),
      Shot.empty: _shows((l) => l.plansPatientName),
      Shot.error: _shows((l) => l.plansPatientName),
      Shot.content: _shows((l) => l.plansWhoFor),
    },
  ),
  _Case(
    'plan builder',
    home: () => const PlanBuilderScreen(planId: samplePlanId),
    fakes: (s) => s == Shot.empty ? const FakeBehaviour(empty: true) : null,
    checks: {Shot.empty: _shows((l) => l.planBuilderStartFromTemplate)},
  ),
  // A portions plan: group portions named by their group, block and day
  // exchange totals, Add opening a portion.
  _Case(
    'plan builder portions',
    home: () => const PlanBuilderScreen(planId: samplePlanId),
    states: _contentOnly,
    fakes: (_) => const FakeBehaviour(planStyle: PlanStyle.portions),
    checks: {Shot.content: _shows((l) => l.planBuilderDayExchanges(''))},
  ),
  // A mixed plan: dishes and portions in one order; Add asks which kind.
  _Case(
    'plan builder mixed add',
    home: () => const PlanBuilderScreen(planId: samplePlanId),
    states: _contentOnly,
    fakes: (_) => const FakeBehaviour(planStyle: PlanStyle.mixed),
    prepare: (tester, l10n, state) async {
      final add = find.byTooltip(
        l10n.planBuilderAddMealOf(l10n.coreMealTypeBreakfast),
      );
      await _reveal(tester, add);
      await _tap(tester, add);
    },
    checks: {Shot.content: _shows((l) => l.planBuilderKindPortionHint)},
  ),
  _Case(
    'portion sheet',
    open: (c) => unawaited(
      showPortionSheet(
        c,
        planId: samplePlanId,
        planDayId: 'day-1',
        slot: MealType.breakfast,
        sortOrder: 0,
      ),
    ),
    states: _contentOnly,
    // A group chosen: the calories and macros show too.
    prepare: (tester, l10n, state) =>
        _tap(tester, find.text(l10n.coreExchangeGroupVegetable)),
    checks: {Shot.content: _shows((l) => l.portionSheetSpecificFood)},
  ),
  _Case(
    'portion sheet edit',
    open: (c) => unawaited(
      showPortionSheet(
        c,
        planId: samplePlanId,
        planDayId: 'day-1',
        slot: MealType.breakfast,
        sortOrder: 0,
        existing: MealFoodItem.fromGroup(
          ExchangeGroup.meat,
          id: 'fg-edit',
          planDayId: 'day-1',
          mealType: MealType.breakfast,
          portions: 2.5,
          note: 'دجاج أو سمك أو بيض',
        ),
      ),
    ),
    states: _contentOnly,
    checks: {Shot.content: _shows((l) => l.portionSheetEditTitle)},
  ),
  _Case(
    'plan style sheet',
    open: (c) => unawaited(showPlanStyleSheet(c, plan: _samplePlan)),
    states: _contentOnly,
    prepare: (tester, l10n, state) =>
        _tap(tester, find.text(l10n.planStyleMixed)),
    checks: {Shot.content: _shows((l) => l.planStyleMixedHint)},
  ),
  _Case(
    'meal sheet',
    fakes: _banksWhenEmpty,
    open: (c) => unawaited(
      showMealSheet(
        c,
        planId: samplePlanId,
        planDayId: 'day-1',
        dayNumber: 1,
        slot: MealType.breakfast,
      ),
    ),
    checks: {Shot.empty: _shows((l) => l.planBuilderRecipeBankEmpty)},
  ),
  _Case(
    'food picker',
    fakes: _banksWhenEmpty,
    open: (c) => unawaited(
      showFoodPicker(
        c,
        planId: samplePlanId,
        planDayId: 'day-1',
        slot: MealType.breakfast,
        sortOrder: 0,
      ),
    ),
  ),
  // Opened from the portion sheet with a group chosen.
  _Case(
    'food picker by group',
    fakes: _banksWhenEmpty,
    open: (c) => unawaited(
      showFoodPicker(
        c,
        planId: samplePlanId,
        planDayId: 'day-1',
        slot: MealType.breakfast,
        sortOrder: 0,
        group: ExchangeGroup.starch,
      ),
    ),
  ),
  _Case(
    'day message sheet',
    fakes: _banksWhenEmpty,
    open: (c) => unawaited(
      showDayMessageSheet(
        c,
        planId: samplePlanId,
        day: const PlanDay(id: 'day-1', planId: samplePlanId, dayNumber: 1),
      ),
    ),
    checks: {Shot.empty: _shows((l) => l.planBuilderNoMessages)},
  ),
  _Case(
    'drinks sheet',
    fakes: _banksWhenEmpty,
    open: (c) => unawaited(showDrinksSheet(c, planId: samplePlanId)),
    checks: {Shot.empty: _shows((l) => l.planBuilderNoDrinks)},
  ),
  _Case(
    'supplements sheet',
    open: (c) => unawaited(showSupplementsSheet(c, planId: samplePlanId)),
    fakes: _banksWhenEmpty,
    checks: {Shot.empty: _shows((l) => l.planBuilderNoSupplements)},
  ),
  // Opened from the supplements sheet, whose add waits for the plan: so
  // only with the plan loaded (the bank empty, or full).
  _Case(
    'supplement form',
    states: const {Shot.empty, Shot.content},
    fakes: _banksWhenEmpty,
    open: (c) => unawaited(showSupplementsSheet(c, planId: samplePlanId)),
    prepare: (tester, l10n, state) async {
      await _tap(tester, find.text(l10n.planBuilderAddSupplementTitle).last);
    },
    checks: {Shot.empty: _shows((l) => l.planBuilderSupplementBankEmpty)},
  ),
  _Case(
    'food lists sheet',
    fakes: _banksWhenEmpty,
    open: (c) => unawaited(showFoodListsSheet(c, planId: samplePlanId)),
    checks: {Shot.empty: _shows((l) => l.planBuilderNoAllowedItems)},
  ),
  _Case(
    'closing sheet',
    fakes: _banksWhenEmpty,
    open: (c) => unawaited(showClosingSheet(c, plan: _samplePlan)),
    prepare: (tester, l10n, state) =>
        _tap(tester, find.text(l10n.planBuilderClosingFromTips)),
    checks: {Shot.empty: _shows((l) => l.planBuilderNoTips)},
  ),
  _Case(
    'template sheet',
    open: (c) => unawaited(showTemplateSheet(c, target: _emptyTarget)),
    checks: {Shot.empty: _shows((l) => l.planBuilderNoTemplatePlans)},
  ),
  _Case(
    'rename sheet',
    open: (c) => unawaited(showRenameSheet(c, current: 'سارة أحمد')),
    states: _contentOnly,
  ),
  _Case(
    'pdf preview',
    home: () => const PdfPreviewScreen(planId: samplePlanId),
    fakes: (s) => switch (s) {
      Shot.empty => const FakeBehaviour(pdfUnavailable: true),
      Shot.error => const FakeBehaviour(pdfFails: true),
      _ => null,
    },
  ),
  // Export opens here first. The sample plan is in Fresh Ink: one colour
  // offered, the rest disabled with the note.
  _Case(
    'pdf export sheet',
    open: (c) => unawaited(showPdfExportSheet(c, planId: samplePlanId)),
    states: const {Shot.loading, Shot.error, Shot.content},
    checks: {Shot.content: _shows((l) => l.pdfFreshInkFixedColours)},
  ),
  _Case(
    'pdf export sheet, a design that takes a colour',
    open: (c) => unawaited(showPdfExportSheet(c, planId: samplePlanId)),
    states: _contentOnly,
    prepare: (tester, l10n, state) =>
        _tap(tester, find.byKey(const ValueKey('pdf-template-aurora'))),
    checks: {
      Shot.content: (_) => find.descendant(
        of: find.byKey(const ValueKey('pdf-template-aurora')),
        matching: find.byWidgetPredicate(
          (w) => w is InkTile && w.tone == InkTileTone.selected,
        ),
      ),
    },
  ),
  // -------------------------------------------------------------- calculator
  _Case(
    'calculator',
    home: () => const CalculatorScreen(),
    // As it opens: no inputs yet.
    states: const {Shot.empty},
    checks: {Shot.empty: _form},
  ),
  _Case(
    'calculator result',
    home: () => const CalculatorScreen(),
    states: _contentOnly,
    checks: {Shot.content: _shows((l) => l.unitKcalPerDay)},
    prepare: (tester, l10n, state) async {
      final fields = find.byType(TextField);
      for (final (i, value) in ['34', '165', '72'].indexed) {
        await _reveal(tester, fields, atLeast: i + 1);
        await tester.enterText(fields.at(i), value);
      }
      FocusManager.instance.primaryFocus?.unfocus();
    },
  ),
  // ----------------------------------------------------------------- foods
  _Case(
    'food sheet',
    open: (c) => unawaited(showFoodSheet(c, sampleExchangeFoods.last)),
    states: _contentOnly,
  ),
  _Case(
    'food form sheet',
    open: (c) => unawaited(showFoodFormSheet(c)),
    states: _contentOnly,
  ),
  // --------------------------------------------------------------- library
  for (final kind in LibraryKind.values)
    _Case('library ${kind.name}', home: () => LibraryScreen(kind: kind)),
  _Case(
    'recipe form',
    open: (c) => unawaited(showRecipeForm(c)),
    states: _contentOnly,
  ),
  _Case(
    'drink form',
    open: (c) => unawaited(showDrinkForm(c)),
    states: _contentOnly,
  ),
  _Case(
    'supplement bank form',
    open: (c) => unawaited(showSupplementForm(c)),
    states: _contentOnly,
  ),
  _Case(
    'tip form',
    open: (c) => unawaited(showTipForm(c)),
    states: _contentOnly,
  ),
  _Case(
    'message form',
    open: (c) => unawaited(showMessageForm(c)),
    states: _contentOnly,
  ),
  _Case(
    'food list form',
    open: (c) => unawaited(showFoodListForm(c)),
    states: _contentOnly,
  ),
  // -------------------------------------------------------------- settings
  // Empty: no clinic profile yet, every value a dash, with the note.
  _Case(
    'settings',
    home: () => const SettingsScreen(),
    checks: {Shot.empty: _shows((l) => l.profileManagedByAdmin)},
  ),
  _Case(
    'change password sheet',
    open: (c) => unawaited(showChangePasswordSheet(c)),
    states: const {Shot.error, Shot.content},
    auth: (s) =>
        FakeAuthService()
          ..changeFailure = s == Shot.error ? AuthFailureCode.network : null,
    // Error: a change the network refused, said in the sheet.
    prepare: (tester, l10n, state) async {
      if (state != Shot.error) return;
      await _type(tester, 0, 'correct-horse-9');
      await _type(tester, 1, 'a-long-new-pass-9');
      await _type(tester, 2, 'a-long-new-pass-9');
      // The cursor's handle under the last field can sit over the button.
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump();
      await _tap(tester, find.text(l10n.settingsChangePassword).last);
    },
    checks: {
      Shot.error: (_) => find.byType(AuthNotice),
      Shot.content: _shows((l) => l.currentPasswordLabel),
    },
  ),
  // ----------------------------------------------------------------- admin
  _Case('admin overview', home: () => const AdminShell(), adminArea: true),
  _Case(
    'admin dietitians',
    home: () => const AdminShell(initial: AdminTab.dietitians),
    adminArea: true,
  ),
  _Case(
    'admin dietitian detail',
    home: () => const DietitianDetailPage(dietitian: _lina),
    adminArea: true,
  ),
  _Case(
    'admin packages',
    home: () => const AdminShell(initial: AdminTab.packages),
    adminArea: true,
  ),
  _Case(
    'admin shared foods',
    home: () => const AdminShell(initial: AdminTab.foods),
    adminArea: true,
  ),
  // Empty: no support contact set yet, the form with its fields empty.
  _Case(
    'admin settings',
    home: () => const AdminShell(initial: AdminTab.settings),
    adminArea: true,
    checks: {Shot.empty: _form},
  ),
  _Case(
    'admin new dietitian sheet',
    open: (c) => unawaited(showNewDietitianSheet(c)),
    adminArea: true,
    states: _contentOnly,
  ),
  _Case(
    'admin temporary password',
    open: (c) => unawaited(
      showTemporaryPassword(
        c,
        name: 'سارة خوري',
        email: 'sara@clinic.io',
        password: 'Tmp7kQx9vWm2Pz',
      ),
    ),
    adminArea: true,
    states: _contentOnly,
  ),
  _Case(
    'admin activate sheet',
    open: (c) => unawaited(showActivateSheet(c, _lina)),
    adminArea: true,
  ),
  // Every field set (the long ones too), and a save refused; then a
  // dietitian with no clinic profile yet.
  _Case(
    'admin edit profile sheet',
    open: (c) => unawaited(
      showEditProfileSheet(c, dietitian: _lina, profile: _linaProfile),
    ),
    adminArea: true,
    states: const {Shot.error, Shot.content},
    // Error: a save the server refused, said above the fields.
    prepare: (tester, l10n, state) async {
      if (state != Shot.error) return;
      await _tap(tester, find.text(l10n.actionSave).last);
    },
    checks: {
      Shot.error: (_) => find.byType(AuthNotice),
      Shot.content: _shows((l) => l.adminProfileRemoveLogo),
    },
  ),
  _Case(
    'admin new profile sheet',
    open: (c) =>
        unawaited(showEditProfileSheet(c, dietitian: _lina, profile: null)),
    adminArea: true,
    states: const {Shot.empty},
    checks: {Shot.empty: _form},
  ),
  _Case(
    'admin package sheet',
    open: (c) => unawaited(showPackageSheet(c)),
    adminArea: true,
    states: _contentOnly,
  ),
];
