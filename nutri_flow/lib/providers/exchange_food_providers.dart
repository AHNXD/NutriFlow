import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/exchange_food.dart';
import '../services/exchange_food_service.dart';
import '../services/supabase_client_provider.dart';

final exchangeFoodServiceProvider = Provider<ExchangeFoodService>((ref) {
  return ExchangeFoodService(ref.watch(supabaseClientProvider));
});

final exchangeFoodListProvider =
    AsyncNotifierProvider<ExchangeFoodNotifier, List<ExchangeFood>>(
      ExchangeFoodNotifier.new,
    );

class ExchangeFoodNotifier extends AsyncNotifier<List<ExchangeFood>> {
  ExchangeFoodService get _service => ref.read(exchangeFoodServiceProvider);

  @override
  Future<List<ExchangeFood>> build() => _service.fetchAll();

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(_service.fetchAll);
  }

  Future<void> create(ExchangeFood food) async {
    final created = await _service.create(food);
    state = AsyncData([created, ...state.valueOrNull ?? []]);
  }

  Future<void> updateFood(ExchangeFood food) async {
    final updated = await _service.update(food);
    final current = state.valueOrNull ?? [];
    state = AsyncData([
      for (final x in current)
        if (x.id == updated.id) updated else x,
    ]);
  }

  Future<void> delete(String id) async {
    await _service.delete(id);
    final current = state.valueOrNull ?? [];
    state = AsyncData(current.where((x) => x.id != id).toList());
  }
}
