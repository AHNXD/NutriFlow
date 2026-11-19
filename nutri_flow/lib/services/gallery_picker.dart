import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

/// Picks one image from the photo library and returns its bytes, or null
/// when the user cancelled. Throws what the plugin throws (a refused
/// permission is a PlatformException); callers say so.
typedef GalleryPicker = Future<Uint8List?> Function();

/// The system photo picker. Tests override it with bytes of their own.
final galleryPickerProvider = Provider<GalleryPicker>(
  (ref) => _pickFromGallery,
);

Future<Uint8List?> _pickFromGallery() async {
  final picked = await ImagePicker().pickImage(
    source: ImageSource.gallery,
    maxWidth: 1024,
    imageQuality: 95,
  );
  if (picked == null) return null;
  return await picked.readAsBytes();
}
