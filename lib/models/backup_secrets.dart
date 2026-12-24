// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'dart:convert';

/// API keys that can travel with a ZIP backup in a plain-text `.env` file.
///
/// The keys are never part of `backup.json`. They are written only when the
/// user chooses "include API keys" at export time, and the app warns that the
/// `.env` is not encrypted. A normal ZIP and a normal JSON backup contain no
/// keys at all.
class BackupSecrets {
  const BackupSecrets({
    this.gemini = '',
    this.groq = '',
    this.usda = '',
    this.spoonacular = '',
  });

  static const String entryName = '.env';
  static const String geminiEnv = 'GEMINI_API_KEY';
  static const String groqEnv = 'GROQ_API_KEY';
  static const String usdaEnv = 'USDA_API_KEY';
  static const String spoonacularEnv = 'SPOONACULAR_API_KEY';

  static const Set<String> knownNames = <String>{
    geminiEnv,
    groqEnv,
    usdaEnv,
    spoonacularEnv,
  };

  final String gemini;
  final String groq;
  final String usda;
  final String spoonacular;

  bool get isEmpty =>
      gemini.trim().isEmpty &&
      groq.trim().isEmpty &&
      usda.trim().isEmpty &&
      spoonacular.trim().isEmpty;

  bool get isNotEmpty => !isEmpty;

  int get count => <String>[
    gemini,
    groq,
    usda,
    spoonacular,
  ].where((String value) => value.trim().isNotEmpty).length;

  List<String> get labels => <String>[
    if (gemini.trim().isNotEmpty) 'Gemini',
    if (groq.trim().isNotEmpty) 'Groq',
    if (usda.trim().isNotEmpty) 'USDA',
    if (spoonacular.trim().isNotEmpty) 'Spoonacular',
  ];

  String get summary => labels.join(', ');

  /// The `.env` body. Values are quoted only when they contain a character
  /// that a dotenv reader would split on.
  String toEnv() {
    final StringBuffer out = StringBuffer()
      ..writeln('# GymFi API keys')
      ..writeln('# PLAIN TEXT. Anyone with this ZIP can use these keys.')
      ..writeln('# Keep this file private and rotate the keys if it leaks.');
    void add(String name, String value) {
      final String clean = value.trim();
      if (clean.isEmpty) return;
      out.writeln('$name=${_quoteIfNeeded(clean)}');
    }

    add(geminiEnv, gemini);
    add(groqEnv, groq);
    add(usdaEnv, usda);
    add(spoonacularEnv, spoonacular);
    return out.toString();
  }

  /// Reads only the four known names. Unknown lines and comments are ignored,
  /// so a hand-edited `.env` cannot inject another setting.
  factory BackupSecrets.fromEnv(String raw) {
    final Map<String, String> values = <String, String>{};
    for (final String line in const LineSplitter().convert(raw)) {
      final String trimmed = line.trim();
      if (trimmed.isEmpty || trimmed.startsWith('#')) continue;
      final int equals = trimmed.indexOf('=');
      if (equals <= 0) continue;
      final String name = trimmed.substring(0, equals).trim();
      if (!knownNames.contains(name)) continue;
      String value = trimmed.substring(equals + 1).trim();
      if (value.length >= 2 &&
          ((value.startsWith('"') && value.endsWith('"')) ||
              (value.startsWith("'") && value.endsWith("'")))) {
        value = value.substring(1, value.length - 1);
        if (value.startsWith('"')) {
          // The exporter uses JSON quoting for the rare value with spaces.
          try {
            final Object? decoded = jsonDecode('"$value"');
            if (decoded is String) value = decoded;
          } catch (_) {
            // Keep the unquoted value when a hand edit is not valid JSON.
          }
        }
      }
      value = value.replaceAll(RegExp(r'[\r\n]'), '').trim();
      if (value.length > 4096) continue;
      if (value.isNotEmpty) values[name] = value;
    }
    return BackupSecrets(
      gemini: values[geminiEnv] ?? '',
      groq: values[groqEnv] ?? '',
      usda: values[usdaEnv] ?? '',
      spoonacular: values[spoonacularEnv] ?? '',
    );
  }

  BackupSecrets copyWith({
    String? gemini,
    String? groq,
    String? usda,
    String? spoonacular,
  }) => BackupSecrets(
    gemini: gemini ?? this.gemini,
    groq: groq ?? this.groq,
    usda: usda ?? this.usda,
    spoonacular: spoonacular ?? this.spoonacular,
  );

  /// A mask for a confirmation sheet. It shows the last four characters only.
  static String mask(String value) {
    final String clean = value.trim();
    if (clean.isEmpty) return '';
    if (clean.length <= 4) return '••••';
    return '••••${clean.substring(clean.length - 4)}';
  }

  static String _quoteIfNeeded(String value) {
    if (RegExp(r'^[A-Za-z0-9._~+/=-]+$').hasMatch(value)) return value;
    return jsonEncode(value);
  }
}
