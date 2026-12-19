import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoardlib/core/network/api_client.dart';
import 'package:hoardlib/core/storage/storage_service.dart';
import 'package:hoardlib/features/library/models/album.dart';
import 'package:hoardlib/features/library/models/track.dart';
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

      final saved = PlaybackStateStore(storage).load();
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
