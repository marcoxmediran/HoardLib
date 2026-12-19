import 'package:flutter/foundation.dart';
import 'package:hoardlib/features/library/models/track.dart';

/// Represents a music album in the HoardLib collection.
class const Album({
  required final int id,
  required final String title,
  final int? year,
  required final bool listened,
  required final bool hasCover,
  required final String coverUrl,
  required final String downloadUrl,
  required final String artistName,
  required final int artistId,
  final List<Track> tracks = const [],
  final String? localCoverPath,
  final bool isDownloaded = false,
}) {
  /// Total size of all tracks in this album, in bytes.
  int get totalSizeBytes =>
      tracks.fold(0, (sum, track) => sum + track.fileSizeBytes);

  /// Returns a copy of this album with the specified fields updated.
  Album copyWith({
    int? id,
    String? title,
    int? year,
    bool? listened,
    bool? hasCover,
    String? coverUrl,
    String? downloadUrl,
    String? artistName,
    int? artistId,
    List<Track>? tracks,
    String? localCoverPath,
    bool? isDownloaded,
  }) {
    return Album(
      id: id ?? this.id,
      title: title ?? this.title,
      year: year ?? this.year,
      listened: listened ?? this.listened,
      hasCover: hasCover ?? this.hasCover,
      coverUrl: coverUrl ?? this.coverUrl,
      downloadUrl: downloadUrl ?? this.downloadUrl,
      artistName: artistName ?? this.artistName,
      artistId: artistId ?? this.artistId,
      tracks: tracks ?? this.tracks,
      localCoverPath: localCoverPath ?? this.localCoverPath,
      isDownloaded: isDownloaded ?? this.isDownloaded,
    );
  }

  /// Parses an [Album] from a JSON map.
  factory Album.fromJson(Map<String, dynamic> json) {
    final rawTracks = json['tracks'];
    final parsedTracks = rawTracks is List
        ? rawTracks
              .map((t) => Track.fromJson(t as Map<String, dynamic>))
              .toList()
        : <Track>[];

    return Album(
      id: json['id'] as int,
      title: json['title'] as String? ?? 'Untitled Album',
      year: json['year'] as int?,
      listened: json['listened'] as bool? ?? false,
      hasCover: json['hasCover'] as bool? ?? false,
      coverUrl: json['coverUrl'] as String? ?? '',
      downloadUrl: json['downloadUrl'] as String? ?? '',
      artistName: json['artistName'] as String? ?? 'Unknown Artist',
      artistId: (json['artistId'] as num?)?.toInt() ?? 0,
      tracks: parsedTracks,
      localCoverPath: json['localCoverPath'] as String?,
      isDownloaded: json['isDownloaded'] as bool? ?? false,
    );
  }

  /// Serializes this album to a JSON map.
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'year': year,
      'listened': listened,
      'hasCover': hasCover,
      'coverUrl': coverUrl,
      'downloadUrl': downloadUrl,
      'artistName': artistName,
      'artistId': artistId,
      'tracks': tracks.map((t) => t.toJson()).toList(),
      'localCoverPath': localCoverPath,
      'isDownloaded': isDownloaded,
    };
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Album &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          title == other.title &&
          year == other.year &&
          listened == other.listened &&
          hasCover == other.hasCover &&
          coverUrl == other.coverUrl &&
          downloadUrl == other.downloadUrl &&
          artistName == other.artistName &&
          artistId == other.artistId &&
          listEquals(tracks, other.tracks) &&
          localCoverPath == other.localCoverPath &&
          isDownloaded == other.isDownloaded;

  @override
  int get hashCode => Object.hash(
    id,
    title,
    year,
    listened,
    hasCover,
    coverUrl,
    downloadUrl,
    artistName,
    artistId,
    Object.hashAll(tracks),
    localCoverPath,
    isDownloaded,
  );
}
