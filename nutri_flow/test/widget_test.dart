// Smoke test: with no --dart-define values (the default under `flutter
// test`), Env.isSupabaseConfigured is false, so the app should show the
// setup-required screen rather than crash trying to reach Supabase.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:nutri_flow/main.dart';

void main() {
  testWidgets('shows setup-required screen without Supabase config', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const ProviderScope(child: NutriFlowApp()));
    await tester.pumpAndSettle();

    expect(
      find.text('هذه النسخة من التطبيق لم تُربط بقاعدة البيانات بعد.'),
      findsOneWidget,
    );
    expect(
      find.text('يُرجى التواصل مع من ثبّت التطبيق لإكمال الإعداد.'),
      findsOneWidget,
    );

    // The installer's instructions stay folded until asked for.
    expect(find.textContaining('--dart-define'), findsNothing);
    await tester.tap(find.text('تفاصيل للمطوّر'));
    await tester.pumpAndSettle();
    expect(find.byType(SelectableText), findsOneWidget);
  });
}
