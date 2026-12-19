import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hoardlib/features/downloads/providers/downloads_providers.dart';
import 'package:hoardlib/features/library/providers/library_providers.dart';
import 'package:hoardlib/features/player/providers/audio_providers.dart';
import 'package:hoardlib/features/stats/models/listening_stats.dart';
import 'package:hoardlib/features/stats/models/play_event.dart';
import 'package:hoardlib/features/stats/models/stats_time_range.dart';
import 'package:hoardlib/features/stats/services/listening_history_backup_service.dart';
import 'package:hoardlib/features/stats/services/listening_history_store.dart';
import 'package:hoardlib/features/stats/services/playback_tracker.dart';
import 'package:hoardlib/features/stats/services/stats_aggregator.dart';

/// Provides the [ListeningHistoryBackupService] for SAF export/import.
final listeningHistoryBackupServiceProvider =
    Provider<ListeningHistoryBackupService>(
      (ref) => const ListeningHistoryBackupService(),
    );

/// Provides the local [ListeningHistoryStore] instance.
final listeningHistoryStoreProvider = Provider<ListeningHistoryStore>(
  (ref) => ListeningHistoryStore(),
);

/// Manages the in-memory listening history backed by [ListeningHistoryStore].
class ListeningHistoryNotifier
    extends StateNotifier<AsyncValue<List<PlayEvent>>> {
  ListeningHistoryNotifier(this._store) : super(const AsyncValue.loading()) {
    _initialLoad = _load();
  }

  final ListeningHistoryStore _store;
  late final Future<void> _initialLoad;

  Future<void> _load() async {
    try {
      final events = await _store.loadAll();
      if (!mounted) return;
      state = AsyncValue.data(events);
    } catch (error, stackTrace) {
      if (!mounted) return;
      state = AsyncValue.error(error, stackTrace);
    }
  }

  /// Appends [event] to local storage and updates the in-memory history list.
  Future<void> addEvent(PlayEvent event) async {
    await _initialLoad;
    await _store.append(event);
    if (!mounted) return;
    final current = state.valueOrNull ?? const <PlayEvent>[];
    state = AsyncValue.data([...current, event]);
  }

  /// Merges [incoming] events into persisted history, deduplicating exact matches.
  Future<HistoryMergeResult> mergeImportedEvents(
    List<PlayEvent> incoming,
  ) async {
    await _initialLoad;
    final current = state.valueOrNull ?? const <PlayEvent>[];
    final result = ListeningHistoryStore.mergeEvents(current, incoming);
    await _store.replaceAll(result.merged);
    if (mounted) {
      state = AsyncValue.data(result.merged);
    }
    return result;
  }

  /// Replaces persisted history with deduplicated [incoming] events.
  Future<int> replaceWithImportedEvents(List<PlayEvent> incoming) async {
    await _initialLoad;
    final deduped = ListeningHistoryStore.mergeEvents(
      const <PlayEvent>[],
      incoming,
    ).merged;
    await _store.replaceAll(deduped);
    if (mounted) {
      state = AsyncValue.data(deduped);
    }
    return deduped.length;
  }

  /// Clears all locally persisted listening history.
  Future<void> clearHistory() async {
    await _initialLoad;
    await _store.clear();
    if (!mounted) return;
    state = const AsyncValue.data(<PlayEvent>[]);
  }

  /// Reloads listening history from local storage.
  Future<void> reload() async {
    state = const AsyncValue.loading();
    await _load();
  }
}

/// Provider for the persisted list of [PlayEvent] records.
final listeningHistoryProvider =
    StateNotifierProvider<
      ListeningHistoryNotifier,
      AsyncValue<List<PlayEvent>>
    >(
      (ref) =>
          ListeningHistoryNotifier(ref.watch(listeningHistoryStoreProvider)),
    );

/// Selected time-window filter for the Stats screen.
final statsTimeFilterProvider = StateProvider<StatsTimeFilter>(
  (ref) => const StatsTimeFilter(preset: StatsTimeRangePreset.last30Days),
);

/// Selected ranking metric (`plays` or `duration`) for the Stats screen.
final statsSortByProvider = StateProvider<StatsSortBy>(
  (ref) => StatsSortBy.plays,
);

/// Computes aggregated [ListeningStats] from the active history, filter, and sort order.
final listeningStatsProvider = Provider<AsyncValue<ListeningStats>>((ref) {
  final historyAsync = ref.watch(listeningHistoryProvider);
  final filter = ref.watch(statsTimeFilterProvider);
  final sortBy = ref.watch(statsSortByProvider);
  final downloadedAlbums = ref.watch(downloadedAlbumsProvider);
  final libraryAlbums = ref.exists(allAlbumsProvider)
      ? ref.watch(allAlbumsProvider).valueOrNull
      : null;

  final albumArtistsById = <int, ({int artistId, String artistName})>{};
  for (final album in downloadedAlbums) {
    albumArtistsById[album.id] = (
      artistId: album.artistId,
      artistName: album.artistName,
    );
  }
  if (libraryAlbums != null) {
    for (final album in libraryAlbums) {
      albumArtistsById[album.id] = (
        artistId: album.artistId,
        artistName: album.artistName,
      );
    }
  }

  return historyAsync.whenData(
    (events) => StatsAggregator.compute(
      events: events,
      filter: filter,
      sortBy: sortBy,
      albumArtistsById: albumArtistsById,
    ),
  );
});

/// Provides the singleton [PlaybackTracker] bound to [AudioPlayerService].
final playbackTrackerProvider = Provider<PlaybackTracker>((ref) {
  final playerService = ref.watch(audioPlayerServiceProvider);
  final tracker = PlaybackTracker(
    playerService,
    getCurrentAlbum: () => ref.read(currentAlbumProvider),
    onPlayRecorded: (event) =>
        ref.read(listeningHistoryProvider.notifier).addEvent(event),
  );
  ref.onDispose(tracker.dispose);
  return tracker;
});
