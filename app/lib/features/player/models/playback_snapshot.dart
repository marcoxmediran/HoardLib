import 'package:hoardlib/features/library/models/album.dart';
import 'package:hoardlib/features/player/models/player_models.dart';

/// Persisted snapshot of the last active playback queue and position.
class const PlaybackSnapshot({
  required final Album album,
  required final int trackIndex,
  required final int positionMs,
  final LoopMode loopMode = LoopMode.off,
  final bool shuffleModeEnabled = false,
}) {
  /// Parses a [PlaybackSnapshot] from a JSON map.
  factory PlaybackSnapshot.fromJson(Map<String, dynamic> json) {
    final rawAlbum = json['album'];
    if (rawAlbum is! Map<String, dynamic>) {
      throw const FormatException('Missing album in PlaybackSnapshot');
    }
    final album = Album.fromJson(rawAlbum);
    final rawIndex = (json['trackIndex'] as num?)?.toInt() ?? 0;
    final clampedIndex = album.tracks.isEmpty
        ? 0
        : rawIndex.clamp(0, album.tracks.length - 1);
    final positionMs = ((json['positionMs'] as num?)?.toInt() ?? 0).clamp(
      0,
      1 << 31,
    );
    final loopMode = switch (json['loopMode'] as String?) {
      'one' => LoopMode.one,
      'all' => LoopMode.all,
      _ => LoopMode.off,
    };
    final shuffleModeEnabled = json['shuffleModeEnabled'] as bool? ?? false;

    return PlaybackSnapshot(
      album: album,
      trackIndex: clampedIndex,
      positionMs: positionMs,
      loopMode: loopMode,
      shuffleModeEnabled: shuffleModeEnabled,
    );
  }

  /// Returns a copy of this snapshot with the specified fields updated.
  PlaybackSnapshot copyWith({
    Album? album,
    int? trackIndex,
    int? positionMs,
    LoopMode? loopMode,
    bool? shuffleModeEnabled,
  }) {
    return PlaybackSnapshot(
      album: album ?? this.album,
      trackIndex: trackIndex ?? this.trackIndex,
      positionMs: positionMs ?? this.positionMs,
      loopMode: loopMode ?? this.loopMode,
      shuffleModeEnabled: shuffleModeEnabled ?? this.shuffleModeEnabled,
    );
  }

  /// Serializes this snapshot to a JSON map.
  Map<String, dynamic> toJson() {
    return {
      'album': album.toJson(),
      'trackIndex': trackIndex,
      'positionMs': positionMs,
      'loopMode': loopMode.name,
      'shuffleModeEnabled': shuffleModeEnabled,
    };
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PlaybackSnapshot &&
          runtimeType == other.runtimeType &&
          album == other.album &&
          trackIndex == other.trackIndex &&
          positionMs == other.positionMs &&
          loopMode == other.loopMode &&
          shuffleModeEnabled == other.shuffleModeEnabled;

  @override
  int get hashCode =>
      Object.hash(album, trackIndex, positionMs, loopMode, shuffleModeEnabled);
}
