import 'package:hoardlib/features/stats/models/listening_stats.dart';
import 'package:hoardlib/features/stats/models/play_event.dart';
import 'package:hoardlib/features/stats/models/stats_time_range.dart';

/// Pure aggregation engine turning raw [PlayEvent]s into Recap [ListeningStats].
class StatsAggregator {
  /// Aggregates [events] for [filter] and ranks results according to [sortBy].
  static ListeningStats compute({
    required List<PlayEvent> events,
    required StatsTimeFilter filter,
    required StatsSortBy sortBy,
    Map<int, ({int artistId, String artistName})> albumArtistsById = const {},
    DateTime? now,
  }) {
    final referenceNow = now ?? DateTime.now();
    final bounds = filter.resolveBounds(referenceNow);
    final start = bounds.start;
    final end = bounds.end;

    final trackGroups = <int, _TrackAccumulator>{};
    final albumGroups = <int, _AlbumAccumulator>{};
    final artistGroups = <String, _ArtistAccumulator>{};

    final filteredEvents =
        <({PlayEvent event, String artistKey, int candidateArtistId})>[];
    final artistKeysByCandidateId = <int, Set<String>>{};

    for (final event in events) {
      final playedAt = event.playedAt;
      if (start != null && playedAt.isBefore(start)) continue;
      if (end != null && playedAt.isAfter(end)) continue;

      final artistKey = _artistKey(event.artistId, event.artistName);
      final candidateArtistId = _candidateArtistId(
        event,
        albumArtistsById[event.albumId],
      );
      if (candidateArtistId > 0) {
        artistKeysByCandidateId
            .putIfAbsent(candidateArtistId, () => <String>{})
            .add(artistKey);
      }
      filteredEvents.add((
        event: event,
        artistKey: artistKey,
        candidateArtistId: candidateArtistId,
      ));
    }

    var totalPlays = 0;
    var totalListenedMs = 0;

    for (final entry in filteredEvents) {
      final event = entry.event;
      final effectiveArtistId =
          entry.candidateArtistId > 0 &&
              artistKeysByCandidateId[entry.candidateArtistId]!.length == 1
          ? entry.candidateArtistId
          : 0;

      totalPlays++;
      totalListenedMs += event.listenedMs;

      trackGroups
          .putIfAbsent(
            event.trackId,
            () => _TrackAccumulator.fromEvent(
              event,
              effectiveArtistId: effectiveArtistId,
            ),
          )
          .add(event, effectiveArtistId: effectiveArtistId);

      albumGroups
          .putIfAbsent(event.albumId, () => _AlbumAccumulator.fromEvent(event))
          .add(event);

      artistGroups
          .putIfAbsent(
            entry.artistKey,
            () => _ArtistAccumulator.fromEvent(
              event,
              entry.artistKey,
              effectiveArtistId: effectiveArtistId,
            ),
          )
          .add(event, effectiveArtistId: effectiveArtistId);
    }

    final topTracks = trackGroups.values.map((acc) => acc.build()).toList()
      ..sort(
        (a, b) => _compareMetrics(
          sortBy: sortBy,
          playsA: a.playCount,
          playsB: b.playCount,
          durationA: a.totalListenedMs,
          durationB: b.totalListenedMs,
          labelA: a.title,
          labelB: b.title,
        ),
      );

    final topAlbums =
        albumGroups.values
            .map(
              (acc) =>
                  acc.build(fallbackAlbumArtist: albumArtistsById[acc.albumId]),
            )
            .toList()
          ..sort(
            (a, b) => _compareMetrics(
              sortBy: sortBy,
              playsA: a.playCount,
              playsB: b.playCount,
              durationA: a.totalListenedMs,
              durationB: b.totalListenedMs,
              labelA: a.title,
              labelB: b.title,
            ),
          );

    final topAlbumByArtistKey = <String, AlbumStat>{};
    for (final album in topAlbums) {
      final key = _artistKey(album.artistId, album.artistName);
      topAlbumByArtistKey.putIfAbsent(key, () => album);
    }

    final topArtists =
        artistGroups.values
            .map(
              (acc) => acc.build(
                topAlbum: topAlbumByArtistKey[acc.key],
                sortBy: sortBy,
              ),
            )
            .toList()
          ..sort(
            (a, b) => _compareMetrics(
              sortBy: sortBy,
              playsA: a.playCount,
              playsB: b.playCount,
              durationA: a.totalListenedMs,
              durationB: b.totalListenedMs,
              labelA: a.name,
              labelB: b.name,
            ),
          );

    return ListeningStats(
      filter: filter,
      dateRangeLabel: filter.formatDateRangeLabel(referenceNow),
      sortBy: sortBy,
      totalPlays: totalPlays,
      totalListenedMs: totalListenedMs,
      uniqueTracks: topTracks.length,
      uniqueAlbums: topAlbums.length,
      uniqueArtists: topArtists.length,
      topTracks: topTracks,
      topAlbums: topAlbums,
      topArtists: topArtists,
    );
  }

