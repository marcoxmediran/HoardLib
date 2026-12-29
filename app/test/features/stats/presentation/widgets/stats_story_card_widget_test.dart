import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoardlib/core/story/story_palette.dart';
import 'package:hoardlib/core/theme/app_theme.dart';
import 'package:hoardlib/features/stats/models/listening_stats.dart';
import 'package:hoardlib/features/stats/models/stats_story_theme.dart';
import 'package:hoardlib/features/stats/models/stats_time_range.dart';
import 'package:hoardlib/features/stats/presentation/widgets/stats_story_card_widget.dart';

void main() {
  ListeningStats buildSampleStats({
    StatsSortBy sortBy = StatsSortBy.plays,
    int totalListenedMs = 75000000, // 1,250 minutes
    int totalPlays = 184,
    int albumCount = 4,
    int artistCount = 6,
    int trackCount = 6,
    String dateRangeLabel = 'December 2026',
  }) {
    final albums = [
      for (var i = 1; i <= albumCount; i++)
        AlbumStat(
          albumId: i,
          title: 'Album Title Number $i With Long Text',
          artistId: i,
          artistName: 'Album Artist $i',
          hasCover: false,
          coverUrl: '',
          playCount: 40 - i * 4,
          totalListenedMs: (40 - i * 4) * 240000,
          uniqueTrackCount: 6,
        ),
    ];

    final artists = [
      for (var i = 1; i <= artistCount; i++)
        ArtistStat(
          artistId: i,
          name: 'Artist Number $i',
          playCount: 65 - i * 8,
          totalListenedMs: (65 - i * 8) * 180000,
          uniqueTrackCount: 4,
          uniqueAlbumCount: 2,
          topAlbumHasCover: false,
          topAlbumCoverUrl: '',
        ),
    ];

    final tracks = [
      for (var i = 1; i <= trackCount; i++)
        TrackStat(
          trackId: i,
          title: 'Track Title Number $i',
          artistId: i,
          artistName: 'Track Artist $i',
          albumId: i,
          albumTitle: 'Album Title Number $i',
          albumHasCover: false,
          albumCoverUrl: '',
          playCount: 24 - i * 2,
          totalListenedMs: (24 - i * 2) * 180000,
        ),
    ];

    return ListeningStats(
      filter: const StatsTimeFilter(preset: StatsTimeRangePreset.thisMonth),
      dateRangeLabel: dateRangeLabel,
      sortBy: sortBy,
      totalPlays: totalPlays,
      totalListenedMs: totalListenedMs,
      uniqueTracks: trackCount,
      uniqueAlbums: albumCount,
      uniqueArtists: artistCount,
      topTracks: tracks,
      topAlbums: albums,
      topArtists: artists,
    );
  }

  Widget wrapCard(StatsStoryCardWidget card, {ThemeData? appTheme}) {
    return MaterialApp(
      theme: appTheme ?? AppTheme.lightTheme(),
      home: Scaffold(
        body: Center(child: FittedBox(child: card)),
      ),
    );
  }

  group('StatsStoryCardWidget', () {
    testWidgets(
      'editorial layout renders top 3 artists, songs (with artist), and albums (with album artist) at 360x640 without overflow',
      (WidgetTester tester) async {
        final stats = buildSampleStats();
        final preset = StatsStoryTheme.presets.first; // Aurora (light)

        await tester.pumpWidget(
          wrapCard(
            StatsStoryCardWidget(
              stats: stats,
              theme: preset,
              layout: StatsStoryLayout.editorial,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);

        expect(find.text('Recap'), findsOneWidget);
        expect(find.text('HoardLib'), findsOneWidget);
        expect(find.text('December 2026'), findsOneWidget);
        expect(find.text('1,250 minutes  •  184 plays'), findsOneWidget);

        // Top 3 Artists (4th excluded).
        expect(find.text('Top Artists'), findsOneWidget);
        expect(find.text('Artist Number 1'), findsOneWidget);
        expect(find.text('Artist Number 3'), findsOneWidget);
        expect(find.text('Artist Number 4'), findsNothing);

        // Top 3 Songs with track artist subtitles (4th excluded).
        expect(find.text('Top Songs'), findsOneWidget);
        expect(find.text('Track Title Number 1'), findsOneWidget);
        expect(find.text('Track Artist 1'), findsOneWidget);
        expect(find.text('Track Title Number 3'), findsOneWidget);
        expect(find.text('Track Title Number 4'), findsNothing);

        // Top 3 Albums with album artist subtitles (4th excluded).
        expect(find.text('Top Albums'), findsOneWidget);
        expect(
          find.text('Album Title Number 1 With Long Text'),
          findsOneWidget,
        );
        expect(find.text('Album Artist 1'), findsOneWidget);
        expect(
          find.text('Album Title Number 3 With Long Text'),
          findsOneWidget,
        );
        expect(find.text('Album Title Number 4 With Long Text'), findsNothing);
      },
    );

    testWidgets(
      'editorialAlbums layout (Style A) renders top 5 artists and top 5 albums without songs and shows 3 cascading artworks per band on light and dark themes',
      (WidgetTester tester) async {
        final stats = buildSampleStats(
          albumCount: 6,
          artistCount: 6,
          trackCount: 6,
        );

        for (final preset in [
          StatsStoryTheme.presets.first, // Aurora (light)
          StatsStoryTheme.presets[1], // Midnight (dark)
        ]) {
          await tester.pumpWidget(
            wrapCard(
              StatsStoryCardWidget(
                stats: stats,
                theme: preset,
                layout: StatsStoryLayout.editorialAlbums,
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);

          // Top 5 Artists (6th excluded).
          expect(find.text('Top Artists'), findsOneWidget);
          expect(find.text('Artist Number 1'), findsOneWidget);
          expect(find.text('Artist Number 5'), findsOneWidget);
          expect(find.text('Artist Number 6'), findsNothing);

          // Top 5 Albums with album artist subtitles (6th excluded).
          expect(find.text('Top Albums'), findsOneWidget);
          expect(
            find.text('Album Title Number 1 With Long Text'),
            findsOneWidget,
          );
          expect(find.text('Album Artist 5'), findsOneWidget);
          expect(
            find.text('Album Title Number 5 With Long Text'),
            findsOneWidget,
          );
          expect(
            find.text('Album Title Number 6 With Long Text'),
            findsNothing,
          );

          // No Top Songs section or track titles.
          expect(find.text('Top Songs'), findsNothing);
          expect(find.text('Track Title Number 1'), findsNothing);

          // 3 circular artist artworks and 3 rounded-square album artworks.
          expect(
            find.descendant(
              of: find.byType(StatsStoryCardWidget),
              matching: find.byType(ClipOval),
            ),
            findsNWidgets(3),
          );
          expect(
            find.descendant(
              of: find.byType(StatsStoryCardWidget),
              matching: find.byType(ClipRRect),
            ),
            findsNWidgets(3),
          );
        }
      },
    );

    testWidgets(
      'editorialAlbums layout handles partial counts (1 and 2 items) without overflow',
      (WidgetTester tester) async {
        final preset = StatsStoryTheme.presets.first;

        for (final counts in [(2, 1), (1, 2)]) {
          final stats = buildSampleStats(
            albumCount: counts.$1,
            artistCount: counts.$2,
            trackCount: 1,
          );

          await tester.pumpWidget(
            wrapCard(
              StatsStoryCardWidget(
                stats: stats,
                theme: preset,
                layout: StatsStoryLayout.editorialAlbums,
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(
            find.descendant(
              of: find.byType(StatsStoryCardWidget),
              matching: find.byType(ClipRRect),
            ),
            findsNWidgets(counts.$1),
          );
          expect(
            find.descendant(
              of: find.byType(StatsStoryCardWidget),
              matching: find.byType(ClipOval),
            ),
            findsNWidgets(counts.$2),
          );
        }
      },
    );

    testWidgets(
      'editorialAlbums layout formats artist metrics as listening duration when sorted by Time',
      (WidgetTester tester) async {
        final stats = buildSampleStats(
          sortBy: StatsSortBy.duration,
          albumCount: 1,
          artistCount: 1,
          trackCount: 1,
        );

        await tester.pumpWidget(
          wrapCard(
            StatsStoryCardWidget(
              stats: stats,
              theme: StatsStoryTheme.presets.first,
              layout: StatsStoryLayout.editorialAlbums,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        // Artist 1: (65 - 8) * 180000ms = 171m = 2h 51m
        expect(find.text('2h 51m'), findsOneWidget);
      },
    );

    testWidgets(
      'detailed layout renders 3 albums, 5 artists, 5 songs, and totals on light and dark themes at 360x640 without overflow',
      (WidgetTester tester) async {
        final stats = buildSampleStats();

        for (final preset in [
          StatsStoryTheme.presets.first, // Aurora (light)
          StatsStoryTheme.presets[1], // Midnight (dark)
        ]) {
          await tester.pumpWidget(
            wrapCard(
              StatsStoryCardWidget(
                stats: stats,
                theme: preset,
                layout: StatsStoryLayout.detailed,
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);

          expect(find.text('4 albums'), findsOneWidget);
          expect(find.text('6 artists'), findsOneWidget);
          expect(find.text('6 songs'), findsOneWidget);

          // Top 3 Albums only (4th excluded).
          expect(
            find.text('Album Title Number 1 With Long Text'),
            findsOneWidget,
          );
          expect(find.text('Album Artist 3'), findsOneWidget);
          expect(
            find.text('Album Title Number 4 With Long Text'),
            findsNothing,
          );

          // Top 5 Artists only (6th excluded).
          expect(find.text('Artist Number 1'), findsOneWidget);
          expect(find.text('Artist Number 5'), findsOneWidget);
          expect(find.text('Artist Number 6'), findsNothing);

          // Top 5 Songs with track artist subtitles (6th excluded).
          expect(find.text('Track Title Number 1'), findsOneWidget);
          expect(find.text('Track Artist 5'), findsOneWidget);
          expect(find.text('Track Title Number 5'), findsOneWidget);
          expect(find.text('Track Title Number 6'), findsNothing);

          // Rank numbers use uniform muted color instead of accent color.
          for (final rankText in tester.widgetList<Text>(find.text('1'))) {
            expect(rankText.style?.color, preset.onBackgroundMuted);
            expect(rankText.style?.color, isNot(preset.accentColor));
          }
          final albumRank = tester.widget<Text>(find.text('1.'));
          expect(albumRank.style?.color, preset.onBackgroundMuted);
          expect(albumRank.style?.color, isNot(preset.accentColor));
        }

        // Partial counts (1 item per section) render cleanly without overflow.
        await tester.pumpWidget(
          wrapCard(
            StatsStoryCardWidget(
              stats: buildSampleStats(
                albumCount: 1,
                artistCount: 1,
                trackCount: 1,
              ),
              theme: StatsStoryTheme.presets.first,
              layout: StatsStoryLayout.detailed,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'displays seconds when total duration is under 60s and handles partial items',
      (WidgetTester tester) async {
        final stats = buildSampleStats(
          totalListenedMs: 45000,
          totalPlays: 1,
          albumCount: 1,
          artistCount: 1,
          trackCount: 1,
          dateRangeLabel: 'All Time',
        );

        await tester.pumpWidget(
          wrapCard(
            StatsStoryCardWidget(
              stats: stats,
              theme: StatsStoryTheme.presets.first,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('All Time'), findsOneWidget);
        expect(find.text('45 seconds  •  1 play'), findsOneWidget);
        expect(find.text('Artist Number 1'), findsOneWidget);
        expect(
          find.text('Album Title Number 1 With Long Text'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'formats row metrics as listening duration when sorted by Time',
      (WidgetTester tester) async {
        final stats = buildSampleStats(
          sortBy: StatsSortBy.duration,
          albumCount: 1,
          artistCount: 1,
          trackCount: 1,
        );

        await tester.pumpWidget(
          wrapCard(
            StatsStoryCardWidget(
              stats: stats,
              theme: StatsStoryTheme.presets.first,
              layout: StatsStoryLayout.detailed,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        // Artist 1: (65 - 8) * 180000ms = 171m = 2h 51m
        // Track 1: (24 - 2) * 180000ms = 66m = 1h 6m
        expect(find.text('2h 51m'), findsOneWidget);
        expect(find.text('1h 6m'), findsOneWidget);
      },
    );

    testWidgets(
      'keeps selected light aurora theme even when app theme is dark, and supports dynamic artwork theme',
      (WidgetTester tester) async {
        final stats = buildSampleStats();
        final lightPreset = StatsStoryTheme.presets[2]; // Sunset (light)

        await tester.pumpWidget(
          wrapCard(
            StatsStoryCardWidget(stats: stats, theme: lightPreset),
            appTheme: AppTheme.darkTheme(),
          ),
        );
        await tester.pumpAndSettle();

        final animatedContainer = tester.widget<AnimatedContainer>(
          find.descendant(
            of: find.byType(StatsStoryCardWidget),
            matching: find.byType(AnimatedContainer),
          ),
        );
        final decoration = animatedContainer.decoration! as BoxDecoration;
        expect(decoration.color, lightPreset.backgroundColor);
        expect(
          lightPreset.backgroundColor.computeLuminance(),
          greaterThan(0.8),
        );

        final dynamicTheme = StatsStoryTheme.fromStoryPalette(
          StoryPalette.fallback,
        );
        expect(dynamicTheme.isDynamic, isTrue);
        expect(dynamicTheme.brightness, Brightness.dark);

        await tester.pumpWidget(
          wrapCard(
            StatsStoryCardWidget(
              stats: stats,
              theme: dynamicTheme,
              layout: StatsStoryLayout.detailed,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );
  });
}
