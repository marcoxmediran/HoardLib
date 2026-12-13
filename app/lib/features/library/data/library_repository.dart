import 'package:hoardlib/core/network/api_client.dart';
import 'package:hoardlib/features/library/models/album.dart';
import 'package:hoardlib/features/library/models/artist.dart';
import 'package:hoardlib/features/library/models/scan_summary.dart';

/// Repository responsible for fetching and mutating music library data via [ApiClient].
class LibraryRepository(final ApiClient _apiClient) {
  /// Generous timeout for full server-side library scans on large collections.
  static const Duration scanReceiveTimeout = Duration(minutes: 5);

  /// Fetches all artists in the library.
  Future<List<Artist>> getArtists() async {
    final response = await _apiClient.get('/api/artists');
    if (response.statusCode == 200 && response.data is List) {
      return (response.data as List<dynamic>)
          .map((item) => Artist.fromJson(item as Map<String, dynamic>))
          .toList();
    }
    return [];
  }

  /// Fetches a single artist and their discography by [id].
  Future<Artist> getArtist(int id) async {
    final response = await _apiClient.get('/api/artists/$id');
    return Artist.fromJson(response.data as Map<String, dynamic>);
  }

  /// Fetches albums, optionally filtered by [listened] status.
  Future<List<Album>> getAlbums({bool? listened}) async {
    final queryParams = <String, dynamic>{'listened': ?listened};

    final response = await _apiClient.get(
      '/api/albums',
      queryParameters: queryParams,
    );

    if (response.statusCode == 200 && response.data is List) {
      return (response.data as List<dynamic>)
          .map((item) => Album.fromJson(item as Map<String, dynamic>))
          .toList();
    }
    return [];
  }

  /// Fetches a single album with its tracks by [id].
  Future<Album> getAlbum(int id) async {
    final response = await _apiClient.get('/api/albums/$id');
    return Album.fromJson(response.data as Map<String, dynamic>);
  }

  /// Toggles or explicitly sets an album's [listened] status.
  Future<Album> toggleAlbumListened(int id, {bool? listened}) async {
    final data = listened != null
        ? <String, dynamic>{'listened': listened}
        : null;
    final response = await _apiClient.patch(
      '/api/albums/$id/listened',
      data: data,
    );
    return Album.fromJson(response.data as Map<String, dynamic>);
  }

  /// Triggers a full server-side library scan.
  Future<ScanSummary> triggerScan() async {
    final response = await _apiClient.post(
      '/api/library/scan',
      receiveTimeout: scanReceiveTimeout,
    );
    return ScanSummary.fromJson(response.data as Map<String, dynamic>);
  }
}
