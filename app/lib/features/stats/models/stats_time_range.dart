import 'package:intl/intl.dart';

/// Preset time windows for filtering listening statistics.
enum StatsTimeRangePreset {
  thisWeek,
  thisMonth,
  thisYear,
  allTime,
  custom;

  /// Human-readable label shown in the filter chip bar.
  String get label => switch (this) {
    StatsTimeRangePreset.thisWeek => 'This Week',
    StatsTimeRangePreset.thisMonth => 'This Month',
    StatsTimeRangePreset.thisYear => 'This Year',
    StatsTimeRangePreset.allTime => 'All Time',
    StatsTimeRangePreset.custom => 'Custom',
  };
}

/// Metric used to rank Top Tracks, Top Albums, and Top Artists.
enum StatsSortBy { plays, duration }

/// Active time-window filter for computing listening statistics.
class const StatsTimeFilter({
  required final StatsTimeRangePreset preset,
  final DateTime? customStart,
  final DateTime? customEnd,
}) {
  /// Computes the inclusive local date boundaries for [now].
  ({DateTime? start, DateTime? end}) resolveBounds(DateTime now) {
    return switch (preset) {
      StatsTimeRangePreset.thisWeek => (
        // Dart uses Sunday = 7, so weekday % 7 gives days since Sunday (0..6).
        start: DateTime(now.year, now.month, now.day - (now.weekday % 7)),
        end: now,
      ),
      StatsTimeRangePreset.thisMonth => (
        start: DateTime(now.year, now.month, 1),
        end: now,
      ),
      StatsTimeRangePreset.thisYear => (
        start: DateTime(now.year, 1, 1),
        end: now,
      ),
      StatsTimeRangePreset.allTime => (start: null, end: null),
      StatsTimeRangePreset.custom => _resolveCustomBounds(),
    };
  }

  ({DateTime? start, DateTime? end}) _resolveCustomBounds() {
    final s = customStart;
    final e = customEnd;
    if (s == null && e == null) {
      return (start: null, end: null);
    }
    var startMonth = s != null ? DateTime(s.year, s.month, 1) : null;
    var endMonth = e != null ? DateTime(e.year, e.month, 1) : null;
    if (startMonth != null &&
        endMonth != null &&
        startMonth.isAfter(endMonth)) {
      final swap = startMonth;
      startMonth = endMonth;
      endMonth = swap;
    }
    final end = endMonth != null
        ? DateTime(endMonth.year, endMonth.month + 1, 0, 23, 59, 59, 999)
        : null;
    return (start: startMonth, end: end);
  }

  /// Formats a concise human-readable label describing the active date range.
  String formatDateRangeLabel(DateTime now) {
    return switch (preset) {
      StatsTimeRangePreset.allTime => 'All Time',
      StatsTimeRangePreset.thisWeek => 'This Week',
      StatsTimeRangePreset.thisMonth => DateFormat('MMMM yyyy').format(now),
      StatsTimeRangePreset.thisYear => '${now.year}',
      StatsTimeRangePreset.custom => _formatCustomRangeLabel(now),
    };
  }

  String _formatCustomRangeLabel(DateTime now) {
    final bounds = resolveBounds(now);
    final start = bounds.start;
    final end = bounds.end;
    if (start == null || end == null) {
      return 'All Time';
    }

    if (start.year == end.year && start.month == end.month) {
      return DateFormat('MMMM yyyy').format(start);
    }

    if (start.year == end.year) {
      final startText = DateFormat('MMM').format(start);
      final endText = DateFormat('MMM yyyy').format(end);
      return '$startText – $endText';
    }

    final monthYearFormat = DateFormat('MMM yyyy');
    return '${monthYearFormat.format(start)} – ${monthYearFormat.format(end)}';
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is StatsTimeFilter &&
          runtimeType == other.runtimeType &&
          preset == other.preset &&
          customStart == other.customStart &&
          customEnd == other.customEnd;

  @override
  int get hashCode => Object.hash(preset, customStart, customEnd);
}
