import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:hoardlib/core/storage/storage_service.dart';
import 'package:hoardlib/features/player/models/playback_snapshot.dart';

/// Persists and restores the last active [PlaybackSnapshot] via [StorageService].
class PlaybackStateStore(final StorageService _storage) {
  static const String storageKey = 'player_playback_snapshot';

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
}
