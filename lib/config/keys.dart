// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

/// API credentials.
///
/// No live credential is compiled into the app. AI and food database keys are
/// entered in Settings → API keys and stored on the device. A release build can
/// supply public demo keys at build time; they are still extractable, so treat
/// them as public and rotate them.
///
/// ```
/// flutter build apk --dart-define=USDA_API_KEY=... --dart-define=SPOONACULAR_API_KEY=...
/// ```
class AppKeys {
  const AppKeys._();

  static const String _builtInUsda = String.fromEnvironment(
    'USDA_API_KEY',
    defaultValue: '',
  );

  /// Spoonacular free tier: 50 points/day, product search costs 1 + 1 per
  /// result, so the app requests at most three products per search.
  static const String _builtInSpoonacular = String.fromEnvironment(
    'SPOONACULAR_API_KEY',
    defaultValue: '',
  );

  static String _usda = '';
  static String _spoonacular = '';

  /// The key requests should use: the user's key when one is saved, otherwise
  /// the bundled build-time default.
  static String get usda =>
      _usda.trim().isNotEmpty ? _usda.trim() : _builtInUsda;

  static String get spoonacular => _spoonacular.trim().isNotEmpty
      ? _spoonacular.trim()
      : _builtInSpoonacular;

  /// True when the active key came from Settings, not from the build.
  static bool get hasCustomUsda => _usda.trim().isNotEmpty;
  static bool get hasCustomSpoonacular => _spoonacular.trim().isNotEmpty;

  static bool get hasUsda => usda.trim().isNotEmpty;
  static bool get hasSpoonacular => spoonacular.trim().isNotEmpty;

  /// Called on load and whenever the user saves a database key, so the
  /// services pick the new value without a restart.
  static void applyFoodKeys({
    required String usda,
    required String spoonacular,
  }) {
    _usda = usda.trim();
    _spoonacular = spoonacular.trim();
  }
}
