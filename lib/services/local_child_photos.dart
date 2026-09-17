import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

class ProfilePhotoException implements Exception {
  const ProfilePhotoException(this.message);
  final String message;
}

/// Profile identification only. Never passed to screening, reports, or inference.
class ProfilePhotoPicker {
  ProfilePhotoPicker({ImagePicker? picker}) : picker = picker ?? ImagePicker();
  final ImagePicker picker;
  bool get cameraSupported => !kIsWeb && (Platform.isAndroid || Platform.isIOS);
  Future<Uint8List?> pick(ImageSource source) async {
    try {
      // A lost picker response has no trusted registration/child binding after
      // process death. Discard it; require an explicit new selection.
      if (!kIsWeb && Platform.isAndroid) await picker.retrieveLostData();
      final selected = await picker.pickImage(
        source: source,
        maxWidth: 512,
        maxHeight: 512,
        imageQuality: 80,
        requestFullMetadata: false,
      );
      if (selected == null) return null;
      if (await selected.length() > 8 * 1024 * 1024) {
        throw const ProfilePhotoException('Choose an image smaller than 8 MB.');
      }
      return await LocalChildPhotos.normalize(await selected.readAsBytes());
    } on PlatformException catch (error) {
      throw ProfilePhotoException(switch (error.code) {
        'camera_access_denied' || 'photo_access_denied' => 'Photo access was denied. You can allow access in Settings or continue without a photo.',
        'camera_access_denied_without_prompt' ||
        'photo_access_denied_without_prompt' ||
        'camera_access_restricted' ||
        'photo_access_restricted' => 'Photo access is restricted. Check your device Settings or continue without a photo.',
        _ => 'Unable to open photos. Please try again or continue without a photo.',
      });
    }
  }
}

/// No Firebase Storage integration: private on-device files, not remote URLs.
/// Caller identity is checked before and after asynchronous work. Opaque path
/// segments cannot traverse directories; different parents/children never share
/// a file or an image-cache key. Replacement is atomic and removes the old image.
class LocalChildPhotos extends ChangeNotifier {
  LocalChildPhotos({
    required this.currentOwner,
    Future<Directory> Function()? directory,
  }) : directory =
           directory ??
           (() => !kIsWeb && Platform.isIOS
               ? getApplicationCacheDirectory()
               : getApplicationSupportDirectory());
  final String? Function() currentOwner;
  final Future<Directory> Function() directory;
  bool _closed = false;
  void _authorize(String owner) {
    if (_closed || owner.isEmpty || currentOwner() != owner) {
      throw const ProfilePhotoException(
        'Please sign in again to manage this photo.',
      );
    }
  }

  Future<File> _file(String owner, String child) async {
    _authorize(owner);
    if (child.isEmpty) {
      throw const ProfilePhotoException('Choose a child first.');
    }
    final root = await directory();
    _authorize(owner);
    String key(String value) => sha256.convert(utf8.encode(value)).toString();
    return File('${root.path}/profile_photos/${key(owner)}/${key(child)}.png');
  }

  Future<Uint8List?> read(String owner, String child) async {
    final file = await _file(owner, child);
    final bytes = await file.exists() ? await file.readAsBytes() : null;
    _authorize(owner);
    return bytes;
  }

  static Future<Uint8List> normalize(Uint8List bytes) async {
    if (bytes.isEmpty || bytes.length > 8 * 1024 * 1024) {
      throw const ProfilePhotoException('Choose an image smaller than 8 MB.');
    }
    // Decode and re-encode, removing EXIF/location metadata and animation.
    ui.ImmutableBuffer? buffer;
    ui.ImageDescriptor? descriptor;
    ui.Codec? codec;
    ui.Image? image;
    try {
      buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
      descriptor = await ui.ImageDescriptor.encoded(buffer);
      final scale =
          512 /
          (descriptor.width > descriptor.height
              ? descriptor.width
              : descriptor.height);
      codec = await descriptor.instantiateCodec(
        targetWidth: scale < 1
            ? (descriptor.width * scale).round().clamp(1, 512)
            : descriptor.width,
        targetHeight: scale < 1
            ? (descriptor.height * scale).round().clamp(1, 512)
            : descriptor.height,
      );
      image = (await codec.getNextFrame()).image;
      final result = await image.toByteData(format: ui.ImageByteFormat.png);
      if (result == null || result.lengthInBytes > 2 * 1024 * 1024) {
        throw const ProfilePhotoException('Choose a smaller image.');
      }
      return result.buffer.asUint8List(
        result.offsetInBytes,
        result.lengthInBytes,
      );
    } catch (_) {
      throw const ProfilePhotoException(
        'Choose a supported photo and try again.',
      );
    } finally {
      image?.dispose();
      codec?.dispose();
      descriptor?.dispose();
      buffer?.dispose();
    }
  }

  Future<void> save(String owner, String child, Uint8List? bytes) async {
    _authorize(owner);
    final normalized = bytes == null ? null : await normalize(bytes);
    final file = await _file(owner, child);
    await file.parent.create(recursive: true);
    _authorize(owner);
    // Synchronous commit after the last authorization check prevents a logout
    // interleaving between the check and rename/delete. Files are <=2 MB.
    if (normalized == null) {
      if (file.existsSync()) file.deleteSync();
    } else {
      final pending = File('${file.path}.pending');
      try {
        pending.writeAsBytesSync(normalized, flush: true);
        pending.renameSync(file.path);
      } finally {
        if (pending.existsSync()) pending.deleteSync();
      }
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _closed = true;
    super.dispose();
  }
}
