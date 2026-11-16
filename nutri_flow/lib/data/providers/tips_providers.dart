import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:nutri_flow/core/models/tip.dart';
import 'package:nutri_flow/services/supabase_client.dart';
import 'package:nutri_flow/data/repositories/tips_repository.dart';

final tipsRepositoryProvider = Provider<TipsRepository>((ref) {
  return TipsRepository(ref.watch(supabaseClientProvider));
});

final tipListProvider = AsyncNotifierProvider<TipListNotifier, List<Tip>>(
  TipListNotifier.new,
);

class TipListNotifier extends AsyncNotifier<List<Tip>> {
  TipsRepository get _repository => ref.read(tipsRepositoryProvider);

  @override
  Future<List<Tip>> build() => _repository.fetchTips();

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(_repository.fetchTips);
  }

  Future<void> create(Tip tip) async {
    final created = await _repository.createTip(tip);
    state = AsyncData([created, ...state.valueOrNull ?? []]);
  }

  Future<void> updateTip(Tip tip) async {
    final updated = await _repository.updateTip(tip);
    final current = state.valueOrNull ?? [];
    state = AsyncData([
      for (final t in current)
        if (t.id == updated.id) updated else t,
    ]);
  }

  Future<void> delete(String id) async {
    await _repository.deleteTip(id);
    final current = state.valueOrNull ?? [];
    state = AsyncData(current.where((t) => t.id != id).toList());
  }
}

final motivationalMessageListProvider =
    AsyncNotifierProvider<
      MotivationalMessageListNotifier,
      List<MotivationalMessage>
    >(MotivationalMessageListNotifier.new);

class MotivationalMessageListNotifier
    extends AsyncNotifier<List<MotivationalMessage>> {
  TipsRepository get _repository => ref.read(tipsRepositoryProvider);

  @override
  Future<List<MotivationalMessage>> build() =>
      _repository.fetchMotivationalMessages();

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(_repository.fetchMotivationalMessages);
  }

  Future<void> create(MotivationalMessage m) async {
    final created = await _repository.createMotivationalMessage(m);
    state = AsyncData([created, ...state.valueOrNull ?? []]);
  }

  Future<void> updateMessage(MotivationalMessage m) async {
    final updated = await _repository.updateMotivationalMessage(m);
    final current = state.valueOrNull ?? [];
    state = AsyncData([
      for (final x in current)
        if (x.id == updated.id) updated else x,
    ]);
  }

  Future<void> delete(String id) async {
    await _repository.deleteMotivationalMessage(id);
    final current = state.valueOrNull ?? [];
    state = AsyncData(current.where((x) => x.id != id).toList());
  }
}
