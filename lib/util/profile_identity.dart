// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.
// Contains parts adapted from GymMane 2.7.0 (Copyright (C) 2026 InlitX,
// GPL-3.0-only with its section 7(b) attribution term). See CREDITS.md.

import 'package:material_ui/material_ui.dart';

import '../models/user_settings.dart';

/// The three seal badges the reference app offers, in its order.
const List<String> kProfileBadges = <String>['gold', 'blue', 'green'];

const Color goldBadgeColor = Color(0xFFE8B84B);
const Color blueBadgeColor = Color(0xFF4A9EEB);
const Color greenBadgeColor = Color(0xFF54B979);

Color profileBadgeColor(String id) => switch (id) {
  'blue' => blueBadgeColor,
  'green' => greenBadgeColor,
  _ => goldBadgeColor,
};

String profileBadgeName(String id) => switch (id) {
  'blue' => 'Blue badge',
  'green' => 'Green badge',
  _ => 'Gold badge',
};

/// The handle shown under the name: the saved one, or a name-based fallback
/// exactly like GymMane's `profileHandle`.
String profileHandleOf(UserSettings settings) {
  final String own = settings.handle.trim();
  if (own.isNotEmpty) return own;
  final String source = settings.name.trim().isEmpty
      ? 'athlete'
      : settings.name.trim();
  final String from = source.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
  return from.isEmpty ? 'athlete' : from;
}

/// Usernames may be lower, upper or mixed case. Only the leading `@` and
/// characters that cannot appear in a handle are removed.
String sanitiseProfileHandle(String value) => value
    .trim()
    .replaceAll(RegExp(r'^@+'), '')
    .replaceAll(RegExp(r'[^A-Za-z0-9_.]'), '');
