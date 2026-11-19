import 'dart:typed_data';

import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:nutri_flow/core/models/recipe.dart';
import 'package:nutri_flow/data/repositories/image_upload.dart';
import 'package:nutri_flow/data/repositories/whole_list.dart';
import 'package:nutri_flow/services/debug_log.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

const _bucket = 'recipe-images';

/// A recipe photo as JPEG, at most 1080 px on its short side.
Future<Uint8List> _compressPhoto(Uint8List bytes) =>
    FlutterImageCompress.compressWithList(bytes, minWidth: 1080, quality: 78);

class RecipeRepository {
  /// [compress] is for tests; the app re-encodes photos where the codec
  /// exists (see [imageCompressionSupported]).
  RecipeRepository(this._client, {ImageCompressor? compress})
    : _compress =
          compress ?? (imageCompressionSupported ? _compressPhoto : null);
  final SupabaseClient _client;
  final ImageCompressor? _compress;

  Future<List<Recipe>> fetchAll() async {
    final rows = await _client
        .from('recipes')
        .select()
        .order('created_at', ascending: false)
        .order('id', ascending: false)
        .allRows();
    return [for (final r in rows) Recipe.fromMap(r)];
  }

  Future<Recipe> create(Recipe recipe) async {
    final row = await _client
        .from('recipes')
        .insert(recipe.toInsertMap())
        .select()
        .single();
    return Recipe.fromMap(row);
  }

  Future<Recipe> update(Recipe recipe) async {
    final row = await _client
        .from('recipes')
        .update(recipe.toInsertMap())
        .eq('id', recipe.id)
        .select()
        .single();
    return Recipe.fromMap(row);
  }

  /// Deletes the recipe, then its photo.
  ///
  /// The row goes first: when that fails the recipe keeps its photo. The
  /// photo is removed best effort afterwards from where [uploadImage]
  /// stores it (`<user id>/<recipe id>.jpg`) and from the path used before
  /// per-account folders (`<recipe id>.jpg`); a photo left behind costs
  /// storage, not data.
  ///
  /// A recipe that plans use keeps its photo: deleting it copies the
  /// recipe, photo link included, into those plans' meals
  /// (copy_recipe_into_plans), which still show it.
  Future<void> delete(String id) async {
    final uses = await _client
        .from('plan_meals')
        .select('id')
        .eq('recipe_id', id)
        .limit(1);
    await _client.from('recipes').delete().eq('id', id);
    if (uses.isNotEmpty) return;
    final uid = _client.auth.currentUser?.id;
    try {
      await _client.storage.from(_bucket).remove([
        if (uid != null) '$uid/$id.jpg',
        '$id.jpg',
      ]);
    } on Exception catch (e) {
      debugLog('recipe image cleanup failed for $id: $e');
    }
  }

  /// Compresses (where supported) and uploads [bytes] as the image for
  /// [recipeId], returning a fresh public URL (cache-busted so the UI
  /// refreshes immediately instead of showing a stale cached image).
  ///
  /// Throws [ImageUploadFailure] for an image over [maxImageUploadBytes]
  /// after compression, or bytes that are not a JPEG, PNG or WebP image:
  /// nothing is uploaded then, and the content type sent is always the
  /// image type the bytes are.
  Future<String> uploadImage({
    required String recipeId,
    required Uint8List bytes,
  }) async {
    // Under the account's own folder: storage lets each account write only
    // there. Checked first: nothing is compressed for an upload that
    // cannot go.
    final uid = _client.auth.currentUser?.id;
    // An Exception (callers catch those and say so), not an Error.
    if (uid == null) throw const AuthException('not signed in');

    var toUpload = bytes;
    if (_compress case final compress?) {
      try {
        toUpload = await compress(bytes);
      } on Exception catch (e) {
        // A codec failure (the plugin's PlatformException, an image it
        // cannot read) falls back to the original bytes, which must then
        // pass the same size and type check.
        debugLog('image compression failed, uploading original: $e');
      }
    }
    final image = checkImageUpload(toUpload);

    final path = '$uid/$recipeId.jpg';
    await refusalsAsImageFailure(
      () => _client.storage
          .from(_bucket)
          .uploadBinary(
            path,
            image.bytes,
            fileOptions: FileOptions(
              contentType: image.contentType,
              upsert: true,
            ),
          ),
    );
    final publicUrl = _client.storage.from(_bucket).getPublicUrl(path);
    // Cache-bust so widgets keyed on URL (cached_network_image) reload after
    // a re-upload to the same recipe id.
    return '$publicUrl?v=${const Uuid().v4()}';
  }
}
