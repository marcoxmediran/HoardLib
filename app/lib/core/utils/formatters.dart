class Formatters {
  static String formatDuration(Duration? duration) {
    if (duration == null || duration == Duration.zero) return '0:00';
    final hours = duration.inHours;
    final minutes = duration.inMinutes.remainder(60);
    final seconds = duration.inSeconds.remainder(60);

    if (hours > 0) {
      return '$hours:${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
    } else {
      return '$minutes:${seconds.toString().padLeft(2, '0')}';
    }
  }

  static String formatBytes(int bytes, [int decimals = 1]) {
    if (bytes <= 0) return '0 B';
    const suffixes = ['B', 'KB', 'MB', 'GB', 'TB'];
    var i = 0;
    double size = bytes.toDouble();
    while (size >= 1024 && i < suffixes.length - 1) {
      size /= 1024;
      i++;
    }
    return '${size.toStringAsFixed(decimals)} ${suffixes[i]}';
  }

  static String formatTrackNumber(int? trackNumber) {
    if (trackNumber == null) return '';
    return trackNumber.toString().padLeft(2, '0');
  }

  /// Formats a listening [duration] into a concise Recap string (e.g. `45s`, `24m`, `12h 35m`).
  static String formatListeningTime(Duration duration) {
    if (duration.inSeconds <= 0) return '0m';
    if (duration.inSeconds < 60) return '${duration.inSeconds}s';
    if (duration.inMinutes < 60) return '${duration.inMinutes}m';

    final hours = duration.inHours;
    final minutes = duration.inMinutes.remainder(60);
    return minutes > 0 ? '${hours}h ${minutes}m' : '${hours}h';
  }
}
