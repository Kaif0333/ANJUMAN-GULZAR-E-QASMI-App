import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:image_picker/image_picker.dart';
import 'package:image_picker_android/image_picker_android.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';

import 'gallery_models.dart';

/// Choosing a photograph, and turning it into the two derivatives the data
/// model requires. Nothing here touches Firebase.
///
/// **Why this exists as its own file.** Three separate contracts meet on one
/// photograph and all three must hold before a single byte is uploaded:
///
///  1. `docs/02` **FR-277** — max 1920 px long edge, JPEG q 82, and rejected
///     above 2 MB after compression. Uncompressed 12 MP uploads are the
///     single largest bill-shock source at this scale.
///  2. `docs/04 §7.4` — a `photo` item MUST carry a `thumbUrl`, a **480 px**
///     derivative. The rules enforce it: `(type == 'link' || has('thumbUrl'))`.
///  3. `storage.rules` — the object name must match
///     `^[A-Za-z0-9._-]{1,128}$` and the content type must be one of
///     `image/(jpeg|png|webp)` under 8 MB. A real camera roll is full of
///     spaces, brackets and Urdu, so the picker's file name is never used.
///     Everything written here is JPEG, so the content type is a constant
///     rather than a guess about what the picker returned.
abstract final class GalleryPhotoPipeline {
  /// FR-277.
  static const maxLongEdge = 1920;
  static const jpegQuality = 82;
  static const maxBytes = 2 * 1024 * 1024;

  /// `04 §7.4` — 480 px, matching `PerfPolicy.galleryThumbPx` for tier B so
  /// the mid tier renders the grid 1:1 rather than downsampling every tile.
  static const thumbLongEdge = 480;
  static const thumbQuality = 78;

  /// Deterministic because every derivative below is re-encoded as JPEG.
  static const contentType = 'image/jpeg';

  /// FR-325 / AC-ADG-2 — the **system photo picker**, so the merged manifest
  /// declares no media permission at all. `useAndroidPhotoPicker` still
  /// defaults to false in `image_picker_android`, and the flag lives on the
  /// platform implementation rather than on `ImagePicker`, which is the only
  /// reason that package is a direct dependency.
  static bool _pickerConfigured = false;

  static void _configurePicker() {
    if (_pickerConfigured) return;
    _pickerConfigured = true;
    final platform = ImagePickerPlatform.instance;
    if (platform is ImagePickerAndroid) {
      platform.useAndroidPhotoPicker = true;
    }
  }

  /// Opens the system picker and returns what the admin chose. An empty list
  /// means they backed out, which is not an error and must not be reported as
  /// one.
  ///
  /// No `maxWidth` / `imageQuality` is passed: the picker's own resizing is
  /// platform-specific about which formats it re-encodes, and every one of
  /// the three contracts above depends on knowing exactly what came out.
  /// [prepare] does the whole job in one place instead.
  static Future<List<PickedPhoto>> pick({ImagePicker? picker}) async {
    _configurePicker();
    final files = await (picker ?? ImagePicker()).pickMultiImage();
    return [
      for (final file in files) PickedPhoto(path: file.path, label: file.name),
    ];
  }

  /// One picked file → the pair of JPEGs the item document needs.
  ///
  /// Throws a [GalleryFailure] carrying [GalleryUploadError] semantics via
  /// [PhotoPreparationException] so the failing row can say what to do next
  /// rather than showing a bare exception.
  static Future<PreparedPhoto> prepare(Uint8List source) async {
    // Fast path: Flutter can read the header, so one exact re-encode does the
    // whole job at full quality.
    var working = source;
    var size = await _dimensions(working);

    if (size == null) {
      // Slow path — a format Flutter cannot decode but the platform can, HEIC
      // from an iPhone being the case that matters. Normalise to JPEG first
      // (the plugin decodes through the platform codec), then measure. The
      // first pass deliberately does not try to hit the target size: with
      // `scale = max(1, min(w/minW, h/minH))` a panorama would not be scaled
      // at all, so this pass is about the FORMAT and the second is about the
      // dimensions.
      working = await FlutterImageCompress.compressWithList(
        source,
        minWidth: maxLongEdge,
        minHeight: maxLongEdge,
        quality: 92,
        format: CompressFormat.jpeg,
      );
      size = await _dimensions(working);
      if (size == null) {
        throw const PhotoPreparationException(GalleryUploadError.unreadable);
      }
    }

    final full = await _encode(
      working,
      size,
      longEdge: maxLongEdge,
      quality: jpegQuality,
    );
    if (full.lengthInBytes > maxBytes) {
      throw const PhotoPreparationException(GalleryUploadError.tooLarge);
    }

    final thumb = await _encode(
      working,
      size,
      longEdge: thumbLongEdge,
      quality: thumbQuality,
    );
    return PreparedPhoto(full: full, thumb: thumb);
  }

