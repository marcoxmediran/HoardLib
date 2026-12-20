import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoardlib/core/storage/storage_service.dart';
import 'package:hoardlib/core/story/story_palette.dart';
import 'package:hoardlib/features/library/models/album.dart';
import 'package:hoardlib/features/library/models/track.dart';
import 'package:hoardlib/features/player/models/lyrics_data.dart';
import 'package:hoardlib/features/player/models/playback_queue_state.dart';
import 'package:hoardlib/features/player/models/playback_snapshot.dart';
import 'package:hoardlib/features/player/models/player_models.dart';
import 'package:hoardlib/features/player/presentation/screens/player_screen.dart';
import 'package:hoardlib/features/player/presentation/widgets/audio_details_sheet.dart';
import 'package:hoardlib/features/player/presentation/widgets/marquee_text.dart';
import 'package:hoardlib/features/player/presentation/widgets/share_story_sheet.dart';
import 'package:hoardlib/features/player/providers/audio_providers.dart';
import 'package:hoardlib/features/player/services/audio_player_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeAudioPlayerService implements AudioPlayerService {
  _FakeAudioPlayerService(
    this._playlist, {
    this.position = Duration.zero,
    this.outputStatus = const AudioOutputStatus(),
    this.playing = false,
    this.shuffleEnabled = false,
    this.loopMode = LoopMode.off,
  });

  final List<Track> _playlist;
  final Duration position;
  final AudioOutputStatus outputStatus;
  final bool playing;
  final bool shuffleEnabled;
  final LoopMode loopMode;
  Duration? lastSeekPosition;
  int seekCalls = 0;
  int seekToNextCalls = 0;
  int seekToPreviousCalls = 0;

  @override
  List<Track> get currentPlaylist => _playlist;

  @override
  int? get currentIndex => 0;

  @override
  Track? get currentTrack => _playlist.isNotEmpty ? _playlist[0] : null;

  @override
  Duration get currentPosition => position;

  @override
  LoopMode get currentLoopMode => loopMode;

  @override
  bool get shuffleModeEnabled => shuffleEnabled;

  @override
  AudioOutputStatus get currentAudioOutputStatus => outputStatus;

  @override
  Stream<PlayerState> get playerStateStream => Stream.value(
    PlayerState(playing: playing, processingState: ProcessingState.ready),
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
  Stream<bool> get shuffleModeEnabledStream => Stream.value(shuffleEnabled);

  @override
  Stream<LoopMode> get loopModeStream => Stream.value(loopMode);

  @override
  Future<void> seek(Duration position, {int? index}) async {
    seekCalls++;
    lastSeekPosition = position;
  }

  @override
  Future<void> seekToNext() async {
    seekToNextCalls++;
  }

  @override
  Future<void> seekToPrevious() async {
    seekToPreviousCalls++;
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
            currentAlbumProvider.overrideWithBuild(
              (ref, notifier) => testAlbum,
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

      // Up Next and Lyrics buttons are in the lower thumb zone (not inside the AppBar).
      final queueFinder = find.text('Up Next');
      final lyricsButtonFinder = find.text('Lyrics');
      expect(queueFinder, findsOneWidget);
      expect(find.text('Up Next (1)'), findsNothing);
      expect(lyricsButtonFinder, findsOneWidget);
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

      // Tapping Lyrics without embedded lyrics still opens the sheet with an empty state.
      await tester.tap(lyricsButtonFinder);
      await tester.pumpAndSettle();
      expect(find.text('No lyrics available'), findsOneWidget);

      final sheetSelectorFinder = find.byWidgetPredicate(
        (widget) => widget is SegmentedButton,
      );
      await tester.tap(
        find.descendant(
          of: sheetSelectorFinder,
          matching: find.text('Up Next'),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(SegmentedButton<Object?>), findsNothing);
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
          currentAlbumProvider.overrideWithBuild(
            (ref, notifier) => longTitleAlbum,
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
            currentAlbumProvider.overrideWithBuild(
              (ref, notifier) => testAlbum,
            ),
            currentTrackLyricsProvider.overrideWith(
              (ref) async => syncedLyrics,
            ),
          ],
          child: const MaterialApp(home: PlayerScreen()),
        ),
      );

      await tester.pumpAndSettle();

      final lyricsButtonFinder = find.text('Lyrics');
      expect(lyricsButtonFinder, findsOneWidget);

      await tester.tap(lyricsButtonFinder);
      await tester.pumpAndSettle();

      expect(find.text('First synced line'), findsOneWidget);
      expect(find.text('Second synced line'), findsOneWidget);

      await tester.tap(find.text('Second synced line'));
      await tester.pumpAndSettle();
      expect(fakeAudioService.lastSeekPosition, const Duration(seconds: 10));

      // Switch to Up Next tab inside the sliding sheet.
      final segmentedFinder = find.byWidgetPredicate(
        (widget) => widget is SegmentedButton,
      );
      await tester.tap(
        find.descendant(of: segmentedFinder, matching: find.text('Up Next')),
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
          currentAlbumProvider.overrideWithBuild((ref, notifier) => testAlbum),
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

    await tester.tap(find.text('Lyrics'));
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
          currentAlbumProvider.overrideWithBuild((ref, notifier) => testAlbum),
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
            currentAlbumProvider.overrideWithBuild(
              (ref, notifier) => testAlbum,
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
            currentAlbumProvider.overrideWithBuild(
              (ref, notifier) => testAlbum,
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
            currentAlbumProvider.overrideWithBuild(
              (ref, notifier) => testAlbum,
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
            currentAlbumProvider.overrideWithBuild((ref, notifier) => null),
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
            currentAlbumProvider.overrideWithBuild(
              (ref, notifier) => testAlbum,
            ),
            playbackQueuesProvider.overrideWithBuild(
              (ref, notifier) => const PlaybackQueueState(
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

  testWidgets('PlayerScreen slider seeks only once when drag ends', (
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
          currentAlbumProvider.overrideWithBuild((ref, notifier) => testAlbum),
          currentTrackLyricsProvider.overrideWith((ref) async => null),
        ],
        child: const MaterialApp(home: PlayerScreen()),
      ),
    );

    await tester.pumpAndSettle();

    final sliderFinder = find.byType(Slider);
    final sliderRect = tester.getRect(sliderFinder);
    final gesture = await tester.startGesture(sliderRect.centerLeft);
    await gesture.moveBy(Offset(sliderRect.width * 0.25, 0));
    await tester.pump();
    await gesture.moveBy(Offset(sliderRect.width * 0.25, 0));
    await tester.pump();
    expect(fakeAudioService.seekCalls, 0);

    await gesture.up();
    await tester.pumpAndSettle();
    expect(fakeAudioService.seekCalls, 1);
    expect(fakeAudioService.lastSeekPosition, isNotNull);
  });

  testWidgets(
    'PlayerScreen audio output badge opens AudioDetailsSheet with format and bitrate',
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
            currentAlbumProvider.overrideWithBuild(
              (ref, notifier) => testAlbum,
            ),
            currentTrackLyricsProvider.overrideWith((ref) async => null),
          ],
          child: const MaterialApp(home: PlayerScreen()),
        ),
      );

      await tester.pumpAndSettle();

      // Bitrate stays hidden on the main player screen.
      expect(find.text('990 kbps'), findsNothing);

      await tester.tap(find.text('Sony WH-1000XM5 • 48 kHz / 24-bit'));
      await tester.pumpAndSettle();

      expect(find.byType(AudioDetailsSheet), findsOneWidget);
      expect(find.text('Audio Details'), findsOneWidget);
      expect(find.text('Sony WH-1000XM5'), findsOneWidget);
      expect(find.text('Bluetooth'), findsOneWidget);
      expect(find.text('Streaming'), findsOneWidget);
      expect(find.text('FLAC'), findsOneWidget);
      expect(find.text('48 kHz / 24-bit'), findsOneWidget);
      expect(find.text('990 kbps'), findsOneWidget);
    },
  );

  testWidgets(
    'PlayerScreen AudioDetailsSheet reports Offline source when track is downloaded',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final storageService = StorageService(prefs);
      final offlineTrack = testTrack.copyWith(localFilePath: '/tmp/track.flac');
      final offlineAlbum = testAlbum.copyWith(
        tracks: [offlineTrack],
        isDownloaded: true,
      );
      final fakeAudioService = _FakeAudioPlayerService(
        [offlineTrack],
        outputStatus: const AudioOutputStatus(
          outputType: AudioOutputType.speaker,
          deviceName: 'Phone Speaker',
          sampleRateHz: 44100,
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            storageServiceProvider.overrideWithValue(storageService),
            audioPlayerServiceProvider.overrideWithValue(fakeAudioService),
            currentAlbumProvider.overrideWithBuild(
              (ref, notifier) => offlineAlbum,
            ),
            currentTrackLyricsProvider.overrideWith((ref) async => null),
          ],
          child: const MaterialApp(home: PlayerScreen()),
        ),
      );

      await tester.pumpAndSettle();

      await tester.tap(find.text('Phone Speaker • 44.1 kHz'));
      await tester.pumpAndSettle();

      expect(find.byType(AudioDetailsSheet), findsOneWidget);
      expect(find.text('Offline (Downloaded)'), findsOneWidget);
    },
  );

  testWidgets('PlayerScreen duration timestamp toggles remaining time', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final storageService = StorageService(prefs);
    final fakeAudioService = _FakeAudioPlayerService([
      testTrack,
    ], position: const Duration(seconds: 6));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          storageServiceProvider.overrideWithValue(storageService),
          audioPlayerServiceProvider.overrideWithValue(fakeAudioService),
          currentAlbumProvider.overrideWithBuild((ref, notifier) => testAlbum),
          currentTrackLyricsProvider.overrideWith((ref) async => null),
        ],
        child: const MaterialApp(home: PlayerScreen()),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('0:06'), findsOneWidget);
    expect(find.text('3:00'), findsOneWidget);

    await tester.tap(find.text('3:00'));
    await tester.pumpAndSettle();

    expect(find.text('-2:54'), findsOneWidget);

    await tester.tap(find.text('-2:54'));
    await tester.pumpAndSettle();

    expect(find.text('3:00'), findsOneWidget);
  });

  testWidgets('PlayerScreen horizontal artwork fling skips tracks', (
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
          currentAlbumProvider.overrideWithBuild((ref, notifier) => testAlbum),
          currentTrackLyricsProvider.overrideWith((ref) async => null),
        ],
        child: const MaterialApp(home: PlayerScreen()),
      ),
    );

    await tester.pumpAndSettle();

    final artFinder = find.byType(Hero);
    await tester.fling(artFinder, const Offset(-200, 0), 800);
    await tester.pumpAndSettle();
    expect(fakeAudioService.seekToNextCalls, 1);

    await tester.fling(artFinder, const Offset(200, 0), 800);
    await tester.pumpAndSettle();
    expect(fakeAudioService.seekToPreviousCalls, 1);
  });

  testWidgets(
    'PlayerScreen artist line invokes onOpenArtist and avoids wrong album artistId',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final storageService = StorageService(prefs);
      (int, String)? openedArtist;

      final fakeAudioService = _FakeAudioPlayerService([testTrack]);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            storageServiceProvider.overrideWithValue(storageService),
            audioPlayerServiceProvider.overrideWithValue(fakeAudioService),
            currentAlbumProvider.overrideWithBuild(
              (ref, notifier) => testAlbum,
            ),
            currentTrackLyricsProvider.overrideWith((ref) async => null),
          ],
          child: MaterialApp(
            home: PlayerScreen(
              onOpenArtist: (id, name) => openedArtist = (id, name),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Test Artist • 2024'));
      await tester.pump();
      expect(openedArtist, (2, 'Test Artist'));

      // Track with a distinct artistName and null artistId must not navigate to album's artistId.
      openedArtist = null;
      const guestTrack = Track(
        id: 2,
        title: 'Guest Cut',
        trackNumber: 2,
        fileSizeBytes: 5000000,
        extension: 'flac',
        streamUrl: '/tracks/2/stream',
        artistName: 'Guest Artist',
      );
      final guestAudioService = _FakeAudioPlayerService([guestTrack]);
      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [
            storageServiceProvider.overrideWithValue(storageService),
            audioPlayerServiceProvider.overrideWithValue(guestAudioService),
            currentAlbumProvider.overrideWithBuild(
              (ref, notifier) => testAlbum,
            ),
            currentTrackLyricsProvider.overrideWith((ref) async => null),
          ],
          child: MaterialApp(
            home: PlayerScreen(
              onOpenArtist: (id, name) => openedArtist = (id, name),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Guest Artist • 2024'));
      await tester.pump();
      expect(openedArtist, isNull);
    },
  );

  testWidgets('PlayerScreen Queues badge uses monochrome primary colors', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final storageService = StorageService(prefs);
    final fakeAudioService = _FakeAudioPlayerService([testTrack]);

    final theme = ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(seedColor: Colors.grey).copyWith(
        primary: const Color(0xFFF2F2F2),
        onPrimary: const Color(0xFF121212),
        error: const Color(0xFFF2B8B5),
      ),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          storageServiceProvider.overrideWithValue(storageService),
          audioPlayerServiceProvider.overrideWithValue(fakeAudioService),
          currentAlbumProvider.overrideWithBuild((ref, notifier) => testAlbum),
          playbackQueuesProvider.overrideWithBuild(
            (ref, notifier) => const PlaybackQueueState(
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
          currentTrackLyricsProvider.overrideWith((ref) async => null),
        ],
        child: MaterialApp(theme: theme, home: const PlayerScreen()),
      ),
    );

    await tester.pumpAndSettle();

    final badge = tester.widget<Badge>(find.byType(Badge));
    expect(badge.backgroundColor, theme.colorScheme.primary);
    expect(badge.textColor, theme.colorScheme.onPrimary);
    expect(badge.backgroundColor, isNot(theme.colorScheme.error));
  });

  testWidgets('MarqueeText handles fitting and overflowing text cleanly', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 240,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                MarqueeText(text: 'Short'),
                MarqueeText(
                  text: 'An extraordinarily long track title that overflows horizontally',
                ),
              ],
            ),
          ),
        ),
      ),
    );

    await tester.pump();
    expect(find.text('Short'), findsOneWidget);
    expect(
      find.text(
        'An extraordinarily long track title that overflows horizontally',
      ),
      findsWidgets,
    );

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets(
    'PlayerScreen reflects playing scale and active shuffle/repeat indicators',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final storageService = StorageService(prefs);
      final fakeAudioService = _FakeAudioPlayerService(
        [testTrack],
        playing: true,
        shuffleEnabled: true,
        loopMode: LoopMode.one,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            storageServiceProvider.overrideWithValue(storageService),
            audioPlayerServiceProvider.overrideWithValue(fakeAudioService),
            currentAlbumProvider.overrideWithBuild(
              (ref, notifier) => testAlbum,
            ),
            currentTrackLyricsProvider.overrideWith((ref) async => null),
          ],
          child: const MaterialApp(home: PlayerScreen()),
        ),
      );
      await tester.pumpAndSettle();

      final scale = tester.widget<AnimatedScale>(find.byType(AnimatedScale));
      expect(scale.scale, 1.0);
      expect(find.byIcon(Icons.repeat_one_rounded), findsOneWidget);
      final dots = tester
          .widgetList<AnimatedOpacity>(find.byType(AnimatedOpacity))
          .toList();
      expect(dots, hasLength(2));
      expect(dots.every((d) => d.opacity == 1.0), isTrue);
    },
  );

  testWidgets(
    'PlayerScreen backdrop stays opaque with gradient and footer spans full width',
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
            currentAlbumProvider.overrideWithBuild(
              (ref, notifier) => testAlbum,
            ),
            currentAlbumPaletteProvider.overrideWith((ref) async => null),
            currentTrackLyricsProvider.overrideWith((ref) async => null),
          ],
          child: const MaterialApp(home: PlayerScreen()),
        ),
      );
      await tester.pumpAndSettle();

      final nullPaletteBackdrop = tester.widget<AnimatedContainer>(
        find.byType(AnimatedContainer),
      );
      final nullDecoration = nullPaletteBackdrop.decoration! as BoxDecoration;
      expect(nullDecoration.color, isNotNull);
      expect(nullDecoration.color!.a, 1.0);
      expect(nullDecoration.gradient, isA<LinearGradient>());
      expect((nullDecoration.gradient! as LinearGradient).colors, hasLength(3));

      // Verify full-width docked footer spans the full PlayerScreen width.
      final screenRect = tester.getRect(find.byType(PlayerScreen));
      final footerMaterialFinder = find.ancestor(
        of: find.text('Up Next'),
        matching: find.byType(Material),
      );
      final footerRect = tester.getRect(footerMaterialFinder.at(1));
      expect(footerRect.left, closeTo(screenRect.left, 0.5));
      expect(footerRect.right, closeTo(screenRect.right, 0.5));
      expect(footerRect.bottom, closeTo(screenRect.bottom, 0.5));

      const tintedPalette = StoryPalette(
        gradientTop: Color(0xFF4A2020),
        gradientMiddle: Color(0xFF321616),
        gradientBottom: Color(0xFF1A0C0C),
        ambientGlow: Color(0x334A2020),
        cardSurface: Colors.white,
        cardBorder: Color(0x14000000),
        onCardPrimary: Colors.black,
        onCardSecondary: Colors.black54,
        onCardMuted: Colors.black38,
      );

      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [
            storageServiceProvider.overrideWithValue(storageService),
            audioPlayerServiceProvider.overrideWithValue(fakeAudioService),
            currentAlbumProvider.overrideWithBuild(
              (ref, notifier) => testAlbum,
            ),
            currentAlbumPaletteProvider.overrideWith(
              (ref) async => tintedPalette,
            ),
            currentTrackLyricsProvider.overrideWith((ref) async => null),
          ],
          child: const MaterialApp(home: PlayerScreen()),
        ),
      );
      await tester.pumpAndSettle();

      final tintedBackdrop = tester.widget<AnimatedContainer>(
        find.byType(AnimatedContainer),
      );
      final tintedDecoration = tintedBackdrop.decoration! as BoxDecoration;
      expect(tintedDecoration.color, isNotNull);
      expect(tintedDecoration.color!.a, 1.0);
      final tintedGradient = tintedDecoration.gradient! as LinearGradient;
      expect(tintedGradient.colors, hasLength(3));
      expect(tintedGradient.colors.first, isNot(tintedGradient.colors.last));
    },
  );

  testWidgets(
    'PlayerScreen ignores upward drags starting in the bottom system gesture zone',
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
            currentAlbumProvider.overrideWithBuild(
              (ref, notifier) => testAlbum,
            ),
            currentTrackLyricsProvider.overrideWith((ref) async => null),
          ],
          child: MaterialApp(
            home: Builder(
              builder: (context) => MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  padding: const EdgeInsets.only(bottom: 24),
                  systemGestureInsets: const EdgeInsets.only(bottom: 36),
                ),
                child: const PlayerScreen(),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final sheetSelectorFinder = find.byWidgetPredicate(
        (widget) => widget is SegmentedButton,
      );
      final screenRect = tester.getRect(find.byType(PlayerScreen));

      // Swipe up from inside the navigation bar padding (bottom 24px).
      await tester.flingFrom(
        Offset(screenRect.center.dx, screenRect.bottom - 10),
        const Offset(0, -260),
        1000,
      );
      await tester.pumpAndSettle();
      expect(sheetSelectorFinder, findsNothing);

      // Swipe up from inside the bottom system gesture inset (bottom 36px + 12px buffer).
      await tester.flingFrom(
        Offset(screenRect.center.dx, screenRect.bottom - 30),
        const Offset(0, -260),
        1000,
      );
      await tester.pumpAndSettle();
      expect(sheetSelectorFinder, findsNothing);

      // Tapping Up Next still opens the sheet normally.
      await tester.tap(find.text('Up Next'));
      await tester.pumpAndSettle();
      expect(sheetSelectorFinder, findsOneWidget);
    },
  );

  testWidgets(
    'PlayerScreen requires intentional drag past deadzone and snaps closed on cancel',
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
            currentAlbumProvider.overrideWithBuild(
              (ref, notifier) => testAlbum,
            ),
            currentTrackLyricsProvider.overrideWith((ref) async => null),
          ],
          child: const MaterialApp(home: PlayerScreen()),
        ),
      );
      await tester.pumpAndSettle();

      final sheetSelectorFinder = find.byWidgetPredicate(
        (widget) => widget is SegmentedButton,
      );
      final queueFinder = find.text('Up Next');

      // Short upward drag does not open the sheet.
      await tester.drag(queueFinder, const Offset(0, -35));
      await tester.pumpAndSettle();
      expect(sheetSelectorFinder, findsNothing);

      // Gentle low-velocity upward flick does not open the sheet.
      await tester.fling(queueFinder, const Offset(0, -50), 400);
      await tester.pumpAndSettle();
      expect(sheetSelectorFinder, findsNothing);

      // OS cancelling an active upward drag immediately snaps the sheet shut.
      final gesture = await tester.startGesture(tester.getCenter(queueFinder));
      await gesture.moveBy(const Offset(0, -30));
      await tester.pump();
      await gesture.moveBy(const Offset(0, -80));
      await tester.pump();
      expect(sheetSelectorFinder, findsOneWidget);

      await gesture.cancel();
      await tester.pump();
      expect(sheetSelectorFinder, findsNothing);
    },
  );
}
