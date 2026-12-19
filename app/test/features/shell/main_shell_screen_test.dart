import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoardlib/core/storage/storage_service.dart';
import 'package:hoardlib/core/theme/app_theme.dart';
import 'package:hoardlib/features/library/models/album.dart';
import 'package:hoardlib/features/library/models/track.dart';
import 'package:hoardlib/features/library/presentation/screens/album_detail_screen.dart';
import 'package:hoardlib/features/library/presentation/widgets/album_card.dart';
import 'package:hoardlib/features/library/providers/library_providers.dart';
import 'package:hoardlib/features/player/models/player_models.dart';
import 'package:hoardlib/features/player/presentation/screens/player_screen.dart';
import 'package:hoardlib/features/player/presentation/widgets/mini_player_dock.dart';
import 'package:hoardlib/features/player/presentation/widgets/share_story_sheet.dart';
import 'package:hoardlib/features/player/providers/audio_providers.dart';
import 'package:hoardlib/features/player/services/audio_player_service.dart';
import 'package:hoardlib/features/settings/providers/settings_providers.dart';
import 'package:hoardlib/features/shell/presentation/main_shell_screen.dart';
import 'package:hoardlib/features/stats/presentation/screens/stats_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeAudioPlayerService implements AudioPlayerService {
  _FakeAudioPlayerService(this._playlist);

  final List<Track> _playlist;

  @override
  List<Track> get currentPlaylist => _playlist;

  @override
  int? get currentIndex => 0;

  @override
  Track? get currentTrack => _playlist.isNotEmpty ? _playlist[0] : null;

  @override
  Duration get currentPosition => Duration.zero;

  @override
  LoopMode get currentLoopMode => LoopMode.off;

  @override
  bool get shuffleModeEnabled => false;

  @override
  AudioOutputStatus get currentAudioOutputStatus => const AudioOutputStatus();

  @override
  Stream<PlayerState> get playerStateStream => Stream.value(
    const PlayerState(playing: false, processingState: ProcessingState.ready),
  );

  @override
  Stream<AudioOutputStatus> get audioOutputStatusStream =>
      Stream.value(const AudioOutputStatus());

  @override
  Stream<Duration> get positionStream => Stream.value(Duration.zero);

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
  Stream<WidgetLaunchAction> get launchActionStream => const Stream.empty();

  @override
  Future<WidgetLaunchAction?> consumePendingLaunchAction() async => null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('HoardLib MainShell navigation and tabs smoke test', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final storageService = StorageService(prefs);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          storageServiceProvider.overrideWithValue(storageService),
          allAlbumsProvider.overrideWith((ref) => Future.value([])),
          artistsProvider.overrideWith((ref) => Future.value([])),
          serverStatusProvider.overrideWith((ref) => Future.value(true)),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme(),
          darkTheme: AppTheme.darkTheme(),
          home: const MainShellScreen(),
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('HoardLib'), findsOneWidget);

    expect(find.text('Offline'), findsOneWidget);
    expect(find.text('Backlog'), findsNothing);
    expect(find.text('Library'), findsOneWidget);
    expect(find.text('Stats'), findsOneWidget);
    expect(find.text('Downloads'), findsNothing);

    // Offline tab is the initial screen.
    expect(find.text('No Offline Albums'), findsOneWidget);

    await tester.tap(find.text('Library'));
    await tester.pumpAndSettle();

    expect(find.text('Albums'), findsOneWidget);
    expect(find.text('Artists'), findsOneWidget);

    await tester.tap(find.text('Stats'));
    await tester.pumpAndSettle();

    expect(find.byType(StatsScreen), findsOneWidget);
    expect(find.text('No Listening Stats Yet'), findsOneWidget);
  });

  testWidgets(
    'Swiping up on MiniPlayerDock opens PlayerScreen and swiping down closes it',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final storageService = StorageService(prefs);

      const testTrack = Track(
        id: 1,
        title: 'Swipe Track',
        trackNumber: 1,
        fileSizeBytes: 5000000,
        extension: 'flac',
        streamUrl: '/tracks/1/stream',
        artistName: 'Test Artist',
      );
      const testAlbum = Album(
        id: 10,
        title: 'Swipe Album',
        year: 2024,
        listened: false,
        hasCover: false,
        coverUrl: '',
        downloadUrl: '/albums/10/download',
        artistName: 'Test Artist',
        artistId: 2,
        tracks: [testTrack],
      );
      final fakeAudioService = _FakeAudioPlayerService([testTrack]);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            storageServiceProvider.overrideWithValue(storageService),
            audioPlayerServiceProvider.overrideWithValue(fakeAudioService),
            currentAlbumProvider.overrideWith(
              (ref) => CurrentAlbumNotifier()..setAlbum(testAlbum),
            ),
            allAlbumsProvider.overrideWith((ref) => Future.value([])),
            artistsProvider.overrideWith((ref) => Future.value([])),
            serverStatusProvider.overrideWith((ref) => Future.value(true)),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme(),
            darkTheme: AppTheme.darkTheme(),
            home: const MainShellScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.byType(MiniPlayerDock), findsOneWidget);
      expect(find.byType(PlayerScreen), findsNothing);

      await tester.fling(
        find.byType(MiniPlayerDock),
        const Offset(0, -250),
        800,
      );
      await tester.pumpAndSettle();

      expect(find.byType(PlayerScreen), findsOneWidget);
      expect(find.text('PLAYING FROM ALBUM'), findsOneWidget);

      await tester.fling(find.byType(PlayerScreen), const Offset(0, 250), 800);
      await tester.pumpAndSettle();

      expect(find.byType(PlayerScreen), findsNothing);

      // Tapping MiniPlayerDock also opens PlayerScreen, and swiping down on
      // an open Playing Queue collapses only the queue without closing PlayerScreen.
      await tester.tap(find.text('Swipe Track'));
      await tester.pumpAndSettle();

      expect(find.byType(PlayerScreen), findsOneWidget);

      await tester.tap(find.text('Queue (1)'));
      await tester.pumpAndSettle();

      final sheetSelectorFinder = find.byWidgetPredicate(
        (widget) => widget is SegmentedButton,
      );
      expect(sheetSelectorFinder, findsOneWidget);

      await tester.fling(
        find.descendant(
          of: find.byType(PlayerScreen),
          matching: find.byType(ListView),
        ),
        const Offset(0, 250),
        800,
      );
      await tester.pumpAndSettle();

      expect(sheetSelectorFinder, findsNothing);
      expect(find.byType(PlayerScreen), findsOneWidget);

      // Re-open queue and verify Android back navigation pops only the queue
      // first, then closes PlayerScreen on the second back navigation.
      await tester.tap(find.text('Queue (1)'));
      await tester.pumpAndSettle();
      expect(sheetSelectorFinder, findsOneWidget);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(sheetSelectorFinder, findsNothing);
      expect(find.byType(PlayerScreen), findsOneWidget);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(PlayerScreen), findsNothing);
    },
  );

  testWidgets(
    'MiniPlayerDock and slide-up PlayerScreen remain available on AlbumDetailScreen',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final storageService = StorageService(prefs);

      const testTrack = Track(
        id: 1,
        title: 'Nested Nav Track',
        trackNumber: 1,
        fileSizeBytes: 5000000,
        extension: 'flac',
        streamUrl: '/tracks/1/stream',
        artistName: 'Test Artist',
      );
      const testAlbum = Album(
        id: 10,
        title: 'Nested Nav Album',
        year: 2024,
        listened: false,
        hasCover: false,
        coverUrl: '',
        downloadUrl: '/albums/10/download',
        artistName: 'Test Artist',
        artistId: 2,
        tracks: [testTrack],
      );
      final fakeAudioService = _FakeAudioPlayerService([testTrack]);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            storageServiceProvider.overrideWithValue(storageService),
            audioPlayerServiceProvider.overrideWithValue(fakeAudioService),
            currentAlbumProvider.overrideWith(
              (ref) => CurrentAlbumNotifier()..setAlbum(testAlbum),
            ),
            allAlbumsProvider.overrideWith((ref) => Future.value([testAlbum])),
            albumDetailProvider(10)
                .overrideWith((ref) => Future.value(testAlbum)),
            artistsProvider.overrideWith((ref) => Future.value([])),
            serverStatusProvider.overrideWith((ref) => Future.value(true)),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme(),
            darkTheme: AppTheme.darkTheme(),
            home: const MainShellScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Navigate to Library tab and open AlbumDetailScreen.
      await tester.tap(find.text('Library'));
      await tester.pumpAndSettle();

      await tester.tapAt(
        tester.getTopLeft(find.byType(AlbumCard).first) + const Offset(40, 40),
      );
      await tester.pumpAndSettle();

      expect(find.byType(AlbumDetailScreen), findsOneWidget);
      expect(find.byType(MiniPlayerDock), findsOneWidget);
      expect(find.text('HoardLib'), findsNothing);

      // Expand PlayerScreen directly from AlbumDetailScreen.
      await tester.tap(
        find.descendant(
          of: find.byType(MiniPlayerDock),
          matching: find.text('Nested Nav Track'),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(PlayerScreen), findsOneWidget);

      // Back closes PlayerScreen first, staying on AlbumDetailScreen.
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(PlayerScreen), findsNothing);
      expect(find.byType(AlbumDetailScreen), findsOneWidget);

      // Second back pops AlbumDetailScreen back to Library tab.
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(AlbumDetailScreen), findsNothing);
      expect(find.text('HoardLib'), findsOneWidget);
    },
  );

  testWidgets(
    'Android predictive back gesture collapses PlayerScreen before AlbumDetailScreen',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final storageService = StorageService(prefs);

      const testTrack = Track(
        id: 1,
        title: 'Predictive Back Track',
        trackNumber: 1,
        fileSizeBytes: 5000000,
        extension: 'flac',
        streamUrl: '/tracks/1/stream',
        artistName: 'Test Artist',
      );
      const testAlbum = Album(
        id: 10,
        title: 'Predictive Back Album',
        year: 2024,
        listened: false,
        hasCover: false,
        coverUrl: '',
        downloadUrl: '/albums/10/download',
        artistName: 'Test Artist',
        artistId: 2,
        tracks: [testTrack],
      );
      final fakeAudioService = _FakeAudioPlayerService([testTrack]);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            storageServiceProvider.overrideWithValue(storageService),
            audioPlayerServiceProvider.overrideWithValue(fakeAudioService),
            currentAlbumProvider.overrideWith(
              (ref) => CurrentAlbumNotifier()..setAlbum(testAlbum),
            ),
            allAlbumsProvider.overrideWith((ref) => Future.value([testAlbum])),
            albumDetailProvider(10)
                .overrideWith((ref) => Future.value(testAlbum)),
            artistsProvider.overrideWith((ref) => Future.value([])),
            serverStatusProvider.overrideWith((ref) => Future.value(true)),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme(),
            darkTheme: AppTheme.darkTheme(),
            home: const MainShellScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      await tester.tap(find.text('Library'));
      await tester.pumpAndSettle();

      await tester.tapAt(
        tester.getTopLeft(find.byType(AlbumCard).first) + const Offset(40, 40),
      );
      await tester.pumpAndSettle();

      expect(find.byType(AlbumDetailScreen), findsOneWidget);

      await tester.tap(
        find.descendant(
          of: find.byType(MiniPlayerDock),
          matching: find.text('Predictive Back Track'),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(PlayerScreen), findsOneWidget);

      Future<void> sendBackGesture(String method, [Object? args]) async {
        await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
          SystemChannels.backGesture.name,
          SystemChannels.backGesture.codec.encodeMethodCall(
            MethodCall(method, args),
          ),
          (_) {},
        );
      }

      await sendBackGesture('startBackGesture', <String, Object?>{
        'touchOffset': <double>[10.0, 300.0],
        'progress': 0.0,
        'swipeEdge': 0,
      });
      await sendBackGesture('updateBackGestureProgress', <String, Object?>{
        'touchOffset': <double>[150.0, 300.0],
        'progress': 1.0,
        'swipeEdge': 0,
      });
      await sendBackGesture('commitBackGesture');
      await tester.pumpAndSettle();

      // PlayerScreen should collapse first, leaving AlbumDetailScreen open.
      expect(find.byType(PlayerScreen), findsNothing);
      expect(find.byType(AlbumDetailScreen), findsOneWidget);
    },
  );

  testWidgets(
    'Android predictive back gesture dismisses ShareStorySheet without sliding PlayerScreen',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final storageService = StorageService(prefs);

      const testTrack = Track(
        id: 1,
        title: 'Story Back Track',
        trackNumber: 1,
        fileSizeBytes: 5000000,
        extension: 'flac',
        streamUrl: '/tracks/1/stream',
        artistName: 'Test Artist',
      );
      const testAlbum = Album(
        id: 10,
        title: 'Story Back Album',
        year: 2024,
        listened: false,
        hasCover: false,
        coverUrl: '',
        downloadUrl: '/albums/10/download',
        artistName: 'Test Artist',
        artistId: 2,
        tracks: [testTrack],
      );
      final fakeAudioService = _FakeAudioPlayerService([testTrack]);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            storageServiceProvider.overrideWithValue(storageService),
            audioPlayerServiceProvider.overrideWithValue(fakeAudioService),
            currentAlbumProvider.overrideWith(
              (ref) => CurrentAlbumNotifier()..setAlbum(testAlbum),
            ),
            allAlbumsProvider.overrideWith((ref) => Future.value([testAlbum])),
            artistsProvider.overrideWith((ref) => Future.value([])),
            serverStatusProvider.overrideWith((ref) => Future.value(true)),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme(),
            darkTheme: AppTheme.darkTheme(),
            home: const MainShellScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      await tester.tap(
        find.descendant(
          of: find.byType(MiniPlayerDock),
          matching: find.text('Story Back Track'),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(PlayerScreen), findsOneWidget);

      await tester.tap(
        find.descendant(
          of: find.byType(AppBar),
          matching: find.byIcon(Icons.share_rounded),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(ShareStorySheet), findsOneWidget);
      expect(tester.getTopLeft(find.byType(PlayerScreen)).dy, 0.0);

      Future<void> sendBackGesture(String method, [Object? args]) async {
        await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
          SystemChannels.backGesture.name,
          SystemChannels.backGesture.codec.encodeMethodCall(
            MethodCall(method, args),
          ),
          (_) {},
        );
      }

      await sendBackGesture('startBackGesture', <String, Object?>{
        'touchOffset': <double>[10.0, 300.0],
        'progress': 0.0,
        'swipeEdge': 0,
      });
      await sendBackGesture('updateBackGestureProgress', <String, Object?>{
        'touchOffset': <double>[150.0, 300.0],
        'progress': 0.5,
        'swipeEdge': 0,
      });
      await tester.pump();

      // PlayerScreen must not slide down while ShareStorySheet is open above it.
      expect(tester.getTopLeft(find.byType(PlayerScreen)).dy, 0.0);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(find.byType(ShareStorySheet), findsNothing);
      expect(find.byType(PlayerScreen), findsOneWidget);
      expect(tester.getTopLeft(find.byType(PlayerScreen)).dy, 0.0);
    },
  );

  testWidgets(
    'Tapping album header in PlayerScreen collapses player and opens AlbumDetailScreen',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final storageService = StorageService(prefs);

      const testTrack = Track(
        id: 1,
        title: 'Header Nav Track',
        trackNumber: 1,
        fileSizeBytes: 5000000,
        extension: 'flac',
        streamUrl: '/tracks/1/stream',
        artistName: 'Test Artist',
      );
      const testAlbum = Album(
        id: 10,
        title: 'Header Nav Album',
        year: 2024,
        listened: false,
        hasCover: false,
        coverUrl: '',
        downloadUrl: '/albums/10/download',
        artistName: 'Test Artist',
        artistId: 2,
        tracks: [testTrack],
      );
      final fakeAudioService = _FakeAudioPlayerService([testTrack]);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            storageServiceProvider.overrideWithValue(storageService),
            audioPlayerServiceProvider.overrideWithValue(fakeAudioService),
            currentAlbumProvider.overrideWith(
              (ref) => CurrentAlbumNotifier()..setAlbum(testAlbum),
            ),
            allAlbumsProvider.overrideWith((ref) => Future.value([testAlbum])),
            albumDetailProvider(10)
                .overrideWith((ref) => Future.value(testAlbum)),
            artistsProvider.overrideWith((ref) => Future.value([])),
            serverStatusProvider.overrideWith((ref) => Future.value(true)),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme(),
            darkTheme: AppTheme.darkTheme(),
            home: const MainShellScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      await tester.tap(
        find.descendant(
          of: find.byType(MiniPlayerDock),
          matching: find.text('Header Nav Track'),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(PlayerScreen), findsOneWidget);

      await tester.tap(
        find.descendant(
          of: find.descendant(
            of: find.byType(PlayerScreen),
            matching: find.byType(AppBar),
          ),
          matching: find.text('Header Nav Album'),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(PlayerScreen), findsNothing);
      expect(find.byType(AlbumDetailScreen), findsOneWidget);
      expect(find.byType(MiniPlayerDock), findsOneWidget);
    },
  );
}
