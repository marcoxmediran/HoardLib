import 'dart:async';
import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hoardlib/core/storage/storage_service.dart';
import 'package:hoardlib/core/story/story_palette.dart';
import 'package:hoardlib/core/story/story_providers.dart';
import 'package:hoardlib/features/library/models/album.dart';
import 'package:hoardlib/features/library/models/track.dart';
import 'package:hoardlib/features/player/models/lyrics_data.dart';
import 'package:hoardlib/features/player/models/playback_queue_state.dart';
import 'package:hoardlib/features/player/models/playback_snapshot.dart';
import 'package:hoardlib/features/player/models/player_models.dart';
import 'package:hoardlib/features/player/services/audio_player_service.dart';
import 'package:hoardlib/features/player/services/lyrics_service.dart';
import 'package:hoardlib/features/player/services/playback_state_store.dart';
import 'package:hoardlib/features/player/services/track_metadata_service.dart';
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

  /// Clears the currently playing album.
  void clearAlbum() {
    state = null;
  }
}

/// Provider for [CurrentAlbumNotifier].
final currentAlbumProvider =
    StateNotifierProvider<CurrentAlbumNotifier, Album?>((ref) {
      return CurrentAlbumNotifier();
    });

/// Holds all open album playback queues and the currently active queue index.
class PlaybackQueuesNotifier extends StateNotifier<PlaybackQueueState> {
  PlaybackQueuesNotifier() : super(const PlaybackQueueState());

  /// Replaces the full queue state.
  void setQueuesState(PlaybackQueueState next) {
    state = next;
  }

  /// Activates the queue for [album] (reusing it if already open) or appends a new queue.
  ///
  /// When reusing an existing queue, its saved loop and shuffle settings are preserved.
  PlaybackSnapshot upsertAndActivate({
    required Album album,
    required int trackIndex,
    int positionMs = 0,
  }) {
    final clampedIndex = album.tracks.isEmpty
        ? 0
        : trackIndex.clamp(0, album.tracks.length - 1);
    final clampedPos = positionMs.clamp(0, 1 << 31);
    final existingIndex = state.queues.indexWhere(
      (q) => q.album.id == album.id,
    );

    final updatedQueues = List<PlaybackSnapshot>.from(state.queues);
    final PlaybackSnapshot target;
    final int targetIndex;

    if (existingIndex >= 0) {
      final existing = updatedQueues[existingIndex];
      target = existing.copyWith(
        album: album,
        trackIndex: clampedIndex,
        positionMs: clampedPos,
      );
      updatedQueues[existingIndex] = target;
      targetIndex = existingIndex;
    } else {
      target = PlaybackSnapshot(
        album: album,
        trackIndex: clampedIndex,
        positionMs: clampedPos,
      );
      updatedQueues.add(target);
      targetIndex = updatedQueues.length - 1;
    }

    state = PlaybackQueueState(queues: updatedQueues, activeIndex: targetIndex);
    return target;
  }

  /// Applies [updater] to the currently active queue, if one exists.
  void updateActiveQueue(
    PlaybackSnapshot Function(PlaybackSnapshot current) updater,
  ) {
    final activeIndex = state.activeIndex;
    final activeQueue = state.activeQueue;
    if (activeIndex == null || activeQueue == null) return;

    final updatedQueues = List<PlaybackSnapshot>.from(state.queues);
    updatedQueues[activeIndex] = updater(activeQueue);
    state = state.copyWith(queues: updatedQueues);
  }

  /// Selects the queue at [index] as active and returns it, or `null` if out of range.
  PlaybackSnapshot? selectQueue(int index) {
    if (index < 0 || index >= state.queues.length) return null;
    state = state.copyWith(activeIndex: index);
    return state.queues[index];
  }

  /// Removes the queue at [index] and adjusts [PlaybackQueueState.activeIndex].
  ({PlaybackQueueState state, bool removedActive}) removeQueue(int index) {
    if (index < 0 || index >= state.queues.length) {
      return (state: state, removedActive: false);
    }

    final updatedQueues = List<PlaybackSnapshot>.from(state.queues)
      ..removeAt(index);
    final previousActive = state.activeIndex;
    final removedActive = index == previousActive;

    final PlaybackQueueState next;
    if (updatedQueues.isEmpty) {
      next = const PlaybackQueueState();
    } else if (removedActive) {
      next = PlaybackQueueState(
        queues: updatedQueues,
        activeIndex: index.clamp(0, updatedQueues.length - 1),
      );
    } else if (previousActive != null && index < previousActive) {
      next = PlaybackQueueState(
        queues: updatedQueues,
        activeIndex: previousActive - 1,
      );
    } else {
      next = PlaybackQueueState(
        queues: updatedQueues,
        activeIndex: previousActive,
      );
    }

    state = next;
    return (state: next, removedActive: removedActive);
  }
}

