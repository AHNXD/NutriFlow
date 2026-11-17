import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/core/models/patient.dart';
import 'package:nutri_flow/data/repositories/patient_list_entry.dart';
import 'package:nutri_flow/data/repositories/patient_repository.dart';

import 'fake_supabase.dart';

void main() {
  group('PatientRepository.fetchPage', () {
    test('asks list_patients with the filters and the device clock', () async {
      final fake = fakeSupabase(
        (_) => json([
          {
            'patient': {'id': 'a', 'full_name': 'أمل', 'goal': 'gain'},
            'plan_count': 3,
            'total_days': 21,
            'last_plan_at': '2026-11-10T08:00:00+00:00',
            'running_until': '2026-11-16',
            'total': 120,
          },
          {'patient': null, 'total': 120},
        ]),
      );

      final now = DateTime(2026, 11, 16, 9);
      final page = await PatientRepository(fake.client).fetchPage(
        query: 'امل ',
        goal: PatientGoal.gain,
        runningOnly: true,
        newestFirst: true,
        page: 1,
        pageSize: 25,
        now: now,
      );

      final request = fake.requests.single;
      expect(request.url.path, '/rest/v1/rpc/list_patients');
      expect(jsonDecode(request.body), {
        'query': 'امل',
        'goal_filter': 'gain',
        'running_only': true,
        'newest_first': true,
        'utc_offset_minutes': now.timeZoneOffset.inMinutes,
        'page': 1,
        'page_size': 25,
      });
      expect(page.total, 120);
      final entry = page.items.single;
      expect(entry.record.fullName, 'أمل');
      expect((entry.planCount, entry.totalDays), (3, 21));
      expect(entry.lastSeen, DateTime.parse('2026-11-10T08:00:00Z'));
      expect(entry.hasRunningPlan(now: now), isTrue);
      expect(entry.hasRunningPlan(now: DateTime(2026, 11, 17)), isFalse);
    });
  });

  test('a patient with no plans is not running and was last seen when '
      'added', () {
    final entry = PatientListEntry.fromRow({
      'patient': {
        'id': 'b',
        'full_name': 'باسم',
        'created_at': '2026-01-02T00:00:00Z',
      },
      'plan_count': 0,
      'total_days': 0,
      'last_plan_at': null,
      'running_until': null,
    })!;
    expect(entry.hasRunningPlan(), isFalse);
    expect(entry.lastSeen, DateTime.parse('2026-01-02T00:00:00Z'));
  });

  test('a count that is not a number reads as none, not a cast '
      'error', () {
    final entry = PatientListEntry.fromRow({
      'patient': {'id': 'c', 'full_name': 'جود'},
      'plan_count': '3',
      'total_days': null,
    })!;
    expect((entry.planCount, entry.totalDays), (0, 0));
  });

  test('fetchAll loads every patient past the row cap, by name', () async {
    final fake = fakeSupabase(
      (r) => pagedRows(r, [
        for (var i = 0; i < 1200; i++) {'id': 'p$i', 'full_name': 'م $i'},
      ]),
    );

    final patients = await PatientRepository(fake.client).fetchAll();

    expect(patients, hasLength(1200));
    expect(
      fake.requests.first.url.queryParameters['order'],
      'full_name.asc.nullslast,id.asc.nullslast',
    );
  });
}
