// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'package:flutter_test/flutter_test.dart';
import 'package:gymfi_flutter/data/exercise_catalog.dart';
import 'package:gymfi_flutter/models/catalog_exercise.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the bundled library loads', () async {
    final List<CatalogExercise> list = await ExerciseCatalog.load();
    expect(list.length, greaterThan(450));
    expect(list.first.name, isNotEmpty);
    expect(list.where((CatalogExercise e) => e.art.isNotEmpty).length, greaterThan(400));
  });

  test('the filter matches names, body parts and equipment', () async {
    final List<CatalogExercise> list = await ExerciseCatalog.load();
    final List<CatalogExercise> bench =
        filterExercises(list, query: 'barbell bench');
    expect(bench.any((CatalogExercise e) => e.name == 'Barbell Bench Press'), isTrue);

    final List<CatalogExercise> legs = filterExercises(list, group: 'Legs');
    expect(legs, isNotEmpty);
    expect(legs.every((CatalogExercise e) => e.muscles.any((m) => muscleGroupOf(m) == 'Legs')), isTrue);

    final List<CatalogExercise> bodyweight =
        filterExercises(list, equipment: 'Bodyweight');
    expect(bodyweight, isNotEmpty);
    expect(bodyweight.every((CatalogExercise e) => e.equipment == 'Bodyweight'), isTrue);
  });
}
