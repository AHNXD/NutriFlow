import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nutri_flow/core/models/tip.dart';
import 'package:nutri_flow/data/repositories/tips_repository.dart';
import 'package:nutri_flow/services/supabase_client.dart';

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
    _apply((current) => [created, ...current]);
  }

  Future<void> updateTip(Tip tip) async {
    final updated = await _repository.updateTip(tip);
    _apply(
      (current) => [
        for (final t in current)
          if (t.id == updated.id) updated else t,
      ],
    );
  }

  Future<void> delete(String id) async {
    await _repository.deleteTip(id);
    _apply((current) => current.where((t) => t.id != id).toList());
  }

  /// Applies a saved change to the loaded list. With no list loaded (the
  /// first fetch failed or is still running) there is nothing to patch:
  /// the list is fetched again, so it never shows the changed row as if
  /// it were all there is.
  void _apply(List<Tip> Function(List<Tip>) change) {
    final current = state.valueOrNull;
    if (current == null) {
      ref.invalidateSelf();
      return;
    }
    state = AsyncData(change(current));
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
    _apply((current) => [created, ...current]);
  }

  Future<void> updateMessage(MotivationalMessage m) async {
    final updated = await _repository.updateMotivationalMessage(m);
    _apply(
      (current) => [
        for (final x in current)
          if (x.id == updated.id) updated else x,
      ],
    );
  }

  Future<void> delete(String id) async {
    await _repository.deleteMotivationalMessage(id);
    _apply((current) => current.where((x) => x.id != id).toList());
  }

  /// Applies a saved change to the loaded list. With no list loaded (the
  /// first fetch failed or is still running) there is nothing to patch:
  /// the list is fetched again, so it never shows the changed row as if
  /// it were all there is.
  void _apply(
    List<MotivationalMessage> Function(List<MotivationalMessage>) change,
  ) {
    final current = state.valueOrNull;
    if (current == null) {
      ref.invalidateSelf();
      return;
    }
    state = AsyncData(change(current));
  }
}
