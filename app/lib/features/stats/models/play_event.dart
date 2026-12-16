/// Represents a single qualifying track playback event recorded locally.
class const PlayEvent({
  required final int playedAtMs,
  required final int trackId,
  required final String trackTitle,
  required final int albumId,
  required final String albumTitle,
  required final int artistId,
  required final String artistName,
  final int? albumArtistId,
  final String? albumArtistName,
  required final int listenedMs,
  final int? trackDurationMs,
  final bool albumHasCover = false,
  final String albumCoverUrl = '',
  final String? albumLocalCoverPath,
}) {
  /// Local [DateTime] when this play was recorded.
  DateTime get playedAt =>
      DateTime.fromMillisecondsSinceEpoch(playedAtMs, isUtc: true).toLocal();

  /// Parses a [PlayEvent] from a JSON map with defensive defaults.
  factory PlayEvent.fromJson(Map<String, dynamic> json) {
    return PlayEvent(
      playedAtMs: (json['playedAtMs'] as num?)?.toInt() ?? 0,
      trackId: (json['trackId'] as num?)?.toInt() ?? 0,
      trackTitle: json['trackTitle'] as String? ?? 'Untitled Track',
      albumId: (json['albumId'] as num?)?.toInt() ?? 0,
      albumTitle: json['albumTitle'] as String? ?? 'Untitled Album',
      artistId: (json['artistId'] as num?)?.toInt() ?? 0,
      artistName: json['artistName'] as String? ?? 'Unknown Artist',
      albumArtistId: (json['albumArtistId'] as num?)?.toInt(),
      albumArtistName: json['albumArtistName'] as String?,
      listenedMs: ((json['listenedMs'] as num?)?.toInt() ?? 0).clamp(
        0,
        1 << 31,
      ),
      trackDurationMs: (json['trackDurationMs'] as num?)?.toInt(),
      albumHasCover: json['albumHasCover'] as bool? ?? false,
      albumCoverUrl: json['albumCoverUrl'] as String? ?? '',
      albumLocalCoverPath: json['albumLocalCoverPath'] as String?,
    );
  }

  /// Serializes this event to a JSON map for JSONL persistence.
  Map<String, dynamic> toJson() {
    return {
      'playedAtMs': playedAtMs,
      'trackId': trackId,
      'trackTitle': trackTitle,
      'albumId': albumId,
      'albumTitle': albumTitle,
      'artistId': artistId,
      'artistName': artistName,
      'albumArtistId': ?albumArtistId,
      'albumArtistName': ?albumArtistName,
      'listenedMs': listenedMs,
      'trackDurationMs': ?trackDurationMs,
      'albumHasCover': albumHasCover,
      'albumCoverUrl': albumCoverUrl,
      'albumLocalCoverPath': ?albumLocalCoverPath,
    };
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PlayEvent &&
          runtimeType == other.runtimeType &&
          playedAtMs == other.playedAtMs &&
          trackId == other.trackId &&
          trackTitle == other.trackTitle &&
          albumId == other.albumId &&
          albumTitle == other.albumTitle &&
          artistId == other.artistId &&
          artistName == other.artistName &&
          albumArtistId == other.albumArtistId &&
          albumArtistName == other.albumArtistName &&
          listenedMs == other.listenedMs &&
          trackDurationMs == other.trackDurationMs &&
          albumHasCover == other.albumHasCover &&
          albumCoverUrl == other.albumCoverUrl &&
          albumLocalCoverPath == other.albumLocalCoverPath;

  @override
  int get hashCode => Object.hash(
    playedAtMs,
    trackId,
    trackTitle,
    albumId,
    albumTitle,
    artistId,
    artistName,
    albumArtistId,
    albumArtistName,
    listenedMs,
    trackDurationMs,
    albumHasCover,
    albumCoverUrl,
    albumLocalCoverPath,
  );
}
