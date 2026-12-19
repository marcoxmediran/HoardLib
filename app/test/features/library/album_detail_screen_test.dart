import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoardlib/core/constants/app_constants.dart';
import 'package:hoardlib/core/network/api_client.dart';
import 'package:hoardlib/core/storage/storage_service.dart';
import 'package:hoardlib/features/downloads/models/download_item.dart';
import 'package:hoardlib/features/downloads/providers/downloads_providers.dart';
import 'package:hoardlib/features/downloads/services/download_service.dart';
import 'package:hoardlib/features/library/models/album.dart';
import 'package:hoardlib/features/library/models/track.dart';
import 'package:hoardlib/features/library/presentation/screens/album_detail_screen.dart';
import 'package:hoardlib/features/library/presentation/widgets/track_list_tile.dart';
import 'package:hoardlib/features/library/providers/library_providers.dart';
import 'package:hoardlib/features/library/services/pending_listened_store.dart';
import 'package:hoardlib/features/settings/providers/settings_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _OfflineHttpAdapter implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) {
    return Future.error(
      DioException(
        requestOptions: options,
        type: DioExceptionType.connectionError,
      ),
    );
  }

  @override
  void close({bool force = false}) {}
}

class _FakeDownloadService extends DownloadService {
  _FakeDownloadService(super.storage);

  int deleteCallCount = 0;

  @override
  Future<void> deleteDownloadedAlbum(int albumId) async {
    deleteCallCount++;
  }
}

