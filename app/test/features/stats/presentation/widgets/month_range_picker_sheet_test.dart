import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoardlib/core/theme/app_theme.dart';
import 'package:hoardlib/features/stats/presentation/widgets/month_range_picker_sheet.dart';

void main() {
  final fixedNow = DateTime(2026, 8, 15, 12, 0);

  Future<({DateTime start, DateTime end})?> openPicker(
    WidgetTester tester, {
    DateTime? initialStart,
    DateTime? initialEnd,
    int firstYear = 2020,
    Future<void> Function(({DateTime start, DateTime end})?)? onResult,
  }) async {
    ({DateTime start, DateTime end})? result;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme(),
        home: Scaffold(
          body: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () async {
                result = await showMonthRangePickerSheet(
                  context: context,
                  initialStart: initialStart,
                  initialEnd: initialEnd,
                  firstYear: firstYear,
                  now: fixedNow,
                );
                if (onResult != null) {
                  await onResult(result);
                }
              },
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    return result;
  }

  testWidgets('supports single-month selection with one tap and Apply', (
    WidgetTester tester,
  ) async {
    ({DateTime start, DateTime end})? picked;
    await openPicker(tester, onResult: (value) async => picked = value);

    await tester.tap(find.text('Mar'));
    await tester.pumpAndSettle();
    expect(find.text('Mar 2026 – Tap end month or Apply'), findsOneWidget);

    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();

    expect(picked, isNotNull);
    expect(picked!.start, DateTime(2026, 3, 1));
    expect(picked!.end, DateTime(2026, 3, 1));
  });

  testWidgets(
    'supports same-year range selection and auto-orders reverse taps',
    (WidgetTester tester) async {
      ({DateTime start, DateTime end})? picked;
      await openPicker(tester, onResult: (value) async => picked = value);

      // Tap Jun first, then Feb — should auto-order to Feb – Jun 2026.
      await tester.tap(find.text('Jun'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Feb'));
      await tester.pumpAndSettle();
      expect(find.text('Feb – Jun 2026'), findsOneWidget);

      await tester.tap(find.text('Apply'));
      await tester.pumpAndSettle();

      expect(picked, isNotNull);
      expect(picked!.start, DateTime(2026, 2, 1));
      expect(picked!.end, DateTime(2026, 6, 1));
    },
  );

  testWidgets('supports cross-year range selection via year navigation', (
    WidgetTester tester,
  ) async {
    ({DateTime start, DateTime end})? picked;
    await openPicker(tester, onResult: (value) async => picked = value);

    // Navigate to 2025, tap Nov, return to 2026, tap Feb.
    await tester.tap(find.byTooltip('Previous year'));
    await tester.pumpAndSettle();
    expect(find.text('2025'), findsOneWidget);

    await tester.tap(find.text('Nov'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Next year'));
    await tester.pumpAndSettle();
    expect(find.text('2026'), findsOneWidget);

    await tester.tap(find.text('Feb'));
    await tester.pumpAndSettle();
    expect(find.text('Nov 2025 – Feb 2026'), findsOneWidget);

    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();

    expect(picked, isNotNull);
    expect(picked!.start, DateTime(2025, 11, 1));
    expect(picked!.end, DateTime(2026, 2, 1));
  });

  testWidgets('disables future months in the current year', (
    WidgetTester tester,
  ) async {
    ({DateTime start, DateTime end})? picked;
    await openPicker(tester, onResult: (value) async => picked = value);

    // fixedNow is August 2026, so Nov is disabled and tapping it leaves selection unchanged.
    await tester.tap(find.text('Nov'));
    await tester.pumpAndSettle();
    expect(find.text('August 2026'), findsOneWidget);

    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();

    expect(picked, isNotNull);
    expect(picked!.start, DateTime(2026, 8, 1));
    expect(picked!.end, DateTime(2026, 8, 1));
  });
}
