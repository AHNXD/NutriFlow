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
}
