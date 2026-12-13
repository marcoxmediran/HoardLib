import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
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
  }) {
    final albums = [
      for (var i = 1; i <= albumCount; i++)
        AlbumStat(
          albumId: i,
          title: 'Album Title Number $i With Long Text',
          artistId: i,
          artistName: 'Artist Name $i',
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
          artistName: 'Artist Number $i',
          albumId: i,
          albumTitle: 'Album Title Number $i',
          albumHasCover: false,
          albumCoverUrl: '',
          playCount: 24 - i * 2,
          totalListenedMs: (24 - i * 2) * 180000,
        ),
    ];

    return ListeningStats(
      filter: const StatsTimeFilter(preset: StatsTimeRangePreset.last30Days),
      dateRangeLabel: 'Nov 13 – Dec 13, 2026',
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
      'renders full 3 albums, 5 artists, 5 songs and comma-formatted minutes at 360x640 without overflow',
      (WidgetTester tester) async {
        final stats = buildSampleStats();
        final preset = StatsStoryTheme.presets[1]; // Blush

        await tester.pumpWidget(
          wrapCard(StatsStoryCardWidget(stats: stats, theme: preset)),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);

        expect(find.text('HOARDLIB RECAP'), findsOneWidget);
        expect(find.text('NOV 13 – DEC 13, 2026'), findsOneWidget);
        expect(find.text('1,250'), findsOneWidget);
        expect(find.text('MINUTES LISTENED'), findsOneWidget);
        expect(find.text('  •  184 plays'), findsOneWidget);

        // Top 3 Albums only (4th album excluded).
        expect(find.text('TOP ALBUMS'), findsOneWidget);
        expect(
          find.text('Album Title Number 1 With Long Text'),
          findsOneWidget,
        );
        expect(
          find.text('Album Title Number 3 With Long Text'),
          findsOneWidget,
        );
        expect(find.text('Album Title Number 4 With Long Text'), findsNothing);

        // Top 5 Artists only (6th excluded).
        expect(find.text('TOP ARTISTS'), findsOneWidget);
        expect(find.text('Artist Number 1'), findsOneWidget);
        expect(find.text('Artist Number 5'), findsOneWidget);
        expect(find.text('Artist Number 6'), findsNothing);

        // Top 5 Songs only (6th excluded).
        expect(find.text('TOP SONGS'), findsOneWidget);
        expect(find.text('Track Title Number 1'), findsOneWidget);
        expect(find.text('Track Title Number 5'), findsOneWidget);
        expect(find.text('Track Title Number 6'), findsNothing);

        expect(find.text('HoardLib'), findsOneWidget);
      },
    );

    testWidgets('displays seconds listened when total duration is under 60s', (
      WidgetTester tester,
    ) async {
      final stats = buildSampleStats(
        totalListenedMs: 45000,
        totalPlays: 1,
        albumCount: 1,
        artistCount: 1,
        trackCount: 1,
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
      expect(find.text('45'), findsOneWidget);
      expect(find.text('SECONDS LISTENED'), findsOneWidget);
      expect(find.text('  •  1 play'), findsOneWidget);
    });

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
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Artist 1: (65 - 8) * 180000ms = 171m = 2h 51m
        // Track 1: (24 - 2) * 180000ms = 66m = 1h 6m
        expect(find.text('2h 51m'), findsOneWidget);
        expect(find.text('1h 6m'), findsOneWidget);
      },
    );

    testWidgets(
      'keeps solid light-theme background even when app theme is dark',
      (WidgetTester tester) async {
        final stats = buildSampleStats();
        final preset = StatsStoryTheme.presets[2]; // Sky

        await tester.pumpWidget(
          wrapCard(
            StatsStoryCardWidget(stats: stats, theme: preset),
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
        expect(decoration.color, preset.backgroundColor);
        expect(decoration.gradient, isNull);
        expect(preset.backgroundColor.computeLuminance(), greaterThan(0.7));
      },
    );
  });
}
