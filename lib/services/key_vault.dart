// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Small interface so tests can use an in-memory vault and the app can use the
/// platform keychain / keystore.
abstract interface class KeyVault {
  Future<String?> read(String key);
  Future<bool> write(String key, String value);
  Future<void> delete(String key);
}

/// Platform secure storage: Android Keystore, iOS Keychain, Windows DPAPI,
/// macOS Keychain. A missing platform plugin is reported as a failed write, so
/// the caller can keep the key only in memory and tell the user.
class SecureKeyVault implements KeyVault {
  const SecureKeyVault();

  static const FlutterSecureStorage _storage = FlutterSecureStorage();

  @override
  Future<String?> read(String key) async {
    try {
      return await _storage.read(key: key);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<bool> write(String key, String value) async {
    try {
      if (value.trim().isEmpty) {
        await _storage.delete(key: key);
      } else {
        await _storage.write(key: key, value: value);
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> delete(String key) async {
    try {
      await _storage.delete(key: key);
    } catch (_) {
      // Nothing to remove, or the platform has no store.
    }
  }
}

/// Test / fallback vault. It keeps values for the life of the process only.
class MemoryKeyVault implements KeyVault {
  MemoryKeyVault([Map<String, String>? initial])
    : values = <String, String>{...?initial};

  final Map<String, String> values;

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<bool> write(String key, String value) async {
    if (value.trim().isEmpty) {
      values.remove(key);
    } else {
      values[key] = value;
    }
    return true;
  }

  @override
  Future<void> delete(String key) async {
    values.remove(key);
  }
}

/// Names used in the vault. They never appear in a backup.
class VaultKeys {
  const VaultKeys._();

  static const String aiGemini = 'gymfi.ai.gemini';
  static const String aiGroq = 'gymfi.ai.groq';

  /// Retired xAI key from builds before R33. It is deleted on load and is
  /// never read as a Groq key.
  static const String aiGrokLegacy = 'gymfi.ai.grok';
  static const String foodUsda = 'gymfi.food.usda';
  static const String foodSpoonacular = 'gymfi.food.spoonacular';
}
