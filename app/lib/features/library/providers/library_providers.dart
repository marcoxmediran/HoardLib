import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hoardlib/features/library/data/library_repository.dart';
import 'package:hoardlib/features/library/models/album.dart';
import 'package:hoardlib/features/library/models/artist.dart';
import 'package:hoardlib/features/library/models/scan_summary.dart';
import 'package:hoardlib/features/settings/providers/settings_providers.dart';

/// Provides the [LibraryRepository] backed by the active [apiClientProvider].
final libraryRepositoryProvider = Provider<LibraryRepository>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return LibraryRepository(apiClient);
});

/// Fetches unlistened backlog albums from the server.
final backlogAlbumsProvider = FutureProvider.autoDispose<List<Album>>((
  ref,
) async {
  final repository = ref.watch(libraryRepositoryProvider);
  return repository.getAlbums(listened: false);
});

/// Fetches all albums from the server.
final allAlbumsProvider = FutureProvider.autoDispose<List<Album>>((ref) async {
  final repository = ref.watch(libraryRepositoryProvider);
  return repository.getAlbums();
});

/// Fetches all artists from the server.
final artistsProvider = FutureProvider.autoDispose<List<Artist>>((ref) async {
  final repository = ref.watch(libraryRepositoryProvider);
  return repository.getArtists();
});

/// Fetches a single album's details by [albumId].
final albumDetailProvider = FutureProvider.autoDispose.family<Album, int>((
  ref,
  albumId,
) async {
  final repository = ref.watch(libraryRepositoryProvider);
  return repository.getAlbum(albumId);
});

/// Fetches a single artist's details by [artistId].
final artistDetailProvider = FutureProvider.autoDispose.family<Artist, int>((
  ref,
  artistId,
) async {
  final repository = ref.watch(libraryRepositoryProvider);
  return repository.getArtist(artistId);
});

/// Manages library-wide mutations such as triggering rescans and toggling listened state.
class LibraryNotifier extends StateNotifier<AsyncValue<ScanSummary?>> {
  LibraryNotifier(this._ref) : super(const AsyncValue.data(null));

  final Ref _ref;

  /// Triggers a full server-side library scan and refreshes cached library providers.
  Future<void> triggerRescan() async {
    state = const AsyncValue.loading();
    try {
      final repository = _ref.read(libraryRepositoryProvider);
      final summary = await repository.triggerScan();
      state = AsyncValue.data(summary);
      refreshLibrary();
    } catch (e, stack) {
      state = AsyncValue.error(e, stack);
    }
  }

  /// Toggles or explicitly sets the listened state for [albumId].
  Future<Album?> toggleListened(int albumId, {bool? explicitStatus}) async {
    try {
      final repository = _ref.read(libraryRepositoryProvider);
      final updated = await repository.toggleAlbumListened(
        albumId,
        listened: explicitStatus,
      );
      _ref.invalidate(backlogAlbumsProvider);
      _ref.invalidate(allAlbumsProvider);
      _ref.invalidate(artistsProvider);
      _ref.invalidate(albumDetailProvider(albumId));
      return updated;
    } catch (_) {
      return null;
    }
  }

  /// Invalidates all library and server status providers to force a refresh.
  void refreshLibrary() {
    _ref.invalidate(backlogAlbumsProvider);
    _ref.invalidate(allAlbumsProvider);
    _ref.invalidate(artistsProvider);
    _ref.invalidate(serverStatusProvider);
  }
}

/// Provider for [LibraryNotifier].
final libraryNotifierProvider =
    StateNotifierProvider<LibraryNotifier, AsyncValue<ScanSummary?>>((ref) {
      return LibraryNotifier(ref);
    });
