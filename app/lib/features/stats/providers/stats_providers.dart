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
class ListeningHistoryNotifier extends AsyncNotifier<List<PlayEvent>> {
  @override
  Future<List<PlayEvent>> build() =>
      ref.watch(listeningHistoryStoreProvider).loadAll();

  Future<void> _waitForInitialLoad() async {
    try {
      await future;
    } catch (_) {
      // Match prior behavior: allow mutations to proceed even if initial load failed.
    }
  }

  /// Appends [event] to local storage and updates the in-memory history list.
  Future<void> addEvent(PlayEvent event) async {
    await _waitForInitialLoad();
    if (!ref.mounted) return;
    await ref.read(listeningHistoryStoreProvider).append(event);
    if (!ref.mounted) return;
    final current = state.value ?? const <PlayEvent>[];
    state = AsyncValue.data([...current, event]);
  }

  /// Merges [incoming] events into persisted history, deduplicating exact matches.
  Future<HistoryMergeResult> mergeImportedEvents(
    List<PlayEvent> incoming,
  ) async {
    await _waitForInitialLoad();
    final current = state.value ?? const <PlayEvent>[];
    final result = ListeningHistoryStore.mergeEvents(current, incoming);
    if (!ref.mounted) return result;
    await ref.read(listeningHistoryStoreProvider).replaceAll(result.merged);
    if (ref.mounted) {
      state = AsyncValue.data(result.merged);
    }
    return result;
  }

  /// Replaces persisted history with deduplicated [incoming] events.
  Future<int> replaceWithImportedEvents(List<PlayEvent> incoming) async {
    await _waitForInitialLoad();
    final deduped = ListeningHistoryStore.mergeEvents(
      const <PlayEvent>[],
      incoming,
    ).merged;
    if (!ref.mounted) return deduped.length;
    await ref.read(listeningHistoryStoreProvider).replaceAll(deduped);
    if (ref.mounted) {
      state = AsyncValue.data(deduped);
    }
    return deduped.length;
  }

  /// Clears all locally persisted listening history.
  Future<void> clearHistory() async {
    await _waitForInitialLoad();
    if (!ref.mounted) return;
    await ref.read(listeningHistoryStoreProvider).clear();
    if (!ref.mounted) return;
    state = const AsyncValue.data(<PlayEvent>[]);
  }

  /// Reloads listening history from local storage.
  Future<void> reload() async {
    state = const AsyncValue.loading();
    final next = await AsyncValue.guard(
      () => ref.read(listeningHistoryStoreProvider).loadAll(),
    );
    if (!ref.mounted) return;
    state = next;
  }
}

/// Provider for the persisted list of [PlayEvent] records.
final listeningHistoryProvider =
    AsyncNotifierProvider<ListeningHistoryNotifier, List<PlayEvent>>(
      ListeningHistoryNotifier.new,
      retry: (retryCount, error) => null,
    );

/// Provides the current local clock used to resolve stats date boundaries.
final statsClockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// Manages the selected time-window filter for the Stats screen.
class StatsTimeFilterNotifier extends Notifier<StatsTimeFilter> {
  @override
  StatsTimeFilter build() =>
      const StatsTimeFilter(preset: StatsTimeRangePreset.thisMonth);

  /// Updates the active time-window [filter].
  void setFilter(StatsTimeFilter filter) {
    state = filter;
  }
}

/// Selected time-window filter for the Stats screen.
final statsTimeFilterProvider =
    NotifierProvider<StatsTimeFilterNotifier, StatsTimeFilter>(
      StatsTimeFilterNotifier.new,
    );

/// Manages the selected ranking metric (`plays` or `duration`) for the Stats screen.
class StatsSortByNotifier extends Notifier<StatsSortBy> {
  @override
  StatsSortBy build() => StatsSortBy.plays;

  /// Updates the active ranking [sortBy] metric.
  void setSortBy(StatsSortBy sortBy) {
    state = sortBy;
  }
}

/// Selected ranking metric (`plays` or `duration`) for the Stats screen.
final statsSortByProvider = NotifierProvider<StatsSortByNotifier, StatsSortBy>(
  StatsSortByNotifier.new,
);

/// Computes aggregated [ListeningStats] from the active history, filter, and sort order.
final listeningStatsProvider = Provider<AsyncValue<ListeningStats>>((ref) {
  final historyAsync = ref.watch(listeningHistoryProvider);
  final filter = ref.watch(statsTimeFilterProvider);
  final sortBy = ref.watch(statsSortByProvider);
  final downloadedAlbums = ref.watch(downloadedAlbumsProvider);
  final libraryAlbums = ref.read(allAlbumsProvider.exists)
      ? ref.watch(allAlbumsProvider).value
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

  final now = ref.watch(statsClockProvider)();

  return historyAsync.whenData(
    (events) => StatsAggregator.compute(
      events: events,
      filter: filter,
      sortBy: sortBy,
      albumArtistsById: albumArtistsById,
      now: now,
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
