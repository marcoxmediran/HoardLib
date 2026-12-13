import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoardlib/core/network/api_client.dart';

class _RecordingAdapter implements HttpClientAdapter {
  RequestOptions? lastOptions;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    lastOptions = options;
    return ResponseBody.fromString(
      jsonEncode(<String, dynamic>{}),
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
  test('uses 15s connectTimeout and 60s default receiveTimeout', () async {
    final adapter = _RecordingAdapter();
    final client = ApiClient(
      baseUrl: 'http://localhost:8080',
      httpClientAdapter: adapter,
    );

    await client.get('/api/albums');

    expect(adapter.lastOptions?.connectTimeout, const Duration(seconds: 15));
    expect(adapter.lastOptions?.receiveTimeout, const Duration(seconds: 60));
  });

  test('supports per-request receiveTimeout override', () async {
    final adapter = _RecordingAdapter();
    final client = ApiClient(
      baseUrl: 'http://localhost:8080',
      httpClientAdapter: adapter,
    );

    await client.post(
      '/api/library/scan',
      receiveTimeout: const Duration(minutes: 5),
    );

    expect(adapter.lastOptions?.receiveTimeout, const Duration(minutes: 5));
  });

  test('checkConnection keeps fast 3s timeouts', () async {
    final adapter = _RecordingAdapter();
    final client = ApiClient(
      baseUrl: 'http://localhost:8080',
      httpClientAdapter: adapter,
    );

    final ok = await client.checkConnection();

    expect(ok, isTrue);
    expect(adapter.lastOptions?.sendTimeout, const Duration(seconds: 3));
    expect(adapter.lastOptions?.receiveTimeout, const Duration(seconds: 3));
  });
}
