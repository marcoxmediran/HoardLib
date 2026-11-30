import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoardlib/core/storage/storage_service.dart';
import 'package:hoardlib/core/widgets/album_cover_image.dart';
import 'package:hoardlib/features/library/models/album.dart';
import 'package:hoardlib/features/library/models/track.dart';
import 'package:hoardlib/features/library/presentation/widgets/album_card.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const testTracks = [
    Track(
      id: 1,
      title: 'Track 1',
      trackNumber: 1,
      fileSizeBytes: 1000,
      extension: 'flac',
      streamUrl: '/tracks/1/stream',
    ),
    Track(
      id: 2,
      title: 'Track 2',
      trackNumber: 2,
      fileSizeBytes: 2000,
      extension: 'flac',
      streamUrl: '/tracks/2/stream',
    ),
  ];

  const testAlbum = Album(
    id: 1,
    title: 'Offline Album',
    year: 2024,
    listened: false,
    hasCover: false,
    coverUrl: '',
    downloadUrl: '/albums/1/download',
    artistName: 'Test Artist',
    artistId: 10,
    tracks: testTracks,
    isDownloaded: true,
  );

  testWidgets('AlbumCard grid mode shows artist, year, tracks and no delete', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final storageService = StorageService(prefs);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [storageServiceProvider.overrideWithValue(storageService)],
        child: const MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 180,
              height: 250,
              child: AlbumCard(
                album: testAlbum,
                showStatusBadges: false,
                showQuickPlayButton: true,
              ),
            ),
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('Offline Album'), findsOneWidget);
    expect(find.text('Test Artist • 2024'), findsOneWidget);
    expect(find.byIcon(Icons.delete_outline_rounded), findsNothing);
    expect(find.byIcon(Icons.play_arrow_rounded), findsOneWidget);
  });

  testWidgets('AlbumCard grid mode status badge shows icon without text', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final storageService = StorageService(prefs);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [storageServiceProvider.overrideWithValue(storageService)],
        child: const MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 180,
              height: 250,
              child: AlbumCard(album: testAlbum, showStatusBadges: true),
            ),
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.fiber_new), findsOneWidget);
    expect(find.text('Backlog'), findsNothing);
    expect(find.text('Listened'), findsNothing);
  });

  testWidgets(
    'AlbumCard compact offline mode shows cover art, subtitle, and delete menu',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final storageService = StorageService(prefs);
      var deleteCalled = false;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [storageServiceProvider.overrideWithValue(storageService)],
          child: MaterialApp(
            home: Scaffold(
              body: AlbumCard(
                album: testAlbum,
                compact: true,
                showStatusBadges: false,
                onDeleteRequested: () => deleteCalled = true,
              ),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.byType(AlbumCoverImage), findsOneWidget);
      expect(find.text('Offline Album'), findsOneWidget);
      expect(find.text('Test Artist • 2024'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.more_vert_rounded));
      await tester.pumpAndSettle();

      expect(find.text('Remove from Device'), findsOneWidget);
      await tester.tap(find.text('Remove from Device'));
      await tester.pumpAndSettle();

      expect(deleteCalled, isTrue);
    },
  );

  test('AlbumCard.formatSubtitle handles missing year', () {
    const singleTrackAlbum = Album(
      id: 2,
      title: 'Single',
      listened: true,
      hasCover: false,
      coverUrl: '',
      downloadUrl: '',
      artistName: 'Solo Artist',
      artistId: 1,
      tracks: [
        Track(
          id: 1,
          title: 'Only Track',
          fileSizeBytes: 500,
          extension: 'mp3',
          streamUrl: '/tracks/1/stream',
        ),
      ],
    );

    expect(AlbumCard.formatSubtitle(singleTrackAlbum), 'Solo Artist');
  });
}
