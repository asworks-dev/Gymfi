// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'package:flutter_test/flutter_test.dart';
import 'package:gymfi_flutter/theme/app_colors.dart';
import 'package:gymfi_flutter/widgets/month_calendar.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('fills every marked day and leaves the rest empty', (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MonthCalendar(
            month: DateTime(2026, 12),
            markedDays: <int>{3, 5, 7, 8},
            onTapDay: (DateTime _) {},
          ),
        ),
      ),
    );

    final Iterable<Container> filled = tester.widgetList<Container>(find.byType(Container)).where(
      (Container container) {
        final Decoration? decoration = container.decoration;
        return decoration is BoxDecoration &&
            decoration.shape == BoxShape.circle &&
            decoration.color == AppColors.light.primary;
      },
    );

    expect(filled.length, 4);
    expect(find.text('3'), findsOneWidget);
    expect(find.text('5'), findsOneWidget);
    expect(find.text('31'), findsOneWidget);
  });
}
