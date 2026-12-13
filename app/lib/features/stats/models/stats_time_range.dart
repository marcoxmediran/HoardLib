import 'package:intl/intl.dart';

/// Preset time windows for filtering listening statistics.
enum StatsTimeRangePreset {
  last7Days,
  last30Days,
  last3Months,
  last6Months,
  thisYear,
  last12Months,
  allTime,
  custom;

  /// Human-readable label shown in the filter chip bar.
  String get label => switch (this) {
    StatsTimeRangePreset.last7Days => 'Last 7 Days',
    StatsTimeRangePreset.last30Days => 'Last 30 Days',
    StatsTimeRangePreset.last3Months => '3 Months',
    StatsTimeRangePreset.last6Months => '6 Months',
    StatsTimeRangePreset.thisYear => 'This Year',
    StatsTimeRangePreset.last12Months => 'Last Year',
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
      StatsTimeRangePreset.last7Days => (
        start: now.subtract(const Duration(days: 7)),
        end: now,
      ),
      StatsTimeRangePreset.last30Days => (
        start: now.subtract(const Duration(days: 30)),
        end: now,
      ),
      StatsTimeRangePreset.last3Months => (
        start: now.subtract(const Duration(days: 90)),
        end: now,
      ),
      StatsTimeRangePreset.last6Months => (
        start: now.subtract(const Duration(days: 180)),
        end: now,
      ),
      StatsTimeRangePreset.thisYear => (
        start: DateTime(now.year, 1, 1),
        end: now,
      ),
      StatsTimeRangePreset.last12Months => (
        start: now.subtract(const Duration(days: 365)),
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
    final start = s != null ? DateTime(s.year, s.month, s.day) : null;
    final end = e != null
        ? DateTime(e.year, e.month, e.day, 23, 59, 59, 999)
        : null;
    return (start: start, end: end);
  }

  /// Formats a concise human-readable label describing the active date range.
  String formatDateRangeLabel(DateTime now) {
    if (preset == StatsTimeRangePreset.allTime) {
      return 'All Time';
    }
    if (preset == StatsTimeRangePreset.thisYear) {
      return '${now.year}';
    }

    final bounds = resolveBounds(now);
    final start = bounds.start;
    final end = bounds.end;
    if (start == null || end == null) {
      return 'All Time';
    }

    if (start.year == end.year) {
      final startText = DateFormat('MMM d').format(start);
      final endText = DateFormat('MMM d, yyyy').format(end);
      return '$startText – $endText';
    }

    final fullFormat = DateFormat('MMM d, yyyy');
    return '${fullFormat.format(start)} – ${fullFormat.format(end)}';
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
