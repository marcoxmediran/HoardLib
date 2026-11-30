import 'dart:io';
import 'dart:isolate';

import 'package:audio_metadata_reader/audio_metadata_reader.dart';
import 'package:hoardlib/features/library/models/track.dart';
import 'package:hoardlib/features/player/models/lyrics_data.dart';

/// Reads and parses embedded lyrics from offline audio files.
class LyricsService {
  static final RegExp _lrcLineRegex = RegExp(
    r'^((?:\[\d{1,3}:\d{2}(?:[.:]\d{1,3})?\])+)(.*)$',
  );
  static final RegExp _lrcTagRegex = RegExp(
    r'\[(\d{1,3}):(\d{2})(?:[.:](\d{1,3}))?\]',
  );
  static final RegExp _lrcOffsetRegex = RegExp(
    r'^\[offset:\s*([+-]?\d+)\s*\]$',
    caseSensitive: false,
  );
  static final RegExp _enhancedWordTagRegex = RegExp(
    r'<\d{1,3}:\d{2}(?:[.:]\d{1,3})?>',
  );

  /// Loads embedded lyrics for [track] if it has an existing local file.
  ///
  /// Returns `null` for streamed tracks, missing files, or tracks without
  /// embedded lyrics.
  Future<LyricsData?> loadLyrics(Track track) async {
    final path = track.localFilePath;
    if (path == null || path.isEmpty) return null;

    final file = File(path);
    if (!await file.exists()) return null;

    try {
      final rawLyrics = await Isolate.run(
        () => readMetadata(File(path), getImage: false).lyrics,
      );
      return parseLyrics(rawLyrics);
    } catch (_) {
      return null;
    }
  }

  /// Parses raw embedded lyrics text into [SyncedLyrics] or [UnsyncedLyrics].
  ///
  /// Returns `null` when [raw] is `null` or whitespace-only.
  LyricsData? parseLyrics(String? raw) {
    if (raw == null) return null;
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;

    final lines = trimmed
        .replaceAll('\r\n', '\n')
        .replaceAll('\r', '\n')
        .split('\n');
    var offsetMs = 0;

    for (final line in lines) {
      final offsetMatch = _lrcOffsetRegex.firstMatch(line.trim());
      if (offsetMatch != null) {
        offsetMs = int.tryParse(offsetMatch.group(1) ?? '') ?? 0;
        break;
      }
    }

    final syncedLines = <SyncedLyricLine>[];
    for (final rawLine in lines) {
      final line = rawLine.trim();
      final match = _lrcLineRegex.firstMatch(line);
      if (match == null) continue;

      final tagsPart = match.group(1) ?? '';
      final textPart = (match.group(2) ?? '')
          .replaceAll(_enhancedWordTagRegex, '')
          .trim();

      for (final tagMatch in _lrcTagRegex.allMatches(tagsPart)) {
        final minutes = int.parse(tagMatch.group(1)!);
        final seconds = int.parse(tagMatch.group(2)!);
        final fraction = tagMatch.group(3);
        final millis = switch (fraction) {
          null => 0,
          final f when f.length == 1 => int.parse(f) * 100,
          final f when f.length == 2 => int.parse(f) * 10,
          final f => int.parse(f),
        };

        final rawMs = (minutes * 60 + seconds) * 1000 + millis;
        final adjustedMs = rawMs - offsetMs;
        final timestamp = Duration(
          milliseconds: adjustedMs < 0 ? 0 : adjustedMs,
        );

        syncedLines.add(SyncedLyricLine(timestamp: timestamp, text: textPart));
      }
    }

    if (syncedLines.isNotEmpty) {
      syncedLines.sort((a, b) => a.timestamp.compareTo(b.timestamp));
      return SyncedLyrics(lines: List.unmodifiable(syncedLines));
    }

    return UnsyncedLyrics(text: trimmed);
  }
}
