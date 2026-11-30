import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoardlib/core/storage/storage_service.dart';
import 'package:hoardlib/features/downloads/presentation/widgets/downloaded_album_tile.dart';
import 'package:hoardlib/features/library/models/album.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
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
    isDownloaded: true,
  );

  testWidgets('Album card hides delete button in grid mode', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final storageService = StorageService(prefs);
    var deleteCalled = false;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [storageServiceProvider.overrideWithValue(storageService)],
        child: MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 180,
              height: 240,
              child: DownloadedAlbumTile(
                album: testAlbum,
                showAlbumArt: true,
                onDeleteRequested: () => deleteCalled = true,
              ),
            ),
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.delete_outline_rounded), findsNothing);
    expect(find.byIcon(Icons.play_arrow_rounded), findsOneWidget);
    expect(deleteCalled, isFalse);
  });

  testWidgets('Compact list shows overflow menu with Remove from Device', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final storageService = StorageService(prefs);
    var deleteCalled = false;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [storageServiceProvider.overrideWithValue(storageService)],
        child: MaterialApp(
          home: Scaffold(
            body: DownloadedAlbumTile(
              album: testAlbum,
              showAlbumArt: false,
              onDeleteRequested: () => deleteCalled = true,
            ),
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.more_vert_rounded), findsOneWidget);
    await tester.tap(find.byIcon(Icons.more_vert_rounded));
    await tester.pumpAndSettle();

    expect(find.text('Remove from Device'), findsOneWidget);
    await tester.tap(find.text('Remove from Device'));
    await tester.pumpAndSettle();

    expect(deleteCalled, isTrue);
  });
}
