// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'dart:convert';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymfi_flutter/app.dart';
import 'package:gymfi_flutter/models/onboarding_draft.dart';
import 'package:gymfi_flutter/screens/onboarding_screen.dart';
import 'package:gymfi_flutter/state/app_state.dart';
import 'package:gymfi_flutter/theme/app_colors.dart';
import 'package:gymfi_flutter/theme/app_theme.dart';
import 'package:gymfi_flutter/util/profile_photo.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A real 1x1 PNG, so the photo preview decodes in the test.
final Uint8List _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
);

Future<AppState> _state() async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  return AppState.bootstrap();
}

Future<void> _pumpOnboarding(
  WidgetTester tester,
  AppState state, {
  Future<Uint8List?> Function(BuildContext)? pickPhoto,
}) async {
  tester.view.physicalSize = const Size(430, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    AppScope(
      state: state,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(AppColors.light),
        home: OnboardingScreen(
          draft: state.onboardingDraft,
          photoPicker: pickPhoto,
        ),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  testWidgets('a draft resumes the same step with every answer', (
    WidgetTester tester,
  ) async {
    final AppState state = await _state();
    state.saveOnboardingDraft(
      const OnboardingDraft(
        step: 6,
        name: 'Ardit',
        goal: 'build',
        unitSystem: 'lb',
        sex: 'female',
        age: 31,
        heightCm: 180,
        weightKg: 80,
        weeklyGoal: 5,
        dailyCalories: 2600,
        dailyProtein: 170,
      ),
    );

    await _pumpOnboarding(tester, state);

    expect(find.text('STEP 7 OF 7'), findsOneWidget);
    expect(find.text('Calories & protein'), findsOneWidget);
    expect(find.text('START TRACKING'), findsOneWidget);
    final Finder calories = find.descendant(
      of: find.byKey(const ValueKey<String>('onboarding-calories')),
      matching: find.byType(TextField),
    );
    expect(tester.widget<TextField>(calories).controller!.text, '2600');
  });

  testWidgets('a photo pick keeps setup open and saves a draft', (
    WidgetTester tester,
  ) async {
    final AppState state = await _state();
    await _pumpOnboarding(
      tester,
      state,
      pickPhoto: (BuildContext _) async => _png,
    );

    await tester.enterText(find.byType(TextField).first, 'Ardit');
    await tester.pump();
    await tester.tap(find.text('NEXT'));
    await tester.pumpAndSettle();
    expect(find.text('STEP 2 OF 7'), findsOneWidget);

    await tester.tap(find.text('Add a photo'));
    await tester.pumpAndSettle();

    // Still in setup: the remaining questions are not replaced by the profile.
    expect(find.text('STEP 2 OF 7'), findsOneWidget);
    expect(state.settings.name, isEmpty);
    expect(state.settings.onboardingComplete, isFalse);
    expect(state.settings.isConfigured, isFalse);
    expect(state.onboardingDraft.name, 'Ardit');
    expect(state.onboardingDraft.step, 1);
    expect(state.onboardingDraft.photo, isNotEmpty);
  });

  testWidgets('finishing writes every draft answer into settings', (
    WidgetTester tester,
  ) async {
    final AppState state = await _state();
    final String photo = encodeProfilePhoto(_png);
    state.saveOnboardingDraft(
      OnboardingDraft(
        step: 6,
        name: 'Ardit',
        photo: photo,
        goal: 'build',
        unitSystem: 'lb',
        sex: 'female',
        age: 31,
        heightCm: 180,
        weightKg: 80,
        weeklyGoal: 5,
        dailyCalories: 2600,
        dailyProtein: 170,
      ),
    );
    tester.view.physicalSize = const Size(430, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(GymFiApp(state: state));
    await tester.pump();

    await tester.tap(find.text('START TRACKING'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(state.settings.onboardingComplete, isTrue);
    expect(state.settings.name, 'Ardit');
    expect(state.settings.photo, isNotEmpty);
    expect(state.settings.goal, 'build');
    expect(state.settings.unit, 'lb');
    expect(state.settings.sex, 'female');
    expect(state.settings.age, 31);
    expect(state.settings.heightCm, 180);
    expect(state.settings.weightKg, 80);
    expect(state.settings.weeklyGoal, 5);
    expect(state.settings.dailyCalories, 2600);
    expect(state.settings.dailyProtein, 170);
    expect(state.onboardingDraft.hasContent, isFalse);
    expect(find.byType(OnboardingScreen), findsNothing);
  });
}
