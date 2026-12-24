// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'package:flutter_test/flutter_test.dart';
import 'package:gymfi_flutter/app.dart';
import 'package:gymfi_flutter/state/app_state.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Regression test for the yellow-and-black overflow stripes on onboarding
/// steps 1 and 2. The hero was taller than its fixed slot at short windows.

Future<AppState> _fresh() async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  return AppState.bootstrap();
}

Future<void> _pumpStep(WidgetTester tester, String label, String where) async {
  final Object? error = tester.takeException();
  expect(error, isNull, reason: 'overflow after $where');
  await tester.tap(find.text(label));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('the keyboard does not cover the name step action',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 760);
    tester.view.devicePixelRatio = 1;
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);
    final AppState state = await _fresh();
    await tester.pumpWidget(GymFiApp(state: state));
    await tester.pump(const Duration(milliseconds: 300));

    await tester.enterText(find.byType(TextField).first, 'Ardit');
    await tester.pump();

    // Scaffold shrinks by the 300 px inset, so NEXT must sit above 460.
    final Rect next = tester.getRect(find.text('NEXT'));
    expect(next.bottom, lessThanOrEqualTo(460));
    await tester.tap(find.text('NEXT'));
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  for (final Size size in const <Size>[
    Size(430, 932),
    Size(430, 760),
    Size(430, 620),
    Size(400, 560),
  ]) {
    testWidgets('onboarding has no overflow at ${size.width.toInt()}x${size.height.toInt()}',
        (WidgetTester tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final AppState state = await _fresh();
      await tester.pumpWidget(GymFiApp(state: state));
      await tester.pump(const Duration(milliseconds: 300));

      // A name and a goal are required, so the walk gives both.
      await tester.enterText(find.byType(TextField).first, 'Ardit');
      await tester.pump();
      await _pumpStep(tester, 'NEXT', 'step 1');
      await _pumpStep(tester, 'LATER', 'step 2');
      final Finder buildMuscle = find.text('Build muscle');
      await tester.ensureVisible(buildMuscle);
      await tester.pump();
      await tester.tap(buildMuscle);
      await tester.pump();
      await _pumpStep(tester, 'NEXT', 'step 3');
      await _pumpStep(tester, 'NEXT', 'step 4');
      await _pumpStep(tester, 'NEXT', 'step 5');
      await _pumpStep(tester, 'NEXT', 'step 6');
      await _pumpStep(tester, 'START TRACKING', 'step 7');

      expect(tester.takeException(), isNull, reason: 'overflow after finishing');
      expect(find.text('CURRENT PROGRESS'), findsOneWidget);
    });
  }
}
