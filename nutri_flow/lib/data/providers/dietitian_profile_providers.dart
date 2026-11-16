import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:nutri_flow/core/models/dietitian_profile.dart';
import 'package:nutri_flow/data/repositories/dietitian_profile_repository.dart';
import 'package:nutri_flow/services/supabase_client.dart';

final dietitianProfileRepositoryProvider = Provider<DietitianProfileRepository>(
  (ref) {
    return DietitianProfileRepository(ref.watch(supabaseClientProvider));
  },
);

final dietitianProfileProvider =
    AsyncNotifierProvider<DietitianProfileNotifier, DietitianProfile?>(
      DietitianProfileNotifier.new,
    );

class DietitianProfileNotifier extends AsyncNotifier<DietitianProfile?> {
  DietitianProfileRepository get _repository =>
      ref.read(dietitianProfileRepositoryProvider);

  @override
  Future<DietitianProfile?> build() => _repository.fetch();

  Future<void> save({required String? name, required String? logoUrl}) async {
    final current = state.valueOrNull;
    final saved = await _repository.save(
      DietitianProfile(id: current?.id ?? '', name: name, logoUrl: logoUrl),
    );
    state = AsyncData(saved);
  }

  /// Name and logo, then the contact details on the same row.
  Future<void> saveWithContact({
    required String? name,
    required String? logoUrl,
    required String? phone,
    required String? email,
    required String? address,
  }) async {
    await save(name: name, logoUrl: logoUrl);
    final saved = state.valueOrNull!;
    state = AsyncData(
      await _repository.saveContact(
        DietitianProfile(
          id: saved.id,
          name: saved.name,
          logoUrl: saved.logoUrl,
          phone: phone,
          email: email,
          address: address,
        ),
      ),
    );
  }

  Future<String> uploadLogo(Uint8List bytes) => _repository.uploadLogo(bytes);
}
