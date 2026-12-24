// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'package:flutter_test/flutter_test.dart';
import 'package:gymfi_flutter/models/app_backup.dart';
import 'package:gymfi_flutter/models/custom_food.dart';
import 'package:gymfi_flutter/models/food_entry.dart';
import 'package:gymfi_flutter/models/progress_photo.dart';
import 'package:gymfi_flutter/models/recipe.dart';
import 'package:gymfi_flutter/models/user_settings.dart';
import 'package:gymfi_flutter/models/weight_entry.dart';
import 'package:gymfi_flutter/models/workout.dart';

void main() {
  group('UserSettings', () {
    test('round trips through JSON', () {
      const UserSettings settings = UserSettings(
        dailyCalories: 2800,
        dailyProtein: 170,
        name: 'Ardit',
        unitSystem: 'lb',
        sex: 'female',
        age: 31,
        heightCm: 168,
        weightKg: 62,
        weeklyGoal: 5,
        goal: 'build',
        onboardingComplete: true,
      );
      final UserSettings copy = UserSettings.fromJson(settings.toJson());
      expect(copy.dailyCalories, 2800);
      expect(copy.dailyProtein, 170);
      expect(copy.name, 'Ardit');
      expect(copy.unit, 'lb');
      expect(copy.sex, 'female');
      expect(copy.age, 31);
      expect(copy.heightCm, 168);
      expect(copy.weightKg, 62);
      expect(copy.weeklyGoal, 5);
      expect(copy.goal, 'build');
      expect(copy.isConfigured, isTrue);
    });

    test('the collapsed photo preference round trips through JSON', () {
      const UserSettings settings = UserSettings(photosCollapsed: true);
      expect(UserSettings.fromJson(settings.toJson()).photosCollapsed, isTrue);
      expect(const UserSettings().photosCollapsed, isFalse);
    });

    test('tolerates missing and stringly typed values', () {
      final UserSettings settings = UserSettings.fromJson(<String, dynamic>{
        'dailyCalories': '3200',
        'name': 'Sam',
      });
      expect(settings.dailyCalories, 3200);
      expect(settings.dailyProtein, 150);
      expect(settings.unit, 'kg');
      expect(settings.weeklyGoal, 4);
      expect(settings.isConfigured, isTrue);
    });

    test('skip can finish onboarding without a name', () {
      const UserSettings settings = UserSettings(onboardingComplete: true);
      expect(settings.isConfigured, isTrue);
    });

    test('profile photo survives JSON', () {
      const String dataUrl = 'data:image/jpeg;base64,/9j/4AAQSkZJRg==';
      const UserSettings settings = UserSettings(
        name: 'Ardit',
        photo: dataUrl,
        onboardingComplete: true,
      );
      final UserSettings copy = UserSettings.fromJson(settings.toJson());
      expect(copy.photo, dataUrl);
      expect(copy.name, 'Ardit');
    });
  });

  group('FoodEntry', () {
    test('round trips every macro and the timestamp', () {
      const FoodEntry entry = FoodEntry(
        id: 'a1',
        name: 'Chicken Breast',
        calories: 165,
        protein: 31,
        carbs: 0,
        fats: 3.6,
        sodium: 74,
        amount: 100,
        amountType: 'grams',
        timestamp: 1717000000000,
      );
      final FoodEntry copy = FoodEntry.fromJson(entry.toJson());
      expect(copy.name, 'Chicken Breast');
      expect(copy.protein, 31);
      expect(copy.fats, 3.6);
      expect(copy.amountType, 'grams');
      expect(copy.timestamp, 1717000000000);
      expect(copy.dateTime.millisecondsSinceEpoch, 1717000000000);
    });

    test('builds from a draft with a generated id and timestamp', () {
      const FoodDraft draft = FoodDraft(
        name: 'Oats',
        amount: 80,
        amountType: 'grams',
        calories: 300,
        protein: 10,
        carbs: 54,
        fats: 6,
        sodium: 2,
      );
      final FoodEntry entry = FoodEntry.fromDraft(
        draft,
        id: 'id-1',
        timestamp: 42,
      );
      expect(entry.id, 'id-1');
      expect(entry.calories, 300);
      expect(entry.timestamp, 42);
    });

    test('draft scaling multiplies every nutrient', () {
      const FoodDraft draft = FoodDraft(
        name: 'Rice',
        amount: 100,
        amountType: 'grams',
        calories: 130,
        protein: 2.7,
        carbs: 28,
        fats: 0.3,
        sodium: 1,
      );
      final FoodDraft doubled = draft.scaled(2);
      expect(doubled.calories, 260);
      expect(doubled.carbs, 56);
      expect(doubled.amount, 100);
    });
  });

  group('CustomFood', () {
    test('round trips and converts per serving values to per 100 g', () {
      const CustomFood food = CustomFood(
        id: 'c1',
        name: 'Protein Shake',
        calories: 240,
        protein: 48,
        carbs: 6,
        fats: 3,
        sodium: 200,
        servingSizeGrams: 60,
        servingUnitName: 'Scoop',
      );
      final CustomFood copy = CustomFood.fromJson(food.toJson());
      expect(copy.name, 'Protein Shake');
      expect(copy.unitName, 'Scoop');
      expect(copy.per100(240), closeTo(400, 0.001));
      expect(copy.per100(48), closeTo(80, 0.001));
    });

    test('falls back to a 100 g serving when the size is unusable', () {
      const CustomFood food = CustomFood(
        id: 'c2',
        name: 'Mystery',
        calories: 100,
        protein: 10,
        carbs: 10,
        fats: 0,
        sodium: 0,
        servingSizeGrams: 0,
      );
      expect(food.per100(100), closeTo(100, 0.001));
      expect(food.unitName, 'Serving');
    });
  });

  group('Recipe', () {
    test('round trips ingredients and sums calories', () {
      const RecipeIngredient oats = RecipeIngredient(
        id: 'i1',
        name: 'Oats',
        amount: 80,
        calories: 300,
        protein: 10,
        carbs: 54,
        fats: 6,
        sodium: 2,
        amountType: 'grams',
      );
      const RecipeIngredient whey = RecipeIngredient(
        id: 'i2',
        name: 'Whey',
        amount: 1,
        calories: 120,
        protein: 24,
        carbs: 3,
        fats: 1,
        sodium: 80,
        amountType: 'Scoop',
      );
      const Recipe recipe = Recipe(
        id: 'r1',
        name: 'Protein Oats',
        ingredients: <RecipeIngredient>[oats, whey],
        instructions: 'Mix hot water.',
        timestamp: 99,
      );
      final Recipe copy = Recipe.fromJson(recipe.toJson());
      expect(copy.ingredients.length, 2);
      expect(copy.calories, 420);
      expect(copy.instructions, 'Mix hot water.');
      expect(copy.ingredients.first.amountType, 'grams');
    });

    test('scaledTo always computes from the original amounts', () {
      const RecipeIngredient ingredient = RecipeIngredient(
        id: 'i3',
        name: 'Rice',
        amount: 100,
        calories: 130,
        protein: 2.7,
        carbs: 28,
        fats: 0.3,
        sodium: 1,
        amountType: 'grams',
      );
      final RecipeIngredient first = ingredient.scaledTo(200);
      // A second edit must start from `ingredient`, not `first`, or it doubles twice.
      final RecipeIngredient second = ingredient.scaledTo(300);
      expect(first.calories, 260);
      expect(second.calories, 390);
      expect(second.calories, isNot(780));
    });
  });

  group('Workout models', () {
    test('split round trips days and exercises', () {
      const WorkoutSplit split = WorkoutSplit(
        name: 'PPL',
        isConfigured: true,
        days: <WorkoutDay>[
          WorkoutDay(
            id: 'd1',
            title: 'Push Day',
            exercises: <Exercise>[
              Exercise(
                id: 'e1',
                name: 'Bench Press',
                sets: 4,
                reps: '8-10',
                weight: 80,
                unit: 'kg',
              ),
            ],
          ),
        ],
      );
      final WorkoutSplit copy = WorkoutSplit.fromJson(split.toJson());
      expect(copy.isConfigured, isTrue);
      expect(copy.days.single.title, 'Push Day');
      expect(copy.days.single.exercises.single.reps, '8-10');
      expect(copy.days.single.exercises.single.weight, 80);
    });

    test('empty day lists fall back to the default split', () {
      final WorkoutSplit split = WorkoutSplit.fromJson(<String, dynamic>{
        'days': <dynamic>[],
      });
      expect(split.days.length, 3);
      expect(split.days.first.title, 'Push Day');
    });

    test('workout log round trips', () {
      const WorkoutLog log = WorkoutLog(
        id: 'l1',
        date: '2026-12-08',
        dayId: 'd1',
        dayTitle: 'Push Day',
        exercises: <Exercise>[
          Exercise(
            id: 'e1',
            name: 'Bench Press',
            sets: 3,
            reps: '10',
            weight: 60,
            unit: 'kg',
          ),
        ],
      );
      final WorkoutLog copy = WorkoutLog.fromJson(log.toJson());
      expect(copy.date, '2026-12-08');
      expect(copy.exercises.single.name, 'Bench Press');
    });
  });

  group('Weight and photo models', () {
    test('weight entry round trips and normalises the unit', () {
      const WeightEntry entry = WeightEntry(
        id: 'w1',
        date: '2026-12-08',
        weight: 78.4,
        unit: 'lbs',
      );
      final WeightEntry copy = WeightEntry.fromJson(entry.toJson());
      expect(copy.weight, 78.4);
      expect(copy.unit, 'lbs');
      expect(
        WeightEntry.fromJson(<String, dynamic>{'unit': 'stone'}).unit,
        'kg',
      );
    });

    test('progress photo round trips its reference', () {
      const ProgressPhoto photo = ProgressPhoto(
        id: 'p1',
        date: '2026-12-08',
        imageUrl: '/tmp/photo.jpg',
      );
      final ProgressPhoto copy = ProgressPhoto.fromJson(photo.toJson());
      expect(copy.imageUrl, '/tmp/photo.jpg');
      expect(copy.note, isEmpty);
    });

    test('progress photo note survives JSON', () {
      const ProgressPhoto photo = ProgressPhoto(
        id: 'p1',
        date: '2026-12-08',
        imageUrl: '/tmp/photo.jpg',
        note: 'First striations in the triceps',
      );
      final ProgressPhoto copy = ProgressPhoto.fromJson(photo.toJson());
      expect(copy.note, 'First striations in the triceps');
      expect(photo.toJson()['note'], 'First striations in the triceps');
      // A backup written before notes existed has no key and reads as blank.
      final ProgressPhoto old = ProgressPhoto.fromJson(<String, dynamic>{
        'id': 'p2',
        'date': '2026-11-01',
        'imageUrl': '/tmp/old.jpg',
      });
      expect(old.note, isEmpty);
    });
  });

  group('AppBackup', () {
    test('round trips a full vault including recipes', () {
      final AppBackup backup = AppBackup(
        timestamp: '2026-12-08T10:00:00.000Z',
        settings: const UserSettings(name: 'Ardit', dailyCalories: 2600),
        logs: <FoodEntry>[
          const FoodEntry(
            id: 'l1',
            name: 'Egg',
            calories: 70,
            protein: 6,
            carbs: 0,
            fats: 5,
            sodium: 70,
            amount: 1,
            amountType: 'Piece',
            timestamp: 1,
          ),
        ],
        customFoods: <CustomFood>[
          const CustomFood(
            id: 'c1',
            name: 'Shake',
            calories: 200,
            protein: 30,
            carbs: 5,
            fats: 2,
            sodium: 100,
            servingSizeGrams: 50,
          ),
        ],
        workoutSplit: WorkoutSplit.initial.copyWith(isConfigured: true),
        workoutLogs: const <WorkoutLog>[],
        weightEntries: <WeightEntry>[
          const WeightEntry(
            id: 'w1',
            date: '2026-12-08',
            weight: 80,
            unit: 'kg',
          ),
        ],
        progressPhotos: const <ProgressPhoto>[],
        recipes: <Recipe>[
          const Recipe(
            id: 'r1',
            name: 'Oats',
            ingredients: <RecipeIngredient>[],
            instructions: '',
            timestamp: 5,
          ),
        ],
      );

      final AppBackup copy = AppBackup.fromJson(backup.toJson());
      expect(copy.settings.name, 'Ardit');
      expect(copy.settings.unit, 'kg');
      expect(copy.settings.goal, 'maintain');
      expect(copy.logs.single.name, 'Egg');
      expect(copy.customFoods.single.name, 'Shake');
      expect(copy.weightEntries.single.weight, 80);
      expect(copy.recipes.single.name, 'Oats');
      expect(copy.workoutSplit.isConfigured, isTrue);
    });

    test('restores a legacy backup that has no recipes', () {
      final AppBackup backup = AppBackup.fromJson(<String, dynamic>{
        'version': '1.0',
        'timestamp': '2025-01-01T00:00:00.000Z',
        'settings': <String, dynamic>{'name': 'Legacy', 'dailyCalories': 2000},
      });
      expect(backup.settings.name, 'Legacy');
      expect(backup.recipes, isEmpty);
      expect(backup.logs, isEmpty);
      expect(backup.workoutSplit.days, isNotEmpty);
    });
  });
}
