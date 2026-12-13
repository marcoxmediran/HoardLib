import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:hoardlib/features/stats/models/play_event.dart';
import 'package:path_provider/path_provider.dart';

/// Persists qualifying [PlayEvent] records locally in an append-only JSONL file.
class ListeningHistoryStore {
  ListeningHistoryStore({Future<File> Function()? fileResolver})
    : _customFileResolver = fileResolver;

  static const String fileName = 'listening_history.jsonl';

  final Future<File> Function()? _customFileResolver;

  Future<File?> _resolveFile() async {
    final custom = _customFileResolver;
    if (custom != null) {
      return custom();
    }
    if (Platform.environment.containsKey('FLUTTER_TEST')) {
      return null;
    }
    final directory = await getApplicationDocumentsDirectory();
    return File('${directory.path}/$fileName');
  }

  /// Loads all recorded [PlayEvent]s ordered chronologically from oldest to newest.
  Future<List<PlayEvent>> loadAll() async {
    try {
      final file = await _resolveFile();
      if (file == null || !file.existsSync()) return const [];

      final lines = await file.readAsLines();
      final events = <PlayEvent>[];
      for (final line in lines) {
        final trimmed = line.trim();
        if (trimmed.isEmpty) continue;
        try {
          final decoded = jsonDecode(trimmed);
          if (decoded is Map<String, dynamic>) {
            events.add(PlayEvent.fromJson(decoded));
          }
        } catch (e) {
          debugPrint('Skipping malformed listening history line: $e');
        }
      }
      events.sort((a, b) => a.playedAtMs.compareTo(b.playedAtMs));
      return events;
    } on MissingPluginException {
      return const [];
    } catch (e) {
      debugPrint('Failed to load listening history: $e');
      return const [];
    }
  }

  /// Appends [event] to the local JSONL history file.
  Future<void> append(PlayEvent event) async {
    try {
      final file = await _resolveFile();
      if (file == null) return;
      await file.parent.create(recursive: true);
      await file.writeAsString(
        '${jsonEncode(event.toJson())}\n',
        mode: FileMode.append,
        flush: true,
      );
    } on MissingPluginException {
      // Gracefully no-op in widget tests without path_provider mocks.
    } catch (e) {
      debugPrint('Failed to append listening history event: $e');
    }
  }

  /// Deletes all locally persisted listening history.
  Future<void> clear() async {
    try {
      final file = await _resolveFile();
      if (file != null && file.existsSync()) {
        await file.delete();
      }
    } on MissingPluginException {
      // Gracefully no-op in widget tests without path_provider mocks.
    } catch (e) {
      debugPrint('Failed to clear listening history: $e');
    }
  }
}
