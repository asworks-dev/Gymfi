// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'package:flutter_test/flutter_test.dart';
import 'package:gymfi_flutter/data/body_art.dart';
import 'package:gymfi_flutter/data/body_svg.dart';
import 'package:gymfi_flutter/data/body_svg_female.dart';
import 'package:gymfi_flutter/util/svg_path.dart';

void main() {
  test('the bundled body paths parse into real geometry', () {
    final double width = svgPath(bodyBaseMain.first).getBounds().width;
    expect(width, greaterThan(0));

    for (final List<String> paths in muscleFills.values) {
      for (final String data in paths) {
        expect(svgPath(data).getBounds().isEmpty, isFalse);
      }
    }
  });

  test('every painted region can also be tapped', () {
    // The lower back was painted but had no hit shape, so a tap there did
    // nothing. Both maps must cover the same regions.
    expect(muscleHits.keys, containsAll(muscleFills.keys));
    expect(femaleHits.keys, containsAll(femaleFills.keys));
  });

  test('both silhouettes expose the same muscle regions', () {
    expect(maleBody.id, 'm');
    expect(femaleBody.id, 'f');
    expect(femaleBody.headCut, greaterThan(0));
    expect(femaleBody.fills.keys.toSet(), maleBody.fills.keys.toSet());
    expect(bodyArtFor('female'), same(femaleBody));
    expect(bodyArtFor('male'), same(maleBody));
  });
}
