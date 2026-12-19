import 'dart:async';
import 'dart:collection';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:hoardlib/core/constants/app_constants.dart';
import 'package:hoardlib/core/storage/storage_service.dart';

class _CachedArtistImage {
  const _CachedArtistImage({required this.url, required this.updatedAtMs});

  final String? url;
  final int updatedAtMs;

  Map<String, dynamic> toJson() => {'url': url, 'updatedAt': updatedAtMs};

  static _CachedArtistImage? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final url = raw['url'];
    final updatedAt = raw['updatedAt'];
    if (url != null && url is! String) return null;
    if (updatedAt is! num) return null;
    return _CachedArtistImage(
      url: url as String?,
      updatedAtMs: updatedAt.toInt(),
    );
  }
}

/// Resolves and persistently caches artist profile photos via Deezer's public API.
class ArtistImageService {
  ArtistImageService(
    this._storage, {
    Dio? dio,
    DateTime Function()? now,
    this.maxConcurrentRequests = 4,
  }) : _dio =
           dio ??
           Dio(
             BaseOptions(
               connectTimeout: const Duration(seconds: 5),
               receiveTimeout: const Duration(seconds: 8),
               headers: const {'Accept': 'application/json'},
             ),
           ),
       _now = now ?? DateTime.now {
    _hydrateCache();
  }

  static const Duration positiveTtl = Duration(days: 30);
  static const Duration negativeTtl = Duration(days: 7);
  static const int maxCacheEntries = 500;
  static const String deezerSearchUrl = 'https://api.deezer.com/search/artist';

  static final RegExp _whitespacePattern = RegExp(r'\s+');
  static final RegExp _leadingThePattern = RegExp(r'^the\s+');
  static final RegExp _punctuationPattern = RegExp(
    r'[^\p{L}\p{N}\s]',
    unicode: true,
  );

  final StorageService _storage;
  final Dio _dio;
  final DateTime Function() _now;
  final int maxConcurrentRequests;

  final Map<String, _CachedArtistImage> _cache = {};
  final Map<String, Future<String?>> _inFlight = {};
  final Queue<Completer<void>> _waiters = Queue<Completer<void>>();
  int _activeRequests = 0;