void main() {
  const testAlbum = Album(
    id: 42,
    title: 'Downloaded Record',
    year: 2023,
    listened: false,
    hasCover: false,
    coverUrl: '',
    downloadUrl: '/albums/42/download',
    artistName: 'Offline Artist',
    artistId: 7,
    isDownloaded: true,
  );

  Future<StorageService> createStorageWithDownloadedAlbum() async {
    SharedPreferences.setMockInitialValues({
      AppConstants.keyDownloadedAlbums: jsonEncode([testAlbum.toJson()]),
    });
    final prefs = await SharedPreferences.getInstance();
    return StorageService(prefs);
  }

  testWidgets(
    'Tapping downloaded icon opens delete/cancel dialog and cancels safely',
    (WidgetTester tester) async {
      final storageService = await createStorageWithDownloadedAlbum();
      final fakeDownloadService = _FakeDownloadService(storageService);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            storageServiceProvider.overrideWithValue(storageService),
            downloadServiceProvider.overrideWithValue(fakeDownloadService),
            albumDetailProvider(testAlbum.id)
                .overrideWith((ref) => Future.value(testAlbum)),
          ],
          child: MaterialApp(
            home: AlbumDetailScreen(
              albumId: testAlbum.id,
              initialAlbum: testAlbum,
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.download_done_rounded));
      await tester.pumpAndSettle();

      expect(find.text('Delete Offline Album?'), findsOneWidget);
      expect(
        find.text('Remove "Downloaded Record" from local device storage?'),
        findsOneWidget,
      );
      expect(find.text('Cancel'), findsOneWidget);
      expect(find.text('Delete'), findsOneWidget);

      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      expect(find.text('Delete Offline Album?'), findsNothing);
      expect(fakeDownloadService.deleteCallCount, 0);
    },
  );

  testWidgets('Confirming delete dialog deletes the offline album', (
    WidgetTester tester,
  ) async {
    final storageService = await createStorageWithDownloadedAlbum();
    final fakeDownloadService = _FakeDownloadService(storageService);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          storageServiceProvider.overrideWithValue(storageService),
          downloadServiceProvider.overrideWithValue(fakeDownloadService),
          albumDetailProvider(testAlbum.id)
              .overrideWith((ref) => Future.value(testAlbum)),
        ],
        child: MaterialApp(
          home: AlbumDetailScreen(
            albumId: testAlbum.id,
            initialAlbum: testAlbum,
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.download_done_rounded));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();

    expect(find.text('Delete Offline Album?'), findsNothing);
    expect(fakeDownloadService.deleteCallCount, 1);
  });

  testWidgets(
    'Track downloaded checkmark stays visible after server album details load',
    (WidgetTester tester) async {
      const offlineTrack = Track(
        id: 101,
        title: 'Offline Track',
        trackNumber: 1,
        fileSizeBytes: 5000000,
        extension: 'flac',
        streamUrl: '/tracks/101/stream',
        localFilePath: '/tmp/offline_track.flac',
        artistName: 'Offline Artist',
      );
      const serverTrack = Track(
        id: 101,
        title: 'Offline Track',
        trackNumber: 1,
        fileSizeBytes: 5000000,
        extension: 'flac',
        streamUrl: '/tracks/101/stream',
        artistName: 'Offline Artist',
      );
      final offlineAlbum = testAlbum.copyWith(tracks: [offlineTrack]);
      final serverAlbum = testAlbum.copyWith(
        isDownloaded: false,
        tracks: [serverTrack],
      );

      SharedPreferences.setMockInitialValues({
        AppConstants.keyDownloadedAlbums: jsonEncode([offlineAlbum.toJson()]),
      });
      final prefs = await SharedPreferences.getInstance();
      final storageService = StorageService(prefs);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            storageServiceProvider.overrideWithValue(storageService),
            albumDetailProvider(offlineAlbum.id)
                .overrideWith((ref) => Future.value(serverAlbum)),
          ],
          child: MaterialApp(
            home: AlbumDetailScreen(
              albumId: offlineAlbum.id,
              initialAlbum: offlineAlbum,
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byType(TrackListTile),
          matching: find.byIcon(Icons.download_done_rounded),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets('shows friendly Album Not Found view on HTTP 404', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final storageService = StorageService(prefs);
    final requestOptions = RequestOptions(path: '/api/albums/999');

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          storageServiceProvider.overrideWithValue(storageService),
          albumDetailProvider(999).overrideWith(
            (ref) => Future.error(
              DioException(
                requestOptions: requestOptions,
                type: DioExceptionType.badResponse,
                response: Response<dynamic>(
                  requestOptions: requestOptions,
                  statusCode: 404,
                ),
              ),
            ),
          ),
        ],
        child: const MaterialApp(home: AlbumDetailScreen(albumId: 999)),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Album Not Found'), findsOneWidget);
    expect(
      find.text('This album is no longer in your HoardLib library.'),
      findsOneWidget,
    );
    expect(find.text('Go Back'), findsOneWidget);
    expect(find.textContaining('DioException'), findsNothing);
  });

  testWidgets('shows ServerUnreachableView on album network error', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final storageService = StorageService(prefs);
    final requestOptions = RequestOptions(path: '/api/albums/888');

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          storageServiceProvider.overrideWithValue(storageService),
          albumDetailProvider(888).overrideWith(
            (ref) => Future.error(
              DioException(
                requestOptions: requestOptions,
                type: DioExceptionType.connectionError,
              ),
            ),
          ),
        ],
        child: const MaterialApp(home: AlbumDetailScreen(albumId: 888)),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.cloud_off_rounded), findsOneWidget);
    expect(find.text('Cannot reach HoardLib Server'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
  });

  testWidgets(
    'tapping Mark as Listened on downloaded album while offline stages change with pending indicator',
    (WidgetTester tester) async {
      final storageService = await createStorageWithDownloadedAlbum();
      final offlineApiClient = ApiClient(
        baseUrl: 'http://localhost:8080',
        httpClientAdapter: _OfflineHttpAdapter(),
      );
      final requestOptions = RequestOptions(path: '/api/albums/42');

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            storageServiceProvider.overrideWithValue(storageService),
            apiClientProvider.overrideWithValue(offlineApiClient),
            albumDetailProvider(testAlbum.id).overrideWith(
              (ref) => Future.error(
                DioException(
                  requestOptions: requestOptions,
                  type: DioExceptionType.connectionError,
                ),
              ),
            ),
          ],
          child: MaterialApp(
            home: AlbumDetailScreen(
              albumId: testAlbum.id,
              initialAlbum: testAlbum,
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.byTooltip('Mark as Listened'), findsOneWidget);
      expect(find.byIcon(Icons.cloud_upload_outlined), findsNothing);

      await tester.tap(find.byTooltip('Mark as Listened'));
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);
      expect(find.byTooltip('Pending sync to server'), findsOneWidget);
      expect(find.byIcon(Icons.cloud_upload_outlined), findsOneWidget);
      expect(PendingListenedStore(storageService).load(), {testAlbum.id: true});

      // Unmount ProviderScope so any periodic retry timer is disposed cleanly.
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'uses default light and dark theme background with floating hero controls',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final storageService = StorageService(prefs);

      const track = Track(
        id: 1,
        title: 'Track One',
        trackNumber: 1,
        fileSizeBytes: 4096000,
        extension: 'flac',
        streamUrl: '/tracks/1/stream',
      );
      final albumWithTrack = testAlbum.copyWith(tracks: [track]);
      final lightTheme = ThemeData.light();
      final darkTheme = ThemeData.dark();

      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey('light'),
          overrides: [
            storageServiceProvider.overrideWithValue(storageService),
            albumDetailProvider(albumWithTrack.id)
                .overrideWith((ref) => Future.value(albumWithTrack)),
          ],
          child: MaterialApp(
            theme: lightTheme,
            home: AlbumDetailScreen(
              albumId: albumWithTrack.id,
              initialAlbum: albumWithTrack,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final lightScaffold = tester.widget<Scaffold>(find.byType(Scaffold));
      expect(lightScaffold.backgroundColor, lightTheme.scaffoldBackgroundColor);
      final playButton = tester.widget<FilledButton>(
        find.ancestor(
          of: find.text('Play'),
          matching: find.byType(FilledButton),
        ),
      );
      expect(playButton.style?.backgroundColor?.resolve({}), Colors.white);
      expect(
        playButton.style?.foregroundColor?.resolve({}),
        const Color(0xFF121214),
      );
      expect(find.text(albumWithTrack.title), findsOneWidget);
      expect(find.text(albumWithTrack.artistName), findsOneWidget);
      expect(
        tester.getSize(find.byKey(const ValueKey('album_detail_hero'))).height,
        greaterThanOrEqualTo(390),
      );

      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey('dark'),
          overrides: [
            storageServiceProvider.overrideWithValue(storageService),
            albumDetailProvider(albumWithTrack.id)
                .overrideWith((ref) => Future.value(albumWithTrack)),
          ],
          child: MaterialApp(
            theme: darkTheme,
            home: AlbumDetailScreen(
              albumId: albumWithTrack.id,
              initialAlbum: albumWithTrack,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final darkScaffold = tester.widget<Scaffold>(find.byType(Scaffold));
      expect(darkScaffold.backgroundColor, darkTheme.scaffoldBackgroundColor);
    },
  );

  testWidgets(
    'shows circular progress ring and status label while album is downloading',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final storageService = StorageService(prefs);
      final serverAlbum = testAlbum.copyWith(isDownloaded: false);

      final container = ProviderContainer(
        overrides: [
          storageServiceProvider.overrideWithValue(storageService),
          albumDetailProvider(serverAlbum.id)
              .overrideWith((ref) => Future.value(serverAlbum)),
        ],
      );
      addTearDown(container.dispose);

      container
          .read(activeDownloadsProvider.notifier)
          .updateProgress(
            DownloadItem(
              album: serverAlbum,
              status: DownloadStatus.downloading,
              progress: 0.42,
            ),
          );

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            home: AlbumDetailScreen(
              albumId: serverAlbum.id,
              initialAlbum: serverAlbum,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('42%'), findsOneWidget);
      expect(find.text('Downloading · 42%'), findsOneWidget);
    },
  );

  testWidgets('streamlined TrackListTile omits trailing play circle buttons', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final storageService = StorageService(prefs);

    const track = Track(
      id: 201,
      title: 'Clean Row Track',
      trackNumber: 1,
      fileSizeBytes: 3500000,
      extension: 'mp3',
      streamUrl: '/tracks/201/stream',
      artistName: 'Offline Artist',
    );
    final albumWithTrack = testAlbum.copyWith(tracks: [track]);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          storageServiceProvider.overrideWithValue(storageService),
          albumDetailProvider(albumWithTrack.id)
              .overrideWith((ref) => Future.value(albumWithTrack)),
        ],
        child: MaterialApp(
          home: AlbumDetailScreen(
            albumId: albumWithTrack.id,
            initialAlbum: albumWithTrack,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(TrackListTile), findsOneWidget);
    expect(find.text('Clean Row Track'), findsOneWidget);
    expect(find.byIcon(Icons.play_circle_fill_rounded), findsNothing);
    expect(find.byIcon(Icons.pause_circle_filled_rounded), findsNothing);
  });

  testWidgets(
    'unified hero scrolls smoothly without SliverAppBar and reveals pinned title',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final storageService = StorageService(prefs);

      final tracks = List.generate(
        16,
        (i) => Track(
          id: 300 + i,
          title: 'Track ${i + 1}',
          trackNumber: i + 1,
          fileSizeBytes: 4000000,
          extension: 'flac',
          streamUrl: '/tracks/${300 + i}/stream',
          artistName: 'Offline Artist',
        ),
      );
      final longAlbum = testAlbum.copyWith(tracks: tracks);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            storageServiceProvider.overrideWithValue(storageService),
            albumDetailProvider(longAlbum.id)
                .overrideWith((ref) => Future.value(longAlbum)),
          ],
          child: MaterialApp(
            home: AlbumDetailScreen(
              albumId: longAlbum.id,
              initialAlbum: longAlbum,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Unified hero avoids SliverAppBar parallax clipping.
      expect(find.byType(SliverAppBar), findsNothing);
      expect(find.text(longAlbum.title), findsOneWidget);
      expect(find.byIcon(Icons.arrow_back_rounded), findsOneWidget);

      // Scroll slightly: hero artwork and title scroll together without error.
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -100));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.arrow_back_rounded), findsOneWidget);

      // Scroll past the hero artwork: pinned header reveals the album title.
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -450));
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byType(Opacity),
          matching: find.text(longAlbum.title),
        ),
        findsOneWidget,
      );
      final pinnedOpacity = tester.widget<Opacity>(find.byType(Opacity));
      expect(pinnedOpacity.opacity, 1.0);
      expect(find.byIcon(Icons.arrow_back_rounded), findsOneWidget);
    },
  );
}
