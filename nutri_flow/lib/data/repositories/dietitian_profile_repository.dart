import 'package:nutri_flow/core/models/dietitian_profile.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// The signed-in dietitian's own clinic profile, read only: the
/// administrator manages it (see [DietitianProfile]). The admin's writes
/// go through `AdminProfileRepository`.
class DietitianProfileRepository {
  DietitianProfileRepository(this._client);
  final SupabaseClient _client;

  /// The caller's own row, or null when the admin has not set one up yet
  /// (or nobody is signed in). Filtered by owner: an admin can read every
  /// row, so "the first row" would be anyone's.
  Future<DietitianProfile?> fetch() async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) return null;
    final rows = await _client
        .from('dietitian_profile')
        .select()
        .eq('owner_id', uid)
        .limit(1);
    if (rows.isEmpty) return null;
    return DietitianProfile.fromMap(rows.first);
  }
}
