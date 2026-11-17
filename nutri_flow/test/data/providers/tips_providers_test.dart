import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_flow/core/models/tip.dart';
import 'package:nutri_flow/data/providers/tips_providers.dart';

import '../../support/fake_data.dart';
import 'offline_once.dart';

class _OfflineAtLaunch extends FakeTipsRepository with OfflineOnce {
  _OfflineAtLaunch() : super(const FakeBehaviour());

  @override
  Future<List<Tip>> fetchTips() async {
    failFirstRead();
    return await super.fetchTips();
  }

  @override
  Future<List<MotivationalMessage>> fetchMotivationalMessages() async {
    failFirstRead();
    return await super.fetchMotivationalMessages();
  }
}

ProviderContainer _container() {
  final c = ProviderContainer(
    overrides: [tipsRepositoryProvider.overrideWithValue(_OfflineAtLaunch())],
  );
  addTearDown(c.dispose);
  return c;
}

void main() {
  // A change saved while the list never loaded must not leave the screen
  // showing that one row (or nothing) as if it were the whole bank.
  test('a tip added after a failed first load shows the whole bank', () async {
    final c = _container();
    final sub = c.listen(tipListProvider, (_, _) {});
    addTearDown(sub.close);
    await expectLater(c.read(tipListProvider.future), throwsA(isA<Offline>()));

    await c.read(tipListProvider.notifier).create(const Tip(id: '', text: 'x'));

    final tips = await c.read(tipListProvider.future);
    expect(tips, hasLength(sampleTips.length + 1));
  });

  test('a message deleted after a failed first load leaves the rest', () async {
    final c = _container();
    final sub = c.listen(motivationalMessageListProvider, (_, _) {});
    addTearDown(sub.close);
    await expectLater(
      c.read(motivationalMessageListProvider.future),
      throwsA(isA<Offline>()),
    );

    await c
        .read(motivationalMessageListProvider.notifier)
        .delete(sampleMessages.first.id);

    final messages = await c.read(motivationalMessageListProvider.future);
    expect(messages, hasLength(sampleMessages.length - 1));
  });

  test('with the bank loaded, a change patches it in place', () async {
    final c = _container();
    final sub = c.listen(tipListProvider, (_, _) {});
    addTearDown(sub.close);
    await expectLater(c.read(tipListProvider.future), throwsA(isA<Offline>()));
    await c.read(tipListProvider.notifier).refresh();
    expect(c.read(tipListProvider).requireValue, hasLength(sampleTips.length));

    await c.read(tipListProvider.notifier).create(const Tip(id: '', text: 'y'));
    final tips = c.read(tipListProvider).requireValue;
    expect(tips.first.text, 'y');
    expect(tips, hasLength(sampleTips.length + 1));
  });
}