  /// Scales so the **long edge** lands on [longEdge], never the short one.
  ///
  /// `flutter_image_compress` computes `scale = max(1, min(w/minWidth,
  /// h/minHeight))` and divides both sides by it. Passing 1920/1920 for a
  /// 4000x3000 photograph therefore yields 2560x1920 — a long edge half again
  /// over the FR-277 budget. Passing the exact proportional pair makes both
  /// ratios equal, so the `min()` is the value we intended whichever way the
  /// image is turned.
  static Future<Uint8List> _encode(
    Uint8List bytes,
    _Size size, {
    required int longEdge,
    required int quality,
  }) {
    final longest = size.width > size.height ? size.width : size.height;
    final scale = longest <= longEdge ? 1.0 : longEdge / longest;
    // At least 1 px on each side: a 4000x1 scan would otherwise ask for a
    // zero-height bitmap and the platform decoder would throw.
    final width = (size.width * scale).round().clamp(1, size.width);
    final height = (size.height * scale).round().clamp(1, size.height);
    return FlutterImageCompress.compressWithList(
      bytes,
      minWidth: width,
      minHeight: height,
      quality: quality,
      format: CompressFormat.jpeg,
    );
  }

  /// Header-only read — it never decodes the pixels, which matters when the
  /// admin has just selected forty 12 MP photographs on a 3 GB phone.
  /// Returns null for anything Flutter itself cannot parse.
  static Future<_Size?> _dimensions(Uint8List bytes) async {
    ui.ImmutableBuffer? buffer;
    ui.ImageDescriptor? descriptor;
    try {
      buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
      descriptor = await ui.ImageDescriptor.encoded(buffer);
      return _Size(descriptor.width, descriptor.height);
    } catch (_) {
      return null;
    } finally {
      descriptor?.dispose();
      // Disposed here and not by the descriptor, matching
      // `ui.instantiateImageCodecWithSize`, which owns the buffer the same way.
      buffer?.dispose();
    }
  }

  /// The Storage object name for one item. `04 §7.4` and `02 §6.8` name the
  /// object after the item's document id, which is a Firestore auto-ID —
  /// twenty characters of `[A-Za-z0-9]`, so it satisfies `safeName()` by
  /// construction and can never collide with another album's file.
  static String objectName(String itemId) => '$itemId.jpg';

  static String thumbObjectName(String itemId) =>
      '${itemId}_$thumbLongEdge.jpg';
}

/// A file the admin chose, before anything has been done to it.
class PickedPhoto {
  const PickedPhoto({required this.path, required this.label});

  final String path;

  /// The picker's own name, shown in the upload list so the admin can tell
  /// which row failed. Never used as a Storage object name.
  final String label;
}

/// The two derivatives one item needs.
class PreparedPhoto {
  const PreparedPhoto({required this.full, required this.thumb});

  final Uint8List full;
  final Uint8List thumb;
}

/// Thrown by [GalleryPhotoPipeline.prepare]; the repository turns it into the
/// per-row error the admin sees.
class PhotoPreparationException implements Exception {
  const PhotoPreparationException(this.reason);

  final GalleryUploadError reason;

  @override
  String toString() => 'PhotoPreparationException(${reason.name})';
}

class _Size {
  const _Size(this.width, this.height);
  final int width;
  final int height;
}
