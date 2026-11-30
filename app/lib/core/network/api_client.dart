import 'package:dio/dio.dart';

/// HTTP transport client for communicating with the HoardLib server.
class ApiClient {
  ApiClient({required this.baseUrl})
    : _dio = Dio(
        BaseOptions(
          baseUrl: baseUrl,
          connectTimeout: const Duration(seconds: 8),
          receiveTimeout: const Duration(seconds: 15),
          headers: const {'Accept': 'application/json'},
        ),
      );

  final Dio _dio;
  String baseUrl;

  /// Updates the active server base URL, trimming any trailing slash.
  void updateBaseUrl(String newBaseUrl) {
    var sanitized = newBaseUrl.trim();
    if (sanitized.endsWith('/')) {
      sanitized = sanitized.substring(0, sanitized.length - 1);
    }
    baseUrl = sanitized;
    _dio.options.baseUrl = sanitized;
  }

  /// Resolves a relative API path against [baseUrl], or returns absolute URLs unchanged.
  String resolveUrl(String relativeOrAbsoluteUrl) {
    if (relativeOrAbsoluteUrl.startsWith('http://') ||
        relativeOrAbsoluteUrl.startsWith('https://')) {
      return relativeOrAbsoluteUrl;
    }
    final path = relativeOrAbsoluteUrl.startsWith('/')
        ? relativeOrAbsoluteUrl
        : '/$relativeOrAbsoluteUrl';
    return '$baseUrl$path';
  }

  /// Checks whether the HoardLib server is reachable.
  Future<bool> checkConnection() async {
    try {
      final response = await _dio.get<dynamic>(
        '/api/albums',
        queryParameters: const {'listened': false},
        options: Options(
          sendTimeout: const Duration(seconds: 3),
          receiveTimeout: const Duration(seconds: 3),
        ),
      );
      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  /// Performs a GET request to [path] with optional [queryParameters].
  Future<Response<dynamic>> get(
    String path, {
    Map<String, dynamic>? queryParameters,
  }) => _dio.get<dynamic>(path, queryParameters: queryParameters);

  /// Performs a POST request to [path] with optional [data].
  Future<Response<dynamic>> post(String path, {Object? data}) =>
      _dio.post<dynamic>(path, data: data);

  /// Performs a PATCH request to [path] with optional [data].
  Future<Response<dynamic>> patch(String path, {Object? data}) =>
      _dio.patch<dynamic>(path, data: data);
}
