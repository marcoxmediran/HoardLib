import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoardlib/core/storage/storage_service.dart';
import 'package:hoardlib/features/library/models/album.dart';
import 'package:hoardlib/features/library/models/track.dart';
import 'package:hoardlib/features/player/presentation/screens/player_screen.dart';
import 'package:hoardlib/features/player/providers/audio_providers.dart';
import 'package:hoardlib/features/player/services/audio_player_service.dart';
import 'package:just_audio/just_audio.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeAudioPlayerService implements AudioPlayerService {
  _FakeAudioPlayerService(this._playlist);

  final List<Track> _playlist;

  @override
  List<Track> get currentPlaylist => _playlist;

  @override
  Stream<PlayerState> get playerStateStream =>
      Stream.value(PlayerState(false, ProcessingState.ready));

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
          ],
          child: const MaterialApp(home: PlayerScreen()),
        ),
      );

      await tester.pumpAndSettle();

      // Listened toggle is removed from PlayerScreen.
      expect(find.byIcon(Icons.check_circle_rounded), findsNothing);
      expect(find.byIcon(Icons.radio_button_unchecked_rounded), findsNothing);

      // Queue button is in the lower thumb zone (not inside the AppBar).
      final queueFinder = find.text('Queue (1)');
      expect(queueFinder, findsOneWidget);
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

      expect(find.text('Playing Queue (1 tracks)'), findsOneWidget);
      expect(find.byIcon(Icons.graphic_eq_rounded), findsNothing);
      expect(find.text('1'), findsOneWidget);
      final currentTile = tester.widget<ListTile>(find.byType(ListTile).first);
      expect(currentTile.selected, isTrue);

      // Swiping down on the queue header closes it, and swiping up on Queue opens it.
      await tester.fling(
        find.text('Playing Queue (1 tracks)'),
        const Offset(0, 250),
        800,
      );
      await tester.pumpAndSettle();

      expect(find.text('Playing Queue (1 tracks)'), findsNothing);

      await tester.fling(queueFinder, const Offset(0, -250), 800);
      await tester.pumpAndSettle();

      expect(find.text('Playing Queue (1 tracks)'), findsOneWidget);

      // Swiping down on the list while at the top also dismisses the queue.
      await tester.fling(find.byType(ListView), const Offset(0, 250), 800);
      await tester.pumpAndSettle();

      expect(find.text('Playing Queue (1 tracks)'), findsNothing);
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
}
