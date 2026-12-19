import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:hoardlib/core/storage/storage_service.dart';
import 'package:hoardlib/features/player/models/playback_queue_state.dart';
import 'package:hoardlib/features/player/models/playback_snapshot.dart';

/// Persists and restores open playback queues and legacy [PlaybackSnapshot] via [StorageService].
class PlaybackStateStore(final StorageService _storage) {
  static const String storageKey = 'player_playback_snapshot';
  static const String queuesStorageKey = 'player_playback_queues';

  /// Loads the last persisted [PlaybackSnapshot], or `null` if unavailable.
  PlaybackSnapshot? load() {
    final raw = _storage.getString(storageKey);
    if (raw == null || raw.isEmpty) return null;

    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      final snapshot = PlaybackSnapshot.fromJson(decoded);
      if (snapshot.album.tracks.isEmpty) return null;
      return snapshot;
    } catch (e) {
      debugPrint('Failed to load playback snapshot: $e');
      return null;
    }
  }

  /// Persists [snapshot] to local storage.
  Future<void> save(PlaybackSnapshot snapshot) async {
    if (snapshot.album.tracks.isEmpty) return;
    try {
      await _storage.setString(storageKey, jsonEncode(snapshot.toJson()));
    } catch (e) {
      debugPrint('Failed to save playback snapshot: $e');
    }
  }

  /// Loads persisted [PlaybackQueueState], migrating the legacy single snapshot if present.
  PlaybackQueueState loadQueues() {
    final raw = _storage.getString(queuesStorageKey);
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          return PlaybackQueueState.fromJson(decoded);
        }
      } catch (e) {
        debugPrint('Failed to load playback queues: $e');
      }
    }

    final legacy = load();
    if (legacy != null) {
      return PlaybackQueueState(queues: [legacy], activeIndex: 0);
    }
    return const PlaybackQueueState();
  }

  /// Persists [state] to local storage, removing legacy single-snapshot data.
  Future<void> saveQueues(PlaybackQueueState state) async {
    try {
      if (state.isEmpty) {
        await _storage.remove(queuesStorageKey);
        await _storage.remove(storageKey);
        return;
      }
      await _storage.setString(queuesStorageKey, jsonEncode(state.toJson()));
      await _storage.remove(storageKey);
    } catch (e) {
      debugPrint('Failed to save playback queues: $e');
    }
  }
}
