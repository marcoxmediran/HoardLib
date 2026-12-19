import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hoardlib/core/storage/storage_service.dart';
import 'package:hoardlib/core/utils/error_formatter.dart';
import 'package:hoardlib/features/downloads/providers/downloads_providers.dart';
import 'package:hoardlib/features/library/data/library_repository.dart';
import 'package:hoardlib/features/library/models/album.dart';
import 'package:hoardlib/features/library/models/artist.dart';
import 'package:hoardlib/features/library/models/scan_summary.dart';
import 'package:hoardlib/features/library/services/artist_image_service.dart';
import 'package:hoardlib/features/library/services/pending_listened_store.dart';
import 'package:hoardlib/features/settings/providers/settings_providers.dart';

/// Applies staged [pendingChanges] onto a list of [albums].
List<Album> applyPendingListenedToAlbums(
  List<Album> albums,
  Map<int, bool> pendingChanges,
) {
  if (pendingChanges.isEmpty) return albums;
  return [
    for (final album in albums)
      if (pendingChanges[album.id] case final bool pending?)
        album.copyWith(listened: pending)
      else
        album,
  ];
}

/// Applies staged [pendingChanges] onto each artist's album list.
List<Artist> applyPendingListenedToArtists(
  List<Artist> artists,
  Map<int, bool> pendingChanges,
) {
  if (pendingChanges.isEmpty) return artists;
  return [
    for (final artist in artists)
      Artist(
        id: artist.id,
        name: artist.name,
        albums: applyPendingListenedToAlbums(artist.albums, pendingChanges),
      ),
  ];
}

/// Provides the [LibraryRepository] backed by the active [apiClientProvider].
final libraryRepositoryProvider = Provider<LibraryRepository>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return LibraryRepository(apiClient);
});

/// Provides [PendingListenedStore] backed by [storageServiceProvider].
final pendingListenedStoreProvider = Provider<PendingListenedStore>((ref) {
  final storage = ref.watch(storageServiceProvider);
  return PendingListenedStore(storage);
});

Duration? _noRetry(int retryCount, Object error) => null;

/// Manages locally staged album listened-status changes waiting to sync to the server.
class PendingListenedNotifier extends Notifier<Map<int, bool>> {
  PendingListenedNotifier({this.retryInterval = const Duration(seconds: 30)});

  final Duration retryInterval;
  Timer? _retryTimer;
  bool _isSyncing = false;
  bool _isForeground = true;

  @override
  Map<int, bool> build() {
    ref.onDispose(() {
      _retryTimer?.cancel();
      _retryTimer = null;
    });
    final initial = Map<int, bool>.unmodifiable(
      ref.watch(pendingListenedStoreProvider).load(),
    );
    _updateRetryTimer(hasPending: initial.isNotEmpty);
    return initial;
  }

  void _updateRetryTimer({bool? hasPending}) {
    if ((hasPending ?? state.isNotEmpty) && _isForeground) {
      _retryTimer ??= Timer.periodic(
        retryInterval,
        (_) => syncPendingChanges(),
      );
    } else {
      _retryTimer?.cancel();
      _retryTimer = null;
    }
  }

  /// Controls whether the periodic foreground retry timer is active.
  void setForeground(bool isForeground) {
    _isForeground = isForeground;
    _updateRetryTimer();
  }

  /// Stages [listened] for [albumId], persists it, and mirrors it into offline metadata.
  Future<void> stageChange(int albumId, bool listened) async {
    state = Map.unmodifiable({...state, albumId: listened});
    await ref.read(pendingListenedStoreProvider).save(state);
    if (!ref.mounted) return;
    await ref
        .read(downloadedAlbumsProvider.notifier)
        .updateAlbumListened(albumId, listened);
    if (!ref.mounted) return;
    _updateRetryTimer();
  }

  /// Clears [albumId] from staged changes only if its staged value still equals [expectedListened].
  ///
  /// Returns `true` if the entry was cleared, or `false` if it was absent or superseded.
  Future<bool> clearIfMatching(int albumId, bool expectedListened) async {
    if (state[albumId] != expectedListened) return false;
    final updated = Map<int, bool>.from(state)..remove(albumId);
    state = Map.unmodifiable(updated);
    await ref.read(pendingListenedStoreProvider).save(state);
    if (!ref.mounted) return true;
    _updateRetryTimer();
    return true;
  }

  /// Replays staged changes against the server and returns the number synced.
  Future<int> syncPendingChanges() async {
    if (_isSyncing || state.isEmpty) return 0;
    _isSyncing = true;

    var syncedCount = 0;
    final syncedAlbumIds = <int>{};
    final syncedArtistIds = <int>{};

    try {
      final snapshot = Map<int, bool>.from(state);
      final repository = ref.read(libraryRepositoryProvider);

      for (final entry in snapshot.entries) {
        final albumId = entry.key;
        final targetListened = entry.value;
        try {
          final updated = await repository.toggleAlbumListened(
            albumId,
            listened: targetListened,
          );
          if (!ref.mounted) return syncedCount;
          final cleared = await clearIfMatching(albumId, targetListened);
          if (!ref.mounted) return syncedCount;
          if (cleared) {
            await ref
                .read(downloadedAlbumsProvider.notifier)
                .updateAlbumListened(albumId, updated.listened);
            if (!ref.mounted) return syncedCount;
          }
          syncedCount++;
          syncedAlbumIds.add(albumId);
          syncedArtistIds.add(updated.artistId);
        } catch (e) {
          if (!ref.mounted) return syncedCount;
          if (AppErrorFormatter.isNetworkError(e)) {
            break;
          }
          if (AppErrorFormatter.isNotFound(e)) {
            await clearIfMatching(albumId, targetListened);
            if (!ref.mounted) return syncedCount;
          }
        }
      }

      if (syncedAlbumIds.isNotEmpty && ref.mounted) {
        ref.invalidate(allAlbumsProvider);
        ref.invalidate(artistsProvider);
        ref.invalidate(serverStatusProvider);
        for (final id in syncedAlbumIds) {
          ref.invalidate(albumDetailProvider(id));
        }
        for (final artistId in syncedArtistIds) {
          ref.invalidate(artistDetailProvider(artistId));
        }
      }
    } finally {
      _isSyncing = false;
      if (ref.mounted) {
        _updateRetryTimer();
      }
    }

    return syncedCount;
  }
}

