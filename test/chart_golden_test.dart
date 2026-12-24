// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymfi_flutter/theme/app_colors.dart';
import 'package:gymfi_flutter/theme/app_theme.dart';
import 'package:gymfi_flutter/widgets/charts.dart';

void main() {
  testWidgets('weight chart draws its x-axis labels', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(430, 340));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final List<WeightPoint> points = <WeightPoint>[
      for (int i = 0; i < 10; i++)
        WeightPoint(
          dateKey: '2026-12-0${i + 1}',
          label: 'Dec 0${i + 1}',
          weight: 77 + i * 0.2,
          hasPhotos: i == 2,
          isPlaceholder: false,
          photoCount: 0,
        ),
    ];

    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(AppColors.dark),
        home: Scaffold(
          backgroundColor: Colors.black,
          body: Center(
            child: SizedBox(
              width: 398,
              child: WeightChart(
                points: points,
                unit: 'kg',
                onTapPoint: (WeightPoint _) {},
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await expectLater(
      find.byType(WeightChart),
      matchesGoldenFile('goldens/weight_chart.png'),
    );
  });
}
