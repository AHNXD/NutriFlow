import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/core/models/dietitian_profile.dart';
import 'package:nutri_flow/data/providers/dietitian_profile_providers.dart';

import '../../support/fake_data.dart';
import 'offline_once.dart';

/// A profile that exists on the server but could not be read at launch.
class _OfflineAtLaunch extends FakeProfileRepository with OfflineOnce {
  _OfflineAtLaunch() : super(const FakeBehaviour());

  @override
  Future<DietitianProfile?> fetch() async {
    failFirstRead();
    return await super.fetch();
  }
}

ProviderContainer _container(FakeProfileRepository repo) {
  final c = ProviderContainer(
    overrides: [dietitianProfileRepositoryProvider.overrideWithValue(repo)],
  );
  addTearDown(c.dispose);
  return c;
}

void main() {
  test('the profile loads read only, as the admin set it up', () async {
    final c = _container(FakeProfileRepository(const FakeBehaviour()));
    final sub = c.listen(dietitianProfileProvider, (_, _) {});
    addTearDown(sub.close);

    final p = await c.read(dietitianProfileProvider.future);

    expect(p?.name, 'د. لينا مراد');
    expect(p?.clinicName, 'عيادة النخيل للتغذية');
  });

  test('no profile yet is null, not an error', () async {
    final c = _container(
      FakeProfileRepository(const FakeBehaviour(noProfile: true)),
    );
    final sub = c.listen(dietitianProfileProvider, (_, _) {});
    addTearDown(sub.close);

    expect(await c.read(dietitianProfileProvider.future), isNull);
  });

  test(
    'a load that failed offline is an error, and a retry reads it',
    () async {
      final c = _container(_OfflineAtLaunch());
      final sub = c.listen(dietitianProfileProvider, (_, _) {});
      addTearDown(sub.close);

      await expectLater(
        c.read(dietitianProfileProvider.future),
        throwsA(isA<Offline>()),
      );
      expect(c.read(dietitianProfileProvider).hasError, isTrue);

      c.invalidate(dietitianProfileProvider);
      final p = await c.read(dietitianProfileProvider.future);
      expect(p?.id, 'p1');
    },
  );

  test('the model sends every managed column, the owner explicitly', () {
    const p = DietitianProfile(
      id: 'p1',
      ownerId: 'd1',
      name: 'د. لينا',
      clinicName: 'عيادة',
      logoUrl: 'l',
      photoUrl: 'ph',
      phone: '1',
      email: 'a@b.c',
      address: 'x',
    );
    expect(p.toAdminMap(), {
      'owner_id': 'd1',
      'name': 'د. لينا',
      'clinic_name': 'عيادة',
      'logo_url': 'l',
      'photo_url': 'ph',
      'phone': '1',
      'email': 'a@b.c',
      'address': 'x',
    });
    final read = DietitianProfile.fromMap({'id': 'p1', ...p.toAdminMap()});
    expect(read.clinicName, 'عيادة');
    expect(read.photoUrl, 'ph');
    expect(read.ownerId, 'd1');
  });
}
