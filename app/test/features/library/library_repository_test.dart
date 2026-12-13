import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoardlib/core/network/api_client.dart';
import 'package:hoardlib/features/library/data/library_repository.dart';

class _ScanRecordingAdapter implements HttpClientAdapter {
  RequestOptions? lastOptions;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    lastOptions = options;
    return ResponseBody.fromString(
      jsonEncode({
        'artistsScanned': 10,
        'albumsScanned': 50,
        'tracksScanned': 500,
        'durationMs': 24000,
      }),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  test('triggerScan uses extended 5-minute receiveTimeout', () async {
    final adapter = _ScanRecordingAdapter();
    final apiClient = ApiClient(
      baseUrl: 'http://localhost:8080',
      httpClientAdapter: adapter,
    );
    final repository = LibraryRepository(apiClient);

    final summary = await repository.triggerScan();

    expect(adapter.lastOptions?.path, '/api/library/scan');
    expect(
      adapter.lastOptions?.receiveTimeout,
      LibraryRepository.scanReceiveTimeout,
    );
    expect(summary.albumsScanned, 50);
    expect(summary.durationMs, 24000);
  });
}
