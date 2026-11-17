import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/features/admin/admin_shell.dart';

import '../../support/app_harness.dart';

Future<FakeAdminService> _pump(WidgetTester tester) async {
  setWindow(tester, phone);
  final admin = FakeAdminService();
  await tester.pumpWidget(
    inkApp(
      home: const AdminShell(initial: AdminTab.packages),
      auth: FakeAuthService(account: sampleAdmin),
      admin: admin,
    ),
  );
  await settleInk(tester);
  await tester.tap(find.text('باقة جديدة'));
  await settleInk(tester);
  return admin;
}

Finder _field(String label) => find.descendant(
  of: find
      .ancestor(
        of: find.textContaining(label, findRichText: true),
        matching: find.byType(Column),
      )
      .first,
  matching: find.byType(TextFormField),
);

void main() {
  setUpAll(loadInkFonts);

  testWidgets('the duration takes Arabic-Indic digits', (tester) async {
    final admin = await _pump(tester);
    await tester.enterText(_field('الاسم'), 'شهري جديد');
    await tester.enterText(_field('المدة'), '٣٠');
    await tester.pump();
    await tester.tap(find.text('إنشاء الباقة'));
    await settleInk(tester);
    expect(admin.calls, contains('save:شهري جديد:30:true'));
  });

  testWidgets('a price the database cannot hold is refused in the form', (
    tester,
  ) async {
    final admin = await _pump(tester);
    await tester.enterText(_field('الاسم'), 'غالية');
    await tester.enterText(_field('المدة'), '30');
    for (final price in ['100000000', 'Infinity', 'NaN']) {
      await tester.enterText(_field('السعر'), price);
      await tester.pump();
      await tester.tap(find.text('إنشاء الباقة'));
      await settleInk(tester);
      expect(admin.calls.where((c) => c.startsWith('save')), isEmpty);
    }
    await tester.enterText(_field('السعر'), '99999999.99');
    await tester.pump();
    await tester.tap(find.text('إنشاء الباقة'));
    await settleInk(tester);
    expect(admin.calls, contains('save:غالية:30:true'));
  });
}
