import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoardlib/core/network/api_client.dart';
import 'package:hoardlib/core/storage/storage_service.dart';
import 'package:hoardlib/features/library/models/album.dart';
import 'package:hoardlib/features/library/models/track.dart';
import 'package:hoardlib/features/player/models/playback_queue_state.dart';
import 'package:hoardlib/features/player/models/playback_snapshot.dart';
import 'package:hoardlib/features/player/models/player_models.dart';
import 'package:hoardlib/features/player/providers/audio_providers.dart';
import 'package:hoardlib/features/player/services/audio_player_service.dart';
import 'package:hoardlib/features/player/services/playback_state_store.dart';
import 'package:hoardlib/features/settings/providers/settings_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _RecordingAudioPlayerService implements AudioPlayerService {
  _RecordingAudioPlayerService({this.nativeState});

  final Map<String, dynamic>? nativeState;

  final _playerStateController = StreamController<PlayerState>.broadcast();
  final _positionController = StreamController<Duration>.broadcast();
  final _indexController = StreamController<int?>.broadcast();
  final _loopModeController = StreamController<LoopMode>.broadcast();
  final _shuffleController = StreamController<bool>.broadcast();

  Album? restoredAlbum;
  int? restoredIndex;
  Album? playedAlbum;
  int? playedInitialIndex;
  int? playedInitialPositionMs;
  bool? playedAutoPlay;
  LoopMode? setLoopModeValue;
  bool? setShuffleValue;
  int playCallCount = 0;
  int clearPlaybackCallCount = 0;

  Duration _position = Duration.zero;
  int? _currentIndex;
  LoopMode _loopMode = LoopMode.off;
  bool _shuffleModeEnabled = false;
  List<Track> _playlist = [];

  @override
  List<Track> get currentPlaylist => _playlist;

  @override
  int? get currentIndex => _currentIndex;

  @override
  Duration get currentPosition => _position;

  @override
  LoopMode get currentLoopMode => _loopMode;

  @override
  bool get shuffleModeEnabled => _shuffleModeEnabled;

  @override
  Stream<PlayerState> get playerStateStream => _playerStateController.stream;

  @override
  Stream<Duration> get positionStream => _positionController.stream;

  @override
  Stream<int?> get currentIndexStream => _indexController.stream;

  @override
  Stream<LoopMode> get loopModeStream => _loopModeController.stream;

  @override
  Stream<bool> get shuffleModeEnabledStream => _shuffleController.stream;

  @override
  Future<Map<String, dynamic>?> getNativePlaybackState() async => nativeState;

  @override
  void restoreAlbumState(Album album, {int? index}) {
    restoredAlbum = album;
    restoredIndex = index;
    _playlist = List.from(album.tracks);
    _currentIndex = index;
  }

  @override
  Future<void> playAlbum({
    required Album album,
    int initialIndex = 0,
    int initialPositionMs = 0,
    bool autoPlay = true,
    required ApiClient apiClient,
  }) async {
    playedAlbum = album;
    playedInitialIndex = initialIndex;
    playedInitialPositionMs = initialPositionMs;
    playedAutoPlay = autoPlay;
    _playlist = List.from(album.tracks);
    _currentIndex = initialIndex;
    _position = Duration(milliseconds: initialPositionMs);
  }

  @override
  Future<void> setLoopMode(LoopMode loopMode) async {
    setLoopModeValue = loopMode;
    _loopMode = loopMode;
  }

  @override
  Future<void> setShuffleModeEnabled(bool enabled) async {
    setShuffleValue = enabled;
    _shuffleModeEnabled = enabled;
  }

  @override
  Future<void> play() async {
    playCallCount++;
  }

  @override
  Future<void> pause() async {}

  @override
  Future<void> seek(Duration position, {int? index}) async {
    _position = position;
  }

  @override
  Future<void> playTrack({
    required Track track,
    required Album album,
    required ApiClient apiClient,
  }) async {
    final trackIndex = album.tracks.indexWhere((t) => t.id == track.id);
    await playAlbum(
      album: album,
      initialIndex: trackIndex >= 0 ? trackIndex : 0,
      apiClient: apiClient,
    );
  }

  @override
  Future<void> clearPlayback() async {
    clearPlaybackCallCount++;
    _playlist = [];
    _currentIndex = null;
    _position = Duration.zero;
    _loopMode = LoopMode.off;
    _shuffleModeEnabled = false;
  }

  @override
  void dispose() {
    _playerStateController.close();
    _positionController.close();
    _indexController.close();
    _loopModeController.close();
    _shuffleController.close();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  const track1 = Track(
    id: 1,
    title: 'Intro',
    trackNumber: 1,
    fileSizeBytes: 1000,
    extension: 'flac',
    streamUrl: '/tracks/1/stream',
  );
  const track2 = Track(
    id: 2,
    title: 'Main Theme',
    trackNumber: 2,
    fileSizeBytes: 2000,
    extension: 'flac',
    streamUrl: '/tracks/2/stream',
  );
  const testAlbum = Album(
    id: 42,
    title: 'Midnight Echoes',
    year: 2025,
    listened: false,
    hasCover: true,
    coverUrl: '/albums/42/cover',
    downloadUrl: '/albums/42/download',
    artistName: 'Test Artist',
    artistId: 7,
    tracks: [track1, track2],
  );
  const track3 = Track(
    id: 3,
    title: 'Opening Note',
    trackNumber: 1,
    fileSizeBytes: 1500,
    extension: 'flac',
    streamUrl: '/tracks/3/stream',
  );
  const track4 = Track(
    id: 4,
    title: 'Closing Note',
    trackNumber: 2,
    fileSizeBytes: 2500,
    extension: 'flac',
    streamUrl: '/tracks/4/stream',
  );
  const secondAlbum = Album(
    id: 99,
    title: 'Solar Drift',
    year: 2026,
    listened: false,
    hasCover: false,
    coverUrl: '',
    downloadUrl: '/albums/99/download',
    artistName: 'Second Artist',
    artistId: 8,
    tracks: [track3, track4],
  );

  group('PlaybackSnapshot', () {
    test('serializes and deserializes with clamping', () {
      final snapshot = PlaybackSnapshot(
        album: testAlbum,
        trackIndex: 1,
        positionMs: 45200,
        loopMode: LoopMode.all,
        shuffleModeEnabled: true,
      );

      final parsed = PlaybackSnapshot.fromJson(snapshot.toJson());
      expect(parsed, snapshot);

      final outOfBounds = PlaybackSnapshot.fromJson({
        'album': testAlbum.toJson(),
        'trackIndex': 99,
        'positionMs': -500,
      });
      expect(outOfBounds.trackIndex, 1);
      expect(outOfBounds.positionMs, 0);
      expect(outOfBounds.loopMode, LoopMode.off);
      expect(outOfBounds.shuffleModeEnabled, false);
    });
  });

  group('PlaybackStateStore', () {
    test('returns null when storage is empty or malformed', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final store = PlaybackStateStore(StorageService(prefs));

      expect(store.load(), isNull);

      await prefs.setString(PlaybackStateStore.storageKey, '{bad-json');
      expect(store.load(), isNull);
    });

    test('saves and loads PlaybackSnapshot', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final store = PlaybackStateStore(StorageService(prefs));

      final snapshot = PlaybackSnapshot(
        album: testAlbum,
        trackIndex: 1,
        positionMs: 12345,
        loopMode: LoopMode.one,
        shuffleModeEnabled: true,
      );

      await store.save(snapshot);
      expect(store.load(), snapshot);
    });
  });

  group('AudioController persistence', () {
    test(
      'restores saved snapshot with autoPlay=false when native player is idle',
      () async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        final storage = StorageService(prefs);
        final store = PlaybackStateStore(storage);
        await store.save(
          const PlaybackSnapshot(
            album: testAlbum,
            trackIndex: 1,
            positionMs: 65000,
            loopMode: LoopMode.all,
            shuffleModeEnabled: true,
          ),
        );

        final fakeService = _RecordingAudioPlayerService(
          nativeState: {'hasMediaItems': false, 'processingState': 'idle'},
        );
        final container = ProviderContainer(
          overrides: [
            storageServiceProvider.overrideWithValue(storage),
            apiClientProvider.overrideWithValue(
              ApiClient(baseUrl: 'http://localhost:8080'),
            ),
            audioPlayerServiceProvider.overrideWithValue(fakeService),
          ],
        );
        addTearDown(container.dispose);

        await container.read(audioControllerProvider).restoreLastPlayback();

        expect(container.read(currentAlbumProvider), testAlbum);
        expect(fakeService.playedAlbum, testAlbum);
        expect(fakeService.playedInitialIndex, 1);
        expect(fakeService.playedInitialPositionMs, 65000);
        expect(fakeService.playedAutoPlay, false);
        expect(fakeService.setLoopModeValue, LoopMode.all);
        expect(fakeService.setShuffleValue, true);
      },
    );

    test(
      'syncs metadata without resetting queue when native service is alive',
      () async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        final storage = StorageService(prefs);
        final store = PlaybackStateStore(storage);
        await store.save(
          const PlaybackSnapshot(
            album: testAlbum,
            trackIndex: 0,
            positionMs: 15000,
          ),
        );

        final fakeService = _RecordingAudioPlayerService(
          nativeState: {
            'hasMediaItems': true,
            'processingState': 'ready',
            'currentIndex': 1,
          },
        );
        final container = ProviderContainer(
          overrides: [
            storageServiceProvider.overrideWithValue(storage),
            apiClientProvider.overrideWithValue(
              ApiClient(baseUrl: 'http://localhost:8080'),
            ),
            audioPlayerServiceProvider.overrideWithValue(fakeService),
          ],
        );
        addTearDown(container.dispose);

        await container.read(audioControllerProvider).restoreLastPlayback();

        expect(container.read(currentAlbumProvider), testAlbum);
        expect(fakeService.playedAlbum, isNull);
        expect(fakeService.restoredAlbum, testAlbum);
        expect(fakeService.restoredIndex, 1);
      },
    );

    test('saves snapshot when playing and seeking', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final storage = StorageService(prefs);
      final fakeService = _RecordingAudioPlayerService();
      final container = ProviderContainer(
        overrides: [
          storageServiceProvider.overrideWithValue(storage),
          apiClientProvider.overrideWithValue(
            ApiClient(baseUrl: 'http://localhost:8080'),
          ),
          audioPlayerServiceProvider.overrideWithValue(fakeService),
        ],
      );
      addTearDown(container.dispose);

      final controller = container.read(audioControllerProvider);
      await controller.playAlbum(testAlbum, initialIndex: 1);
      await controller.seek(const Duration(seconds: 32));

      final saved = PlaybackStateStore(storage).loadQueues().activeQueue;
      expect(saved, isNotNull);
      expect(saved!.album, testAlbum);
      expect(saved.trackIndex, 1);
      expect(saved.positionMs, 32000);
    });

    test(
      'restores saved snapshot with autoPlay=true when native player is idle',
      () async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        final storage = StorageService(prefs);
        await PlaybackStateStore(storage).save(
          const PlaybackSnapshot(
            album: testAlbum,
            trackIndex: 0,
            positionMs: 12000,
          ),
        );

        final fakeService = _RecordingAudioPlayerService(
          nativeState: {'hasMediaItems': false, 'processingState': 'idle'},
        );
        final container = ProviderContainer(
          overrides: [
            storageServiceProvider.overrideWithValue(storage),
            apiClientProvider.overrideWithValue(
              ApiClient(baseUrl: 'http://localhost:8080'),
            ),
            audioPlayerServiceProvider.overrideWithValue(fakeService),
          ],
        );
        addTearDown(container.dispose);

        await container
            .read(audioControllerProvider)
            .restoreLastPlayback(autoPlay: true);

        expect(container.read(currentAlbumProvider), testAlbum);
        expect(fakeService.playedAlbum, testAlbum);
        expect(fakeService.playedAutoPlay, true);
        expect(fakeService.playCallCount, 0);
      },
    );

    test(
      'resumes playback when autoPlay=true and live native queue is paused',
      () async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        final storage = StorageService(prefs);
        await PlaybackStateStore(storage).save(
          const PlaybackSnapshot(
            album: testAlbum,
            trackIndex: 0,
            positionMs: 12000,
          ),
        );

        final fakeService = _RecordingAudioPlayerService(
          nativeState: {
            'hasMediaItems': true,
            'processingState': 'ready',
            'playing': false,
            'currentIndex': 1,
          },
        );
        final container = ProviderContainer(
          overrides: [
            storageServiceProvider.overrideWithValue(storage),
            apiClientProvider.overrideWithValue(
              ApiClient(baseUrl: 'http://localhost:8080'),
            ),
            audioPlayerServiceProvider.overrideWithValue(fakeService),
          ],
        );
        addTearDown(container.dispose);

        await container
            .read(audioControllerProvider)
            .restoreLastPlayback(autoPlay: true);

        expect(fakeService.restoredAlbum, testAlbum);
        expect(fakeService.restoredIndex, 1);
        expect(fakeService.playedAlbum, isNull);
        expect(fakeService.playCallCount, 1);
      },
    );
  });

  group('PlaybackQueueState & multi-queue persistence', () {
    test('serializes, deserializes, filters malformed entries, and clamps', () {
      const state = PlaybackQueueState(
        queues: [
          PlaybackSnapshot(
            album: testAlbum,
            trackIndex: 1,
            positionMs: 45000,
            loopMode: LoopMode.all,
          ),
          PlaybackSnapshot(
            album: secondAlbum,
            trackIndex: 0,
            positionMs: 12000,
            shuffleModeEnabled: true,
          ),
        ],
        activeIndex: 1,
      );

      expect(PlaybackQueueState.fromJson(state.toJson()), state);

      final parsed = PlaybackQueueState.fromJson({
        'queues': [
          state.queues.first.toJson(),
          {'broken': true},
          state.queues.last.toJson(),
        ],
        'activeIndex': 99,
      });
      expect(parsed.length, 2);
      expect(parsed.activeIndex, 1);
    });

    test(
      'loadQueues migrates legacy snapshot and saveQueues clears empty',
      () async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        final store = PlaybackStateStore(StorageService(prefs));

        const legacy = PlaybackSnapshot(
          album: testAlbum,
          trackIndex: 1,
          positionMs: 22000,
        );
        await store.save(legacy);

        final migrated = store.loadQueues();
        expect(migrated.length, 1);
        expect(migrated.activeIndex, 0);
        expect(migrated.activeQueue, legacy);

        await store.saveQueues(migrated);
        expect(prefs.getString(PlaybackStateStore.storageKey), isNull);
        expect(store.loadQueues(), migrated);

        await store.saveQueues(const PlaybackQueueState());
        expect(prefs.getString(PlaybackStateStore.queuesStorageKey), isNull);
        expect(store.loadQueues().isEmpty, true);
      },
    );
  });

  group('AudioController multi-queue lifecycle', () {
    ProviderContainer createContainer(
      StorageService storage,
      _RecordingAudioPlayerService fakeService,
    ) {
      final container = ProviderContainer(
        overrides: [
          storageServiceProvider.overrideWithValue(storage),
          apiClientProvider.overrideWithValue(
            ApiClient(baseUrl: 'http://localhost:8080'),
          ),
          audioPlayerServiceProvider.overrideWithValue(fakeService),
        ],
      );
      addTearDown(container.dispose);
      return container;
    }

    test(
      'playing albums snapshots previous queue and reuses existing album',
      () async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        final storage = StorageService(prefs);
        final fakeService = _RecordingAudioPlayerService();
        final container = createContainer(storage, fakeService);
        final controller = container.read(audioControllerProvider);

        await controller.playAlbum(testAlbum, initialIndex: 1);
        await controller.seek(const Duration(seconds: 45));
        await controller.setLoopMode(LoopMode.all);

        await controller.playAlbum(secondAlbum, initialIndex: 0);
        await controller.seek(const Duration(seconds: 18));
        await controller.setShuffleMode(true);

        var queues = container.read(playbackQueuesProvider);
        expect(queues.length, 2);
        expect(queues.activeIndex, 1);
        expect(queues.queues[0].album, testAlbum);
        expect(queues.queues[0].trackIndex, 1);
        expect(queues.queues[0].positionMs, 45000);
        expect(queues.queues[0].loopMode, LoopMode.all);
        expect(queues.queues[0].shuffleModeEnabled, false);

        // Replaying a track from testAlbum reuses its queue and preserves loop/shuffle.
        await controller.playTrack(track1, testAlbum);
        queues = container.read(playbackQueuesProvider);
        expect(queues.length, 2);
        expect(queues.activeIndex, 0);
        expect(queues.queues[0].trackIndex, 0);
        expect(queues.queues[0].positionMs, 0);
        expect(queues.queues[0].loopMode, LoopMode.all);
        expect(fakeService.setLoopModeValue, LoopMode.all);
        expect(fakeService.setShuffleValue, false);
        expect(queues.queues[1].positionMs, 18000);
        expect(queues.queues[1].shuffleModeEnabled, true);
      },
    );

    test(
      'switchToQueue snapshots active and restores target with autoPlay=true',
      () async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        final storage = StorageService(prefs);
        final fakeService = _RecordingAudioPlayerService();
        final container = createContainer(storage, fakeService);
        final controller = container.read(audioControllerProvider);

        await controller.playAlbum(testAlbum, initialIndex: 1);
        await controller.seek(const Duration(seconds: 30));
        await controller.setLoopMode(LoopMode.one);

        await controller.playAlbum(secondAlbum, initialIndex: 1);
        await controller.seek(const Duration(seconds: 25));
        await controller.setShuffleMode(true);

        await controller.switchToQueue(0);

        expect(container.read(currentAlbumProvider), testAlbum);
        expect(fakeService.playedAlbum, testAlbum);
        expect(fakeService.playedInitialIndex, 1);
        expect(fakeService.playedInitialPositionMs, 30000);
        expect(fakeService.playedAutoPlay, true);
        expect(fakeService.setLoopModeValue, LoopMode.one);
        expect(fakeService.setShuffleValue, false);

        final queues = container.read(playbackQueuesProvider);
        expect(queues.activeIndex, 0);
        expect(queues.queues[1].positionMs, 25000);
        expect(queues.queues[1].shuffleModeEnabled, true);
      },
    );

    test(
      'closeQueue handles inactive, active neighbor, and last queue',
      () async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        final storage = StorageService(prefs);
        final fakeService = _RecordingAudioPlayerService();
        final container = createContainer(storage, fakeService);
        final controller = container.read(audioControllerProvider);

        await controller.playAlbum(testAlbum, initialIndex: 0);
        await controller.seek(const Duration(seconds: 15));
        await controller.playAlbum(secondAlbum, initialIndex: 1);

        // Close inactive queue (index 0): active queue stays active and shifts to index 0.
        await controller.closeQueue(0);
        var queues = container.read(playbackQueuesProvider);
        expect(queues.length, 1);
        expect(queues.activeIndex, 0);
        expect(queues.activeQueue?.album, secondAlbum);
        expect(fakeService.clearPlaybackCallCount, 0);

        // Re-add testAlbum (becomes index 1, active), then close active -> switches paused to secondAlbum.
        await controller.playAlbum(testAlbum, initialIndex: 0);
        await controller.closeQueue(1);
        queues = container.read(playbackQueuesProvider);
        expect(queues.length, 1);
        expect(queues.activeIndex, 0);
        expect(container.read(currentAlbumProvider), secondAlbum);
        expect(fakeService.playedAlbum, secondAlbum);
        expect(fakeService.playedAutoPlay, false);

        // Close final queue -> clears album, playback service, and storage.
        await controller.closeQueue(0);
        expect(container.read(playbackQueuesProvider).isEmpty, true);
        expect(container.read(currentAlbumProvider), isNull);
        expect(fakeService.clearPlaybackCallCount, 1);
        expect(PlaybackStateStore(storage).loadQueues().isEmpty, true);
      },
    );
  });

  group('AudioPlayerService.consumePendingLaunchAction', () {
    test(
      'returns null gracefully when plugin channel is unavailable',
      () async {
        TestWidgetsFlutterBinding.ensureInitialized();
        final service = AudioPlayerService();
        addTearDown(service.dispose);

        expect(await service.consumePendingLaunchAction(), isNull);
      },
    );
  });
}
