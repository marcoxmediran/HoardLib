import 'dart:io';

import 'package:dio/dio.dart';

/// Translates transport and HTTP errors into concise, user-friendly messages.
class AppErrorFormatter {
  /// Returns `true` when [error] is an HTTP 404 Not Found response.
  static bool isNotFound(Object? error) =>
      error is DioException &&
      error.type == DioExceptionType.badResponse &&
      error.response?.statusCode == 404;

  /// Returns `true` when [error] indicates the server could not be reached.
  static bool isNetworkError(Object? error) {
    if (error is SocketException) return true;
    if (error is! DioException) return false;
    return switch (error.type) {
      DioExceptionType.connectionError ||
      DioExceptionType.connectionTimeout ||
      DioExceptionType.receiveTimeout ||
      DioExceptionType.sendTimeout => true,
      DioExceptionType.unknown => error.error is SocketException,
      _ => false,
    };
  }

  /// Formats [error] into a concise message suitable for display in the UI.
  static String format(
    Object? error, {
    String fallback = 'Something went wrong. Please try again.',
  }) {
    if (error is SocketException) {
      return 'Cannot reach HoardLib Server. Check your network and server URL.';
    }
    if (error is! DioException) {
      return fallback;
    }

    return switch (error.type) {
      DioExceptionType.connectionTimeout =>
        'Connection timed out. Check your network and server URL.',
      DioExceptionType.receiveTimeout => 'Server took too long to respond.',
      DioExceptionType.sendTimeout => 'Request timed out while sending data.',
      DioExceptionType.transformTimeout =>
        'Request timed out while processing the response.',
      DioExceptionType.connectionError =>
        'Cannot reach HoardLib Server. Check your network and server URL.',
      DioExceptionType.cancel => 'Request was cancelled.',
      DioExceptionType.badCertificate =>
        'Could not verify the server SSL certificate.',
      DioExceptionType.badResponse => switch (error.response?.statusCode) {
        404 => 'The requested item was not found on the server.',
        final int code when code >= 500 =>
          'Server error (HTTP $code). Please try again later.',
        final int code => 'Server returned an error (HTTP $code).',
        null => fallback,
      },
      DioExceptionType.unknown =>
        error.error is SocketException
            ? 'Cannot reach HoardLib Server. Check your network and server URL.'
            : fallback,
    };
  }
}
