import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/core/models/meal_type.dart';
import 'package:nutri_flow/data/repositories/plan_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'fake_supabase.dart';

Map<String, dynamic> day(String id, int n, {List<Object>? blocks}) => {
  'id': id,
  'plan_id': 'p1',
  'day_number': n,
  'motivational_text': null,
  'meals': [
    {'id': 'm-$id-2', 'plan_day_id': id, 'meal_type': 'lunch', 'sort_order': 2},
    {
      'id': 'm-$id-1',
      'plan_day_id': id,
      'meal_type': 'breakfast',
      'sort_order': 1,
    },
  ],
  'foods': [
    {
      'id': 'f-$id',
      'plan_day_id': id,
      'meal_type': 'snack',
      'name': 'تمر',
      'exchanges': <Object>[],
    },
    // A row the embed should never carry; skipped, not a crash.
    {'plan_day_id': id},
  ],
  'blocks': ?blocks,
};

Map<String, dynamic> block(String id, String dayId, int position) => {
  'id': id,
  'plan_day_id': dayId,
  'meal_type': 'snack',
  'title': null,
  'position': position,
};

void main() {
  group('fetchPlanDaysWithContent', () {
    test('loads every day with its dishes, foods and blocks in one '
        'request', () async {
      final fake = fakeSupabase(
        (_) => json([
          day('d2', 2, blocks: [block('b2', 'd2', 0)]),
          day('d1', 1, blocks: [block('b1b', 'd1', 1), block('b1a', 'd1', 0)]),
        ]),
      );

      final days = await PlanRepository(
        fake.client,
      ).fetchPlanDaysWithContent('p1');

      expect(fake.requests, hasLength(1));
      final url = fake.requests.single.url;
      expect(url.path, '/rest/v1/plan_days');
      expect(url.queryParameters['plan_id'], 'eq.p1');
      final select = url.queryParameters['select']!;
      expect(select, contains('meals:plan_meals!plan_meals_plan_day_id_fkey'));
      expect(
        select,
        contains('foods:meal_food_items!meal_food_items_plan_day_id_fkey'),
      );
      expect(select, contains('blocks:day_meals!day_meals_plan_day_id_fkey'));
      expect(url.queryParameters['order'], 'day_number.asc.nullslast');
      expect(url.queryParameters['meals.order'], startsWith('sort_order.asc'));

      expect([for (final d in days) d.id], ['d1', 'd2']);
      final first = days.first;
      expect([for (final m in first.meals) m.id], ['m-d1-2', 'm-d1-1']);
      expect(first.meals.first.mealType, MealType.lunch);
      expect([for (final f in first.foods) f.id], ['f-d1']);
      expect([for (final b in first.blocks) b.id], ['b1a', 'b1b']);
    });

    test('falls back to days without blocks on a database before '
        'day_meals', () async {
      final fake = fakeSupabase((request) {
        if (request.url.queryParameters['select']!.contains('day_meals')) {
          return json({
            'code': 'PGRST200',
            'message': 'Could not find a relationship',
          }, status: 400);
        }
        return json([day('d1', 1)]);
      });

      final days = await PlanRepository(
        fake.client,
      ).fetchPlanDaysWithContent('p1');

      expect(fake.requests, hasLength(2));
      expect(days.single.blocks, isEmpty);
      expect(days.single.meals, hasLength(2));
    });

    test('any other failure is not hidden', () async {
      final fake = fakeSupabase(
        (_) => json({
          'code': 'subscription_expired',
          'message': 'انتهى الاشتراك',
        }, status: 402),
      );

      await expectLater(
        PlanRepository(fake.client).fetchPlanDaysWithContent('p1'),
        throwsA(isA<PostgrestException>()),
      );
      expect(fake.requests, hasLength(1));
    });
  });

  group('fetchPlansPage', () {
    test('asks list_plans for one page and reads the total', () async {
      final fake = fakeSupabase(
        (_) => json([
          {
            'plan': {
              'id': 'p2',
              'patient_name': 'سارة',
              'dietitian_name': 'د',
              'duration_days': 7,
            },
            'total': 73,
          },
          {'plan': null, 'total': 73},
        ]),
      );

      final page = await PlanRepository(fake.client).fetchPlansPage(
        query: ' ساره ',
        patientId: 'pt1',
        page: 2,
        pageSize: 20,
      );

      final request = fake.requests.single;
      expect(request.url.path, '/rest/v1/rpc/list_plans');
      expect(jsonDecode(request.body), {
        'query': 'ساره',
        'patient': 'pt1',
        'page': 2,
        'page_size': 20,
      });
      expect([for (final p in page.items) p.id], ['p2']);
      expect(page.total, 73);
      expect(page.hasMoreAfter(60), isTrue);
      expect(page.hasMoreAfter(73), isFalse);
    });

    test('a page past the end is empty with no total', () async {
      final fake = fakeSupabase((_) => json(<Object>[]));
      final page = await PlanRepository(fake.client).fetchPlansPage(page: 9);
      expect(page.items, isEmpty);
      expect(page.total, 0);
    });
  });

  test('attached ids skip rows without one instead of crashing', () async {
    final fake = fakeSupabase((request) {
      if (request.url.path.endsWith('plan_drinks')) {
        return json([
          {'drink_id': 'd1'},
          {'drink_id': null},
          <String, Object?>{},
        ]);
      }
      return json([
        {'food_list_id': 'f1'},
        {'food_list_id': null},
      ]);
    });
    final repository = PlanRepository(fake.client);

    expect(await repository.fetchPlanDrinkIds('p1'), ['d1']);
    expect(await repository.fetchPlanFoodListIds('p1'), ['f1']);
  });
}