  static int _compareMetrics({
    required StatsSortBy sortBy,
    required int playsA,
    required int playsB,
    required int durationA,
    required int durationB,
    required String labelA,
    required String labelB,
  }) {
    final primary = switch (sortBy) {
      StatsSortBy.plays => playsB.compareTo(playsA),
      StatsSortBy.duration => durationB.compareTo(durationA),
    };
    if (primary != 0) return primary;

    final secondary = switch (sortBy) {
      StatsSortBy.plays => durationB.compareTo(durationA),
      StatsSortBy.duration => playsB.compareTo(playsA),
    };
    if (secondary != 0) return secondary;

    return labelA.toLowerCase().compareTo(labelB.toLowerCase());
  }

  static int _candidateArtistId(
    PlayEvent event,
    ({int artistId, String artistName})? fallbackAlbumArtist,
  ) {
    if (event.artistId <= 0) return 0;

    final albumArtistId = event.albumArtistId ?? fallbackAlbumArtist?.artistId;
    final explicitAlbumArtistName = event.albumArtistName?.trim();
    final albumArtistName =
        (explicitAlbumArtistName != null && explicitAlbumArtistName.isNotEmpty)
        ? explicitAlbumArtistName
        : fallbackAlbumArtist?.artistName.trim();

    if (albumArtistId != null &&
        event.artistId == albumArtistId &&
        albumArtistName != null &&
        albumArtistName.isNotEmpty &&
        event.artistName.trim().toLowerCase() !=
            albumArtistName.toLowerCase()) {
      return 0;
    }

    return event.artistId;
  }

  static String _artistKey(int artistId, String artistName) {
    final normalized = artistName.trim().toLowerCase();
    if (normalized.isNotEmpty) return 'name:$normalized';
    return artistId > 0 ? 'id:$artistId' : 'name:';
  }
}

class _TrackAccumulator {
  _TrackAccumulator.fromEvent(PlayEvent event, {required int effectiveArtistId})
    : trackId = event.trackId,
      title = event.trackTitle,
      artistId = effectiveArtistId,
      artistName = event.artistName,
      albumId = event.albumId,
      albumTitle = event.albumTitle,
      albumHasCover = event.albumHasCover,
      albumCoverUrl = event.albumCoverUrl,
      albumLocalCoverPath = event.albumLocalCoverPath;

  final int trackId;
  String title;
  int artistId;
  String artistName;
  int albumId;
  String albumTitle;
  bool albumHasCover;
  String albumCoverUrl;
  String? albumLocalCoverPath;
  int playCount = 0;
  int totalListenedMs = 0;

  void add(PlayEvent event, {required int effectiveArtistId}) {
    playCount++;
    totalListenedMs += event.listenedMs;
    title = event.trackTitle;
    artistId = effectiveArtistId;
    artistName = event.artistName;
    albumId = event.albumId;
    albumTitle = event.albumTitle;
    albumHasCover = albumHasCover || event.albumHasCover;
    if (event.albumCoverUrl.isNotEmpty) {
      albumCoverUrl = event.albumCoverUrl;
    }
    final localCover = event.albumLocalCoverPath;
    if (localCover != null && localCover.isNotEmpty) {
      albumLocalCoverPath = localCover;
    }
  }

  TrackStat build() {
    return TrackStat(
      trackId: trackId,
      title: title,
      artistId: artistId,
      artistName: artistName,
      albumId: albumId,
      albumTitle: albumTitle,
      albumHasCover: albumHasCover,
      albumCoverUrl: albumCoverUrl,
      albumLocalCoverPath: albumLocalCoverPath,
      playCount: playCount,
      totalListenedMs: totalListenedMs,
    );
  }
}

class _AlbumAccumulator {
  _AlbumAccumulator.fromEvent(PlayEvent event)
    : albumId = event.albumId,
      title = event.albumTitle,
      trackArtistId = event.artistId,
      trackArtistName = event.artistName,
      hasCover = event.albumHasCover,
      coverUrl = event.albumCoverUrl,
      localCoverPath = event.albumLocalCoverPath;

  final int albumId;
  String title;
  int trackArtistId;
  String trackArtistName;
  int? explicitAlbumArtistId;
  String? explicitAlbumArtistName;
  bool hasCover;
  String coverUrl;
  String? localCoverPath;
  int playCount = 0;
  int totalListenedMs = 0;
  final Set<int> uniqueTrackIds = <int>{};
  final Set<String> distinctTrackArtistKeys = <String>{};

  void add(PlayEvent event) {
    playCount++;
    totalListenedMs += event.listenedMs;
    uniqueTrackIds.add(event.trackId);
    distinctTrackArtistKeys.add(
      StatsAggregator._artistKey(event.artistId, event.artistName),
    );
    title = event.albumTitle;
    trackArtistId = event.artistId;
    trackArtistName = event.artistName;

    final explicitName = event.albumArtistName?.trim();
    if (explicitName != null && explicitName.isNotEmpty) {
      explicitAlbumArtistName = explicitName;
      explicitAlbumArtistId = event.albumArtistId ?? 0;
    }

    hasCover = hasCover || event.albumHasCover;
    if (event.albumCoverUrl.isNotEmpty) {
      coverUrl = event.albumCoverUrl;
    }
    final localCover = event.albumLocalCoverPath;
    if (localCover != null && localCover.isNotEmpty) {
      localCoverPath = localCover;
    }
  }

