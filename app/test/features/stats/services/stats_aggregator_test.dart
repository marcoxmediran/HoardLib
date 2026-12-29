import 'package:flutter_test/flutter_test.dart';
import 'package:hoardlib/features/stats/models/play_event.dart';
import 'package:hoardlib/features/stats/models/stats_time_range.dart';
import 'package:hoardlib/features/stats/services/stats_aggregator.dart';

void main() {
  // Wednesday, December 16, 2026 (week starts Sunday, December 13, 2026)
  final referenceNow = DateTime(2026, 12, 16, 15, 0);

  PlayEvent makeEvent({
    required DateTime playedAtLocal,
    required int trackId,
    required String trackTitle,
    required int albumId,
    required String albumTitle,
    required int artistId,
    required String artistName,
    int? albumArtistId,
    String? albumArtistName,
    required int listenedMs,
    bool albumHasCover = false,
    String albumCoverUrl = '',
    String? albumLocalCoverPath,
  }) {
    return PlayEvent(
      playedAtMs: playedAtLocal.toUtc().millisecondsSinceEpoch,
      trackId: trackId,
      trackTitle: trackTitle,
      albumId: albumId,
      albumTitle: albumTitle,
      artistId: artistId,
      artistName: artistName,
      albumArtistId: albumArtistId,
      albumArtistName: albumArtistName,
      listenedMs: listenedMs,
      albumHasCover: albumHasCover,
      albumCoverUrl: albumCoverUrl,
      albumLocalCoverPath: albumLocalCoverPath,
    );
  }

  final sampleEvents = [
    // Within this week (Sun Dec 13 – Wed Dec 16, 2026)
    makeEvent(
      playedAtLocal: DateTime(2026, 12, 15, 10),
      trackId: 1,
      trackTitle: 'Morning Light',
      albumId: 100,
      albumTitle: 'Sunburst',
      artistId: 10,
      artistName: 'Aurora Band',
      listenedMs: 240000,
      albumHasCover: true,
      albumCoverUrl: '/albums/100/cover',
    ),
    makeEvent(
      playedAtLocal: DateTime(2026, 12, 14, 14),
      trackId: 1,
      trackTitle: 'Morning Light',
      albumId: 100,
      albumTitle: 'Sunburst',
      artistId: 10,
      artistName: 'Aurora Band',
      listenedMs: 240000,
      albumHasCover: true,
      albumCoverUrl: '/albums/100/cover',
      albumLocalCoverPath: '/offline/sunburst.jpg',
    ),
    // Earlier this month (outside this week, inside December 2026)
    makeEvent(
      playedAtLocal: DateTime(2026, 12, 3, 12),
      trackId: 2,
      trackTitle: 'Deep Dive',
      albumId: 200,
      albumTitle: 'Oceanic',
      artistId: 20,
      artistName: 'Tidepool',
      listenedMs: 600000,
    ),
    // Previous month (Nov 30, 2026 — outside this month, inside this year)
    makeEvent(
      playedAtLocal: DateTime(2026, 11, 30, 23, 59),
      trackId: 3,
      trackTitle: 'Autumn Walk',
      albumId: 200,
      albumTitle: 'Oceanic',
      artistId: 20,
      artistName: 'Tidepool',
      listenedMs: 120000,
    ),
    // October 2026 (inside this year)
    makeEvent(
      playedAtLocal: DateTime(2026, 10, 14, 12),
      trackId: 4,
      trackTitle: 'Summer Breeze',
      albumId: 300,
      albumTitle: 'Solstice',
      artistId: 30,
      artistName: 'Daydream',
      listenedMs: 90000,
    ),
    // January 2026 (inside this year)
    makeEvent(
      playedAtLocal: DateTime(2026, 1, 27, 12),
      trackId: 5,
      trackTitle: 'Winter Frost',
      albumId: 300,
      albumTitle: 'Solstice',
      artistId: 30,
      artistName: 'Daydream',
      listenedMs: 90000,
    ),
    // Previous year (Dec 1, 2025)
    makeEvent(
      playedAtLocal: DateTime(2025, 12, 1, 12),
      trackId: 6,
      trackTitle: 'Old Echo',
      albumId: 400,
      albumTitle: 'Archive',
      artistId: 40,
      artistName: 'Retro',
      listenedMs: 180000,
    ),
    // Previous year (Dec 20, 2025)
    makeEvent(
      playedAtLocal: DateTime(2025, 12, 20, 12),
      trackId: 7,
      trackTitle: 'Year End',
      albumId: 400,
      albumTitle: 'Archive',
      artistId: 40,
      artistName: 'Retro',
      listenedMs: 180000,
    ),
  ];

  test('filters correctly across all time presets', () {
    int playsFor(StatsTimeFilter filter) => StatsAggregator.compute(
      events: sampleEvents,
      filter: filter,
      sortBy: StatsSortBy.plays,
      now: referenceNow,
    ).totalPlays;

    expect(
      playsFor(const StatsTimeFilter(preset: StatsTimeRangePreset.thisWeek)),
      2,
    );
    expect(
      playsFor(const StatsTimeFilter(preset: StatsTimeRangePreset.thisMonth)),
      3,
    );
    expect(
      playsFor(const StatsTimeFilter(preset: StatsTimeRangePreset.thisYear)),
      6,
    );
    expect(
      playsFor(const StatsTimeFilter(preset: StatsTimeRangePreset.allTime)),
      8,
    );
    expect(
      playsFor(
        StatsTimeFilter(
          preset: StatsTimeRangePreset.custom,
          customStart: DateTime(2026, 10, 20),
          customEnd: DateTime(2026, 11, 5),
        ),
      ),
      2,
    );
  });

  group('StatsTimeFilter bounds and labels', () {
    test(
      'thisWeek starts on Sunday 00:00 including Sunday and year rollover',
      () {
        const filter = StatsTimeFilter(preset: StatsTimeRangePreset.thisWeek);

        // Wednesday Dec 16, 2026 -> Sunday Dec 13, 2026
        final wedBounds = filter.resolveBounds(DateTime(2026, 12, 16, 15, 0));
        expect(wedBounds.start, DateTime(2026, 12, 13, 0, 0));
        expect(wedBounds.end, DateTime(2026, 12, 16, 15, 0));

        // Verify inclusive boundary on Sun Dec 13 00:00 and exclusive Sat Dec 12 23:59:59.999
        final boundaryEvents = [
          makeEvent(
            playedAtLocal: DateTime(2026, 12, 12, 23, 59, 59, 999),
            trackId: 1,
            trackTitle: 'Before Week',
            albumId: 1,
            albumTitle: 'A',
            artistId: 1,
            artistName: 'Art',
            listenedMs: 60000,
          ),
          makeEvent(
            playedAtLocal: DateTime(2026, 12, 13, 0, 0),
            trackId: 2,
            trackTitle: 'Week Start',
            albumId: 1,
            albumTitle: 'A',
            artistId: 1,
            artistName: 'Art',
            listenedMs: 60000,
          ),
        ];
        final boundaryStats = StatsAggregator.compute(
          events: boundaryEvents,
          filter: filter,
          sortBy: StatsSortBy.plays,
          now: DateTime(2026, 12, 16, 15, 0),
        );
        expect(boundaryStats.totalPlays, 1);
        expect(boundaryStats.topTracks.single.title, 'Week Start');

        // When now is itself Sunday Dec 13, 2026
        final sunBounds = filter.resolveBounds(DateTime(2026, 12, 13, 9, 30));
        expect(sunBounds.start, DateTime(2026, 12, 13, 0, 0));
        expect(sunBounds.end, DateTime(2026, 12, 13, 9, 30));

        // Year boundary: Thursday Jan 1, 2026 -> Sunday Dec 28, 2025
        final newYearBounds = filter.resolveBounds(DateTime(2026, 1, 1, 12, 0));
        expect(newYearBounds.start, DateTime(2025, 12, 28, 0, 0));
        expect(newYearBounds.end, DateTime(2026, 1, 1, 12, 0));
      },
    );

    test('thisMonth starts on 1st of month at 00:00', () {
      const filter = StatsTimeFilter(preset: StatsTimeRangePreset.thisMonth);
      final bounds = filter.resolveBounds(referenceNow);
      expect(bounds.start, DateTime(2026, 12, 1, 0, 0));
      expect(bounds.end, referenceNow);

      final boundaryEvents = [
        makeEvent(
          playedAtLocal: DateTime(2026, 11, 30, 23, 59, 59, 999),
          trackId: 1,
          trackTitle: 'Prev Month',
          albumId: 1,
          albumTitle: 'A',
          artistId: 1,
          artistName: 'Art',
          listenedMs: 60000,
        ),
        makeEvent(
          playedAtLocal: DateTime(2026, 12, 1, 0, 0),
          trackId: 2,
          trackTitle: 'Month Start',
          albumId: 1,
          albumTitle: 'A',
          artistId: 1,
          artistName: 'Art',
          listenedMs: 60000,
        ),
      ];
      final stats = StatsAggregator.compute(
        events: boundaryEvents,
        filter: filter,
        sortBy: StatsSortBy.plays,
        now: referenceNow,
      );
      expect(stats.totalPlays, 1);
      expect(stats.topTracks.single.title, 'Month Start');
    });

    test('custom normalizes to whole months, handles leap years, and swaps reversed inputs', () {
      // Mid-month inputs expand to full month bounds.
      final midRange = StatsTimeFilter(
        preset: StatsTimeRangePreset.custom,
        customStart: DateTime(2026, 3, 18),
        customEnd: DateTime(2026, 5, 4),
      ).resolveBounds(referenceNow);
      expect(midRange.start, DateTime(2026, 3, 1, 0, 0));
      expect(midRange.end, DateTime(2026, 5, 31, 23, 59, 59, 999));

      // Single month range (leap-year February 2024).
      final leapFeb = StatsTimeFilter(
        preset: StatsTimeRangePreset.custom,
        customStart: DateTime(2024, 2, 10),
        customEnd: DateTime(2024, 2, 12),
      ).resolveBounds(referenceNow);
      expect(leapFeb.start, DateTime(2024, 2, 1, 0, 0));
      expect(leapFeb.end, DateTime(2024, 2, 29, 23, 59, 59, 999));

      // Reversed start/end are swapped cleanly.
      final swapped = StatsTimeFilter(
        preset: StatsTimeRangePreset.custom,
        customStart: DateTime(2026, 11, 20),
        customEnd: DateTime(2025, 12, 5),
      ).resolveBounds(referenceNow);
      expect(swapped.start, DateTime(2025, 12, 1, 0, 0));
      expect(swapped.end, DateTime(2026, 11, 30, 23, 59, 59, 999));

      // December end boundary rolls year properly.
      final decEnd = StatsTimeFilter(
        preset: StatsTimeRangePreset.custom,
        customStart: DateTime(2025, 12, 1),
        customEnd: DateTime(2025, 12, 15),
      ).resolveBounds(referenceNow);
      expect(decEnd.start, DateTime(2025, 12, 1, 0, 0));
      expect(decEnd.end, DateTime(2025, 12, 31, 23, 59, 59, 999));
    });

    test(
      'formatDateRangeLabel produces concise labels without day numbers',
      () {
        expect(
          const StatsTimeFilter(preset: StatsTimeRangePreset.thisWeek)
              .formatDateRangeLabel(referenceNow),
          'This Week',
        );
        expect(
          const StatsTimeFilter(preset: StatsTimeRangePreset.thisMonth)
              .formatDateRangeLabel(referenceNow),
          'December 2026',
        );
        expect(
          const StatsTimeFilter(preset: StatsTimeRangePreset.thisYear)
              .formatDateRangeLabel(referenceNow),
          '2026',
        );
        expect(
          const StatsTimeFilter(preset: StatsTimeRangePreset.allTime)
              .formatDateRangeLabel(referenceNow),
          'All Time',
        );
        expect(
          const StatsTimeFilter(preset: StatsTimeRangePreset.custom)
              .formatDateRangeLabel(referenceNow),
          'All Time',
        );
        expect(
          StatsTimeFilter(
            preset: StatsTimeRangePreset.custom,
            customStart: DateTime(2026, 10, 15),
            customEnd: DateTime(2026, 10, 20),
          ).formatDateRangeLabel(referenceNow),
          'October 2026',
        );
        expect(
          StatsTimeFilter(
            preset: StatsTimeRangePreset.custom,
            customStart: DateTime(2026, 10, 15),
            customEnd: DateTime(2026, 12, 3),
          ).formatDateRangeLabel(referenceNow),
          'Oct – Dec 2026',
        );
        expect(
          StatsTimeFilter(
            preset: StatsTimeRangePreset.custom,
            customStart: DateTime(2025, 11, 29),
            customEnd: DateTime(2026, 2, 1),
          ).formatDateRangeLabel(referenceNow),
          'Nov 2025 – Feb 2026',
        );
      },
    );
  });

  test('ranks artists, albums, and tracks by plays or duration', () {
    const filter = StatsTimeFilter(preset: StatsTimeRangePreset.thisMonth);

    final byPlays = StatsAggregator.compute(
      events: sampleEvents,
      filter: filter,
      sortBy: StatsSortBy.plays,
      now: referenceNow,
    );
    expect(byPlays.totalPlays, 3);
    expect(byPlays.totalListenedMs, 1080000);
    expect(byPlays.uniqueTracks, 2);
    expect(byPlays.uniqueAlbums, 2);
    expect(byPlays.uniqueArtists, 2);
    expect(byPlays.topArtists.first.name, 'Aurora Band');
    expect(byPlays.topArtists.first.playCount, 2);
    expect(byPlays.topAlbums.first.localCoverPath, '/offline/sunburst.jpg');
    expect(byPlays.topTracks.first.title, 'Morning Light');

    final byDuration = StatsAggregator.compute(
      events: sampleEvents,
      filter: filter,
      sortBy: StatsSortBy.duration,
      now: referenceNow,
    );
    expect(byDuration.topArtists.first.name, 'Tidepool');
    expect(byDuration.topArtists.first.totalListenedMs, 600000);
    expect(byDuration.topAlbums.first.title, 'Oceanic');
    expect(byDuration.topTracks.first.title, 'Deep Dive');
  });

  group('multi-artist album resolution', () {
    const filter = StatsTimeFilter(preset: StatsTimeRangePreset.allTime);

    test(
      'uses recorded albumArtistName instead of last-played track artist',
      () {
        final events = [
          makeEvent(
            playedAtLocal: DateTime(2026, 12, 10, 10),
            trackId: 101,
            trackTitle: 'Song One',
            albumId: 500,
            albumTitle: 'Pamasko Ng Mga Bituin',
            artistId: 1,
            artistName: 'Track Artist A',
            albumArtistId: 900,
            albumArtistName: 'Various Artists',
            listenedMs: 180000,
            albumHasCover: true,
            albumCoverUrl: '/albums/500/cover',
          ),
          makeEvent(
            playedAtLocal: DateTime(2026, 12, 11, 10),
            trackId: 102,
            trackTitle: 'Song Two',
            albumId: 500,
            albumTitle: 'Pamasko Ng Mga Bituin',
            artistId: 2,
            artistName: 'Verni Gonzales',
            albumArtistId: 900,
            albumArtistName: 'Various Artists',
            listenedMs: 200000,
            albumHasCover: true,
            albumCoverUrl: '/albums/500/cover',
          ),
        ];

        final stats = StatsAggregator.compute(
          events: events,
          filter: filter,
          sortBy: StatsSortBy.plays,
          now: referenceNow,
        );

        expect(stats.topAlbums, hasLength(1));
        expect(stats.topAlbums.first.artistId, 900);
        expect(stats.topAlbums.first.artistName, 'Various Artists');
        expect(stats.topArtists.map((a) => a.name), [
          'Verni Gonzales',
          'Track Artist A',
        ]);
        // Compilation-only artists still get cover art from the album they appeared on.
        expect(stats.topArtists.first.topAlbumHasCover, isTrue);
        expect(stats.topArtists.first.topAlbumCoverUrl, '/albums/500/cover');
        expect(stats.topArtists.last.topAlbumHasCover, isTrue);
        expect(stats.topArtists.last.topAlbumCoverUrl, '/albums/500/cover');
      },
    );

    test('resolves legacy events via albumArtistsById lookup', () {
      final legacyEvents = [
        makeEvent(
          playedAtLocal: DateTime(2026, 12, 10, 10),
          trackId: 101,
          trackTitle: 'Track A',
          albumId: 501,
          albumTitle: 'Collab Album',
          artistId: 1,
          artistName: 'Guest Artist',
          listenedMs: 180000,
        ),
        makeEvent(
          playedAtLocal: DateTime(2026, 12, 11, 10),
          trackId: 102,
          trackTitle: 'Track B',
          albumId: 501,
          albumTitle: 'Collab Album',
          artistId: 2,
          artistName: 'Another Guest',
          listenedMs: 180000,
        ),
      ];

      final stats = StatsAggregator.compute(
        events: legacyEvents,
        filter: filter,
        sortBy: StatsSortBy.plays,
        albumArtistsById: const {501: (artistId: 77, artistName: 'Main Band')},
        now: referenceNow,
      );

      expect(stats.topAlbums.single.artistId, 77);
      expect(stats.topAlbums.single.artistName, 'Main Band');
    });

    test('falls back to Various Artists for legacy multi-artist plays without lookup', () {
      final legacyEvents = [
        makeEvent(
          playedAtLocal: DateTime(2026, 12, 10, 10),
          trackId: 101,
          trackTitle: 'Track A',
          albumId: 502,
          albumTitle: 'Compilation',
          artistId: 1,
          artistName: 'Artist One',
          listenedMs: 180000,
        ),
        makeEvent(
          playedAtLocal: DateTime(2026, 12, 11, 10),
          trackId: 102,
          trackTitle: 'Track B',
          albumId: 502,
          albumTitle: 'Compilation',
          artistId: 2,
          artistName: 'Artist Two',
          listenedMs: 180000,
        ),
      ];

      final stats = StatsAggregator.compute(
        events: legacyEvents,
        filter: filter,
        sortBy: StatsSortBy.plays,
        now: referenceNow,
      );

      expect(stats.topAlbums.single.artistId, 0);
      expect(stats.topAlbums.single.artistName, 'Various Artists');
    });

    test('retains single track artist for legacy single-artist album without lookup', () {
      final legacyEvents = [
        makeEvent(
          playedAtLocal: DateTime(2026, 12, 10, 10),
          trackId: 101,
          trackTitle: 'Track A',
          albumId: 503,
          albumTitle: 'Solo Record',
          artistId: 15,
          artistName: 'Solo Artist',
          listenedMs: 180000,
        ),
        makeEvent(
          playedAtLocal: DateTime(2026, 12, 11, 10),
          trackId: 102,
          trackTitle: 'Track B',
          albumId: 503,
          albumTitle: 'Solo Record',
          artistId: 15,
          artistName: 'Solo Artist',
          listenedMs: 180000,
        ),
      ];

      final stats = StatsAggregator.compute(
        events: legacyEvents,
        filter: filter,
        sortBy: StatsSortBy.plays,
        now: referenceNow,
      );

      expect(stats.topAlbums.single.artistId, 15);
      expect(stats.topAlbums.single.artistName, 'Solo Artist');
    });

    test('separates pre-fix compilation events sharing albumArtistId across track artists', () {
      final events = [
        makeEvent(
          playedAtLocal: DateTime(2026, 12, 10, 10),
          trackId: 201,
          trackTitle: 'First Song',
          albumId: 600,
          albumTitle: 'Comp Vol. 1',
          artistId: 42,
          artistName: 'Artist Alpha',
          albumArtistId: 42,
          albumArtistName: 'Compilations',
          listenedMs: 180000,
          albumHasCover: true,
          albumCoverUrl: '/albums/600/cover',
        ),
        makeEvent(
          playedAtLocal: DateTime(2026, 12, 11, 10),
          trackId: 202,
          trackTitle: 'Second Song',
          albumId: 600,
          albumTitle: 'Comp Vol. 1',
          artistId: 42,
          artistName: 'Artist Alpha',
          albumArtistId: 42,
          albumArtistName: 'Compilations',
          listenedMs: 120000,
          albumHasCover: true,
          albumCoverUrl: '/albums/600/cover',
        ),
        makeEvent(
          playedAtLocal: DateTime(2026, 12, 12, 10),
          trackId: 203,
          trackTitle: 'Third Song',
          albumId: 600,
          albumTitle: 'Comp Vol. 1',
          artistId: 42,
          artistName: 'Artist Beta',
          albumArtistId: 42,
          albumArtistName: 'Compilations',
          listenedMs: 240000,
          albumHasCover: true,
          albumCoverUrl: '/albums/600/cover',
        ),
      ];

      final stats = StatsAggregator.compute(
        events: events,
        filter: filter,
        sortBy: StatsSortBy.plays,
        now: referenceNow,
      );

      expect(stats.topArtists, hasLength(2));
      expect(stats.uniqueArtists, 2);

      final alpha = stats.topArtists[0];
      expect(alpha.name, 'Artist Alpha');
      expect(alpha.artistId, 0);
      expect(alpha.playCount, 2);
      expect(alpha.totalListenedMs, 300000);
      expect(alpha.topAlbumHasCover, isTrue);
      expect(alpha.topAlbumCoverUrl, '/albums/600/cover');

      final beta = stats.topArtists[1];
      expect(beta.name, 'Artist Beta');
      expect(beta.artistId, 0);
      expect(beta.playCount, 1);
      expect(beta.totalListenedMs, 240000);
      expect(beta.topAlbumHasCover, isTrue);
      expect(beta.topAlbumCoverUrl, '/albums/600/cover');

      expect(stats.topAlbums.single.artistId, 42);
      expect(stats.topAlbums.single.artistName, 'Compilations');
      expect(stats.topTracks.map((t) => t.artistId), everyElement(0));
    });

    test('merges artist across solo album and pre-fix or post-fix compilation plays', () {
      final events = [
        makeEvent(
          playedAtLocal: DateTime(2026, 12, 10, 10),
          trackId: 301,
          trackTitle: 'Solo Track',
          albumId: 700,
          albumTitle: 'Solo LP',
          artistId: 10,
          artistName: 'Aurora Band',
          albumArtistId: 10,
          albumArtistName: 'Aurora Band',
          listenedMs: 200000,
          albumHasCover: true,
          albumCoverUrl: '/albums/700/cover',
        ),
        // Pre-fix compilation play carrying Compilations albumArtistId
        makeEvent(
          playedAtLocal: DateTime(2026, 12, 11, 10),
          trackId: 302,
          trackTitle: 'Comp Track 1',
          albumId: 701,
          albumTitle: 'Comp Vol. 2',
          artistId: 42,
          artistName: 'aurora band',
          albumArtistId: 42,
          albumArtistName: 'Compilations',
          listenedMs: 150000,
          albumHasCover: true,
          albumCoverUrl: '/albums/701/cover',
        ),
        // Post-fix compilation play with artistId 0
        makeEvent(
          playedAtLocal: DateTime(2026, 12, 12, 10),
          trackId: 303,
          trackTitle: 'Comp Track 2',
          albumId: 701,
          albumTitle: 'Comp Vol. 2',
          artistId: 0,
          artistName: 'Aurora Band',
          albumArtistId: 42,
          albumArtistName: 'Compilations',
          listenedMs: 100000,
          albumHasCover: true,
          albumCoverUrl: '/albums/701/cover',
        ),
      ];

      final stats = StatsAggregator.compute(
        events: events,
        filter: filter,
        sortBy: StatsSortBy.plays,
        now: referenceNow,
      );

      expect(stats.topArtists, hasLength(1));
      final artist = stats.topArtists.single;
      expect(artist.artistId, 10);
      expect(artist.name, 'Aurora Band');
      expect(artist.playCount, 3);
      expect(artist.totalListenedMs, 450000);
      expect(artist.uniqueAlbumCount, 2);
      expect(artist.uniqueTrackCount, 3);
      expect(artist.topAlbumHasCover, isTrue);
      expect(artist.topAlbumCoverUrl, '/albums/700/cover');
    });

    test('separates legacy compilation events sharing artistId without albumArtistName or lookup', () {
      final legacyEvents = [
        makeEvent(
          playedAtLocal: DateTime(2026, 12, 10, 10),
          trackId: 401,
          trackTitle: 'Old Comp A',
          albumId: 800,
          albumTitle: 'Old Compilation',
          artistId: 99,
          artistName: 'Legacy One',
          listenedMs: 180000,
        ),
        makeEvent(
          playedAtLocal: DateTime(2026, 12, 11, 10),
          trackId: 402,
          trackTitle: 'Old Comp B',
          albumId: 800,
          albumTitle: 'Old Compilation',
          artistId: 99,
          artistName: 'Legacy Two',
          listenedMs: 240000,
        ),
      ];

      final stats = StatsAggregator.compute(
        events: legacyEvents,
        filter: filter,
        sortBy: StatsSortBy.plays,
        now: referenceNow,
      );

      expect(stats.topArtists, hasLength(2));
      expect(stats.topArtists.map((a) => a.name), ['Legacy Two', 'Legacy One']);
      expect(stats.topArtists.map((a) => a.artistId), everyElement(0));
      expect(stats.topAlbums.single.artistId, 0);
      expect(stats.topAlbums.single.artistName, 'Various Artists');
    });
  });
}
