import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hoardlib/core/storage/storage_service.dart';
import 'package:hoardlib/features/library/models/album.dart';
import 'package:hoardlib/features/library/models/track.dart';
import 'package:hoardlib/features/player/models/lyrics_data.dart';
import 'package:hoardlib/features/player/models/playback_snapshot.dart';
import 'package:hoardlib/features/player/models/player_models.dart';
import 'package:hoardlib/features/player/services/audio_player_service.dart';
import 'package:hoardlib/features/player/services/lyrics_service.dart';
import 'package:hoardlib/features/player/services/playback_state_store.dart';
import 'package:hoardlib/features/player/services/story_color_extractor.dart';
import 'package:hoardlib/features/player/services/story_share_service.dart';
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

/// Provides the [PlaybackStateStore] for persisting the last played queue and position.
final playbackStateStoreProvider = Provider<PlaybackStateStore>((ref) {
  return PlaybackStateStore(ref.watch(storageServiceProvider));
});

/// Coordinates playback actions between [AudioPlayerService], persistence, and Riverpod state.
class AudioController {
  AudioController(this._service, this._ref, this._store);

  final AudioPlayerService _service;
  final Ref _ref;
  final PlaybackStateStore _store;

  static const _positionSaveInterval = Duration(seconds: 5);

  final List<StreamSubscription<dynamic>> _subscriptions = [];
  DateTime _lastPositionSaveAt = DateTime.fromMillisecondsSinceEpoch(0);
  bool _persistenceStarted = false;
  bool _isRestoring = false;

  /// Begins listening to player streams to persist playback state automatically.
  void startPersistence() {
    if (_persistenceStarted) return;
    _persistenceStarted = true;

    _subscriptions.addAll([
      _service.currentIndexStream.listen((_) {
        if (!_isRestoring) {
          saveCurrentPlaybackState();
        }
      }),
      _service.playerStateStream.listen((state) {
        if (!_isRestoring && !state.playing) {
          saveCurrentPlaybackState();
        }
      }),
      _service.positionStream.listen((_) {
        if (_isRestoring) return;
        final now = DateTime.now();
        if (now.difference(_lastPositionSaveAt) >= _positionSaveInterval) {
          _lastPositionSaveAt = now;
          saveCurrentPlaybackState();
        }
      }),
      _service.loopModeStream.listen((_) {
        if (!_isRestoring) {
          saveCurrentPlaybackState();
        }
      }),
      _service.shuffleModeEnabledStream.listen((_) {
        if (!_isRestoring) {
          saveCurrentPlaybackState();
        }
      }),
    ]);
  }

  /// Restores the last saved album, track index, and position without auto-playing.
  Future<void> restoreLastPlayback() async {
    startPersistence();
    if (_ref.read(currentAlbumProvider) != null) return;

    final snapshot = _store.load();
    if (snapshot == null) return;

    _isRestoring = true;
    try {
      final nativeState = await _service.getNativePlaybackState();
      final hasLiveQueue =
          nativeState != null &&
          nativeState['hasMediaItems'] == true &&
          nativeState['processingState'] != 'idle';

      _ref.read(currentAlbumProvider.notifier).setAlbum(snapshot.album);

      if (hasLiveQueue) {
        final nativeIndex = (nativeState['currentIndex'] as num?)?.toInt();
        _service.restoreAlbumState(
          snapshot.album,
          index: nativeIndex ?? snapshot.trackIndex,
        );
        return;
      }

      final apiClient = _ref.read(apiClientProvider);
      await _service.playAlbum(
        album: snapshot.album,
        initialIndex: snapshot.trackIndex,
        initialPositionMs: snapshot.positionMs,
        autoPlay: false,
        apiClient: apiClient,
      );
      if (snapshot.loopMode != LoopMode.off) {
        await _service.setLoopMode(snapshot.loopMode);
      }
      if (snapshot.shuffleModeEnabled) {
        await _service.setShuffleModeEnabled(true);
      }
    } finally {
      _isRestoring = false;
    }
  }

  /// Persists the current album, track index, and playback position to storage.
  Future<void> saveCurrentPlaybackState({
    Album? albumOverride,
    int? indexOverride,
    int? positionMsOverride,
  }) async {
    final album = albumOverride ?? _ref.read(currentAlbumProvider);
    if (album == null || album.tracks.isEmpty) return;

    final index = (indexOverride ?? _service.currentIndex ?? 0).clamp(
      0,
      album.tracks.length - 1,
    );
    final positionMs =
        positionMsOverride ?? _service.currentPosition.inMilliseconds;

    _lastPositionSaveAt = DateTime.now();
    await _store.save(
      PlaybackSnapshot(
        album: album,
        trackIndex: index,
        positionMs: positionMs.clamp(0, 1 << 31),
        loopMode: _service.currentLoopMode,
        shuffleModeEnabled: _service.shuffleModeEnabled,
      ),
    );
  }

  /// Starts playing [album] from [initialIndex].
  Future<void> playAlbum(Album album, {int initialIndex = 0}) async {
    startPersistence();
    final apiClient = _ref.read(apiClientProvider);
    _ref.read(currentAlbumProvider.notifier).setAlbum(album);
    await _service.playAlbum(
      album: album,
      initialIndex: initialIndex,
      apiClient: apiClient,
    );
    await saveCurrentPlaybackState(
      albumOverride: album,
      indexOverride: initialIndex,
      positionMsOverride: 0,
    );
  }

  /// Starts playing [track] within [album].
  Future<void> playTrack(Track track, Album album) async {
    startPersistence();
    final apiClient = _ref.read(apiClientProvider);
    _ref.read(currentAlbumProvider.notifier).setAlbum(album);
    final trackIndex = album.tracks.indexWhere((t) => t.id == track.id);
    await _service.playTrack(track: track, album: album, apiClient: apiClient);
    await saveCurrentPlaybackState(
      albumOverride: album,
      indexOverride: trackIndex >= 0 ? trackIndex : 0,
      positionMsOverride: 0,
    );
  }

  Future<void> play() => _service.play();

  Future<void> pause() async {
    await _service.pause();
    await saveCurrentPlaybackState();
  }

  Future<void> seek(Duration position) async {
    await _service.seek(position);
    await saveCurrentPlaybackState(positionMsOverride: position.inMilliseconds);
  }

  Future<void> seekToNext() => _service.seekToNext();
  Future<void> seekToPrevious() => _service.seekToPrevious();

  Future<void> setLoopMode(LoopMode mode) async {
    await _service.setLoopMode(mode);
    await saveCurrentPlaybackState();
  }

  Future<void> setShuffleMode(bool enabled) async {
    await _service.setShuffleModeEnabled(enabled);
    await saveCurrentPlaybackState();
  }

  void dispose() {
    for (final subscription in _subscriptions) {
      subscription.cancel();
    }
    _subscriptions.clear();
  }
}

/// Provider for [AudioController].
final audioControllerProvider = Provider<AudioController>((ref) {
  final service = ref.watch(audioPlayerServiceProvider);
  final store = ref.watch(playbackStateStoreProvider);
  final controller = AudioController(service, ref, store);
  ref.onDispose(controller.dispose);
  return controller;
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

/// Provides [StoryColorExtractor] for extracting album-art palettes for story cards.
final storyColorExtractorProvider = Provider<StoryColorExtractor>(
  (ref) => const StoryColorExtractor(),
);

/// Provides [StoryShareService] for capturing and sharing story card images.
final storyShareServiceProvider = Provider<StoryShareService>(
  (ref) => const StoryShareService(),
);
