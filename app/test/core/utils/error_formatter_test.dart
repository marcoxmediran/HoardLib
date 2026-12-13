import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoardlib/core/utils/error_formatter.dart';

void main() {
  final requestOptions = RequestOptions(path: '/api/artists/1');

  DioException makeDioError({
    required DioExceptionType type,
    int? statusCode,
    Object? error,
  }) {
    return DioException(
      requestOptions: requestOptions,
      type: type,
      error: error,
      response: statusCode != null
          ? Response<dynamic>(
              requestOptions: requestOptions,
              statusCode: statusCode,
            )
          : null,
    );
  }

  group('AppErrorFormatter', () {
    test('detects 404 Not Found responses', () {
      final notFound = makeDioError(
        type: DioExceptionType.badResponse,
        statusCode: 404,
      );
      final serverError = makeDioError(
        type: DioExceptionType.badResponse,
        statusCode: 500,
      );

      expect(AppErrorFormatter.isNotFound(notFound), isTrue);
      expect(AppErrorFormatter.isNotFound(serverError), isFalse);
      expect(AppErrorFormatter.isNotFound(Exception('other')), isFalse);
    });

    test('detects network and timeout errors', () {
      expect(
        AppErrorFormatter.isNetworkError(
          makeDioError(type: DioExceptionType.connectionError),
        ),
        isTrue,
      );
      expect(
        AppErrorFormatter.isNetworkError(
          makeDioError(type: DioExceptionType.receiveTimeout),
        ),
        isTrue,
      );
      expect(
        AppErrorFormatter.isNetworkError(
          makeDioError(
            type: DioExceptionType.unknown,
            error: const SocketException('Connection refused'),
          ),
        ),
        isTrue,
      );
      expect(
        AppErrorFormatter.isNetworkError(const SocketException('Offline')),
        isTrue,
      );
      expect(
        AppErrorFormatter.isNetworkError(
          makeDioError(type: DioExceptionType.badResponse, statusCode: 404),
        ),
        isFalse,
      );
    });

    test(
      'formats DioException and generic errors cleanly without stack dumps',
      () {
        expect(
          AppErrorFormatter.format(
            makeDioError(type: DioExceptionType.badResponse, statusCode: 404),
          ),
          'The requested item was not found on the server.',
        );
        expect(
          AppErrorFormatter.format(
            makeDioError(type: DioExceptionType.badResponse, statusCode: 503),
          ),
          'Server error (HTTP 503). Please try again later.',
        );
        expect(
          AppErrorFormatter.format(
            makeDioError(type: DioExceptionType.connectionTimeout),
          ),
          'Connection timed out. Check your network and server URL.',
        );
        expect(
          AppErrorFormatter.format(
            makeDioError(type: DioExceptionType.receiveTimeout),
          ),
          'Server took too long to respond.',
        );
        expect(
          AppErrorFormatter.format(
            Exception('raw internal detail'),
            fallback: 'Custom fallback.',
          ),
          'Custom fallback.',
        );
      },
    );
  });
}
