import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hoardlib/core/utils/formatters.dart';
import 'package:hoardlib/core/widgets/album_cover_image.dart';
import 'package:hoardlib/features/library/presentation/widgets/artist_profile_image.dart';
import 'package:hoardlib/features/settings/providers/settings_providers.dart';
import 'package:hoardlib/features/stats/models/stats_time_range.dart';

/// View model for a single ranked entry inside [RankedStatsSection].
class RankedStatItem {
  const RankedStatItem({
    required this.rank,
    required this.title,
    required this.subtitle,
    required this.playCount,
    required this.totalListenedMs,
    required this.hasCover,
    required this.coverUrl,
    this.localCoverPath,
    this.artistImageName,
    required this.fallbackIcon,
    this.circularAvatar = false,
    this.onTap,
  });

  final int rank;
  final String title;
  final String subtitle;
  final int playCount;
  final int totalListenedMs;
  final bool hasCover;
  final String coverUrl;
  final String? localCoverPath;
  final String? artistImageName;
  final IconData fallbackIcon;
  final bool circularAvatar;
  final VoidCallback? onTap;
}

/// Reusable ranked leaderboard card used by Top Artists, Albums, and Tracks.
class RankedStatsSection extends ConsumerStatefulWidget {
  const RankedStatsSection({
    super.key,
    required this.title,
    required this.items,
    required this.sortBy,
    this.initialLimit = 5,
  });

  final String title;
  final List<RankedStatItem> items;
  final StatsSortBy sortBy;
  final int initialLimit;

  @override
  ConsumerState<RankedStatsSection> createState() => _RankedStatsSectionState();
}

class _RankedStatsSectionState extends ConsumerState<RankedStatsSection> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    if (widget.items.isEmpty) {
      return const SizedBox.shrink();
    }

    final theme = Theme.of(context);
    final apiClient = ref.watch(apiClientProvider);
    final hasOverflow = widget.items.length > widget.initialLimit;
    final visibleItems = _expanded
        ? widget.items
        : widget.items.take(widget.initialLimit).toList();

    final maxMetric = switch (widget.sortBy) {
      StatsSortBy.plays => widget.items.first.playCount.toDouble(),
      StatsSortBy.duration => widget.items.first.totalListenedMs.toDouble(),
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Row(
            children: [
              Text(
                widget.title,
                style: TextStyle(
                  fontSize: 12,
                  letterSpacing: 1.1,
                  fontWeight: FontWeight.bold,
                  color: theme.colorScheme.primary,
                ),
              ),
              const Spacer(),
              if (hasOverflow)
                TextButton(
                  onPressed: () => setState(() => _expanded = !_expanded),
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                  child: Text(
                    _expanded
                        ? 'Show top ${widget.initialLimit}'
                        : 'Show all (${widget.items.length})',
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Card(
          child: Column(
            children: [
              for (var i = 0; i < visibleItems.length; i++) ...[
                if (i > 0)
                  Divider(
                    height: 1,
                    indent: 72,
                    color: theme.colorScheme.outlineVariant.withValues(
                      alpha: 0.5,
                    ),
                  ),
                _RankedStatRow(
                  item: visibleItems[i],
                  sortBy: widget.sortBy,
                  maxMetric: maxMetric,
                  resolvedCoverUrl:
                      visibleItems[i].artistImageName == null &&
                          visibleItems[i].coverUrl.isNotEmpty
                      ? apiClient.resolveUrl(visibleItems[i].coverUrl)
                      : null,
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _RankedStatRow extends StatelessWidget {
  const _RankedStatRow({
    required this.item,
    required this.sortBy,
    required this.maxMetric,
    required this.resolvedCoverUrl,
  });

  final RankedStatItem item;
  final StatsSortBy sortBy;
  final double maxMetric;
  final String? resolvedCoverUrl;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final currentMetric = switch (sortBy) {
      StatsSortBy.plays => item.playCount.toDouble(),
      StatsSortBy.duration => item.totalListenedMs.toDouble(),
    };
    final progress = maxMetric > 0
        ? (currentMetric / maxMetric).clamp(0.0, 1.0)
        : 0.0;

    final playLabel = item.playCount == 1
        ? '1 play'
        : '${item.playCount} plays';
    final durationLabel = Formatters.formatListeningTime(
      Duration(milliseconds: item.totalListenedMs),
    );
    final metricSummary = switch (sortBy) {
      StatsSortBy.plays => '$playLabel • $durationLabel',
      StatsSortBy.duration => '$durationLabel • $playLabel',
    };

    final cover = SizedBox(
      width: 44,
      height: 44,
      child: item.artistImageName != null
          ? ArtistProfileImage(
              artistName: item.artistImageName!,
              fallbackLocalCoverPath: item.localCoverPath,
              fallbackHasCover: item.hasCover,
              fallbackCoverUrl: item.coverUrl,
              fallbackIconSize: 22,
              alignment: const Alignment(0, -0.2),
              showLoadingSpinner: false,
            )
          : AlbumCoverImage(
              localCoverPath: item.localCoverPath,
              hasCover: item.hasCover,
              resolvedCoverUrl: resolvedCoverUrl,
              fallbackIcon: item.fallbackIcon,
              fallbackIconSize: 22,
              showLoadingSpinner: false,
            ),
    );

    return InkWell(
      onTap: item.onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            SizedBox(
              width: 24,
              child: Text(
                '${item.rank}',
                textAlign: TextAlign.center,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: item.rank <= 3
                      ? FontWeight.w800
                      : FontWeight.w600,
                  color: item.rank == 1
                      ? theme.colorScheme.primary
                      : theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            const SizedBox(width: 10),
            item.circularAvatar
                ? ClipOval(child: cover)
                : ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: cover,
                  ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    item.subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 4,
                      backgroundColor:
                          theme.colorScheme.surfaceContainerHighest,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Text(
              metricSummary,
              style: theme.textTheme.labelMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
