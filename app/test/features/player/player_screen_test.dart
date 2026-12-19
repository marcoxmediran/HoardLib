import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoardlib/core/storage/storage_service.dart';
import 'package:hoardlib/features/library/models/album.dart';
import 'package:hoardlib/features/library/models/track.dart';
import 'package:hoardlib/features/player/models/lyrics_data.dart';
import 'package:hoardlib/features/player/models/playback_queue_state.dart';
import 'package:hoardlib/features/player/models/playback_snapshot.dart';
import 'package:hoardlib/features/player/models/player_models.dart';
import 'package:hoardlib/features/player/presentation/screens/player_screen.dart';
import 'package:hoardlib/features/player/presentation/widgets/share_story_sheet.dart';
import 'package:hoardlib/features/player/providers/audio_providers.dart';
import 'package:hoardlib/features/player/services/audio_player_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeAudioPlayerService implements AudioPlayerService {
  _FakeAudioPlayerService(
    this._playlist, {
    this.position = Duration.zero,
    this.outputStatus = const AudioOutputStatus(),
  });

  final List<Track> _playlist;
  final Duration position;
  final AudioOutputStatus outputStatus;
  Duration? lastSeekPosition;

  @override
  List<Track> get currentPlaylist => _playlist;

  @override
  int? get currentIndex => 0;

  @override
  Track? get currentTrack => _playlist.isNotEmpty ? _playlist[0] : null;

  @override
  Duration get currentPosition => position;

  @override
  LoopMode get currentLoopMode => LoopMode.off;

  @override
  bool get shuffleModeEnabled => false;

  @override
  AudioOutputStatus get currentAudioOutputStatus => outputStatus;

  @override
  Stream<PlayerState> get playerStateStream => Stream.value(
    const PlayerState(playing: false, processingState: ProcessingState.ready),
  );

  @override
  Stream<AudioOutputStatus> get audioOutputStatusStream =>
      Stream.value(outputStatus);

  @override
  Stream<Duration> get positionStream => Stream.value(position);

  @override
  Stream<Duration?> get durationStream =>
      Stream.value(const Duration(minutes: 3));

  @override
  Stream<int?> get currentIndexStream => Stream.value(0);

  @override
  Stream<bool> get shuffleModeEnabledStream => Stream.value(false);

  @override
  Stream<LoopMode> get loopModeStream => Stream.value(LoopMode.off);

  @override
  Future<void> seek(Duration position, {int? index}) async {
    lastSeekPosition = position;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  const testTrack = Track(
    id: 1,
    title: 'Opening Track',
    trackNumber: 1,
    fileSizeBytes: 5000000,
    extension: 'flac',
    streamUrl: '/tracks/1/stream',
    artistName: 'Test Artist',
  );

  const testAlbum = Album(
    id: 10,
    title: 'Thumb Zone Record',
    year: 2024,
    listened: false,
    hasCover: false,
    coverUrl: '',
    downloadUrl: '/albums/10/download',
    artistName: 'Test Artist',
    artistId: 2,
    tracks: [testTrack],
  );

  testWidgets(
    'PlayerScreen hides listened button and places Queue in thumb zone',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final storageService = StorageService(prefs);
      final fakeAudioService = _FakeAudioPlayerService([testTrack]);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            storageServiceProvider.overrideWithValue(storageService),
            audioPlayerServiceProvider.overrideWithValue(fakeAudioService),
            currentAlbumProvider.overrideWith(
              (ref) => CurrentAlbumNotifier()..setAlbum(testAlbum),
            ),
            currentTrackLyricsProvider.overrideWith((ref) async => null),
          ],
          child: const MaterialApp(home: PlayerScreen()),
        ),
      );

      await tester.pumpAndSettle();

      // Listened toggle is removed from PlayerScreen.
      expect(find.byIcon(Icons.check_circle_rounded), findsNothing);
      expect(find.byIcon(Icons.radio_button_unchecked_rounded), findsNothing);

      // Queue and Lyrics buttons are in the lower thumb zone (not inside the AppBar).
      final queueFinder = find.text('Queue (1)');
      final lyricsButtonFinder = find.widgetWithText(TextButton, 'Lyrics');
      expect(queueFinder, findsOneWidget);
      expect(lyricsButtonFinder, findsOneWidget);
      expect(tester.widget<TextButton>(lyricsButtonFinder).onPressed, isNull);
      expect(
        find.descendant(
          of: find.byType(AppBar),
          matching: find.byIcon(Icons.queue_music_rounded),
        ),
        findsNothing,
      );

      final playButtonCenter = tester.getCenter(
        find.byIcon(Icons.play_arrow_rounded),
      );
      final queueButtonCenter = tester.getCenter(queueFinder);
      expect(queueButtonCenter.dy, greaterThan(playButtonCenter.dy));

      await tester.tap(queueFinder);
      await tester.pumpAndSettle();

      expect(find.byType(SegmentedButton<Object?>), findsNothing);
      final sheetSelectorFinder = find.byWidgetPredicate(
        (widget) => widget is SegmentedButton,
      );
      expect(sheetSelectorFinder, findsOneWidget);
      expect(find.byIcon(Icons.graphic_eq_rounded), findsNothing);
      expect(find.text('1'), findsOneWidget);
      final currentTile = tester.widget<ListTile>(find.byType(ListTile).first);
      expect(currentTile.selected, isTrue);

      // Swiping down on the queue header closes it, and swiping up on Queue opens it.
      await tester.fling(sheetSelectorFinder, const Offset(0, 250), 800);
      await tester.pumpAndSettle();

      expect(sheetSelectorFinder, findsNothing);

      await tester.fling(queueFinder, const Offset(0, -250), 800);
      await tester.pumpAndSettle();

      expect(sheetSelectorFinder, findsOneWidget);

      // Swiping down on the list while at the top also dismisses the queue.
      await tester.fling(find.byType(ListView), const Offset(0, 250), 800);
      await tester.pumpAndSettle();

      expect(sheetSelectorFinder, findsNothing);
    },
  );

  testWidgets('PlayerScreen keeps AppBar title centered for long album names', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final storageService = StorageService(prefs);
    final fakeAudioService = _FakeAudioPlayerService([testTrack]);
    const longTitleAlbum = Album(
      id: 11,
      title: 'An Extraordinarily Long Album Title That Should Truncate With Ellipsis While Remaining Centered',
      year: 2024,
      listened: false,
      hasCover: false,
      coverUrl: '',
      downloadUrl: '/albums/11/download',
      artistName: 'Test Artist',
      artistId: 2,
      tracks: [testTrack],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          storageServiceProvider.overrideWithValue(storageService),
          audioPlayerServiceProvider.overrideWithValue(fakeAudioService),
          currentAlbumProvider.overrideWith(
            (ref) => CurrentAlbumNotifier()..setAlbum(longTitleAlbum),
          ),
        ],
        child: const MaterialApp(home: PlayerScreen()),
      ),
    );

    await tester.pumpAndSettle();

    final appBarCenter = tester.getCenter(find.byType(AppBar));
    final headerCenter = tester.getCenter(find.text('PLAYING FROM ALBUM'));
    expect(headerCenter.dx, closeTo(appBarCenter.dx, 1.0));
  });

  testWidgets(
    'PlayerScreen opens synced lyrics, seeks on tap, and switches to Queue',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final storageService = StorageService(prefs);
      final fakeAudioService = _FakeAudioPlayerService([
        testTrack,
      ], position: const Duration(seconds: 6));
      const syncedLyrics = SyncedLyrics(
        lines: [
          SyncedLyricLine(
            timestamp: Duration(seconds: 2),
            text: 'First synced line',
          ),
          SyncedLyricLine(
            timestamp: Duration(seconds: 10),
            text: 'Second synced line',
          ),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            storageServiceProvider.overrideWithValue(storageService),
            audioPlayerServiceProvider.overrideWithValue(fakeAudioService),
            currentAlbumProvider.overrideWith(
              (ref) => CurrentAlbumNotifier()..setAlbum(testAlbum),
            ),
            currentTrackLyricsProvider.overrideWith(
              (ref) async => syncedLyrics,
            ),
          ],
          child: const MaterialApp(home: PlayerScreen()),
        ),
      );

      await tester.pumpAndSettle();

      final lyricsButtonFinder = find.widgetWithText(TextButton, 'Lyrics');
      expect(
        tester.widget<TextButton>(lyricsButtonFinder).onPressed,
        isNotNull,
      );

      await tester.tap(lyricsButtonFinder);
      await tester.pumpAndSettle();

      expect(find.text('First synced line'), findsOneWidget);
      expect(find.text('Second synced line'), findsOneWidget);

      await tester.tap(find.text('Second synced line'));
      await tester.pumpAndSettle();
      expect(fakeAudioService.lastSeekPosition, const Duration(seconds: 10));

      // Switch to Queue tab inside the sliding sheet.
      final segmentedFinder = find.byWidgetPredicate(
        (widget) => widget is SegmentedButton,
      );
      await tester.tap(
        find.descendant(of: segmentedFinder, matching: find.text('Queue (1)')),
      );
      await tester.pumpAndSettle();

      expect(find.byType(ListTile), findsOneWidget);
    },
  );

  testWidgets('PlayerScreen displays unsynced plain-text lyrics', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final storageService = StorageService(prefs);
    final fakeAudioService = _FakeAudioPlayerService([testTrack]);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          storageServiceProvider.overrideWithValue(storageService),
          audioPlayerServiceProvider.overrideWithValue(fakeAudioService),
          currentAlbumProvider.overrideWith(
            (ref) => CurrentAlbumNotifier()..setAlbum(testAlbum),
          ),
          currentTrackLyricsProvider.overrideWith(
            (ref) async => const UnsyncedLyrics(
              text: 'Plain verse one\nPlain chorus line',
            ),
          ),
        ],
        child: const MaterialApp(home: PlayerScreen()),
      ),
    );

    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(TextButton, 'Lyrics'));
    await tester.pumpAndSettle();

    expect(find.text('Plain verse one\nPlain chorus line'), findsOneWidget);
  });

  testWidgets('PlayerScreen shows USB DAC audio details badge when connected', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final storageService = StorageService(prefs);
    final fakeAudioService = _FakeAudioPlayerService(
      [testTrack],
      outputStatus: const AudioOutputStatus(
        isUsbConnected: true,
        deviceName: 'USB DAC',
        sampleRateHz: 96000,
        bitDepth: 24,
      ),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          storageServiceProvider.overrideWithValue(storageService),
          audioPlayerServiceProvider.overrideWithValue(fakeAudioService),
          currentAlbumProvider.overrideWith(
            (ref) => CurrentAlbumNotifier()..setAlbum(testAlbum),
          ),
        ],
        child: const MaterialApp(home: PlayerScreen()),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('USB DAC • 96 kHz / 24-bit'), findsOneWidget);
    expect(find.text('222 kbps'), findsNothing);
  });

  testWidgets(
    'PlayerScreen shows dynamic Bluetooth output device without bitrate badge',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final storageService = StorageService(prefs);
      final fakeAudioService = _FakeAudioPlayerService(
        [testTrack],
        outputStatus: const AudioOutputStatus(
          outputType: AudioOutputType.bluetooth,
          deviceName: 'Sony WH-1000XM5',
          sampleRateHz: 48000,
          bitDepth: 24,
          bitrateBps: 990000,
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            storageServiceProvider.overrideWithValue(storageService),
            audioPlayerServiceProvider.overrideWithValue(fakeAudioService),
            currentAlbumProvider.overrideWith(
              (ref) => CurrentAlbumNotifier()..setAlbum(testAlbum),
            ),
          ],
          child: const MaterialApp(home: PlayerScreen()),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('Sony WH-1000XM5 • 48 kHz / 24-bit'), findsOneWidget);
      expect(find.byIcon(Icons.bluetooth_audio_rounded), findsOneWidget);
      expect(find.text('990 kbps'), findsNothing);
      expect(find.byIcon(Icons.speed_rounded), findsNothing);
    },
  );

  testWidgets(
    'PlayerScreen shows share button in AppBar and opens ShareStorySheet',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final storageService = StorageService(prefs);
      final fakeAudioService = _FakeAudioPlayerService([testTrack]);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            storageServiceProvider.overrideWithValue(storageService),
            audioPlayerServiceProvider.overrideWithValue(fakeAudioService),
            currentAlbumProvider.overrideWith(
              (ref) => CurrentAlbumNotifier()..setAlbum(testAlbum),
            ),
            currentTrackLyricsProvider.overrideWith((ref) async => null),
          ],
          child: const MaterialApp(home: PlayerScreen()),
        ),
      );

      await tester.pumpAndSettle();

      final shareIconFinder = find.descendant(
        of: find.byType(AppBar),
        matching: find.byIcon(Icons.share_rounded),
      );
      expect(shareIconFinder, findsOneWidget);

      await tester.tap(shareIconFinder);
      await tester.pumpAndSettle();

      expect(find.byType(ShareStorySheet), findsOneWidget);
      expect(find.text('Share to Story'), findsOneWidget);
      expect(find.text('Thumb Zone Record • 2024'), findsNothing);
      expect(find.text(testTrack.title), findsWidgets);
      expect(find.text(testAlbum.artistName), findsWidgets);
      expect(find.text('HoardLib'), findsWidgets);
      expect(find.widgetWithText(FilledButton, 'Share'), findsOneWidget);
    },
  );

  testWidgets(
    'PlayerScreen album header invokes onOpenAlbum cleanly without chevron',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final storageService = StorageService(prefs);
      final fakeAudioService = _FakeAudioPlayerService([testTrack]);
      Album? openedAlbum;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            storageServiceProvider.overrideWithValue(storageService),
            audioPlayerServiceProvider.overrideWithValue(fakeAudioService),
            currentAlbumProvider.overrideWith(
              (ref) => CurrentAlbumNotifier()..setAlbum(testAlbum),
            ),
            currentTrackLyricsProvider.overrideWith((ref) async => null),
          ],
          child: MaterialApp(
            home: PlayerScreen(onOpenAlbum: (album) => openedAlbum = album),
          ),
        ),
      );

      await tester.pumpAndSettle();

      final appBarFinder = find.byType(AppBar);
      expect(
        find.descendant(
          of: appBarFinder,
          matching: find.text('PLAYING FROM ALBUM'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: appBarFinder,
          matching: find.text('Thumb Zone Record'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: appBarFinder,
          matching: find.byIcon(Icons.chevron_right_rounded),
        ),
        findsNothing,
      );

      await tester.tap(
        find.descendant(
          of: appBarFinder,
          matching: find.text('Thumb Zone Record'),
        ),
      );
      await tester.pump();

      expect(openedAlbum, testAlbum);
    },
  );

  testWidgets(
    'PlayerScreen album header does not invoke onOpenAlbum when no album is loaded',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final storageService = StorageService(prefs);
      final fakeAudioService = _FakeAudioPlayerService(const []);
      Album? openedAlbum;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            storageServiceProvider.overrideWithValue(storageService),
            audioPlayerServiceProvider.overrideWithValue(fakeAudioService),
            currentAlbumProvider.overrideWith((ref) => CurrentAlbumNotifier()),
            currentTrackLyricsProvider.overrideWith((ref) async => null),
          ],
          child: MaterialApp(
            home: PlayerScreen(onOpenAlbum: (album) => openedAlbum = album),
          ),
        ),
      );

      await tester.pumpAndSettle();

      await tester.tap(
        find.descendant(
          of: find.byType(AppBar),
          matching: find.text('HoardLib'),
        ),
      );
      await tester.pump();

      expect(openedAlbum, isNull);
    },
  );

  testWidgets(
    'PlayerScreen AppBar shows Queues button with badge count and opens sheet',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final storageService = StorageService(prefs);
      final fakeAudioService = _FakeAudioPlayerService([testTrack]);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            storageServiceProvider.overrideWithValue(storageService),
            audioPlayerServiceProvider.overrideWithValue(fakeAudioService),
            currentAlbumProvider.overrideWith(
              (ref) => CurrentAlbumNotifier()..setAlbum(testAlbum),
            ),
            playbackQueuesProvider.overrideWith(
              (ref) => PlaybackQueuesNotifier()
                ..setQueuesState(
                  const PlaybackQueueState(
                    queues: [
                      PlaybackSnapshot(
                        album: testAlbum,
                        trackIndex: 0,
                        positionMs: 12000,
                      ),
                    ],
                    activeIndex: 0,
                  ),
                ),
            ),
            currentTrackLyricsProvider.overrideWith((ref) async => null),
          ],
          child: const MaterialApp(home: PlayerScreen()),
        ),
      );

      await tester.pumpAndSettle();

      final queuesButton = find.descendant(
        of: find.byType(AppBar),
        matching: find.byIcon(Icons.layers_rounded),
      );
      expect(queuesButton, findsOneWidget);
      expect(
        find.descendant(of: find.byType(AppBar), matching: find.text('1')),
        findsOneWidget,
      );

      await tester.tap(queuesButton);
      await tester.pumpAndSettle();

      expect(find.text('Queues'), findsOneWidget);
      expect(find.text('1 open'), findsOneWidget);
    },
  );
}
