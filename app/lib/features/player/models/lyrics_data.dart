/// Parsed embedded lyrics for an audio track.
sealed class LyricsData {
  const LyricsData();
}

/// A single timestamped line in a synced LRC lyric track.
class const SyncedLyricLine({
  required final Duration timestamp,
  required final String text,
});

/// Time-synchronized lyrics parsed from embedded LRC tags.
final class SyncedLyrics extends LyricsData {
  const SyncedLyrics({required this.lines});

  /// Chronologically sorted timestamped lyric lines.
  final List<SyncedLyricLine> lines;
}

/// Plain-text lyrics without timestamps.
final class UnsyncedLyrics extends LyricsData {
  const UnsyncedLyrics({required this.text});

  /// Trimmed plain-text lyrics body.
  final String text;
}
