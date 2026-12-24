// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

/// Writes progress photos as JPEG files under the app support directory and
/// hands back absolute paths, so progress photos never bloat preferences.
class PhotoStore {
  /// [folder] is for tests and tools. The app uses the platform support
  /// directory so the files survive an update.
  const PhotoStore({this.baseFolder});

  final Directory? baseFolder;

  Future<String> store(Uint8List bytes, String extension) =>
      _write(bytes, extension, 'progress_photos');

  /// A demo clip for a custom exercise, kept next to the progress photos.
  Future<String> storeVideo(Uint8List bytes, String extension) =>
      _write(bytes, extension, 'exercise_media');

  Future<String> _write(
    Uint8List bytes,
    String extension,
    String folder,
  ) async {
    final Directory base = baseFolder ?? await getApplicationSupportDirectory();
    final Directory dir = Directory(
      '${base.path}${Platform.pathSeparator}$folder',
    );
    if (!dir.existsSync()) {
      await dir.create(recursive: true);
    }
    final String path =
        '${dir.path}${Platform.pathSeparator}${const Uuid().v4()}.$extension';
    await File(path).writeAsBytes(bytes, flush: true);
    return path;
  }

  /// Normalises a stored reference into a portable data URL for backups.
  /// Images and exercise demo clips keep their real MIME type, so a restored
  /// PNG stays a PNG and a video stays playable.
  Future<String> toDataUrl(String ref) async {
    if (ref.startsWith('data:')) return ref;
    if (ref.isEmpty || ref.startsWith('http')) return ref;
    try {
      final File file = ref.startsWith('file://')
          ? File.fromUri(Uri.parse(ref))
          : File(ref);
      if (!file.existsSync()) return '';
      final String mime = _mimeOfPath(ref);
      return 'data:$mime;base64,${base64Encode(await file.readAsBytes())}';
    } catch (_) {
      // One unreadable photo must not stop the whole export. The record stays
      // in the backup and the Data page reports that its image is missing.
      return '';
    }
  }

  /// Converts a backup data URL back into a local file reference.
  Future<String> fromDataUrl(String dataUrl) async {
    if (!dataUrl.startsWith('data:')) return dataUrl;
    final int comma = dataUrl.indexOf(',');
    if (comma < 0) return dataUrl;
    try {
      final Uint8List bytes = base64Decode(dataUrl.substring(comma + 1));
      final String header = dataUrl.substring(5, comma);
      final String mime = header.split(';').first.toLowerCase();
      final String extension = _extensionOfMime(mime);
      if (mime.startsWith('video/')) {
        return await storeVideo(bytes, extension);
      }
      return await store(bytes, extension);
    } catch (_) {
      // If the file system is full or unavailable, keep the data URL. The
      // photo still renders, so a restore never silently loses an image.
      return dataUrl;
    }
  }

  static String _mimeOfPath(String path) {
    final String extension = path.split('.').last.toLowerCase();
    return switch (extension) {
      'png' => 'image/png',
      'gif' => 'image/gif',
      'webp' => 'image/webp',
      'heic' => 'image/heic',
      'heif' => 'image/heif',
      'mp4' => 'video/mp4',
      'mov' => 'video/quicktime',
      'm4v' => 'video/x-m4v',
      'webm' => 'video/webm',
      _ => 'image/jpeg',
    };
  }

  static String _extensionOfMime(String mime) {
    return switch (mime) {
      'image/png' => 'png',
      'image/gif' => 'gif',
      'image/webp' => 'webp',
      'video/mp4' => 'mp4',
      'video/quicktime' => 'mov',
      'video/x-m4v' => 'm4v',
      'video/webm' => 'webm',
      _ => 'jpg',
    };
  }

  ImageProvider image(String ref) {
    if (ref.startsWith('data:')) {
      final int comma = ref.indexOf(',');
      if (comma > 0) {
        return MemoryImage(base64Decode(ref.substring(comma + 1)));
      }
    }
    return FileImage(File(ref));
  }

  Future<void> delete(String ref) async {
    if (ref.startsWith('data:')) return;
    final File file = File(ref);
    if (file.existsSync()) {
      await file.delete();
    }
  }
}
