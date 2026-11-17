import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/core/models/plan.dart';
import 'package:nutri_flow/core/models/plan_timing.dart';

/// The first day of 2026 whose local midnight is not 24 hours after the
/// one before (a daylight-saving change), or null in a zone without one.
DateTime? _clockChange() {
  for (
    var d = DateTime(2026);
    d.year == 2026;
    d = DateTime(d.year, d.month, d.day + 1)
  ) {
    final next = DateTime(d.year, d.month, d.day + 1);
    if (next.difference(d) != const Duration(days: 1)) return next;
  }
  return null;
}

Plan _plan(DateTime createdAt, {int days = 7}) => Plan(
  id: 'p',
  patientName: 'سارة',
  dietitianName: 'د. لينا',
  durationDays: days,
  createdAt: createdAt,
);

void main() {
  // Run with TZ=America/New_York (or any zone with daylight saving) to
  // exercise the clock change; elsewhere these are ordinary dates.
  final change = _clockChange() ?? DateTime(2026, 3, 29);

  test('the plan day counts calendar days across a clock change', () {
    final created = DateTime(change.year, change.month, change.day - 1, 9);
    final now = DateTime(change.year, change.month, change.day + 1, 9);
    final timing = PlanTiming.of(_plan(created), now: now);
    expect(timing.dayIndex, 3);
    expect(timing.isRunning, isTrue);
  });

  test(
    'the last seven days are seven calendar dates, midnight to midnight',
    () {
      final now = DateTime(change.year, change.month, change.day + 3, 10);
      final plans = [
        for (var i = 0; i < 7; i++)
          _plan(DateTime(now.year, now.month, now.day - i, 8)),
      ];
      final week = lastSevenDays(plans, now: now);
      expect(week.counts, List.filled(7, 1));
      for (final d in week.days) {
        expect((d.hour, d.minute), (0, 0));
      }
      expect(week.days.first, DateTime(now.year, now.month, now.day - 6));
    },
  );

  test('a plan with no length has no progress, not NaN', () {
    final now = DateTime(2026, 11, 16, 12);
    final timing = PlanTiming.of(
      _plan(DateTime(2026, 11, 14), days: 0),
      now: now,
    );
    expect(timing.fraction, 0);
    expect(timing.isRunning, isFalse);
    expect(
      PlanTiming.of(_plan(DateTime(2026, 11, 14), days: -1), now: now).fraction,
      0,
    );
  });
}