/// Provider for locally staged album listened-status changes.
final pendingListenedChangesProvider =
    NotifierProvider<PendingListenedNotifier, Map<int, bool>>(
      PendingListenedNotifier.new,
    );

/// Fetches all albums from the server.
final allAlbumsProvider = FutureProvider.autoDispose<List<Album>>((ref) async {
  final repository = ref.watch(libraryRepositoryProvider);
  return repository.getAlbums();
}, retry: _noRetry);

/// Fetches all artists from the server.
final artistsProvider = FutureProvider.autoDispose<List<Artist>>((ref) async {
  final repository = ref.watch(libraryRepositoryProvider);
  return repository.getArtists();
}, retry: _noRetry);

/// Fetches a single album's details by [albumId].
final albumDetailProvider = FutureProvider.autoDispose.family<Album, int>((
  ref,
  albumId,
) async {
  final repository = ref.watch(libraryRepositoryProvider);
  return repository.getAlbum(albumId);
}, retry: _noRetry);

/// Fetches a single artist's details by [artistId].
final artistDetailProvider = FutureProvider.autoDispose.family<Artist, int>((
  ref,
  artistId,
) async {
  final repository = ref.watch(libraryRepositoryProvider);
  return repository.getArtist(artistId);
}, retry: _noRetry);

/// Provides the [ArtistImageService] for resolving and caching artist profile photos.
final artistImageServiceProvider = Provider<ArtistImageService>((ref) {
  final storage = ref.watch(storageServiceProvider);
  return ArtistImageService(storage);
});

/// Resolves the cached or remote profile photo URL for [artistName].
final artistImageUrlProvider = FutureProvider.autoDispose
    .family<String?, String>((ref, artistName) async {
      final service = ref.watch(artistImageServiceProvider);
      return service.getArtistImageUrl(artistName);
    });

/// Manages library-wide mutations such as triggering rescans and toggling listened state.
class LibraryNotifier extends Notifier<AsyncValue<ScanSummary?>> {
  @override
  AsyncValue<ScanSummary?> build() => const AsyncValue.data(null);

  /// Triggers a full server-side library scan and refreshes cached library providers.
  Future<void> triggerRescan() async {
    state = const AsyncValue.loading();
    try {
      final repository = ref.read(libraryRepositoryProvider);
      final summary = await repository.triggerScan();
      if (!ref.mounted) return;
      state = AsyncValue.data(summary);
      await refreshLibrary();
    } catch (e, stack) {
      if (!ref.mounted) return;
      state = AsyncValue.error(e, stack);
    }
  }

  /// Toggles or explicitly sets the listened state for [albumId].
  ///
  /// Stages the target state locally right away so offline changes persist and
  /// sync automatically once the server becomes reachable.
  Future<Album?> toggleListened(
    int albumId, {
    required bool currentListened,
    bool? explicitStatus,
  }) async {
    final targetListened = explicitStatus ?? !currentListened;
    final pendingNotifier = ref.read(pendingListenedChangesProvider.notifier);
    await pendingNotifier.stageChange(albumId, targetListened);
    if (!ref.mounted) return null;

    try {
      final repository = ref.read(libraryRepositoryProvider);
      final updated = await repository.toggleAlbumListened(
        albumId,
        listened: targetListened,
      );
      if (!ref.mounted) return updated;
      final cleared = await pendingNotifier.clearIfMatching(
        albumId,
        targetListened,
      );
      if (!ref.mounted) return updated;
      if (cleared) {
        await ref
            .read(downloadedAlbumsProvider.notifier)
            .updateAlbumListened(albumId, updated.listened);
        if (!ref.mounted) return updated;
      }
      ref.invalidate(allAlbumsProvider);
      ref.invalidate(artistsProvider);
      ref.invalidate(albumDetailProvider(albumId));
      ref.invalidate(artistDetailProvider(updated.artistId));
      return updated;
    } catch (e) {
      if (!ref.mounted) return null;
      if (AppErrorFormatter.isNotFound(e)) {
        final cleared = await pendingNotifier.clearIfMatching(
          albumId,
          targetListened,
        );
        if (!ref.mounted) return null;
        if (cleared) {
          await ref
              .read(downloadedAlbumsProvider.notifier)
              .updateAlbumListened(albumId, currentListened);
        }
      }
      return null;
    }
  }

  /// Syncs any pending listened changes and refreshes all library and server status providers.
  Future<void> refreshLibrary() async {
    await ref
        .read(pendingListenedChangesProvider.notifier)
        .syncPendingChanges();
    if (!ref.mounted) return;
    ref.invalidate(allAlbumsProvider);
    ref.invalidate(artistsProvider);
    ref.invalidate(serverStatusProvider);
  }
}

/// Provider for [LibraryNotifier].
final libraryNotifierProvider =
    NotifierProvider<LibraryNotifier, AsyncValue<ScanSummary?>>(
      LibraryNotifier.new,
    );
