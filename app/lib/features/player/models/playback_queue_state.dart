import 'package:flutter/foundation.dart';
import 'package:hoardlib/features/player/models/playback_snapshot.dart';

/// Persisted collection of open album playback queues and the active index.
class const PlaybackQueueState({
  final List<PlaybackSnapshot> queues = const [],
  final int? activeIndex,
}) {
  /// Currently active queue snapshot, or `null` if no valid queue is active.
  PlaybackSnapshot? get activeQueue {
    final index = activeIndex;
    if (index == null || index < 0 || index >= queues.length) return null;
    return queues[index];
  }

  /// Whether there are no open queues.
  bool get isEmpty => queues.isEmpty;

  /// Number of open queues.
  int get length => queues.length;

  /// Parses a [PlaybackQueueState] from a JSON map, skipping malformed entries.
  factory PlaybackQueueState.fromJson(Map<String, dynamic> json) {
    final rawQueues = json['queues'];
    final queues = <PlaybackSnapshot>[];
    if (rawQueues is List<dynamic>) {
      for (final item in rawQueues) {
        if (item is! Map<String, dynamic>) continue;
        try {
          final snapshot = PlaybackSnapshot.fromJson(item);
          if (snapshot.album.tracks.isNotEmpty) {
            queues.add(snapshot);
          }
        } catch (_) {
          // Skip malformed queue entries without failing the entire list.
        }
      }
    }

    if (queues.isEmpty) return const PlaybackQueueState();

    final rawActiveIndex = (json['activeIndex'] as num?)?.toInt() ?? 0;
    final clampedIndex = rawActiveIndex.clamp(0, queues.length - 1);
    return PlaybackQueueState(queues: queues, activeIndex: clampedIndex);
  }

  /// Returns a copy of this state with the specified fields updated.
  PlaybackQueueState copyWith({
    List<PlaybackSnapshot>? queues,
    int? activeIndex,
    bool clearActiveIndex = false,
  }) {
    return PlaybackQueueState(
      queues: queues ?? this.queues,
      activeIndex: clearActiveIndex ? null : (activeIndex ?? this.activeIndex),
    );
  }

  /// Serializes this queue state to a JSON map.
  Map<String, dynamic> toJson() {
    return {
      'queues': [for (final q in queues) q.toJson()],
      'activeIndex': activeIndex,
    };
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PlaybackQueueState &&
          runtimeType == other.runtimeType &&
          listEquals(queues, other.queues) &&
          activeIndex == other.activeIndex;

  @override
  int get hashCode => Object.hash(Object.hashAll(queues), activeIndex);
}