  AlbumStat build({({int artistId, String artistName})? fallbackAlbumArtist}) {
    final (resolvedArtistId, resolvedArtistName) = _resolveAlbumArtist(
      fallbackAlbumArtist,
    );

    return AlbumStat(
      albumId: albumId,
      title: title,
      artistId: resolvedArtistId,
      artistName: resolvedArtistName,
      hasCover: hasCover,
      coverUrl: coverUrl,
      localCoverPath: localCoverPath,
      playCount: playCount,
      totalListenedMs: totalListenedMs,
      uniqueTrackCount: uniqueTrackIds.length,
    );
  }

  (int, String) _resolveAlbumArtist(
    ({int artistId, String artistName})? fallbackAlbumArtist,
  ) {
    final explicitName = explicitAlbumArtistName;
    if (explicitName != null) {
      return (explicitAlbumArtistId ?? 0, explicitName);
    }

    if (fallbackAlbumArtist != null &&
        fallbackAlbumArtist.artistName.trim().isNotEmpty) {
      return (fallbackAlbumArtist.artistId, fallbackAlbumArtist.artistName);
    }

    if (distinctTrackArtistKeys.length > 1) {
      return (0, 'Various Artists');
    }

    return (trackArtistId, trackArtistName);
  }
}

class _ArtistAccumulator {
  _ArtistAccumulator.fromEvent(
    PlayEvent event,
    this.key, {
    required int effectiveArtistId,
  }) : artistId = effectiveArtistId,
       name = event.artistName.trim().isEmpty
           ? event.artistName
           : event.artistName.trim();

  final String key;
  int artistId;
  String name;
  int playCount = 0;
  int totalListenedMs = 0;
  final Set<int> uniqueTrackIds = <int>{};
  final Set<int> uniqueAlbumIds = <int>{};
  final Map<int, _ArtistAlbumMetrics> albumMetrics =
      <int, _ArtistAlbumMetrics>{};

  void add(PlayEvent event, {required int effectiveArtistId}) {
    playCount++;
    totalListenedMs += event.listenedMs;
    uniqueTrackIds.add(event.trackId);
    uniqueAlbumIds.add(event.albumId);
    albumMetrics
        .putIfAbsent(event.albumId, () => _ArtistAlbumMetrics.fromEvent(event))
        .add(event);
    if (effectiveArtistId > 0) {
      artistId = effectiveArtistId;
    }
    final trimmedName = event.artistName.trim();
    if (trimmedName.isNotEmpty) {
      name = trimmedName;
    }
  }

  ArtistStat build({AlbumStat? topAlbum, required StatsSortBy sortBy}) {
    final fallbackAlbum = topAlbum == null ? _bestPlayedAlbum(sortBy) : null;

    return ArtistStat(
      artistId: artistId,
      name: name,
      playCount: playCount,
      totalListenedMs: totalListenedMs,
      uniqueTrackCount: uniqueTrackIds.length,
      uniqueAlbumCount: uniqueAlbumIds.length,
      topAlbumHasCover: topAlbum?.hasCover ?? fallbackAlbum?.hasCover ?? false,
      topAlbumCoverUrl: topAlbum?.coverUrl ?? fallbackAlbum?.coverUrl ?? '',
      topAlbumLocalCoverPath:
          topAlbum?.localCoverPath ?? fallbackAlbum?.localCoverPath,
    );
  }

  _ArtistAlbumMetrics? _bestPlayedAlbum(StatsSortBy sortBy) {
    if (albumMetrics.isEmpty) return null;
    final sorted = albumMetrics.values.toList()
      ..sort(
        (a, b) => StatsAggregator._compareMetrics(
          sortBy: sortBy,
          playsA: a.playCount,
          playsB: b.playCount,
          durationA: a.totalListenedMs,
          durationB: b.totalListenedMs,
          labelA: a.albumTitle,
          labelB: b.albumTitle,
        ),
      );
    return sorted.first;
  }
}

class _ArtistAlbumMetrics {
  _ArtistAlbumMetrics.fromEvent(PlayEvent event)
    : albumTitle = event.albumTitle,
      hasCover = event.albumHasCover,
      coverUrl = event.albumCoverUrl,
      localCoverPath = event.albumLocalCoverPath;

  String albumTitle;
  bool hasCover;
  String coverUrl;
  String? localCoverPath;
  int playCount = 0;
  int totalListenedMs = 0;

  void add(PlayEvent event) {
    playCount++;
    totalListenedMs += event.listenedMs;
    albumTitle = event.albumTitle;
    hasCover = hasCover || event.albumHasCover;
    if (event.albumCoverUrl.isNotEmpty) {
      coverUrl = event.albumCoverUrl;
    }
    final localCover = event.albumLocalCoverPath;
    if (localCover != null && localCover.isNotEmpty) {
      localCoverPath = localCover;
    }
  }
}
