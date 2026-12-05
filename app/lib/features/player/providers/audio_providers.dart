import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hoardlib/features/library/models/album.dart';
import 'package:hoardlib/features/library/models/track.dart';
import 'package:hoardlib/features/player/models/lyrics_data.dart';
import 'package:hoardlib/features/player/models/player_models.dart';
import 'package:hoardlib/features/player/services/audio_player_service.dart';
import 'package:hoardlib/features/player/services/lyrics_service.dart';
import 'package:hoardlib/features/settings/providers/settings_providers.dart';

/// Provides the singleton [AudioPlayerService] and disposes it with the container.
final audioPlayerServiceProvider = Provider<AudioPlayerService>((ref) {
  final service = AudioPlayerService();
  ref.onDispose(service.dispose);
  return service;
});

/// Stream of the current [PlayerState].
final playerStateStreamProvider = StreamProvider.autoDispose<PlayerState>((
  ref,
) {
  final playerService = ref.watch(audioPlayerServiceProvider);
  return playerService.playerStateStream;
});

/// Stream of the current playback position.
final playerPositionStreamProvider = StreamProvider.autoDispose<Duration>((
  ref,
) {
  final playerService = ref.watch(audioPlayerServiceProvider);
  return playerService.positionStream;
});

/// Stream of the current track duration.
final playerDurationStreamProvider = StreamProvider.autoDispose<Duration?>((
  ref,
) {
  final playerService = ref.watch(audioPlayerServiceProvider);
  return playerService.durationStream;
});

/// Stream of the buffered playback position.
final playerBufferedPositionStreamProvider =
    StreamProvider.autoDispose<Duration>((ref) {
      final playerService = ref.watch(audioPlayerServiceProvider);
      return playerService.bufferedPositionStream;
    });

/// Stream of the currently playing track index in the queue.
final playerIndexStreamProvider = StreamProvider.autoDispose<int?>((ref) {
  final playerService = ref.watch(audioPlayerServiceProvider);
  return playerService.currentIndexStream;
});

/// Stream of the active audio output route and USB bit-perfect status.
final audioOutputStatusStreamProvider =
    StreamProvider.autoDispose<AudioOutputStatus>((ref) {
      final playerService = ref.watch(audioPlayerServiceProvider);
      return playerService.audioOutputStatusStream;
    });

/// Holds the currently loaded [Album].
class CurrentAlbumNotifier extends StateNotifier<Album?> {
  CurrentAlbumNotifier() : super(null);

  /// Sets [album] as the currently playing album.
  void setAlbum(Album album) {
    state = album;
  }
}

/// Provider for [CurrentAlbumNotifier].
final currentAlbumProvider =
    StateNotifierProvider<CurrentAlbumNotifier, Album?>((ref) {
      return CurrentAlbumNotifier();
    });

/// Coordinates playback actions between [AudioPlayerService] and Riverpod state.
class AudioController(final AudioPlayerService _service, final Ref _ref) {
  /// Starts playing [album] from [initialIndex].
  Future<void> playAlbum(Album album, {int initialIndex = 0}) async {
    final apiClient = _ref.read(apiClientProvider);
    _ref.read(currentAlbumProvider.notifier).setAlbum(album);
    await _service.playAlbum(
      album: album,
      initialIndex: initialIndex,
      apiClient: apiClient,
    );
  }

  /// Starts playing [track] within [album].
  Future<void> playTrack(Track track, Album album) async {
    final apiClient = _ref.read(apiClientProvider);
    _ref.read(currentAlbumProvider.notifier).setAlbum(album);
    await _service.playTrack(track: track, album: album, apiClient: apiClient);
  }

  Future<void> play() => _service.play();
  Future<void> pause() => _service.pause();
  Future<void> seek(Duration position) => _service.seek(position);
  Future<void> seekToNext() => _service.seekToNext();
  Future<void> seekToPrevious() => _service.seekToPrevious();
  Future<void> setLoopMode(LoopMode mode) => _service.setLoopMode(mode);
  Future<void> setShuffleMode(bool enabled) =>
      _service.setShuffleModeEnabled(enabled);
}

/// Provider for [AudioController].
final audioControllerProvider = Provider<AudioController>((ref) {
  final service = ref.watch(audioPlayerServiceProvider);
  return AudioController(service, ref);
});

/// Provides the [LyricsService] for reading embedded offline track lyrics.
final lyricsServiceProvider = Provider<LyricsService>((ref) => LyricsService());

/// Derives the currently active [Track] from the loaded album and queue index.
final currentTrackProvider = Provider.autoDispose<Track?>((ref) {
  final album = ref.watch(currentAlbumProvider);
  final playerService = ref.watch(audioPlayerServiceProvider);
  final index = ref.watch(playerIndexStreamProvider).valueOrNull ?? 0;
  final playlist = playerService.currentPlaylist.isNotEmpty
      ? playerService.currentPlaylist
      : (album?.tracks ?? const <Track>[]);
  if (index < 0 || index >= playlist.length) return null;
  return playlist[index];
});

/// Loads embedded lyrics for the currently playing track, if available offline.
final currentTrackLyricsProvider = FutureProvider.autoDispose<LyricsData?>((
  ref,
) async {
  final track = ref.watch(currentTrackProvider);
  if (track == null) return null;
  final service = ref.watch(lyricsServiceProvider);
  return service.loadLyrics(track);
});
