import 'package:hoardlib/features/stats/models/stats_time_range.dart';

/// Aggregated listening statistics for a single track.
class const TrackStat({
  required final int trackId,
  required final String title,
  required final int artistId,
  required final String artistName,
  required final int albumId,
  required final String albumTitle,
  required final bool albumHasCover,
  required final String albumCoverUrl,
  final String? albumLocalCoverPath,
  required final int playCount,
  required final int totalListenedMs,
}) {
  /// Total active listening duration for this track.
  Duration get totalDuration => Duration(milliseconds: totalListenedMs);
}

/// Aggregated listening statistics for a single album.
class const AlbumStat({
  required final int albumId,
  required final String title,
  required final int artistId,
  required final String artistName,
  required final bool hasCover,
  required final String coverUrl,
  final String? localCoverPath,
  required final int playCount,
  required final int totalListenedMs,
  required final int uniqueTrackCount,
}) {
  /// Total active listening duration for this album.
  Duration get totalDuration => Duration(milliseconds: totalListenedMs);
}

/// Aggregated listening statistics for a single artist.
class const ArtistStat({
  required final int artistId,
  required final String name,
  required final int playCount,
  required final int totalListenedMs,
  required final int uniqueTrackCount,
  required final int uniqueAlbumCount,
  required final bool topAlbumHasCover,
  required final String topAlbumCoverUrl,
  final String? topAlbumLocalCoverPath,
}) {
  /// Total active listening duration for this artist.
  Duration get totalDuration => Duration(milliseconds: totalListenedMs);
}

/// Complete listening statistics snapshot for a selected time window and sort mode.
class const ListeningStats({
  required final StatsTimeFilter filter,
  required final String dateRangeLabel,
  required final StatsSortBy sortBy,
  required final int totalPlays,
  required final int totalListenedMs,
  required final int uniqueTracks,
  required final int uniqueAlbums,
  required final int uniqueArtists,
  required final List<TrackStat> topTracks,
  required final List<AlbumStat> topAlbums,
  required final List<ArtistStat> topArtists,
}) {
  /// Whether there are zero qualifying plays in this period.
  bool get isEmpty => totalPlays == 0;

  /// Total active listening duration across all plays in this period.
  Duration get totalDuration => Duration(milliseconds: totalListenedMs);
}
