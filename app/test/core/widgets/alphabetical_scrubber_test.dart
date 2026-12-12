import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoardlib/core/widgets/alphabetical_scrubber.dart';

void main() {
  group('AlphabeticalScrubber helpers', () {
    test(
      'bucketFor normalizes letters, whitespace, and non-alphabetic chars',
      () {
        expect(AlphabeticalScrubber.bucketFor('Album'), 'A');
        expect(AlphabeticalScrubber.bucketFor('  zebra'), 'Z');
        expect(AlphabeticalScrubber.bucketFor('1989'), '#');
        expect(AlphabeticalScrubber.bucketFor('!wow'), '#');
        expect(AlphabeticalScrubber.bucketFor(''), '#');
      },
    );

    test('compareLabels sorts A-Z first and # (digits, symbols, CJK) at the bottom', () {
      final items = ['1989', '日本語', 'Beta', '中文', 'alpha', '!wow', 'Zulu']
        ..sort(AlphabeticalScrubber.compareLabels);

      expect(items, ['alpha', 'Beta', 'Zulu', '!wow', '1989', '中文', '日本語']);
    });

    test(
      'findTargetIndex finds exact bucket, next bucket, or clamps to end',
      () {
        final labels = ['Alpha', 'Beta', 'Delta', 'Zulu', '1989', '日本語'];
        expect(AlphabeticalScrubber.findTargetIndex(labels, 'A'), 0);
        expect(AlphabeticalScrubber.findTargetIndex(labels, 'B'), 1);
        // C is missing -> falls back to D (index 2)
        expect(AlphabeticalScrubber.findTargetIndex(labels, 'C'), 2);
        // Z is at index 3
        expect(AlphabeticalScrubber.findTargetIndex(labels, 'Z'), 3);
        // # is at the bottom (index 4)
        expect(AlphabeticalScrubber.findTargetIndex(labels, '#'), 4);
        // Empty list -> null
        expect(AlphabeticalScrubber.findTargetIndex(const [], 'A'), isNull);
      },
    );

    test(
      'bucketsFor and findTargetIndex support ScrubberMode.exact for years',
      () {
        final yearLabels = ['2025', '2024', '2024', '2020', '?'];
        expect(
          AlphabeticalScrubber.bucketsFor(yearLabels, mode: ScrubberMode.exact),
          ['2025', '2024', '2020', '?'],
        );
        expect(
          AlphabeticalScrubber.findTargetIndex(
            yearLabels,
            '2025',
            mode: ScrubberMode.exact,
          ),
          0,
        );
        expect(
          AlphabeticalScrubber.findTargetIndex(
            yearLabels,
            '2024',
            mode: ScrubberMode.exact,
          ),
          1,
        );
        expect(
          AlphabeticalScrubber.findTargetIndex(
            yearLabels,
            '?',
            mode: ScrubberMode.exact,
          ),
          4,
        );
      },
    );
  });

  group('AlphabeticalScrubber widget', () {
    testWidgets(
      'hides rail legends, auto-hides thumb after delay, and scrubs on right-edge drag',
      (WidgetTester tester) async {
        final controller = ScrollController();
        addTearDown(controller.dispose);
        final sliverKey = GlobalKey();
        final labels = [
          for (final letter in 'ABCDEFGHIJKLMNOPQRSTUVWXYZ'.split(''))
            '$letter Album',
          '日本語 Album',
        ];

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: AlphabeticalScrubber(
                scrollController: controller,
                sliverKey: sliverKey,
                itemLabels: labels,
                isGrid: false,
                fallbackListItemExtent: 80,
                autoHideDelay: const Duration(milliseconds: 500),
                child: CustomScrollView(
                  controller: controller,
                  slivers: [
                    SliverList(
                      key: sliverKey,
                      delegate: SliverChildBuilderDelegate(
                        (context, index) =>
                            SizedBox(height: 80, child: Text(labels[index])),
                        childCount: labels.length,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );

        // No rail legends are rendered.
        expect(find.text('#'), findsNothing);
        expect(find.text('Z'), findsNothing);

        // Scrollbar thumb starts hidden.
        AnimatedOpacity opacityWidget() =>
            tester.widget<AnimatedOpacity>(find.byType(AnimatedOpacity));
        expect(opacityWidget().opacity, 0.0);

        // Dragging on the right edge scrubs to # (at bottom) and shows the thumb & bubble.
        final scrubberRect = tester.getRect(find.byType(AlphabeticalScrubber));
        final bottomRight = Offset(
          scrubberRect.right - 10,
          scrubberRect.bottom - 16,
        );
        final gesture = await tester.startGesture(bottomRight);
        await tester.pump();

        expect(controller.offset, greaterThan(0.0));
        expect(opacityWidget().opacity, 1.0);
        expect(find.text('#'), findsOneWidget);

        await gesture.up();
        await tester.pump();

        // Bubble hides immediately on release, thumb stays visible briefly.
        expect(find.text('#'), findsNothing);
        expect(opacityWidget().opacity, 1.0);

        // Thumb auto-hides after autoHideDelay.
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pumpAndSettle();
        expect(opacityWidget().opacity, 0.0);
      },
    );

    testWidgets('does not render scrollbar when enabled is false', (
      WidgetTester tester,
    ) async {
      final controller = ScrollController();
      addTearDown(controller.dispose);
      final sliverKey = GlobalKey();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AlphabeticalScrubber(
              scrollController: controller,
              sliverKey: sliverKey,
              itemLabels: const ['Alpha'],
              isGrid: false,
              enabled: false,
              child: CustomScrollView(
                controller: controller,
                slivers: [
                  SliverList(
                    key: sliverKey,
                    delegate: SliverChildBuilderDelegate(
                      (context, index) => const Text('Alpha'),
                      childCount: 1,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      expect(find.byType(AnimatedOpacity), findsNothing);
    });

    testWidgets('scrubs by exact year buckets in ScrubberMode.exact', (
      WidgetTester tester,
    ) async {
      final controller = ScrollController();
      addTearDown(controller.dispose);
      final sliverKey = GlobalKey();
      final years = [for (var y = 2025; y >= 2000; y--) '$y'];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AlphabeticalScrubber(
              scrollController: controller,
              sliverKey: sliverKey,
              itemLabels: years,
              mode: ScrubberMode.exact,
              isGrid: false,
              fallbackListItemExtent: 80,
              child: CustomScrollView(
                controller: controller,
                slivers: [
                  SliverList(
                    key: sliverKey,
                    delegate: SliverChildBuilderDelegate(
                      (context, index) => SizedBox(
                        height: 80,
                        child: Text('Album ${years[index]}'),
                      ),
                      childCount: years.length,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      final scrubberRect = tester.getRect(find.byType(AlphabeticalScrubber));
      final gesture = await tester.startGesture(
        Offset(scrubberRect.right - 10, scrubberRect.bottom - 16),
      );
      await tester.pump();

      expect(controller.offset, greaterThan(0.0));
      expect(find.text('2000'), findsOneWidget);
      final bubbleSize = tester.getSize(
        find
            .ancestor(of: find.text('2000'), matching: find.byType(Material))
            .first,
      );
      expect(bubbleSize.height, 48.0);

      await gesture.up();
      await tester.pump();
    });
  });
}
