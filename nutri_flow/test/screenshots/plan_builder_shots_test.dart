import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/screens/plan_builder/meal_editor_page.dart';
import 'package:nutri_flow/models/meal_type.dart';
import 'package:nutri_flow/screens/plan_builder/plan_detail_screen.dart';
import 'package:nutri_flow/theme/app_theme.dart';
import 'package:nutri_flow/widgets/app_shell.dart';

import '../support/fake_data.dart';
import '../support/screenshot.dart';

/// The plan builder in every state, at phone, small-phone and tablet sizes,
/// light and dark. Always checks that nothing overflows or throws; with
/// `--dart-define=SHOT_DIR=...` it also writes a PNG per scene.
void main() {
  setUpAll(loadAppFonts);

  const phone = Size(390, 844);
  const smallPhone = Size(360, 640);
  const tablet = Size(1112, 834);

  Widget app(
    Brightness b,
    Widget home, [
    FakeBehaviour f = const FakeBehaviour(),
  ]) => ProviderScope(
    overrides: fakeOverrides(f),
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(b),
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: home,
    ),
  );

  /// Opens the sample plan from the plans list inside the real shell.
  Future<void> openPlan(
    WidgetTester tester,
    Brightness b, [
    FakeBehaviour f = const FakeBehaviour(),
  ]) async {
    await tester.pumpWidget(app(b, const AppShell(), f));
    await settle(tester);
    await tester.tap(find.text('سارة أحمد').first);
    await settle(tester);
  }

  for (final (name, size, b) in [
    ('phone-light', phone, Brightness.light),
    ('phone-dark', phone, Brightness.dark),
    ('small-phone-light', smallPhone, Brightness.light),
    ('tablet-light', tablet, Brightness.light),
    ('tablet-dark', tablet, Brightness.dark),
  ]) {
    testWidgets('days tab $name', (tester) async {
      setWindow(tester, size);
      await openPlan(tester, b);
      expect(tester.takeException(), isNull);
      expect(find.text('الأيام'), findsOneWidget);
      // The meal names resolve (the old screen showed "وصفة من البنك").
      expect(find.text("بيض مسلوق مع خبز أسمر"), findsWidgets);
      await capture(tester, 'after-$name-days');
    });
  }

  for (final (tab, file) in [
    ('المشروبات', 'drinks'),
    ('المكملات', 'supplements'),
    ('الأطعمة', 'food-lists'),
    ('الختام', 'closing'),
  ]) {
    testWidgets('$file tab on phone', (tester) async {
      setWindow(tester, phone);
      await openPlan(tester, Brightness.light);
      await tester.tap(find.widgetWithText(Tab, tab));
      await settle(tester);
      expect(tester.takeException(), isNull);
      expect(
        tester.widget<TabBar>(find.byType(TabBar)).controller!.index,
        isNot(0),
        reason: 'the tab switched (all five tabs are visible on a phone)',
      );
      await capture(tester, 'after-phone-$file');
    });
  }

  testWidgets('empty plan on phone', (tester) async {
    setWindow(tester, phone);
    await openPlan(tester, Brightness.light, const FakeBehaviour(empty: true));
    expect(find.textContaining('+ إضافة'), findsNWidgets(5));
    await capture(tester, 'after-phone-empty');
    await tester.tap(find.widgetWithText(Tab, 'المكملات'));
    await settle(tester);
    expect(find.text('لا مكملات في هذه الخطة'), findsOneWidget);
    await capture(tester, 'after-phone-empty-supplements');
  });

  testWidgets('load error on phone', (tester) async {
    setWindow(tester, phone);
    await tester.pumpWidget(
      app(
        Brightness.light,
        const _Pushed(PlanDetailScreen(planId: samplePlanId)),
        const FakeBehaviour(fail: true),
      ),
    );
    await settle(tester);
    expect(find.text('تعذّر فتح الخطة'), findsOneWidget);
    expect(
      find.textContaining('SocketException'),
      findsNothing,
      reason: 'no raw exception text',
    );
    expect(find.text('إعادة المحاولة'), findsOneWidget);
    await capture(tester, 'after-phone-error');
  });

  testWidgets('loading on phone', (tester) async {
    setWindow(tester, phone);
    await tester.pumpWidget(
      app(
        Brightness.light,
        const _Pushed(PlanDetailScreen(planId: samplePlanId)),
        const FakeBehaviour(latency: Duration(seconds: 5)),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await capture(tester, 'after-phone-loading');
    // Every read in the fake waits; let the whole chain finish.
    await tester.pump(const Duration(minutes: 2));
    // The banks start loading once the plan has arrived; let those finish too.
    await tester.pump(const Duration(minutes: 2));
  });

  testWidgets('day stepper moves and the picker lists days', (tester) async {
    setWindow(tester, phone);
    await openPlan(tester, Brightness.light);
    await tester.tap(find.byTooltip('اليوم التالي'));
    await settle(tester);
    expect(find.text('اليوم 2 من 7'), findsOneWidget);
    await tester.tap(find.text('اليوم 2 من 7'));
    await settle(tester);
    expect(find.text('أيام الخطة'), findsOneWidget);
    await capture(tester, 'after-phone-day-picker');
  });

  for (final (size, name) in [(phone, 'phone'), (tablet, 'tablet')]) {
    testWidgets('supplement editor on $name', (tester) async {
      setWindow(tester, size);
      await openPlan(tester, Brightness.light);
      await tester.tap(find.widgetWithText(Tab, 'المكملات'));
      await settle(tester);
      await tester.tap(find.text('فيتامين د'));
      await settle(tester);
      expect(find.text('تعديل المكمّل'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await capture(tester, 'after-$name-supplement-sheet');
    });
  }

  testWidgets('message sheet on phone', (tester) async {
    setWindow(tester, phone);
    await openPlan(tester, Brightness.light);
    await tester.tap(find.text('كل خطوة صغيرة تقرّبك من هدفك.').first);
    await settle(tester);
    expect(find.text('رسالة اليوم 1'), findsOneWidget);
    await capture(tester, 'after-phone-message-sheet');
  });

  for (final (name, b, manual) in [
    ('bank-light', Brightness.light, false),
    ('manual-dark', Brightness.dark, true),
  ]) {
    testWidgets('meal editor $name', (tester) async {
      setWindow(tester, phone);
      await tester.pumpWidget(
        app(
          b,
          const _Pushed(
            MealEditorPage(
              planId: samplePlanId,
              planDayId: 'day-1',
              dayNumber: 1,
              mealType: MealType.breakfast,
            ),
          ),
        ),
      );
      await settle(tester);
      if (manual) {
        await tester.tap(find.text('إدخال يدوي'));
        await settle(tester);
      }
      expect(tester.takeException(), isNull);
      await capture(tester, 'after-phone-meal-editor-$name');
    });
  }

  testWidgets('meal editor: saving without a recipe explains what is missing', (
    tester,
  ) async {
    setWindow(tester, phone);
    await tester.pumpWidget(
      app(
        Brightness.light,
        const _Pushed(
          MealEditorPage(
            planId: samplePlanId,
            planDayId: 'day-1',
            dayNumber: 1,
            mealType: MealType.dinner,
          ),
        ),
      ),
    );
    await settle(tester);
    await tester.tap(find.text('إضافة الوجبة'));
    await settle(tester);
    expect(
      find.text('اختر وصفة من القائمة، أو انتقل إلى «إدخال يدوي».'),
      findsOneWidget,
    );
    await capture(tester, 'after-phone-meal-editor-validation');
  });

  testWidgets('deleting a meal offers undo and undo restores it', (
    tester,
  ) async {
    setWindow(tester, phone);
    await openPlan(tester, Brightness.light);
    await tester.tap(find.byTooltip('خيارات بيض مسلوق مع خبز أسمر'));
    await settle(tester);
    await tester.tap(find.text('حذف الوجبة'));
    await settle(tester);
    expect(find.text('بيض مسلوق مع خبز أسمر'), findsNothing);
    expect(find.text('تراجع'), findsOneWidget);
    await capture(tester, 'after-phone-undo');
    await tester.tap(find.text('تراجع'));
    await settle(tester);
    expect(find.text('بيض مسلوق مع خبز أسمر'), findsOneWidget);
  });
}

/// Pumps until animations finish, then lets any pending short timers run.
Future<void> settle(WidgetTester tester) async {
  await tester.pumpAndSettle();
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pumpAndSettle();
}

/// Shows [child] as a pushed route, so it has a back button like in the app.
class _Pushed extends StatefulWidget {
  const _Pushed(this.child);

  final Widget child;

  @override
  State<_Pushed> createState() => _PushedState();
}

class _PushedState extends State<_Pushed> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Navigator.of(
        context,
      ).push(MaterialPageRoute<void>(builder: (_) => widget.child));
    });
  }

  @override
  Widget build(BuildContext context) => const Scaffold();
}
