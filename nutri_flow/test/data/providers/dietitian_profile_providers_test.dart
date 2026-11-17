import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/core/models/dietitian_profile.dart';
import 'package:nutri_flow/data/providers/dietitian_profile_providers.dart';

import '../../support/fake_data.dart';
import 'offline_once.dart';

/// A profile that exists on the server but could not be read at launch.
class _OfflineAtLaunch extends FakeProfileRepository with OfflineOnce {
  _OfflineAtLaunch() : super(const FakeBehaviour());

  /// The id each save was sent with: empty means "insert a new row".
  final sentIds = <String>[];

  @override
  Future<DietitianProfile?> fetch() async {
    failFirstRead();
    return await super.fetch();
  }

  @override
  Future<DietitianProfile> save(DietitianProfile profile) {
    sentIds.add(profile.id);
    return super.save(profile);
  }
}

/// A name-and-logo save that waits until the test lets it finish.
class _HeldNameSave extends FakeProfileRepository {
  _HeldNameSave() : super(const FakeBehaviour());

  final release = Completer<void>();

  @override
  Future<DietitianProfile> save(DietitianProfile profile) async {
    await release.future;
    return await super.save(profile);
  }
}

void main() {
  test('a save outliving its account (signed out meanwhile) still writes '
      'the contact details', () async {
    final repo = _HeldNameSave();
    final c = ProviderContainer(
      overrides: [dietitianProfileRepositoryProvider.overrideWithValue(repo)],
    );
    final sub = c.listen(dietitianProfileProvider, (_, _) {});
    await c.read(dietitianProfileProvider.future);
    final saving = c
        .read(dietitianProfileProvider.notifier)
        .saveWithContact(
          name: 'د. لينا',
          logoUrl: null,
          phone: '0999',
          email: null,
          address: null,
        );
    // Signing out disposes the account's container under the save.
    sub.close();
    c.dispose();
    repo.release.complete();
    await saving;
    expect(repo.saved.last.phone, '0999');
  });

  test('saving after a failed load updates the existing row', () async {
    // Inserting instead would collide with the one row each account has.
    final repo = _OfflineAtLaunch();
    final c = ProviderContainer(
      overrides: [dietitianProfileRepositoryProvider.overrideWithValue(repo)],
    );
    addTearDown(c.dispose);
    final sub = c.listen(dietitianProfileProvider, (_, _) {});
    addTearDown(sub.close);
    await expectLater(
      c.read(dietitianProfileProvider.future),
      throwsA(isA<Offline>()),
    );

    await c
        .read(dietitianProfileProvider.notifier)
        .saveWithContact(
          name: 'د. لينا',
          logoUrl: null,
          phone: '0999',
          email: null,
          address: null,
        );

    expect(repo.sentIds, ['p1']);
    final saved = c.read(dietitianProfileProvider).requireValue!;
    expect(saved.id, 'p1');
    expect(saved.phone, '0999');
  });

  test('the first save of a new account inserts', () async {
    final repo = FakeProfileRepository(const FakeBehaviour(noProfile: true));
    final c = ProviderContainer(
      overrides: [dietitianProfileRepositoryProvider.overrideWithValue(repo)],
    );
    addTearDown(c.dispose);
    final sub = c.listen(dietitianProfileProvider, (_, _) {});
    addTearDown(sub.close);
    expect(await c.read(dietitianProfileProvider.future), isNull);

    await c
        .read(dietitianProfileProvider.notifier)
        .save(name: 'د. لينا', logoUrl: null);

    expect(repo.saved.single.name, 'د. لينا');
    expect(c.read(dietitianProfileProvider).requireValue?.id, 'p1');
  });
}
