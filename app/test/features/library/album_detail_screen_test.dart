import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoardlib/core/constants/app_constants.dart';
import 'package:hoardlib/core/network/api_client.dart';
import 'package:hoardlib/core/storage/storage_service.dart';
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

import 'dart:typed_data';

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

      expect(find.text('Mark as Listened'), findsOneWidget);
      expect(find.byIcon(Icons.cloud_upload_outlined), findsNothing);

      await tester.tap(find.text('Mark as Listened'));
      await tester.pumpAndSettle();

      expect(find.text('Listened'), findsOneWidget);
      expect(find.byIcon(Icons.cloud_upload_outlined), findsOneWidget);
      expect(PendingListenedStore(storageService).load(), {testAlbum.id: true});

      // Unmount ProviderScope so any periodic retry timer is disposed cleanly.
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
