// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'package:flutter_test/flutter_test.dart';
import 'package:gymfi_flutter/strength/ranking.dart';
import 'package:gymfi_flutter/strength/standards.dart';
import 'package:gymfi_flutter/widgets/medal_reveal.dart';
import 'package:gymfi_flutter/widgets/tier_medal.dart';
import 'package:gymfi_flutter/widgets/tier_style.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('every tier has its own colour', () {
    final List<int> values = <int>[
      for (final StrengthTier tier in kStrengthTiers) tierColor(tier.id).toARGB32(),
    ];
    expect(values.toSet().length, kStrengthTiers.length);
  });

  test('untrained and intermediate never read as the same grey', () {
    final Color untrained = tierColor('untrained');
    final Color intermediate = tierColor('intermediate');
    expect(untrained, isNot(intermediate));
    // Untrained is a pale grey, intermediate a dark steel: a clear step.
    expect(
      (untrained.computeLuminance() - intermediate.computeLuminance()).abs(),
      greaterThan(0.1),
    );
  });

  test('every tier has its own medal', () {
    expect(
      kTierMedalAssets.keys.toSet(),
      <String>{for (final StrengthTier tier in kStrengthTiers) tier.id},
    );
    for (final String tierId in kTierMedalAssets.keys) {
      expect(tierMedalAsset(tierId), endsWith('.png'));
    }
  });

  testWidgets('the award card drops the burst when motion is reduced', (
    WidgetTester tester,
  ) async {
    Future<void> show(bool reduceMotion) => tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MedalReveal(
            animation: const AlwaysStoppedAnimation<double>(0.4),
            placement: placementFor(112),
            subject: 'CHEST',
            reduceMotion: reduceMotion,
          ),
        ),
      ),
    );

    await show(false);
    expect(
      find.byKey(const ValueKey<String>('medal-burst')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('medal-reveal-medal')),
      findsOneWidget,
    );

    await show(true);
    expect(find.byKey(const ValueKey<String>('medal-burst')), findsNothing);
    expect(
      find.byKey(const ValueKey<String>('medal-reveal-medal')),
      findsOneWidget,
    );
  });

  test('the rim is darker than the fill it outlines', () {
    for (final StrengthTier tier in kStrengthTiers) {
      expect(
        tierRim(tier.id).computeLuminance(),
        lessThanOrEqualTo(tierColor(tier.id).computeLuminance()),
      );
    }
  });
}
