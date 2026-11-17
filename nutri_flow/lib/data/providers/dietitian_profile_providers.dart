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

  Future<void> save({required String? name, required String? logoUrl}) =>
      _save(_repository, name: name, logoUrl: logoUrl);

  /// Saves name and logo and returns the stored row.
  ///
  /// The row's id decides insert or update, so it must come from a fetch
  /// that succeeded: when the first load failed (or has not finished)
  /// there is no "no profile yet" to go on, and inserting would collide
  /// with the account's existing row (one per owner).
  ///
  /// [repository] is read before the first await: a sign-out disposes the
  /// container meanwhile, and reading through `ref` then throws, leaving
  /// the save half done.
  Future<DietitianProfile> _save(
    DietitianProfileRepository repository, {
    required String? name,
    required String? logoUrl,
  }) async {
    final current = state.hasValue
        ? state.valueOrNull
        : await repository.fetch();
    final saved = await repository.save(
      DietitianProfile(id: current?.id ?? '', name: name, logoUrl: logoUrl),
    );
    state = AsyncData(saved);
    return saved;
  }

  /// Name and logo, then the contact details on the same row.
  Future<void> saveWithContact({
    required String? name,
    required String? logoUrl,
    required String? phone,
    required String? email,
    required String? address,
  }) async {
    final repository = _repository;
    final saved = await _save(repository, name: name, logoUrl: logoUrl);
    state = AsyncData(
      await repository.saveContact(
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
