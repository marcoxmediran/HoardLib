import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoardlib/features/player/models/lyrics_data.dart';
import 'package:hoardlib/features/player/presentation/widgets/lyrics_view.dart';
import 'package:hoardlib/features/player/providers/audio_providers.dart';

void main() {
  testWidgets(
    'Synced lyrics use uniform larger font size and weight for active and inactive lines',
    (WidgetTester tester) async {
      const lyrics = SyncedLyrics(
        lines: [
          SyncedLyricLine(
            timestamp: Duration(seconds: 1),
            text: 'Active lyric line',
          ),
          SyncedLyricLine(
            timestamp: Duration(seconds: 10),
            text: 'Inactive lyric line',
          ),
        ],
      );
      final scrollController = ScrollController();
      addTearDown(scrollController.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            playerPositionStreamProvider.overrideWith(
              (ref) => Stream.value(const Duration(seconds: 5)),
            ),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: LyricsView(
                lyrics: lyrics,
                scrollController: scrollController,
                physics: const ClampingScrollPhysics(),
              ),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      final theme = Theme.of(tester.element(find.byType(LyricsView)));

      final activeStyle = tester
          .widget<AnimatedDefaultTextStyle>(
            find
                .ancestor(
                  of: find.text('Active lyric line'),
                  matching: find.byType(AnimatedDefaultTextStyle),
                )
                .first,
          )
          .style;
      final inactiveStyle = tester
          .widget<AnimatedDefaultTextStyle>(
            find
                .ancestor(
                  of: find.text('Inactive lyric line'),
                  matching: find.byType(AnimatedDefaultTextStyle),
                )
                .first,
          )
          .style;

      expect(activeStyle.fontSize, 22.0);
      expect(inactiveStyle.fontSize, 22.0);
      expect(activeStyle.fontWeight, FontWeight.w600);
      expect(inactiveStyle.fontWeight, FontWeight.w600);
      expect(activeStyle.color, theme.colorScheme.primary);
      expect(
        inactiveStyle.color,
        theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.55),
      );
      expect(activeStyle.color, isNot(equals(inactiveStyle.color)));
    },
  );

  testWidgets('Unsynced lyrics use larger font size', (
    WidgetTester tester,
  ) async {
    const lyrics = UnsyncedLyrics(text: 'Plain verse one\nPlain chorus line');
    final scrollController = ScrollController();
    addTearDown(scrollController.dispose);

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: LyricsView(
              lyrics: lyrics,
              scrollController: scrollController,
              physics: const ClampingScrollPhysics(),
            ),
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();

    final textWidget = tester.widget<Text>(
      find.text('Plain verse one\nPlain chorus line'),
    );
    expect(textWidget.style?.fontSize, 22.0);
  });

  testWidgets(
    'Synced lyrics auto-scroll back after user scrolls far away and cooldown expires',
    (WidgetTester tester) async {
      final lyrics = SyncedLyrics(
        lines: List.generate(
          50,
          (index) => SyncedLyricLine(
            timestamp: Duration(seconds: index),
            text: 'Lyric line $index',
          ),
        ),
      );
      final positionController = StreamController<Duration>();
      addTearDown(positionController.close);
      final scrollController = ScrollController();
      addTearDown(scrollController.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            playerPositionStreamProvider.overrideWith(
              (ref) => positionController.stream,
            ),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: SizedBox(
                height: 300,
                child: LyricsView(
                  lyrics: lyrics,
                  scrollController: scrollController,
                  physics: const ClampingScrollPhysics(),
                ),
              ),
            ),
          ),
        ),
      );

      positionController.add(const Duration(seconds: 2));
      await tester.pumpAndSettle();

      // Drag far down away from line 2 so it is well outside a typical cache extent.
      final scrollableFinder = find.byType(SingleChildScrollView);
      for (var i = 0; i < 6; i++) {
        await tester.drag(scrollableFinder, const Offset(0, -250));
        await tester.pump(const Duration(milliseconds: 50));
      }
      await tester.pumpAndSettle();

      final scrolledOffset = scrollController.offset;
      expect(scrolledOffset, greaterThan(1000));

      // Within the 3-second cooldown, changing the active line should not snap back yet.
      positionController.add(const Duration(seconds: 3));
      await tester.pump(const Duration(milliseconds: 500));
      expect(scrollController.offset, closeTo(scrolledOffset, 1.0));

      // Wait past the 3-second cooldown, then emit the next line.
      await tester.pump(const Duration(seconds: 4));
      positionController.add(const Duration(seconds: 4));
      await tester.pumpAndSettle();

      expect(scrollController.offset, lessThan(scrolledOffset));

      final viewportBox = tester.renderObject<RenderBox>(scrollableFinder);
      final viewportTop = viewportBox.localToGlobal(Offset.zero).dy;
      final viewportBottom = viewportTop + viewportBox.size.height;
      final line4Rect = tester.getRect(find.text('Lyric line 4'));
      expect(line4Rect.top, greaterThanOrEqualTo(viewportTop));
      expect(line4Rect.bottom, lessThanOrEqualTo(viewportBottom));
    },
  );

  testWidgets('Synced lyrics auto-scroll to active line when opened mid-song', (
    WidgetTester tester,
  ) async {
    final lyrics = SyncedLyrics(
      lines: List.generate(
        50,
        (index) => SyncedLyricLine(
          timestamp: Duration(seconds: index),
          text: 'Lyric line $index',
        ),
      ),
    );
    final scrollController = ScrollController();
    addTearDown(scrollController.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          playerPositionStreamProvider.overrideWith(
            (ref) => Stream.value(const Duration(seconds: 35)),
          ),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: SizedBox(
              height: 300,
              child: LyricsView(
                lyrics: lyrics,
                scrollController: scrollController,
                physics: const ClampingScrollPhysics(),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(scrollController.offset, greaterThan(0));

    final scrollableFinder = find.byType(SingleChildScrollView);
    final viewportBox = tester.renderObject<RenderBox>(scrollableFinder);
    final viewportTop = viewportBox.localToGlobal(Offset.zero).dy;
    final viewportBottom = viewportTop + viewportBox.size.height;
    final line35Rect = tester.getRect(find.text('Lyric line 35'));
    expect(line35Rect.top, greaterThanOrEqualTo(viewportTop));
    expect(line35Rect.bottom, lessThanOrEqualTo(viewportBottom));
  });
}
