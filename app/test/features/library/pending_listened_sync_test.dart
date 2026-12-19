import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoardlib/core/constants/app_constants.dart';
import 'package:hoardlib/core/network/api_client.dart';
import 'package:hoardlib/core/storage/storage_service.dart';
import 'package:hoardlib/features/downloads/providers/downloads_providers.dart';
import 'package:hoardlib/features/library/models/album.dart';
import 'package:hoardlib/features/library/providers/library_providers.dart';
import 'package:hoardlib/features/settings/providers/settings_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

typedef _FetchHandler = Future<ResponseBody> Function(RequestOptions options);

class _MockHttpAdapter implements HttpClientAdapter {
  _MockHttpAdapter(this.handler);

  _FetchHandler handler;
  final List<RequestOptions> requests = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) {
    requests.add(options);
    return handler(options);
  }

  @override
  void close({bool force = false}) {}
}

Album _makeAlbum({
  required int id,
  bool listened = false,
  int artistId = 7,
  bool isDownloaded = true,
}) {
  return Album(
    id: id,
    title: 'Album $id',
    year: 2024,
    listened: listened,
    hasCover: false,
    coverUrl: '',
    downloadUrl: '/albums/$id/download',
    artistName: 'Artist $artistId',
    artistId: artistId,
    isDownloaded: isDownloaded,
  );
}

ResponseBody _jsonResponse(Map<String, dynamic> body, [int statusCode = 200]) {
  return ResponseBody.fromString(
    jsonEncode(body),
    statusCode,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );
}

