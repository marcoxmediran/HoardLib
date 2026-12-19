/// Represents an audio track belonging to an album.
class const Track({
  required final int id,
  required final String title,
  final int? trackNumber,
  required final int fileSizeBytes,
  required final String extension,
  required final String streamUrl,
  final String? localFilePath,
  final String? artistName,
  final int? artistId,
}) {
  /// Returns the track's artist name if non-empty, otherwise [fallback].
  String resolveArtistName(String fallback) =>
      (artistName != null && artistName!.isNotEmpty) ? artistName! : fallback;

  /// Returns a copy of this track with the specified fields updated.
  Track copyWith({
    int? id,
    String? title,
    int? trackNumber,
    int? fileSizeBytes,
    String? extension,
    String? streamUrl,
    String? localFilePath,
    String? artistName,
    int? artistId,
  }) {
    return Track(
      id: id ?? this.id,
      title: title ?? this.title,
      trackNumber: trackNumber ?? this.trackNumber,
      fileSizeBytes: fileSizeBytes ?? this.fileSizeBytes,
      extension: extension ?? this.extension,
      streamUrl: streamUrl ?? this.streamUrl,
      localFilePath: localFilePath ?? this.localFilePath,
      artistName: artistName ?? this.artistName,
      artistId: artistId ?? this.artistId,
    );
  }

  /// Parses a [Track] from a JSON map, supporting both flat and nested artist payloads.
  factory Track.fromJson(Map<String, dynamic> json) {
    final directArtistName = json['artistName'] as String?;
    final directArtistId = (json['artistId'] as num?)?.toInt();

    final (parsedArtistName, parsedArtistId) = switch (json['artist']) {
      final String name => (directArtistName ?? name, directArtistId),
      {'name': final String? name, 'id': final num? id} => (
        directArtistName ?? name,
        directArtistId ?? id?.toInt(),
      ),
      _ => (directArtistName, directArtistId),
    };

    return Track(
      id: json['id'] as int,
      title: json['title'] as String? ?? 'Untitled Track',
      trackNumber: json['trackNumber'] as int?,
      fileSizeBytes: (json['fileSizeBytes'] as num?)?.toInt() ?? 0,
      extension: json['extension'] as String? ?? 'mp3',
      streamUrl: json['streamUrl'] as String? ?? '',
      localFilePath: json['localFilePath'] as String?,
      artistName: parsedArtistName,
      artistId: parsedArtistId,
    );
  }

  /// Serializes this track to a JSON map.
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'trackNumber': trackNumber,
      'fileSizeBytes': fileSizeBytes,
      'extension': extension,
      'streamUrl': streamUrl,
      'localFilePath': localFilePath,
      'artistName': artistName,
      'artistId': artistId,
    };
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Track &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          title == other.title &&
          trackNumber == other.trackNumber &&
          fileSizeBytes == other.fileSizeBytes &&
          extension == other.extension &&
          streamUrl == other.streamUrl &&
          localFilePath == other.localFilePath &&
          artistName == other.artistName &&
          artistId == other.artistId;

  @override
  int get hashCode => Object.hash(
    id,
    title,
    trackNumber,
    fileSizeBytes,
    extension,
    streamUrl,
    localFilePath,
    artistName,
    artistId,
  );
}
