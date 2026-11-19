import 'dart:io' show Platform;
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb; // adaptive-ok
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:nutri_flow/core/models/dietitian_profile.dart';
import 'package:nutri_flow/services/debug_log.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

const _bucket = 'dietitian-logo';

/// PNG, not JPEG. A clinic logo is a graphic with a transparent background,
/// and JPEG has no alpha channel — re-encoding one to JPEG flattens every
/// transparent pixel to black, which is what the logo used to turn into
/// after upload. Recipe photos stay JPEG (see recipe_service.dart): they are
/// photographs with no transparency, where JPEG is the right trade.
///
/// Stored under the account's own folder (`<user id>/logo.png`): storage
/// lets each account write only there.
const _logoName = 'logo.png';

/// The pre-PNG path. New uploads replace it, so it is deleted on the way
/// past rather than left behind as an orphan in the bucket.
const _legacyLogoPath = 'logo.jpg';

bool get _compressionSupported =>
    kIsWeb || // adaptive-ok: plugin support, not layout
    Platform.isAndroid || // adaptive-ok
    Platform.isIOS || // adaptive-ok
    Platform.isMacOS; // adaptive-ok

/// Single-row profile (name + clinic logo) embedded in every exported PDF —
/// see schema.sql's `dietitian_profile` table comment.
class DietitianProfileRepository {
  DietitianProfileRepository(this._client);
  final SupabaseClient _client;

  Future<DietitianProfile?> fetch() async {
    final rows = await _client.from('dietitian_profile').select().limit(1);
    if (rows.isEmpty) return null;
    return DietitianProfile.fromMap(rows.first);
  }

  /// Creates the single row on first save, updates it on every save after.
  Future<DietitianProfile> save(DietitianProfile profile) async {
    if (profile.id.isEmpty) {
      final row = await _client
          .from('dietitian_profile')
          .insert(profile.toInsertMap())
          .select()
          .single();
      return DietitianProfile.fromMap(row);
    }
    final row = await _client
        .from('dietitian_profile')
        .update(profile.toInsertMap())
        .eq('id', profile.id)
        .select()
        .single();
    return DietitianProfile.fromMap(row);
  }

  /// Saves the clinic contact columns (migration
  /// 20261114140000_clinic_contact) on the existing row.
  Future<DietitianProfile> saveContact(DietitianProfile profile) async {
    final row = await _client
        .from('dietitian_profile')
        .update(profile.toContactMap())
        .eq('id', profile.id)
        .select()
        .single();
    return DietitianProfile.fromMap(row);
  }

  Future<String> uploadLogo(Uint8List bytes) async {
    // Checked first: nothing is compressed for an upload that cannot go.
    final uid = _client.auth.currentUser?.id;
    // An Exception (callers catch those and say so), not an Error.
    if (uid == null) throw const AuthException('not signed in');

    var toUpload = bytes;
    if (_compressionSupported) {
      try {
        toUpload = await FlutterImageCompress.compressWithList(
          bytes,
          minWidth: 800,
          minHeight: 800,
          // Ignored for PNG (it is lossless) but harmless to pass.
          quality: 85,
          format: CompressFormat.png,
        );
      } on Exception catch (e) {
        // A codec failure (the plugin's PlatformException, an image it
        // cannot read) falls back to the original bytes.
        debugLog('logo compression failed, uploading original: $e');
      }
    }

    final logoPath = '$uid/$_logoName';
    await _client.storage
        .from(_bucket)
        .uploadBinary(
          logoPath,
          toUpload,
          fileOptions: const FileOptions(
            contentType: 'image/png',
            upsert: true,
          ),
        );

    // Best effort: a profile saved before the PNG switch still has a
    // logo.jpg sitting in the bucket that nothing points at any more.
    try {
      await _client.storage.from(_bucket).remove(['$uid/$_legacyLogoPath']);
    } on Exception catch (e) {
      debugLog('could not remove legacy logo.jpg: $e');
    }

    final publicUrl = _client.storage.from(_bucket).getPublicUrl(logoPath);
    return '$publicUrl?v=${const Uuid().v4()}';
  }
}
