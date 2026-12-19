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
}
