import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/theme/ink_theme.dart';
import 'package:nutri_flow/widgets/states.dart';

void main() {
  Future<BuildContext> host(WidgetTester tester) async {
    late BuildContext context;
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: buildInkTheme(Brightness.light),
          home: Scaffold(
            body: Builder(
              builder: (c) {
                context = c;
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
      ),
    );
    return context;
  }

  testWidgets('runInk: a failed action is said in words and returns false', (
    tester,
  ) async {
    final context = await host(tester);
    final ok = await runInk(
      context,
      () async => throw const FormatException('offline'),
      failure: 'تعذّر الحفظ.',
    );
    await tester.pump();
    expect(ok, isFalse);
    expect(find.textContaining('تعذّر الحفظ.'), findsOneWidget);
  });

  testWidgets('runInk: a bug (an Error) is not dressed up as a failure', (
    tester,
  ) async {
    final context = await host(tester);
    await expectLater(
      runInk(
        context,
        () async => throw StateError('bug'),
        failure: 'تعذّر الحفظ.',
      ),
      throwsStateError,
    );
    await tester.pump();
    expect(find.textContaining('تعذّر الحفظ.'), findsNothing);
  });

  testWidgets('runInk: a failed Undo is said, not reported as done', (
    tester,
  ) async {
    final context = await host(tester);
    final ok = await runInk(
      context,
      () async {},
      failure: 'تعذّر الحذف.',
      success: 'حُذف.',
      onUndo: () async => throw const FormatException('offline'),
    );
    expect(ok, isTrue);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('تراجع'));
    await tester.pump();
    // Shown once the Undo snackbar has left.
    await tester.pump(const Duration(seconds: 1));
    expect(find.textContaining('تعذّر التراجع.'), findsOneWidget);
  });

  testWidgets('runInk: Undo runs the restore', (tester) async {
    final context = await host(tester);
    var restored = 0;
    await runInk(
      context,
      () async {},
      failure: 'تعذّر الحذف.',
      success: 'حُذف.',
      onUndo: () async => restored++,
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('تراجع'));
    await tester.pump();
    expect(restored, 1);
    expect(find.textContaining('تعذّر التراجع.'), findsNothing);
  });

  testWidgets('launchInk: a failure the action does not report is said', (
    tester,
  ) async {
    final context = await host(tester);
    launchInk(
      context,
      () async => throw const FormatException('offline'),
      failure: 'تعذّر الحفظ.',
    );
    await tester.pump();
    await tester.pump();
    expect(find.textContaining('تعذّر الحفظ.'), findsOneWidget);
  });

  testWidgets('undoInk: a failed restore is said', (tester) async {
    final context = await host(tester);
    final undo = undoInk(
      context,
      () async => throw const FormatException('offline'),
    );
    undo();
    await tester.pump();
    await tester.pump();
    expect(find.textContaining('تعذّر التراجع.'), findsOneWidget);
  });
}
