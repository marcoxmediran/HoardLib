import 'package:flutter/material.dart';
import 'package:hoardlib/features/stats/models/stats_time_range.dart';
import 'package:intl/intl.dart';

/// Opens a modal bottom sheet to select an inclusive range of whole months.
Future<({DateTime start, DateTime end})?> showMonthRangePickerSheet({
  required BuildContext context,
  DateTime? initialStart,
  DateTime? initialEnd,
  int firstYear = 2020,
  DateTime? now,
}) {
  final theme = Theme.of(context);
  return showModalBottomSheet<({DateTime start, DateTime end})>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: theme.colorScheme.surfaceContainerLow,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (context) => MonthRangePickerSheet(
      initialStart: initialStart,
      initialEnd: initialEnd,
      firstYear: firstYear,
      now: now,
    ),
  );
}

/// Bottom sheet allowing selection of a single month or contiguous month range.
class MonthRangePickerSheet extends StatefulWidget {
  const MonthRangePickerSheet({
    super.key,
    this.initialStart,
    this.initialEnd,
    this.firstYear = 2020,
    this.now,
  });

  final DateTime? initialStart;
  final DateTime? initialEnd;
  final int firstYear;
  final DateTime? now;

  @override
  State<MonthRangePickerSheet> createState() => _MonthRangePickerSheetState();
}

class _MonthRangePickerSheetState extends State<MonthRangePickerSheet> {
  static final _shortMonthFormat = DateFormat.MMM();
  static final _monthYearFormat = DateFormat('MMM yyyy');

  late final DateTime _now;
  late final DateTime _maxMonth;
  late final int _effectiveFirstYear;
  late final DateTime _minMonth;

  late int _displayedYear;
  late DateTime _startMonth;
  DateTime? _endMonth;

  @override
  void initState() {
    super.initState();
    _now = widget.now ?? DateTime.now();
    _maxMonth = DateTime(_now.year, _now.month, 1);
    _effectiveFirstYear = widget.firstYear > _now.year
        ? _now.year
        : widget.firstYear;
    _minMonth = DateTime(_effectiveFirstYear, 1, 1);

    final rawStart = widget.initialStart;
    final rawEnd = widget.initialEnd;

    var start = rawStart != null ? _clampMonth(rawStart) : _maxMonth;
    var end = rawEnd != null ? _clampMonth(rawEnd) : start;

    if (rawStart == null && rawEnd != null) {
      start = end;
    } else if (start.isAfter(end)) {
      final swap = start;
      start = end;
      end = swap;
    }

    _startMonth = start;
    _endMonth = end;
    _displayedYear = end.year;
  }

  DateTime _clampMonth(DateTime value) {
    final normalized = DateTime(value.year, value.month, 1);
    if (normalized.isBefore(_minMonth)) return _minMonth;
    if (normalized.isAfter(_maxMonth)) return _maxMonth;
    return normalized;
  }

  void _onMonthTap(DateTime cellMonth) {
    setState(() {
      if (_endMonth != null) {
        _startMonth = cellMonth;
        _endMonth = null;
      } else if (cellMonth.isBefore(_startMonth)) {
        _endMonth = _startMonth;
        _startMonth = cellMonth;
      } else {
        _endMonth = cellMonth;
      }
    });
  }

  String _selectionSummary() {
    final end = _endMonth;
    if (end == null) {
      return '${_monthYearFormat.format(_startMonth)} – Tap end month or Apply';
    }
    return StatsTimeFilter(
      preset: StatsTimeRangePreset.custom,
      customStart: _startMonth,
      customEnd: end,
    ).formatDateRangeLabel(_now);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final canGoPrevious = _displayedYear > _effectiveFirstYear;
    final canGoNext = _displayedYear < _now.year;

    return SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Center(
            child: Container(
              margin: const EdgeInsets.only(top: 12, bottom: 4),
              width: 32,
              height: 4,
              decoration: BoxDecoration(
                color: colorScheme.onSurfaceVariant.withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 8, 4),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Select Month Range',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded),
                  tooltip: 'Close',
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: colorScheme.surfaceContainerHigh,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                _selectionSummary(),
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: colorScheme.onSurface,
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.chevron_left_rounded),
                  tooltip: 'Previous year',
                  onPressed: canGoPrevious
                      ? () => setState(() => _displayedYear--)
                      : null,
                ),
                Expanded(
                  child: Text(
                    '$_displayedYear',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.chevron_right_rounded),
                  tooltip: 'Next year',
                  onPressed: canGoNext
                      ? () => setState(() => _displayedYear++)
                      : null,
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
            child: GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 4,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                childAspectRatio: 1.9,
              ),
              itemCount: 12,
              itemBuilder: (context, index) {
                final month = index + 1;
                final cellMonth = DateTime(_displayedYear, month, 1);
                final isDisabled = cellMonth.isAfter(_maxMonth);
                final isEndpoint =
                    cellMonth == _startMonth || cellMonth == _endMonth;
                final isInRange =
                    _endMonth != null &&
                    cellMonth.isAfter(_startMonth) &&
                    cellMonth.isBefore(_endMonth!);
                final isCurrentMonth = cellMonth == _maxMonth;

                final Color backgroundColor;
                final Color foregroundColor;
                final BoxBorder? border;

                if (isEndpoint) {
                  backgroundColor = colorScheme.primary;
                  foregroundColor = colorScheme.onPrimary;
                  border = null;
                } else if (isInRange) {
                  backgroundColor = colorScheme.primaryContainer;
                  foregroundColor = colorScheme.onPrimaryContainer;
                  border = null;
                } else {
                  backgroundColor = Colors.transparent;
                  foregroundColor = isDisabled
                      ? colorScheme.onSurface.withValues(alpha: 0.35)
                      : colorScheme.onSurface;
                  border = isCurrentMonth
                      ? Border.all(color: colorScheme.primary)
                      : Border.all(
                          color: colorScheme.outlineVariant.withValues(
                            alpha: 0.4,
                          ),
                        );
                }

                return Material(
                  color: backgroundColor,
                  borderRadius: BorderRadius.circular(12),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: isDisabled ? null : () => _onMonthTap(cellMonth),
                    child: Container(
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: border,
                      ),
                      child: Text(
                        _shortMonthFormat.format(DateTime(2000, month)),
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: foregroundColor,
                          fontWeight: isEndpoint
                              ? FontWeight.bold
                              : FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Cancel'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: () => Navigator.of(
                      context,
                    ).pop((start: _startMonth, end: _endMonth ?? _startMonth)),
                    child: const Text('Apply'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
