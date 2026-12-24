// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'json_helpers.dart';

/// A PR the user logged by hand because it was not in a training session.
///
/// The weight is stored in kilograms so a unit switch never rewrites history.
/// [liftId] is set only when the exercise matches a reference lift, which is
/// what lets the PR move a muscle rank. Any other exercise is still saved, with
/// [exerciseName] and [muscleId] so it appears in that muscle's history.
class ManualLift {
  const ManualLift({
    required this.id,
    required this.liftId,
    required this.weightKg,
    required this.reps,
    required this.date,
    this.exerciseName = '',
    this.muscleId = '',
  });

  final String id;

  /// A [LiftStandard.id] from `lib/strength/standards.dart`, or empty.
  final String liftId;
  final double weightKg;
  final int reps;

  /// `yyyy-MM-dd`.
  final String date;

  /// The exercise the user picked, e.g. `Incline Dumbbell Press`.
  final String exerciseName;

  /// The exercise's primary muscle, e.g. `chest`.
  final String muscleId;

  factory ManualLift.fromJson(Map<String, dynamic> json) => ManualLift(
        id: jStr(json['id']),
        liftId: jStr(json['liftId']),
        weightKg: jNum(json['weightKg']),
        reps: jInt(json['reps']),
        date: jStr(json['date']),
        exerciseName: jStr(json['exerciseName']),
        muscleId: jStr(json['muscleId']),
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'liftId': liftId,
        'weightKg': weightKg,
        'reps': reps,
        'date': date,
        if (exerciseName.isNotEmpty) 'exerciseName': exerciseName,
        if (muscleId.isNotEmpty) 'muscleId': muscleId,
      };
}
