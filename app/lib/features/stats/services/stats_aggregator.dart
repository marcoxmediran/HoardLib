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
    DateTime? now,
  }) {
    final referenceNow = now ?? DateTime.now();
    final bounds = filter.resolveBounds(referenceNow);
    final start = bounds.start;
    final end = bounds.end;

    final trackGroups = <int, _TrackAccumulator>{};
    final albumGroups = <int, _AlbumAccumulator>{};
    final artistGroups = <String, _ArtistAccumulator>{};

    var totalPlays = 0;
    var totalListenedMs = 0;

    for (final event in events) {
      final playedAt = event.playedAt;
      if (start != null && playedAt.isBefore(start)) continue;
      if (end != null && playedAt.isAfter(end)) continue;

      totalPlays++;
      totalListenedMs += event.listenedMs;

      trackGroups
          .putIfAbsent(event.trackId, () => _TrackAccumulator.fromEvent(event))
          .add(event);

      albumGroups
          .putIfAbsent(event.albumId, () => _AlbumAccumulator.fromEvent(event))
          .add(event);

      final artistKey = event.artistId > 0
          ? 'id:${event.artistId}'
          : 'name:${event.artistName.trim().toLowerCase()}';
      artistGroups
          .putIfAbsent(
            artistKey,
            () => _ArtistAccumulator.fromEvent(event, artistKey),
          )
          .add(event);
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

    final topAlbums = albumGroups.values.map((acc) => acc.build()).toList()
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
      final key = album.artistId > 0
          ? 'id:${album.artistId}'
          : 'name:${album.artistName.trim().toLowerCase()}';
      topAlbumByArtistKey.putIfAbsent(key, () => album);
    }

    final topArtists =
        artistGroups.values
            .map((acc) => acc.build(topAlbum: topAlbumByArtistKey[acc.key]))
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
}

class _TrackAccumulator {
  _TrackAccumulator.fromEvent(PlayEvent event)
    : trackId = event.trackId,
      title = event.trackTitle,
      artistId = event.artistId,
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

  void add(PlayEvent event) {
    playCount++;
    totalListenedMs += event.listenedMs;
    title = event.trackTitle;
    artistId = event.artistId;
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
      artistId = event.artistId,
      artistName = event.artistName,
      hasCover = event.albumHasCover,
      coverUrl = event.albumCoverUrl,
      localCoverPath = event.albumLocalCoverPath;

  final int albumId;
  String title;
  int artistId;
  String artistName;
  bool hasCover;
  String coverUrl;
  String? localCoverPath;
  int playCount = 0;
  int totalListenedMs = 0;
  final Set<int> uniqueTrackIds = <int>{};

  void add(PlayEvent event) {
    playCount++;
    totalListenedMs += event.listenedMs;
    uniqueTrackIds.add(event.trackId);
    title = event.albumTitle;
    artistId = event.artistId;
    artistName = event.artistName;
    hasCover = hasCover || event.albumHasCover;
    if (event.albumCoverUrl.isNotEmpty) {
      coverUrl = event.albumCoverUrl;
    }
    final localCover = event.albumLocalCoverPath;
    if (localCover != null && localCover.isNotEmpty) {
      localCoverPath = localCover;
    }
  }

  AlbumStat build() {
    return AlbumStat(
      albumId: albumId,
      title: title,
      artistId: artistId,
      artistName: artistName,
      hasCover: hasCover,
      coverUrl: coverUrl,
      localCoverPath: localCoverPath,
      playCount: playCount,
      totalListenedMs: totalListenedMs,
      uniqueTrackCount: uniqueTrackIds.length,
    );
  }
}

class _ArtistAccumulator {
  _ArtistAccumulator.fromEvent(PlayEvent event, this.key)
    : artistId = event.artistId,
      name = event.artistName;

  final String key;
  int artistId;
  String name;
  int playCount = 0;
  int totalListenedMs = 0;
  final Set<int> uniqueTrackIds = <int>{};
  final Set<int> uniqueAlbumIds = <int>{};

  void add(PlayEvent event) {
    playCount++;
    totalListenedMs += event.listenedMs;
    uniqueTrackIds.add(event.trackId);
    uniqueAlbumIds.add(event.albumId);
    if (event.artistId > 0) {
      artistId = event.artistId;
    }
    name = event.artistName;
  }

  ArtistStat build({AlbumStat? topAlbum}) {
    return ArtistStat(
      artistId: artistId,
      name: name,
      playCount: playCount,
      totalListenedMs: totalListenedMs,
      uniqueTrackCount: uniqueTrackIds.length,
      uniqueAlbumCount: uniqueAlbumIds.length,
      topAlbumHasCover: topAlbum?.hasCover ?? false,
      topAlbumCoverUrl: topAlbum?.coverUrl ?? '',
      topAlbumLocalCoverPath: topAlbum?.localCoverPath,
    );
  }
}
