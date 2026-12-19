import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoardlib/core/network/api_client.dart';
import 'package:hoardlib/core/storage/storage_service.dart';
import 'package:hoardlib/features/library/models/album.dart';
import 'package:hoardlib/features/library/models/track.dart';
import 'package:hoardlib/features/player/models/playback_queue_state.dart';
import 'package:hoardlib/features/player/models/playback_snapshot.dart';
import 'package:hoardlib/features/player/models/player_models.dart';
import 'package:hoardlib/features/player/presentation/widgets/queues_sheet.dart';
import 'package:hoardlib/features/player/providers/audio_providers.dart';
import 'package:hoardlib/features/player/services/audio_player_service.dart';
import 'package:hoardlib/features/settings/providers/settings_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeAudioPlayerService implements AudioPlayerService {
  final _playerStateController = StreamController<PlayerState>.broadcast();
  final _positionController = StreamController<Duration>.broadcast();
  final _indexController = StreamController<int?>.broadcast();
  final _loopModeController = StreamController<LoopMode>.broadcast();
  final _shuffleController = StreamController<bool>.broadcast();

  Album? lastPlayedAlbum;
  int? lastInitialIndex;
  int? lastInitialPositionMs;
  bool? lastAutoPlay;
  int clearPlaybackCallCount = 0;

  Duration _position = const Duration(seconds: 20);
  int? _currentIndex = 0;
  LoopMode _loopMode = LoopMode.off;
  bool _shuffle = false;

  @override
  int? get currentIndex => _currentIndex;

  @override
  Duration get currentPosition => _position;

  @override
  LoopMode get currentLoopMode => _loopMode;

  @override
  bool get shuffleModeEnabled => _shuffle;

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
  Future<void> playAlbum({
    required Album album,
    int initialIndex = 0,
    int initialPositionMs = 0,
    bool autoPlay = true,
    required ApiClient apiClient,
  }) async {
    lastPlayedAlbum = album;
    lastInitialIndex = initialIndex;
    lastInitialPositionMs = initialPositionMs;
    lastAutoPlay = autoPlay;
    _currentIndex = initialIndex;
    _position = Duration(milliseconds: initialPositionMs);
  }

  @override
  Future<void> setLoopMode(LoopMode loopMode) async {
    _loopMode = loopMode;
  }

  @override
  Future<void> setShuffleModeEnabled(bool enabled) async {
    _shuffle = enabled;
  }

  @override
  Future<void> clearPlayback() async {
    clearPlaybackCallCount++;
    _currentIndex = null;
    _position = Duration.zero;
    _loopMode = LoopMode.off;
    _shuffle = false;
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
  const albumA = Album(
    id: 1,
    title: 'First Vinyl',
    year: 2020,
    listened: false,
    hasCover: false,
    coverUrl: '',
    downloadUrl: '/albums/1/download',
    artistName: 'Artist A',
    artistId: 1,
    tracks: [
      Track(
        id: 101,
        title: 'Side A1',
        trackNumber: 1,
        fileSizeBytes: 1000,
        extension: 'flac',
        streamUrl: '/tracks/101/stream',
      ),
      Track(
        id: 102,
        title: 'Side A2',
        trackNumber: 2,
        fileSizeBytes: 1000,
        extension: 'flac',
        streamUrl: '/tracks/102/stream',
      ),
    ],
  );
  const albumB = Album(
    id: 2,
    title: 'Second Vinyl',
    year: 2021,
    listened: false,
    hasCover: false,
    coverUrl: '',
    downloadUrl: '/albums/2/download',
    artistName: 'Artist B',
    artistId: 2,
    tracks: [
      Track(
        id: 201,
        title: 'Side B1',
        trackNumber: 1,
        fileSizeBytes: 1000,
        extension: 'flac',
        streamUrl: '/tracks/201/stream',
      ),
    ],
  );

  Future<({StorageService storage, _FakeAudioPlayerService service})>
  pumpQueuesHost(
    WidgetTester tester, {
    required PlaybackQueueState initialQueues,
    required Album initialAlbum,
    VoidCallback? onAllQueuesClosed,
  }) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final storage = StorageService(prefs);
    final service = _FakeAudioPlayerService();
    addTearDown(service.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          storageServiceProvider.overrideWithValue(storage),
          apiClientProvider.overrideWithValue(
            ApiClient(baseUrl: 'http://localhost:8080'),
          ),
          audioPlayerServiceProvider.overrideWithValue(service),
          currentAlbumProvider.overrideWith(
            (ref) => CurrentAlbumNotifier()..setAlbum(initialAlbum),
          ),
          playbackQueuesProvider.overrideWith(
            (ref) => PlaybackQueuesNotifier()..setQueuesState(initialQueues),
          ),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => showQueuesSheet(
                  context,
                  onAllQueuesClosed: onAllQueuesClosed,
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    return (storage: storage, service: service);
  }

  testWidgets('renders queues with tracks and timestamps and switches on tap', (
    tester,
  ) async {
    final harness = await pumpQueuesHost(
      tester,
      initialAlbum: albumB,
      initialQueues: const PlaybackQueueState(
        queues: [
          PlaybackSnapshot(
            album: albumA,
            trackIndex: 1,
            positionMs: 65000,
            loopMode: LoopMode.all,
          ),
          PlaybackSnapshot(
            album: albumB,
            trackIndex: 0,
            positionMs: 20000,
            shuffleModeEnabled: true,
          ),
        ],
        activeIndex: 1,
      ),
    );

    expect(find.text('2 open'), findsOneWidget);
    expect(find.text('First Vinyl'), findsOneWidget);
    expect(find.text('Track 2/2 • Side A2'), findsOneWidget);
    expect(find.text('1:05'), findsOneWidget);
    expect(find.text('Second Vinyl'), findsOneWidget);
    expect(find.text('Track 1/1 • Side B1'), findsOneWidget);
    expect(find.text('0:20'), findsOneWidget);

    await tester.tap(find.text('First Vinyl'));
    await tester.pumpAndSettle();

    expect(find.byType(QueuesSheet), findsNothing);
    expect(harness.service.lastPlayedAlbum, albumA);
    expect(harness.service.lastInitialIndex, 1);
    expect(harness.service.lastInitialPositionMs, 65000);
    expect(harness.service.lastAutoPlay, true);
  });

  testWidgets('closing last queue dismisses sheet and triggers callback', (
    tester,
  ) async {
    var allClosed = false;
    final harness = await pumpQueuesHost(
      tester,
      initialAlbum: albumA,
      initialQueues: const PlaybackQueueState(
        queues: [
          PlaybackSnapshot(album: albumA, trackIndex: 0, positionMs: 5000),
        ],
        activeIndex: 0,
      ),
      onAllQueuesClosed: () => allClosed = true,
    );

    await tester.tap(find.byTooltip('Close queue'));
    await tester.pumpAndSettle();

    expect(find.byType(QueuesSheet), findsNothing);
    expect(allClosed, true);
    expect(harness.service.clearPlaybackCallCount, 1);
  });
}
