import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/data/repositories/exchange_food_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'fake_supabase.dart';

void main() {
  test('a search row without a total or id does not crash the page', () async {
    final fake = fakeSupabase(
      (_) => json([
        {'id': 'f1', 'name': 'فول', 'total': null},
        {'name': 'بلا معرّف'},
      ]),
    );
    final page = await ExchangeFoodRepository(fake.client).search();
    expect([for (final f in page.items) f.id], ['f1']);
    expect(page.total, 0);
  });

  test('saving answers the copy id, or fails as an Exception callers '
      'catch (not an Error) when it got none', () async {
    var answer = json('copy-1');
    final fake = fakeSupabase((_) => answer);
    final repository = ExchangeFoodRepository(fake.client);
    expect(await repository.saveToMyBank('f1'), 'copy-1');

    answer = json(null);
    await expectLater(
      repository.saveToMyBank('f1'),
      throwsA(isA<PostgrestException>()),
    );
  });

  test('saving a food that is no longer public fails as a typed failure; '
      'other refusals stay as they are', () async {
    var answer = json({
      'code': 'P0002',
      'message': 'food not found',
    }, status: 400);
    final fake = fakeSupabase((_) => answer);
    final repository = ExchangeFoodRepository(fake.client);
    await expectLater(
      repository.saveToMyBank('f1'),
      throwsA(
        isA<FoodNoLongerSharedException>().having(
          (e) => e.foodId,
          'foodId',
          'f1',
        ),
      ),
    );

    answer = json({'code': '42501', 'message': 'not allowed'}, status: 403);
    await expectLater(
      repository.saveToMyBank('f1'),
      throwsA(isA<PostgrestException>()),
    );
  });
}
