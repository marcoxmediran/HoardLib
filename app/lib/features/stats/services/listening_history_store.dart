import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:hoardlib/features/stats/models/play_event.dart';
import 'package:path_provider/path_provider.dart';

/// Result of parsing imported listening history content.
class const HistoryImportParseResult({
  required final List<PlayEvent> events,
  required final int skippedCount,
});

/// Result of merging incoming [PlayEvent]s with existing listening history.
class const HistoryMergeResult({
  required final List<PlayEvent> merged,
  required final int addedCount,
  required final int duplicateCount,
});

/// Persists qualifying [PlayEvent] records locally in an append-only JSONL file.
class ListeningHistoryStore {
  ListeningHistoryStore({Future<File> Function()? fileResolver})
    : _customFileResolver = fileResolver;

  static const String fileName = 'listening_history.jsonl';

  final Future<File> Function()? _customFileResolver;

  /// Encodes [events] as chronologically sorted JSONL.
  static String encodeJsonl(List<PlayEvent> events) {
    if (events.isEmpty) return '';
    final sorted = List<PlayEvent>.of(events)
      ..sort((a, b) => a.playedAtMs.compareTo(b.playedAtMs));
    return '${sorted.map((e) => jsonEncode(e.toJson())).join('\n')}\n';
  }

  /// Parses JSONL or a JSON array of [PlayEvent] records from [raw].
  static HistoryImportParseResult parseImportContent(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      return const HistoryImportParseResult(events: [], skippedCount: 0);
    }

    final events = <PlayEvent>[];
    var skippedCount = 0;

    if (trimmed.startsWith('[')) {
      try {
        final decoded = jsonDecode(trimmed);
        if (decoded is List<dynamic>) {
          for (final item in decoded) {
            final event = _tryParseEventMap(item);
            if (event != null) {
              events.add(event);
            } else {
              skippedCount++;
            }
          }
          events.sort((a, b) => a.playedAtMs.compareTo(b.playedAtMs));
          return HistoryImportParseResult(
            events: events,
            skippedCount: skippedCount,
          );
        }
      } catch (_) {
        // Fall through to line-by-line JSONL parsing.
      }
    }

    final lines = raw
        .replaceAll('\r\n', '\n')
        .replaceAll('\r', '\n')
        .split('\n');
    for (final line in lines) {
      final lineTrimmed = line.trim();
      if (lineTrimmed.isEmpty) continue;
      try {
        final decoded = jsonDecode(lineTrimmed);
        final event = _tryParseEventMap(decoded);
        if (event != null) {
          events.add(event);
        } else {
          skippedCount++;
        }
      } catch (_) {
        skippedCount++;
      }
    }

    events.sort((a, b) => a.playedAtMs.compareTo(b.playedAtMs));
    return HistoryImportParseResult(events: events, skippedCount: skippedCount);
  }

  /// Merges [incoming] events into [existing], deduplicating by timestamp, track, album, and duration.
  static HistoryMergeResult mergeEvents(
    List<PlayEvent> existing,
    List<PlayEvent> incoming,
  ) {
    final seen = <(int, int, int, int)>{
      for (final event in existing) _eventKey(event),
    };
    final merged = List<PlayEvent>.of(existing);
    var addedCount = 0;
    var duplicateCount = 0;

    for (final event in incoming) {
      if (seen.add(_eventKey(event))) {
        merged.add(event);
        addedCount++;
      } else {
        duplicateCount++;
      }
    }

    merged.sort((a, b) => a.playedAtMs.compareTo(b.playedAtMs));
    return HistoryMergeResult(
      merged: merged,
      addedCount: addedCount,
      duplicateCount: duplicateCount,
    );
  }

  static (int, int, int, int) _eventKey(PlayEvent event) =>
      (event.playedAtMs, event.trackId, event.albumId, event.listenedMs);

  static PlayEvent? _tryParseEventMap(dynamic decoded) {
    if (decoded is! Map<String, dynamic>) return null;
    final playedAtMs = decoded['playedAtMs'];
    final trackId = decoded['trackId'];
    final listenedMs = decoded['listenedMs'];
    if (playedAtMs is! num || playedAtMs.toInt() <= 0) return null;
    if (trackId is! num) return null;
    if (listenedMs is! num || listenedMs.toInt() < 0) return null;
    return PlayEvent.fromJson(decoded);
  }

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

  /// Replaces all locally persisted listening history with [events].
  Future<void> replaceAll(List<PlayEvent> events) async {
    try {
      final file = await _resolveFile();
      if (file == null) return;
      if (events.isEmpty) {
        if (file.existsSync()) {
          await file.delete();
        }
        return;
      }
      await file.parent.create(recursive: true);
      await file.writeAsString(
        encodeJsonl(events),
        mode: FileMode.write,
        flush: true,
      );
    } on MissingPluginException {
      // Gracefully no-op in widget tests without path_provider mocks.
    } catch (e) {
      debugPrint('Failed to replace listening history: $e');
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
