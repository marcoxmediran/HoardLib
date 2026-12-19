import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hoardlib/features/stats/models/stats_time_range.dart';
import 'package:hoardlib/features/stats/providers/stats_providers.dart';

/// Horizontally scrollable preset chips and custom date range picker for stats.
class StatsTimeRangeBar extends ConsumerWidget {
  const StatsTimeRangeBar({super.key});

  Future<void> _selectPreset(
    BuildContext context,
    WidgetRef ref,
    StatsTimeRangePreset preset,
    StatsTimeFilter currentFilter,
  ) async {
    if (preset != StatsTimeRangePreset.custom) {
      ref
          .read(statsTimeFilterProvider.notifier)
          .setFilter(StatsTimeFilter(preset: preset));
      return;
    }

    final now = DateTime.now();
    final initialStart =
        currentFilter.customStart ?? now.subtract(const Duration(days: 7));
    final initialEnd = currentFilter.customEnd ?? now;
    final safeEnd = initialEnd.isAfter(now) ? now : initialEnd;
    final safeStart = initialStart.isAfter(safeEnd) ? safeEnd : initialStart;

    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: now,
      initialDateRange: DateTimeRange(start: safeStart, end: safeEnd),
      helpText: 'Select Stats Date Range',
    );
    if (picked == null) return;

    ref
        .read(statsTimeFilterProvider.notifier)
        .setFilter(
          StatsTimeFilter(
            preset: StatsTimeRangePreset.custom,
            customStart: picked.start,
            customEnd: picked.end,
          ),
        );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activeFilter = ref.watch(statsTimeFilterProvider);
    final presets = StatsTimeRangePreset.values;

    return SizedBox(
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: presets.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final preset = presets[index];
          final selected = activeFilter.preset == preset;
          return ChoiceChip(
            label: Text(preset.label),
            selected: selected,
            onSelected: (_) =>
                _selectPreset(context, ref, preset, activeFilter),
          );
        },
      ),
    );
  }
}
