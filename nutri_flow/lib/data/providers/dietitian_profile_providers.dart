import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:nutri_flow/core/models/dietitian_profile.dart';
import 'package:nutri_flow/data/repositories/dietitian_profile_repository.dart';
import 'package:nutri_flow/services/supabase_client.dart';

final dietitianProfileRepositoryProvider = Provider<DietitianProfileRepository>(
  (ref) {
    return DietitianProfileRepository(ref.watch(supabaseClientProvider));
  },
);

/// The signed-in dietitian's clinic profile, read only (the administrator
/// manages it). A failed load is retried with `ref.invalidate`.
final dietitianProfileProvider =
    AsyncNotifierProvider<DietitianProfileNotifier, DietitianProfile?>(
      DietitianProfileNotifier.new,
    );

class DietitianProfileNotifier extends AsyncNotifier<DietitianProfile?> {
  @override
  Future<DietitianProfile?> build() =>
      ref.watch(dietitianProfileRepositoryProvider).fetch();
}
