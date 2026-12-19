import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoardlib/core/storage/storage_service.dart';
import 'package:hoardlib/features/library/services/artist_image_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

typedef _FetchHandler = Future<ResponseBody> Function(RequestOptions options);

class _FakeHttpAdapter implements HttpClientAdapter {
  _FakeHttpAdapter(this._handler);

  final _FetchHandler _handler;
  int callCount = 0;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) {
    callCount++;
    return _handler(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _jsonResponse(Object body, {int statusCode = 200}) {
  return ResponseBody.fromString(
    jsonEncode(body),
    statusCode,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );
}

void main() {
  Future<StorageService> createStorage() async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    return StorageService(prefs);
  }

  group('selectBestImageUrl', () {
    test('prefers exact normalized match over higher-ranked partial match', () {
      final items = [
        {
          'name': 'Daft Punk Tribute',
          'picture_xl': 'https://cdn.example.com/tribute.jpg',
        },
        {
          'name': 'Daft Punk',
          'picture_xl': 'https://cdn.example.com/daft-xl.jpg',
          'picture_big': 'https://cdn.example.com/daft-big.jpg',
        },
      ];

      expect(
        ArtistImageService.selectBestImageUrl('daft   punk', items),
        'https://cdn.example.com/daft-xl.jpg',
      );
    });

    test('falls back to matching without leading "The " or punctuation', () {
      final items = [
        {
          'name': 'The Beatles',
          'picture_big': 'https://cdn.example.com/beatles-big.jpg',
        },
        {'name': 'AC/DC', 'picture_xl': 'https://cdn.example.com/acdc-xl.jpg'},
      ];

      expect(
        ArtistImageService.selectBestImageUrl('Beatles', items),
        'https://cdn.example.com/beatles-big.jpg',
      );
      expect(
        ArtistImageService.selectBestImageUrl('AC DC', items),
        'https://cdn.example.com/acdc-xl.jpg',
      );
    });

    test('rejects Deezer placeholder silhouette URLs', () {
      final items = [
        {
          'name': 'Obscure Band',
          'picture_xl': 'https://e-cdns-images.dzcdn.net/images/artist//1000x1000-000000-80-0-0.jpg',
          'picture_big': 'https://e-cdns-images.dzcdn.net/images/artist//500x500-000000-80-0-0.jpg',
        },
      ];

      expect(
        ArtistImageService.selectBestImageUrl('Obscure Band', items),
        isNull,
      );
    });
  });

  group('caching and networking', () {
    test('caches positive results persistently for 30 days', () async {
      final storage = await createStorage();
      var currentTime = DateTime.utc(2026, 1, 1);
      final adapter = _FakeHttpAdapter(
        (_) async => _jsonResponse({
          'data': [
            {
              'name': 'Radiohead',
              'picture_xl': 'https://cdn.example.com/radiohead.jpg',
            },
          ],
        }),
      );
      final dio = Dio()..httpClientAdapter = adapter;
      final service = ArtistImageService(
        storage,
        dio: dio,
        now: () => currentTime,
      );

      final first = await service.getArtistImageUrl('Radiohead');
      expect(first, 'https://cdn.example.com/radiohead.jpg');
      expect(adapter.callCount, 1);
      expect(
        service.getCachedUrl('radiohead'),
        'https://cdn.example.com/radiohead.jpg',
      );

      // Fresh service instance hydrates from StorageService without refetching.
      currentTime = currentTime.add(const Duration(days: 29));
      final rehydrated = ArtistImageService(
        storage,
        dio: dio,
        now: () => currentTime,
      );
      expect(
        rehydrated.getCachedUrl('Radiohead'),
        'https://cdn.example.com/radiohead.jpg',
      );
      expect(await rehydrated.getArtistImageUrl('Radiohead'), first);
      expect(adapter.callCount, 1);

      // After 30 days, TTL expires and triggers a fresh lookup.
      currentTime = currentTime.add(const Duration(days: 2));
      expect(rehydrated.getCachedUrl('Radiohead'), isNull);
      expect(await rehydrated.getArtistImageUrl('Radiohead'), first);
      expect(adapter.callCount, 2);
    });

    test('negative-caches empty HTTP 200 responses for 7 days', () async {
      final storage = await createStorage();
      var currentTime = DateTime.utc(2026, 2, 1);
      final adapter = _FakeHttpAdapter(
        (_) async => _jsonResponse({'data': <dynamic>[]}),
      );
      final dio = Dio()..httpClientAdapter = adapter;
      final service = ArtistImageService(
        storage,
        dio: dio,
        now: () => currentTime,
      );

      expect(await service.getArtistImageUrl('Local Bedroom Artist'), isNull);
      expect(adapter.callCount, 1);

      currentTime = currentTime.add(const Duration(days: 6));
      expect(await service.getArtistImageUrl('Local Bedroom Artist'), isNull);
      expect(adapter.callCount, 1);

      currentTime = currentTime.add(const Duration(days: 2));
      expect(await service.getArtistImageUrl('Local Bedroom Artist'), isNull);
      expect(adapter.callCount, 2);
    });

    test('does not negative-cache transient network or 500 errors', () async {
      final storage = await createStorage();
      var shouldFail = true;
      final adapter = _FakeHttpAdapter((options) async {
        if (shouldFail) {
          throw DioException(
            requestOptions: options,
            type: DioExceptionType.connectionError,
          );
        }
        return _jsonResponse({
          'data': [
            {
              'name': 'Recovered Artist',
              'picture_xl': 'https://cdn.example.com/recovered.jpg',
            },
          ],
        });
      });
      final dio = Dio()..httpClientAdapter = adapter;
      final service = ArtistImageService(storage, dio: dio);

      expect(await service.getArtistImageUrl('Recovered Artist'), isNull);
      expect(adapter.callCount, 1);

      shouldFail = false;
      expect(
        await service.getArtistImageUrl('Recovered Artist'),
        'https://cdn.example.com/recovered.jpg',
      );
      expect(adapter.callCount, 2);
    });

    test(
      'deduplicates concurrent in-flight requests for the same artist',
      () async {
        final storage = await createStorage();
        final started = Completer<void>();
        final completer = Completer<ResponseBody>();
        final adapter = _FakeHttpAdapter((_) {
          if (!started.isCompleted) started.complete();
          return completer.future;
        });
        final dio = Dio()..httpClientAdapter = adapter;
        final service = ArtistImageService(storage, dio: dio);

        final f1 = service.getArtistImageUrl('Björk');
        final f2 = service.getArtistImageUrl('björk');

        await started.future;
        expect(adapter.callCount, 1);

        completer.complete(
          _jsonResponse({
            'data': [
              {
                'name': 'Björk',
                'picture_xl': 'https://cdn.example.com/bjork.jpg',
              },
            ],
          }),
        );

        final results = await Future.wait([f1, f2]);
        expect(results, [
          'https://cdn.example.com/bjork.jpg',
          'https://cdn.example.com/bjork.jpg',
        ]);
        expect(adapter.callCount, 1);
      },
    );

    test(
      'refreshArtistImageUrl evicts cache and fetches fresh result',
      () async {
        final storage = await createStorage();
        var version = 1;
        final adapter = _FakeHttpAdapter(
          (_) async => _jsonResponse({
            'data': [
              {
                'name': 'Sade',
                'picture_xl': 'https://cdn.example.com/sade-v$version.jpg',
              },
            ],
          }),
        );
        final dio = Dio()..httpClientAdapter = adapter;
        final service = ArtistImageService(storage, dio: dio);

        expect(
          await service.getArtistImageUrl('Sade'),
          'https://cdn.example.com/sade-v1.jpg',
        );
        expect(adapter.callCount, 1);

        version = 2;
        expect(
          await service.refreshArtistImageUrl('Sade'),
          'https://cdn.example.com/sade-v2.jpg',
        );
        expect(adapter.callCount, 2);
        expect(
          service.getCachedUrl('Sade'),
          'https://cdn.example.com/sade-v2.jpg',
        );
      },
    );
  });
}
