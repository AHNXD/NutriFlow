import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:nutri_flow/l10n/app_format.dart';
import 'package:nutri_flow/l10n/gen/app_localizations.dart';

void main() {
  setUpAll(initializeDateFormatting);

  final ar = lookupAppLocalizations(const Locale('ar'));
  final en = lookupAppLocalizations(const Locale('en'));
  final nov4 = DateTime(2026, 11, 4); // a Wednesday

  test('dates use the language for names and Latin digits for numbers', () {
    expect(ar.dayMonth(nov4), '4 نوفمبر');
    expect(ar.dayMonthYear(nov4), '4 نوفمبر 2026');
    expect(en.dayMonth(nov4), '4 November');
    expect(en.dayMonthYear(nov4), '4 November 2026');
    expect(ar.weekday(nov4), 'الأربعاء');
    expect(en.weekday(nov4), 'Wednesday');
  });

  test('counts agree with the number in Arabic and English', () {
    expect(ar.days(1), 'يوم واحد');
    expect(ar.days(2), 'يومان');
    expect(ar.days(7), '7 أيام');
    expect(ar.days(14), '14 يومًا');
    expect(ar.days(100), '100 يوم');
    expect(en.days(1), '1 day');
    expect(en.days(14), '14 days');
    expect(en.plans(0), 'No plans');
  });

  test('greeting follows the hour', () {
    expect(en.greeting(DateTime(2026, 1, 1, 9)), 'Good morning');
    expect(ar.greeting(DateTime(2026, 1, 1, 20)), 'مساء النور');
  });
}