void main() {
  Future<StorageService> createStorage({
    List<Album> downloadedAlbums = const [],
    Map<int, bool> pendingChanges = const {},
  }) async {
    SharedPreferences.setMockInitialValues({
      if (downloadedAlbums.isNotEmpty)
        AppConstants.keyDownloadedAlbums: jsonEncode(
          downloadedAlbums.map((a) => a.toJson()).toList(),
        ),
      if (pendingChanges.isNotEmpty)
        AppConstants.keyPendingListenedChanges: jsonEncode({
          for (final entry in pendingChanges.entries)
            '${entry.key}': entry.value,
        }),
    });
    final prefs = await SharedPreferences.getInstance();
    return StorageService(prefs);
  }

  ProviderContainer createContainer({
    required StorageService storage,
    required _MockHttpAdapter adapter,
  }) {
    final apiClient = ApiClient(
      baseUrl: 'http://localhost:8080',
      httpClientAdapter: adapter,
    );
    return ProviderContainer(
      overrides: [
        storageServiceProvider.overrideWithValue(storage),
        apiClientProvider.overrideWithValue(apiClient),
      ],
    );
  }

  test('toggling while offline stages target state, persists it, and updates downloaded album metadata', () async {
    final album = _makeAlbum(id: 42, listened: false);
    final storage = await createStorage(downloadedAlbums: [album]);
    final adapter = _MockHttpAdapter(
      (options) => Future.error(
        DioException(
          requestOptions: options,
          type: DioExceptionType.connectionError,
        ),
      ),
    );
    final container = createContainer(storage: storage, adapter: adapter);
    addTearDown(container.dispose);

    final result = await container
        .read(libraryNotifierProvider.notifier)
        .toggleListened(42, currentListened: false);

    expect(result, isNull);
    expect(container.read(pendingListenedChangesProvider), {42: true});
    expect(container.read(pendingListenedStoreProvider).load(), {42: true});
    expect(container.read(downloadedAlbumsProvider).single.listened, isTrue);
    expect(adapter.requests.single.data, {'listened': true});
  });

  test(
    'toggling twice while offline collapses to the final desired state',
    () async {
      final album = _makeAlbum(id: 42, listened: false);
      final storage = await createStorage(downloadedAlbums: [album]);
      final adapter = _MockHttpAdapter(
        (options) => Future.error(
          DioException(
            requestOptions: options,
            type: DioExceptionType.connectionError,
          ),
        ),
      );
      final container = createContainer(storage: storage, adapter: adapter);
      addTearDown(container.dispose);

      final notifier = container.read(libraryNotifierProvider.notifier);
      await notifier.toggleListened(42, currentListened: false);
      await notifier.toggleListened(42, currentListened: true);

      expect(container.read(pendingListenedChangesProvider), {42: false});
      expect(container.read(pendingListenedStoreProvider).load(), {42: false});
      expect(container.read(downloadedAlbumsProvider).single.listened, isFalse);
    },
  );

  test('syncPendingChanges sends explicit PATCH, clears pending map, and updates downloaded metadata', () async {
    final album1 = _makeAlbum(id: 1, listened: false, artistId: 10);
    final album2 = _makeAlbum(id: 2, listened: true, artistId: 20);
    final storage = await createStorage(
      downloadedAlbums: [album1, album2],
      pendingChanges: {1: true, 2: false},
    );
    final adapter = _MockHttpAdapter((options) async {
      final match = RegExp(r'/api/albums/(\d+)/listened')
          .firstMatch(options.path);
      final id = int.parse(match!.group(1)!);
      final body = options.data as Map<String, dynamic>;
      final listened = body['listened'] as bool;
      return _jsonResponse(
        _makeAlbum(
          id: id,
          listened: listened,
          artistId: id == 1 ? 10 : 20,
        ).toJson(),
      );
    });
    final container = createContainer(storage: storage, adapter: adapter);
    addTearDown(container.dispose);

    final synced = await container
        .read(pendingListenedChangesProvider.notifier)
        .syncPendingChanges();

    expect(synced, 2);
    expect(container.read(pendingListenedChangesProvider), isEmpty);
    expect(container.read(pendingListenedStoreProvider).load(), isEmpty);

    final downloaded = container.read(downloadedAlbumsProvider);
    expect(downloaded.firstWhere((a) => a.id == 1).listened, isTrue);
    expect(downloaded.firstWhere((a) => a.id == 2).listened, isFalse);

    expect(adapter.requests, hasLength(2));
    expect(adapter.requests[0].method, 'PATCH');
    expect(adapter.requests[0].path, '/api/albums/1/listened');
    expect(adapter.requests[0].data, {'listened': true});
    expect(adapter.requests[1].path, '/api/albums/2/listened');
    expect(adapter.requests[1].data, {'listened': false});
  });

  test(
    'network error during sync stops early and keeps remaining staged entries',
    () async {
      final storage = await createStorage(pendingChanges: {1: true, 2: false});
      final adapter = _MockHttpAdapter(
        (options) => Future.error(
          DioException(
            requestOptions: options,
            type: DioExceptionType.connectionError,
          ),
        ),
      );
      final container = createContainer(storage: storage, adapter: adapter);
      addTearDown(container.dispose);

      final synced = await container
          .read(pendingListenedChangesProvider.notifier)
          .syncPendingChanges();

      expect(synced, 0);
      expect(adapter.requests, hasLength(1));
      expect(container.read(pendingListenedChangesProvider), {
        1: true,
        2: false,
      });
    },
  );

  test('HTTP 404 during sync drops stale entry and continues syncing remaining albums', () async {
    final storage = await createStorage(pendingChanges: {1: true, 2: false});
    final adapter = _MockHttpAdapter((options) async {
      if (options.path == '/api/albums/1/listened') {
        throw DioException(
          requestOptions: options,
          type: DioExceptionType.badResponse,
          response: Response<dynamic>(requestOptions: options, statusCode: 404),
        );
      }
      return _jsonResponse(_makeAlbum(id: 2, listened: false).toJson());
    });
    final container = createContainer(storage: storage, adapter: adapter);
    addTearDown(container.dispose);

    final synced = await container
        .read(pendingListenedChangesProvider.notifier)
        .syncPendingChanges();

    expect(synced, 1);
    expect(container.read(pendingListenedChangesProvider), isEmpty);
    expect(adapter.requests, hasLength(2));
  });

  test('concurrent re-toggle while a PATCH is in flight is preserved rather than cleared', () async {
    final storage = await createStorage(pendingChanges: {1: true});
    final requestStarted = Completer<void>();
    final completer = Completer<ResponseBody>();
    final adapter = _MockHttpAdapter((options) {
      if (options.path == '/api/albums/1/listened') {
        if (!requestStarted.isCompleted) {
          requestStarted.complete();
        }
        return completer.future;
      }
      return Future.value(_jsonResponse(_makeAlbum(id: 1).toJson()));
    });
    final container = createContainer(storage: storage, adapter: adapter);
    addTearDown(container.dispose);

    final syncFuture = container
        .read(pendingListenedChangesProvider.notifier)
        .syncPendingChanges();

    // Wait until the PATCH request has actually reached the adapter.
    await requestStarted.future;
    expect(adapter.requests, hasLength(1));

    // User changes mind while sync PATCH (listened: true) is still in flight.
    await container
        .read(pendingListenedChangesProvider.notifier)
        .stageChange(1, false);

    // In-flight PATCH returns success for listened: true.
    completer.complete(
      _jsonResponse(_makeAlbum(id: 1, listened: true).toJson()),
    );
    await syncFuture;

    // Newer staged value (false) must NOT be cleared.
    expect(container.read(pendingListenedChangesProvider), {1: false});
    expect(container.read(pendingListenedStoreProvider).load(), {1: false});
  });
}
