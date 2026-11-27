import 'package:intl/intl.dart';
import 'package:nutri_flow/l10n/gen/app_localizations.dart';

/// Dates, counts and greetings in the app's language. Numbers stay Latin
/// digits in every language (the design's rule): only month and weekday
/// names come from `intl`.
extension AppFormat on AppLocalizations {
  /// "4 نوفمبر" / "4 November".
  String dayMonth(DateTime d) => dateDayMonth(d.day, _month(d));

  /// "4 نوفمبر 2026" / "4 November 2026".
  String dayMonthYear(DateTime d) => dateDayMonthYear(d.day, _month(d), d.year);

  /// "4 نوفمبر" / "4 Nov": where room is tight (a table's dates, a
  /// chart's ends).
  String dayShortMonth(DateTime d) => dateDayMonth(d.day, _shortMonth(d));

  /// "4 نوفمبر 2026" / "4 Nov 2026".
  String dayShortMonthYear(DateTime d) =>
      dateDayMonthYear(d.day, _shortMonth(d), d.year);

  /// "الاثنين" / "Monday".
  String weekday(DateTime d) => DateFormat.EEEE(localeName).format(d);

  /// One-letter weekday: "ن" / "M".
  String weekdayInitial(DateTime d) => DateFormat.EEEEE(localeName).format(d);

  String days(int n) => countDays(n);
  String plans(int n) => countPlans(n);
  String meals(int n) => countMeals(n);
  String patients(int n) => countPatients(n);
  String items(int n) => countItems(n);

  /// Greeting by local hour.
  String greeting(DateTime now) => now.hour < 12
      ? greetingMorning
      : now.hour < 18
      ? greetingAfternoon
      : greetingEvening;

  /// [items] joined with the language's list separator.
  String joinList(Iterable<String> items) => items.join(listSeparator);

  String _month(DateTime d) => DateFormat.MMMM(localeName).format(d);
  String _shortMonth(DateTime d) => DateFormat.MMM(localeName).format(d);
}
