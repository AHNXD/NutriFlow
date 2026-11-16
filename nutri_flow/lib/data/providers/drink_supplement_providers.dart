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
    state = AsyncData([created, ...state.valueOrNull ?? []]);
  }

  Future<void> updateDrink(HelperDrink drink) async {
    final updated = await _repository.update(drink);
    final current = state.valueOrNull ?? [];
    state = AsyncData([
      for (final d in current)
        if (d.id == updated.id) updated else d,
    ]);
  }

  Future<void> delete(String id) async {
    await _repository.delete(id);
    final current = state.valueOrNull ?? [];
    state = AsyncData(current.where((d) => d.id != id).toList());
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
    state = AsyncData([created, ...state.valueOrNull ?? []]);
  }

  Future<void> updateSupplement(Supplement s) async {
    final updated = await _repository.update(s);
    final current = state.valueOrNull ?? [];
    state = AsyncData([
      for (final x in current)
        if (x.id == updated.id) updated else x,
    ]);
  }

  Future<void> delete(String id) async {
    await _repository.delete(id);
    final current = state.valueOrNull ?? [];
    state = AsyncData(current.where((x) => x.id != id).toList());
  }
}
