import 'dart:typed_data';

import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:nutri_flow/core/models/dietitian_profile.dart';
import 'package:nutri_flow/data/repositories/image_upload.dart';
import 'package:nutri_flow/services/debug_log.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

const _bucket = 'dietitian-logo';

/// Which of a profile's two images.
enum ProfileImageKind {
  logo,
  photo;

  /// A new object's name in the dietitian's folder: `logo-<uuid>.png`.
  /// Each upload is a new object, never an overwrite, so an image goes
  /// live only when a saved (and audited) row points at it: an upload whose
  /// save then fails or is abandoned changes nothing anybody prints.
  String newFileName(String contentType) =>
      '$name-${const Uuid().v4()}.${_extensions[contentType] ?? 'png'}';
}

const _extensions = {
  'image/png': 'png',
  'image/jpeg': 'jpg',
  'image/webp': 'webp',
};

/// The object name inside [folder] of the dietitian-logo bucket that the
/// public [url] points at, or null when it points elsewhere.
String? _objectIn(String folder, String? url) {
  if (url == null) return null;
  const marker = '/storage/v1/object/public/$_bucket/';
  final at = url.indexOf(marker);
  if (at < 0) return null;
  final path = Uri.decodeComponent(
    url.substring(at + marker.length).split('?').first,
  );
  return path.startsWith('$folder/') ? path.substring(folder.length + 1) : null;
}

/// PNG, not JPEG. A clinic logo is a graphic with a transparent background,
/// and JPEG has no alpha channel: re-encoding one to JPEG flattens every
/// transparent pixel to black. The photo goes the same way, so both images
/// follow one rule. At most 800 px on the short side.
Future<Uint8List> _compressPng(Uint8List bytes) =>
    FlutterImageCompress.compressWithList(
      bytes,
      minWidth: 800,
      minHeight: 800,
      // Ignored for PNG (it is lossless) but harmless to pass.
      quality: 85,
      format: CompressFormat.png,
    );

/// The administrator's side of the clinic profiles: read, save and upload
/// images for any dietitian. The database lets only an admin do this
/// (migration 20261120100000_profile_admin_only); a dietitian's own reads
/// go through `DietitianProfileRepository`.
class AdminProfileRepository {
  /// [compress] is for tests; the app re-encodes images where the codec
  /// exists (see [imageCompressionSupported]).
  AdminProfileRepository(this._client, {ImageCompressor? compress})
    : _compress = compress ?? (imageCompressionSupported ? _compressPng : null);
  final SupabaseClient _client;
  final ImageCompressor? _compress;

  /// [dietitianId]'s profile, or null when none was set up yet.
  Future<DietitianProfile?> fetchFor(String dietitianId) async {
    final row = await _client
        .from('dietitian_profile')
        .select()
        .eq('owner_id', dietitianId)
        .maybeSingle();
    return row == null ? null : DietitianProfile.fromMap(row);
  }

  /// Creates the dietitian's row or updates it (one per owner), with the
  /// owner sent explicitly. Then, best effort, deletes every image in the
  /// dietitian's folder the saved row no longer points at: the bucket is
  /// public, so a removed or replaced photo must not stay readable, and an
  /// upload left behind by an earlier failed save goes too.
  Future<DietitianProfile> save(DietitianProfile profile) async {
    final owner = profile.ownerId;
    if (owner == null || owner.isEmpty) {
      throw ArgumentError.value(profile.ownerId, 'ownerId', 'required');
    }
    final row = await _client
        .from('dietitian_profile')
        .upsert(profile.toAdminMap(), onConflict: 'owner_id')
        .select()
        .single();
    final saved = DietitianProfile.fromMap(row);
    await _pruneImages(owner, saved);
    return saved;
  }

  /// Never throws: the row is saved, and what is left over is only cleared
  /// again on the next save.
  Future<void> _pruneImages(String owner, DietitianProfile saved) async {
    try {
      final keep = {
        _objectIn(owner, saved.logoUrl),
        _objectIn(owner, saved.photoUrl),
      };
      final bucket = _client.storage.from(_bucket);
      final stale = [
        for (final o in await bucket.list(path: owner))
          // A folder entry has no id.
          if (o.id != null && !keep.contains(o.name)) '$owner/${o.name}',
      ];
      if (stale.isNotEmpty) await bucket.remove(stale);
    } on Exception catch (e) {
      debugLog('could not clear old profile images: $e');
    }
  }

  /// Compresses (where supported) and uploads [bytes] as [dietitianId]'s
  /// [kind] image as a new object in the dietitian's folder
  /// (`<dietitianId>/logo-<uuid>.png`, see [ProfileImageKind.newFileName]),
  /// returning its public URL. Nothing prints it until [save] stores it.
  ///
  /// Throws [ImageUploadFailure] for an image over [maxImageUploadBytes]
  /// after compression, or bytes that are not a JPEG, PNG or WebP image:
  /// nothing is uploaded then, and the content type sent is always the
  /// image type the bytes are.
  Future<String> uploadImage(
    String dietitianId,
    Uint8List bytes,
    ProfileImageKind kind,
  ) async {
    var toUpload = bytes;
    if (_compress case final compress?) {
      try {
        toUpload = await compress(bytes);
      } on Exception catch (e) {
        // A codec failure (the plugin's PlatformException, an image it
        // cannot read) falls back to the original bytes, which must then
        // pass the same size and type check.
        debugLog('profile image compression failed, uploading original: $e');
      }
    }
    final image = checkImageUpload(toUpload);

    final path = '$dietitianId/${kind.newFileName(image.contentType)}';
    await refusalsAsImageFailure(
      () => _client.storage
          .from(_bucket)
          .uploadBinary(
            path,
            image.bytes,
            fileOptions: FileOptions(contentType: image.contentType),
          ),
    );
    // A new name each time: no cache-buster needed.
    return _client.storage.from(_bucket).getPublicUrl(path);
  }
}
