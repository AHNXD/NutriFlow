import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/data/repositories/dietitian_profile_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'fake_supabase.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('uploading a logo while signed out fails as an Exception callers '
      'catch, not an Error', () async {
    final fake = fakeSupabase((_) => json(<Object>[]));

    await expectLater(
      DietitianProfileRepository(fake.client).uploadLogo(Uint8List(4)),
      throwsA(isA<AuthException>()),
    );
    expect(fake.requests, isEmpty);
  });
}