/// Provider for [PlaybackQueuesNotifier].
final playbackQueuesProvider =
    StateNotifierProvider<PlaybackQueuesNotifier, PlaybackQueueState>((ref) {
      return PlaybackQueuesNotifier();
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
  bool _isSwitchingQueue = false;

  /// Begins listening to player streams to persist playback state automatically.
  void startPersistence() {
    if (_persistenceStarted) return;
    _persistenceStarted = true;

    _subscriptions.addAll([
      _service.currentIndexStream.listen((_) {
        if (!_isRestoring && !_isSwitchingQueue) {
          saveCurrentPlaybackState();
        }
      }),
      _service.playerStateStream.listen((state) {
        if (!_isRestoring && !_isSwitchingQueue && !state.playing) {
          saveCurrentPlaybackState();
        }
      }),
      _service.positionStream.listen((_) {
        if (_isRestoring || _isSwitchingQueue) return;
        final now = DateTime.now();
        if (now.difference(_lastPositionSaveAt) >= _positionSaveInterval) {
          _lastPositionSaveAt = now;
          saveCurrentPlaybackState();
        }
      }),
      _service.loopModeStream.listen((_) {
        if (!_isRestoring && !_isSwitchingQueue) {
          saveCurrentPlaybackState();
        }
      }),
      _service.shuffleModeEnabledStream.listen((_) {
        if (!_isRestoring && !_isSwitchingQueue) {
          saveCurrentPlaybackState();
        }
      }),
    ]);
  }

  void _snapshotActiveQueue() {
    final queueState = _ref.read(playbackQueuesProvider);
    final activeQueue = queueState.activeQueue;
    if (activeQueue == null) return;
    final currentAlbum = _ref.read(currentAlbumProvider);
    if (currentAlbum?.id != activeQueue.album.id) return;

    final trackCount = activeQueue.album.tracks.length;
    if (trackCount == 0) return;
    final index = (_service.currentIndex ?? activeQueue.trackIndex).clamp(
      0,
      trackCount - 1,
    );
    final positionMs = _service.currentPosition.inMilliseconds.clamp(
      0,
      1 << 31,
    );

    _ref
        .read(playbackQueuesProvider.notifier)
        .updateActiveQueue(
          (current) => current.copyWith(
            trackIndex: index,
            positionMs: positionMs,
            loopMode: _service.currentLoopMode,
            shuffleModeEnabled: _service.shuffleModeEnabled,
          ),
        );
  }

  Future<void> _loadQueueIntoPlayer(
    PlaybackSnapshot queue, {
    required bool autoPlay,
  }) async {
    _isSwitchingQueue = true;
    try {
      final apiClient = _ref.read(apiClientProvider);
      _ref.read(currentAlbumProvider.notifier).setAlbum(queue.album);
      await _service.playAlbum(
        album: queue.album,
        initialIndex: queue.trackIndex,
        initialPositionMs: queue.positionMs,
        autoPlay: autoPlay,
        apiClient: apiClient,
      );
      await _service.setLoopMode(queue.loopMode);
      await _service.setShuffleModeEnabled(queue.shuffleModeEnabled);
    } finally {
      _isSwitchingQueue = false;
    }
  }

  /// Restores the last saved queues and active album, optionally auto-playing.
  Future<void> restoreLastPlayback({bool autoPlay = false}) async {
    startPersistence();
    if (_ref.read(currentAlbumProvider) != null) {
      if (autoPlay) {
        await _service.play();
      }
      return;
    }

    final queueState = _store.loadQueues();
    final snapshot = queueState.activeQueue;
    if (snapshot == null) return;

    _isRestoring = true;
    try {
      _ref.read(playbackQueuesProvider.notifier).setQueuesState(queueState);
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
        if (autoPlay && nativeState['playing'] != true) {
          await _service.play();
        }
        return;
      }

      final apiClient = _ref.read(apiClientProvider);
      await _service.playAlbum(
        album: snapshot.album,
        initialIndex: snapshot.trackIndex,
        initialPositionMs: snapshot.positionMs,
        autoPlay: autoPlay,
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

  /// Persists the current queues and active album playback position to storage.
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
        (positionMsOverride ?? _service.currentPosition.inMilliseconds).clamp(
          0,
          1 << 31,
        );
    final loopMode = _service.currentLoopMode;
    final shuffleModeEnabled = _service.shuffleModeEnabled;

    final queuesNotifier = _ref.read(playbackQueuesProvider.notifier);
    final activeQueue = _ref.read(playbackQueuesProvider).activeQueue;
    if (activeQueue == null || activeQueue.album.id != album.id) {
      queuesNotifier.upsertAndActivate(
        album: album,
        trackIndex: index,
        positionMs: positionMs,
      );
    }
    queuesNotifier.updateActiveQueue(
      (current) => current.copyWith(
        album: album,
        trackIndex: index,
        positionMs: positionMs,
        loopMode: loopMode,
        shuffleModeEnabled: shuffleModeEnabled,
      ),
    );

    _lastPositionSaveAt = DateTime.now();
    await _store.saveQueues(_ref.read(playbackQueuesProvider));
  }

  /// Starts playing [album] from [initialIndex], adding or reusing its queue.
  Future<void> playAlbum(Album album, {int initialIndex = 0}) async {
    if (album.tracks.isEmpty) return;
    startPersistence();
    _snapshotActiveQueue();
    final target = _ref
        .read(playbackQueuesProvider.notifier)
        .upsertAndActivate(
          album: album,
          trackIndex: initialIndex,
          positionMs: 0,
        );
    await _loadQueueIntoPlayer(target, autoPlay: true);
    await _store.saveQueues(_ref.read(playbackQueuesProvider));
  }

  /// Starts playing [track] within [album], adding or reusing the album's queue.
  Future<void> playTrack(Track track, Album album) async {
    final trackIndex = album.tracks.indexWhere((t) => t.id == track.id);
    await playAlbum(album, initialIndex: trackIndex >= 0 ? trackIndex : 0);
  }

  /// Switches playback to the queue at [index] and immediately starts playing.
  Future<void> switchToQueue(int index) async {
    startPersistence();
    final currentState = _ref.read(playbackQueuesProvider);
    if (index < 0 || index >= currentState.queues.length) return;
    if (index == currentState.activeIndex) {
      await _service.play();
      return;
    }

    _snapshotActiveQueue();
    final target = _ref
        .read(playbackQueuesProvider.notifier)
        .selectQueue(index);
    if (target == null) return;
    await _loadQueueIntoPlayer(target, autoPlay: true);
    await _store.saveQueues(_ref.read(playbackQueuesProvider));
  }

  /// Removes the queue at [index], switching paused to a neighbor or clearing playback if empty.
  Future<void> closeQueue(int index) async {
    final result = _ref
        .read(playbackQueuesProvider.notifier)
        .removeQueue(index);
    if (!result.removedActive) {
      await _store.saveQueues(result.state);
      return;
    }

    final nextQueue = result.state.activeQueue;
    if (nextQueue != null) {
      await _loadQueueIntoPlayer(nextQueue, autoPlay: false);
      await _store.saveQueues(result.state);
    } else {
      _ref.read(currentAlbumProvider.notifier).clearAlbum();
      await _service.clearPlayback();
      await _store.saveQueues(result.state);
    }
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

/// Provides the [TrackMetadataService] for reading embedded track title and artist tags.
final trackMetadataServiceProvider = Provider<TrackMetadataService>(
  (ref) => TrackMetadataService(),
);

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

/// Extracts and caches the ambient [StoryPalette] for the currently loaded album cover.
final currentAlbumPaletteProvider = FutureProvider<StoryPalette?>((ref) async {
  final album = ref.watch(currentAlbumProvider);
  if (album == null) return null;

  final localPath = album.localCoverPath;
  final hasLocalFile = localPath != null && File(localPath).existsSync();
  final apiClient = ref.watch(apiClientProvider);
  final resolvedCoverUrl = album.coverUrl.isNotEmpty
      ? apiClient.resolveUrl(album.coverUrl)
      : null;
  final hasNetworkCover =
      album.hasCover && resolvedCoverUrl != null && resolvedCoverUrl.isNotEmpty;

  if (!hasLocalFile && !hasNetworkCover) return null;

  final ImageProvider provider = hasLocalFile
      ? FileImage(File(localPath))
      : CachedNetworkImageProvider(resolvedCoverUrl!);

  final extracted = await ref
      .read(storyColorExtractorProvider)
      .extractFromImageProvider(provider);
  return extracted == StoryPalette.fallback ? null : extracted;
});
