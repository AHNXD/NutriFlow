import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/core/models/subscription.dart';
import 'package:nutri_flow/features/admin/admin_feedback.dart';
import 'package:nutri_flow/features/admin/admin_shell.dart';
import 'package:nutri_flow/features/admin/standing.dart';
import 'package:nutri_flow/l10n/gen/app_localizations.dart';
import 'package:nutri_flow/services/admin_service.dart';

void main() {
  final ar = lookupAppLocalizations(const Locale('ar'));
  final en = lookupAppLocalizations(const Locale('en'));

  test('every admin failure code reads as its own sentence', () {
    for (final l10n in [ar, en]) {
      final texts = {
        for (final code in AdminFailureCode.values)
          adminFailureText(AdminFailure(code), l10n),
      };
      expect(texts, hasLength(AdminFailureCode.values.length));
      expect(texts.every((t) => t.trim().isNotEmpty), isTrue);
    }
    expect(
      adminFailureText(const AdminFailure(AdminFailureCode.emailTaken), en),
      'This email is already registered to another account.',
    );
    // Anything that is not a typed failure never shows its own text.
    expect(
      adminFailureText(Exception('raw server text'), en),
      isNot(contains('raw server text')),
    );
  });

  test('standing lines follow the language', () {
    const active = DietitianSummary(
      id: '1',
      email: 'a@b.io',
      fullName: 'A',
      daysLeft: 12,
      standing: Standing.active,
    );
    expect(active.standingLine(en), 'Active · 12 days left');
    expect(active.standingLine(ar), 'فعّال · 12 يومًا');
    const expiring = DietitianSummary(
      id: '2',
      email: 'b@b.io',
      fullName: 'B',
      daysLeft: 1,
      standing: Standing.expiring,
    );
    expect(expiring.standingLine(en), 'Ends in 1 day');
    const disabled = DietitianSummary(
      id: '3',
      email: 'c@b.io',
      fullName: 'C',
      standing: Standing.disabled,
    );
    expect(disabled.standingLine(en), 'Disabled');
  });

  test('tabs are labelled in both languages', () {
    for (final tab in AdminTab.values) {
      expect(tab.label(en), isNot(tab.label(ar)));
    }
  });
}
