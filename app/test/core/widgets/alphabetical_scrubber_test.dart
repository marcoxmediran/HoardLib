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

    test(
      'findTargetIndex finds exact bucket, next bucket, or clamps to end',
      () {
        final labels = ['1989', 'Alpha', 'Beta', 'Delta', 'Zulu'];
        expect(AlphabeticalScrubber.findTargetIndex(labels, '#'), 0);
        expect(AlphabeticalScrubber.findTargetIndex(labels, 'A'), 1);
        expect(AlphabeticalScrubber.findTargetIndex(labels, 'B'), 2);
        // C is missing -> falls back to D (index 3)
        expect(AlphabeticalScrubber.findTargetIndex(labels, 'C'), 3);
        // Z is at index 4
        expect(AlphabeticalScrubber.findTargetIndex(labels, 'Z'), 4);
        // Empty list -> null
        expect(AlphabeticalScrubber.findTargetIndex(const [], 'A'), isNull);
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

        // Dragging on the right edge scrubs to Z and shows the thumb & bubble.
        final scrubberRect = tester.getRect(find.byType(AlphabeticalScrubber));
        final bottomRight = Offset(
          scrubberRect.right - 10,
          scrubberRect.bottom - 16,
        );
        final gesture = await tester.startGesture(bottomRight);
        await tester.pump();

        expect(controller.offset, greaterThan(0.0));
        expect(opacityWidget().opacity, 1.0);
        expect(find.text('Z'), findsOneWidget);

        await gesture.up();
        await tester.pump();

        // Bubble hides immediately on release, thumb stays visible briefly.
        expect(find.text('Z'), findsNothing);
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
  });
}
