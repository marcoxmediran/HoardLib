import 'dart:io';
import 'dart:isolate';

import 'package:audio_metadata_reader/audio_metadata_reader.dart';

/// Embedded track title and artist extracted from audio file tags.
class const EmbeddedTrackMetadata({final String? title, final String? artist}) {
  /// Whether both [title] and [artist] are absent.
  bool get isEmpty => title == null && artist == null;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is EmbeddedTrackMetadata &&
          runtimeType == other.runtimeType &&
          title == other.title &&
          artist == other.artist;

  @override
  int get hashCode => Object.hash(title, artist);
}

/// Reads embedded audio tag metadata (ID3v2, Vorbis, MP4, RIFF, APE) from local files.
class TrackMetadataService {
  /// Reads embedded title and artist metadata from [localFilePath] in a background isolate.
  ///
  /// Returns `null` when [localFilePath] is missing, unreadable, or has no title/artist tags.
  Future<EmbeddedTrackMetadata?> readFromLocalFile(
    String? localFilePath,
  ) async {
    if (localFilePath == null || localFilePath.isEmpty) return null;

    final file = File(localFilePath);
    if (!await file.exists()) return null;

    try {
      return await Isolate.run(() => _readTagsSync(localFilePath));
    } catch (_) {
      return null;
    }
  }

  static EmbeddedTrackMetadata? _readTagsSync(String path) {
    final tag = readAllMetadata(File(path), getImage: false);
    final (String? title, String? artist) = switch (tag) {
      Mp3Metadata m => (
        _clean(m.songName),
        _clean(m.leadPerformer) ??
            _clean(m.bandOrOrchestra) ??
            _clean(m.originalArtist),
      ),
      VorbisMetadata m => (
        _clean(m.title.firstOrNull),
        _clean(m.artist.firstOrNull) ?? _clean(m.albumArtist.firstOrNull),
      ),
      Mp4Metadata m => (_clean(m.title), _clean(m.artist)),
      RiffMetadata m => (_clean(m.title), _clean(m.artist)),
      ApeMetadata m => (_clean(m.title), _clean(m.artist)),
    };

    if (title == null && artist == null) return null;
    return EmbeddedTrackMetadata(title: title, artist: artist);
  }

  static String? _clean(String? value) {
    final trimmed = value?.trim();
    return (trimmed != null && trimmed.isNotEmpty) ? trimmed : null;
  }
}
