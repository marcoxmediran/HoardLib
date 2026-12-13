import 'package:dio/dio.dart';

/// HTTP transport client for communicating with the HoardLib server.
class ApiClient {
  ApiClient({required this.baseUrl, HttpClientAdapter? httpClientAdapter})
    : _dio = Dio(
        BaseOptions(
          baseUrl: baseUrl,
          connectTimeout: defaultConnectTimeout,
          receiveTimeout: defaultReceiveTimeout,
          headers: const {'Accept': 'application/json'},
        ),
      ) {
    if (httpClientAdapter != null) {
      _dio.httpClientAdapter = httpClientAdapter;
    }
  }

  static const Duration defaultConnectTimeout = Duration(seconds: 15);
  static const Duration defaultReceiveTimeout = Duration(seconds: 60);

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

  Options? _timeoutOptions(Duration? receiveTimeout) =>
      receiveTimeout != null ? Options(receiveTimeout: receiveTimeout) : null;

  /// Performs a GET request to [path] with optional [queryParameters] and [receiveTimeout].
  Future<Response<dynamic>> get(
    String path, {
    Map<String, dynamic>? queryParameters,
    Duration? receiveTimeout,
  }) => _dio.get<dynamic>(
    path,
    queryParameters: queryParameters,
    options: _timeoutOptions(receiveTimeout),
  );

  /// Performs a POST request to [path] with optional [data] and [receiveTimeout].
  Future<Response<dynamic>> post(
    String path, {
    Object? data,
    Duration? receiveTimeout,
  }) => _dio.post<dynamic>(
    path,
    data: data,
    options: _timeoutOptions(receiveTimeout),
  );

  /// Performs a PATCH request to [path] with optional [data] and [receiveTimeout].
  Future<Response<dynamic>> patch(
    String path, {
    Object? data,
    Duration? receiveTimeout,
  }) => _dio.patch<dynamic>(
    path,
    data: data,
    options: _timeoutOptions(receiveTimeout),
  );
}
