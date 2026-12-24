// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

/// A second, file-based copy of the local vault.
///
/// The preferences/cache layer is fast. This layer is the durable folder copy
/// the owner asked for: if the cache is missing or corrupt, the app can read
/// the same keys from disk.
abstract interface class LocalMirror {
  /// False on web and on a platform where no app folder is available.
  bool get isEnabled;

  Future<Map<String, String>> readAll();

  Future<String?> read(String key);

  Future<bool> write(String key, String value);

  Future<void> clear();
}

/// No-op mirror for web and tests that do not inject one.
class NullMirror implements LocalMirror {
  const NullMirror();

  @override
  bool get isEnabled => false;

  @override
  Future<Map<String, String>> readAll() async => const <String, String>{};

  @override
  Future<String?> read(String key) async => null;

  @override
  Future<bool> write(String key, String value) async => true;

  @override
  Future<void> clear() async {}
}
