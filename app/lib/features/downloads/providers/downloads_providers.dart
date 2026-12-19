import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hoardlib/core/storage/storage_service.dart';
import 'package:hoardlib/features/downloads/models/download_item.dart';
import 'package:hoardlib/features/downloads/services/download_service.dart';
import 'package:hoardlib/features/library/models/album.dart';
import 'package:hoardlib/features/settings/providers/settings_providers.dart';

/// Provides [DownloadService] backed by [storageServiceProvider].
final downloadServiceProvider = Provider<DownloadService>((ref) {
  final storage = ref.watch(storageServiceProvider);
  return DownloadService(storage);
});

/// Tracks active and failed downloads keyed by album ID.
class ActiveDownloadsNotifier extends StateNotifier<Map<int, DownloadItem>> {
  ActiveDownloadsNotifier() : super({});

  /// Updates or inserts the download state for [item].
  void updateProgress(DownloadItem item) {
    state = {...state, item.album.id: item};
  }

  /// Removes any active or failed download entry for [albumId].
  void removeDownload(int albumId) {
    final updated = Map<int, DownloadItem>.from(state)..remove(albumId);
    state = updated;
  }
}

/// Provider for [ActiveDownloadsNotifier].
final activeDownloadsProvider =
    StateNotifierProvider<ActiveDownloadsNotifier, Map<int, DownloadItem>>((
      ref,
    ) {
      return ActiveDownloadsNotifier();
    });

/// Manages the persisted list of offline-downloaded albums.
class DownloadedAlbumsNotifier extends StateNotifier<List<Album>> {
  DownloadedAlbumsNotifier(this._downloadService, this._ref) : super([]) {
    loadDownloadedAlbums();
  }

  final DownloadService _downloadService;
  final Ref _ref;

  /// Reloads the downloaded albums index from local storage.
  void loadDownloadedAlbums() {
    state = _downloadService.getDownloadedAlbums();
  }

  /// Starts downloading and extracting [album] for offline playback.
  Future<void> startDownload(Album album) async {
    final apiClient = _ref.read(apiClientProvider);
    final activeNotifier = _ref.read(activeDownloadsProvider.notifier);

    await _downloadService.downloadAndExtractAlbum(
      album: album,
      apiClient: apiClient,
      onProgress: (item) {
        activeNotifier.updateProgress(item);
        if (item.status == DownloadStatus.completed) {
          loadDownloadedAlbums();
          _ref.invalidate(storageUsageProvider);
        }
      },
    );
  }

  /// Deletes the offline copy of [albumId] and updates storage metrics.
  Future<void> deleteDownload(int albumId) async {
    await _downloadService.deleteDownloadedAlbum(albumId);
    _ref.read(activeDownloadsProvider.notifier).removeDownload(albumId);
    loadDownloadedAlbums();
    _ref.invalidate(storageUsageProvider);
  }

  /// Updates the local [listened] status for [albumId] if it is downloaded.
  Future<void> updateAlbumListened(int albumId, bool listened) async {
    final updated = await _downloadService.updateDownloadedAlbumListened(
      albumId,
      listened,
    );
    if (updated) {
      loadDownloadedAlbums();
    }
  }

  /// Returns whether [albumId] is currently downloaded offline.
  bool isAlbumDownloaded(int albumId) => state.any((a) => a.id == albumId);
}

/// Provider for [DownloadedAlbumsNotifier].
final downloadedAlbumsProvider =
    StateNotifierProvider<DownloadedAlbumsNotifier, List<Album>>((ref) {
      final downloadService = ref.watch(downloadServiceProvider);
      return DownloadedAlbumsNotifier(downloadService, ref);
    });

/// Computes total local storage used by offline albums, in bytes.
final storageUsageProvider = FutureProvider.autoDispose<int>((ref) async {
  final downloadService = ref.watch(downloadServiceProvider);
  return downloadService.getTotalStorageUsageBytes();
});