  void _hydrateCache() {
    final raw = _storage.getString(AppConstants.keyArtistImageCache);
    if (raw == null || raw.isEmpty) return;

    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return;
      for (final entry in decoded.entries) {
        final key = entry.key;
        if (key is! String) continue;
        final parsed = _CachedArtistImage.fromJson(entry.value);
        if (parsed != null) {
          _cache[key] = parsed;
        }
      }
    } catch (_) {
      // Ignore corrupt cache payloads and rebuild cleanly.
    }
  }

  Future<void> _persistCache() async {
    if (_cache.length > maxCacheEntries) {
      final sortedEntries = _cache.entries.toList()
        ..sort((a, b) => a.value.updatedAtMs.compareTo(b.value.updatedAtMs));
      final overflow = _cache.length - maxCacheEntries;
      for (var i = 0; i < overflow; i++) {
        _cache.remove(sortedEntries[i].key);
      }
    }

    final encoded = jsonEncode({
      for (final entry in _cache.entries) entry.key: entry.value.toJson(),
    });
    await _storage.setString(AppConstants.keyArtistImageCache, encoded);
  }

  /// Normalizes an artist name for cache lookup and primary exact matching.
  static String normalizeKey(String name) =>
      name.trim().toLowerCase().replaceAll(_whitespacePattern, ' ');

  static String _normalizeLoose(String name) {
    final primary = normalizeKey(name);
    final withoutThe = primary.replaceFirst(_leadingThePattern, '');
    return withoutThe
        .replaceAll(_punctuationPattern, ' ')
        .replaceAll(_whitespacePattern, ' ')
        .trim();
  }

  static bool _isValidImageUrl(String? url) {
    if (url == null) return false;
    final trimmed = url.trim();
    if (trimmed.isEmpty) return false;
    if (!trimmed.startsWith('http://') && !trimmed.startsWith('https://')) {
      return false;
    }
    // Deezer serves a blank grey silhouette at URLs containing /images/artist//.
    if (trimmed.contains('/images/artist//')) return false;
    return true;
  }

  static String? _extractBestCandidateUrl(Map<String, dynamic> candidate) {
    for (final field in const ['picture_xl', 'picture_big', 'picture_medium']) {
      final value = candidate[field];
      if (value is String && _isValidImageUrl(value)) {
        return value.trim();
      }
    }
    return null;
  }

  /// Selects the best non-placeholder artist image URL from Deezer search [items].
  @visibleForTesting
  static String? selectBestImageUrl(String queryName, List<dynamic> items) {
    final primaryQuery = normalizeKey(queryName);
    if (primaryQuery.isEmpty) return null;
    final looseQuery = _normalizeLoose(queryName);

    String? looseFallback;

    for (final item in items) {
      if (item is! Map) continue;
      final candidate = item.cast<String, dynamic>();
      final candidateName = candidate['name'];
      if (candidateName is! String) continue;

      final candidateUrl = _extractBestCandidateUrl(candidate);
      if (candidateUrl == null) continue;

      final primaryCandidate = normalizeKey(candidateName);
      if (primaryCandidate == primaryQuery) {
        return candidateUrl;
      }

      if (looseFallback == null &&
          looseQuery.isNotEmpty &&
          _normalizeLoose(candidateName) == looseQuery) {
        looseFallback = candidateUrl;
      }
    }

    return looseFallback;
  }

  bool _isFresh(_CachedArtistImage entry) {
    final ttl = entry.url != null ? positiveTtl : negativeTtl;
    final ageMs = _now().millisecondsSinceEpoch - entry.updatedAtMs;
    return ageMs >= 0 && ageMs < ttl.inMilliseconds;
  }

  /// Synchronously returns a fresh cached photo URL for [artistName], if available.
  String? getCachedUrl(String artistName) {
    final key = normalizeKey(artistName);
    if (key.isEmpty) return null;
    final entry = _cache[key];
    if (entry == null || entry.url == null) return null;
    return _isFresh(entry) ? entry.url : null;
  }

  /// Resolves the profile photo URL for [artistName], using cache before querying Deezer.
  Future<String?> getArtistImageUrl(String artistName) {
    final trimmed = artistName.trim();
    if (trimmed.isEmpty) return Future.value(null);

    final key = normalizeKey(trimmed);
    final cached = _cache[key];
    if (cached != null && _isFresh(cached)) {
      return Future.value(cached.url);
    }

    final existing = _inFlight[key];
    if (existing != null) return existing;

    final future = _fetchAndCache(key, trimmed);
    _inFlight[key] = future;
    future.whenComplete(() => _inFlight.remove(key));
    return future;
  }

  /// Evicts any cached entry for [artistName] and re-queries Deezer.
  Future<String?> refreshArtistImageUrl(String artistName) async {
    final key = normalizeKey(artistName);
    if (key.isEmpty) return null;
    _cache.remove(key);
    await _persistCache();
    return getArtistImageUrl(artistName);
  }

  Future<void> _acquireSlot() async {
    if (_activeRequests < maxConcurrentRequests) {
      _activeRequests++;
      return;
    }
    final completer = Completer<void>();
    _waiters.add(completer);
    await completer.future;
  }

  void _releaseSlot() {
    if (_waiters.isNotEmpty) {
      final next = _waiters.removeFirst();
      next.complete();
    } else if (_activeRequests > 0) {
      _activeRequests--;
    }
  }

  Future<String?> _fetchAndCache(String key, String queryName) async {
    await _acquireSlot();
    try {
      final response = await _dio.get<dynamic>(
        deezerSearchUrl,
        queryParameters: {'q': queryName, 'limit': 10},
      );

      final data = response.data;
      if (response.statusCode == 200 && data is Map && data['data'] is List) {
        final url = selectBestImageUrl(
          queryName,
          data['data'] as List<dynamic>,
        );
        _cache[key] = _CachedArtistImage(
          url: url,
          updatedAtMs: _now().millisecondsSinceEpoch,
        );
        await _persistCache();
        return url;
      }
      return null;
    } catch (_) {
      // Never persist transient network or server errors into the negative cache.
      return null;
    } finally {
      _releaseSlot();
    }
  }
}
