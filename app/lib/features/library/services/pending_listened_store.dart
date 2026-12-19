import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:hoardlib/core/constants/app_constants.dart';
import 'package:hoardlib/core/storage/storage_service.dart';

/// Persists and restores staged album listened-status changes via [StorageService].
class PendingListenedStore(final StorageService _storage) {
  /// Loads pending album listened-status overrides (`albumId -> listened`).
  ///
  /// Returns an empty map if nothing is stored or if the persisted payload is invalid.
  Map<int, bool> load() {
    final raw = _storage.getString(AppConstants.keyPendingListenedChanges);
    if (raw == null || raw.isEmpty) return <int, bool>{};

    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return <int, bool>{};

      final result = <int, bool>{};
      for (final entry in decoded.entries) {
        final albumId = int.tryParse(entry.key);
        final value = entry.value;
        if (albumId != null && value is bool) {
          result[albumId] = value;
        }
      }
      return result;
    } catch (e) {
      debugPrint('Failed to load pending listened changes: $e');
      return <int, bool>{};
    }
  }

  /// Persists [changes] to local storage as a JSON object keyed by album ID strings.
  Future<void> save(Map<int, bool> changes) async {
    try {
      final serialized = <String, bool>{
        for (final entry in changes.entries) '${entry.key}': entry.value,
      };
      await _storage.setString(
        AppConstants.keyPendingListenedChanges,
        jsonEncode(serialized),
      );
    } catch (e) {
      debugPrint('Failed to save pending listened changes: $e');
    }
  }
}
