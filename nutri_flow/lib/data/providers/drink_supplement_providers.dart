import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:nutri_flow/core/models/helper_drink.dart';
import 'package:nutri_flow/core/models/supplement.dart';
import 'package:nutri_flow/data/repositories/drink_supplement_repository.dart';
import 'package:nutri_flow/services/supabase_client.dart';

final helperDrinkRepositoryProvider = Provider<HelperDrinkRepository>((ref) {
  return HelperDrinkRepository(ref.watch(supabaseClientProvider));
});

final helperDrinkListProvider =
    AsyncNotifierProvider<HelperDrinkListNotifier, List<HelperDrink>>(
      HelperDrinkListNotifier.new,
    );

class HelperDrinkListNotifier extends AsyncNotifier<List<HelperDrink>> {
  HelperDrinkRepository get _repository =>
      ref.read(helperDrinkRepositoryProvider);

  @override
  Future<List<HelperDrink>> build() => _repository.fetchAll();

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(_repository.fetchAll);
  }

  Future<void> create(HelperDrink drink) async {
    final created = await _repository.create(drink);
    _apply((current) => [created, ...current]);
  }

  Future<void> updateDrink(HelperDrink drink) async {
    final updated = await _repository.update(drink);
    _apply(
      (current) => [
        for (final d in current)
          if (d.id == updated.id) updated else d,
      ],
    );
  }

  Future<void> delete(String id) async {
    await _repository.delete(id);
    _apply((current) => current.where((d) => d.id != id).toList());
  }

  /// Applies a saved change to the loaded list. With no list loaded (the
  /// first fetch failed or is still running) there is nothing to patch:
  /// the list is fetched again, so it never shows the one changed row as
  /// if it were all there is.
  void _apply(List<HelperDrink> Function(List<HelperDrink>) change) {
    final current = state.valueOrNull;
    if (current == null) {
      ref.invalidateSelf();
      return;
    }
    state = AsyncData(change(current));
  }
}

final supplementRepositoryProvider = Provider<SupplementRepository>((ref) {
  return SupplementRepository(ref.watch(supabaseClientProvider));
});

final supplementListProvider =
    AsyncNotifierProvider<SupplementListNotifier, List<Supplement>>(
      SupplementListNotifier.new,
    );

class SupplementListNotifier extends AsyncNotifier<List<Supplement>> {
  SupplementRepository get _repository =>
      ref.read(supplementRepositoryProvider);

  @override
  Future<List<Supplement>> build() => _repository.fetchAll();

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(_repository.fetchAll);
  }

  Future<void> create(Supplement s) async {
    final created = await _repository.create(s);
    _apply((current) => [created, ...current]);
  }

  Future<void> updateSupplement(Supplement s) async {
    final updated = await _repository.update(s);
    _apply(
      (current) => [
        for (final x in current)
          if (x.id == updated.id) updated else x,
      ],
    );
  }

  Future<void> delete(String id) async {
    await _repository.delete(id);
    _apply((current) => current.where((x) => x.id != id).toList());
  }

  /// Applies a saved change to the loaded list, or fetches it again when
  /// none is loaded (see the drinks list above).
  void _apply(List<Supplement> Function(List<Supplement>) change) {
    final current = state.valueOrNull;
    if (current == null) {
      ref.invalidateSelf();
      return;
    }
    state = AsyncData(change(current));
  }
}
