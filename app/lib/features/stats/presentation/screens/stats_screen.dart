import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hoardlib/core/utils/error_formatter.dart';
import 'package:hoardlib/core/widgets/app_error_view.dart';
import 'package:hoardlib/features/library/presentation/screens/artist_detail_screen.dart';
import 'package:hoardlib/features/stats/models/listening_stats.dart';
import 'package:hoardlib/features/stats/models/stats_time_range.dart';
import 'package:hoardlib/features/stats/presentation/widgets/share_stats_story_sheet.dart';
import 'package:hoardlib/features/stats/presentation/widgets/stats_overview_card.dart';
import 'package:hoardlib/features/stats/presentation/widgets/stats_time_range_bar.dart';
import 'package:hoardlib/features/stats/presentation/widgets/top_albums_section.dart';
import 'package:hoardlib/features/stats/presentation/widgets/top_artists_section.dart';
import 'package:hoardlib/features/stats/presentation/widgets/top_tracks_section.dart';
import 'package:hoardlib/features/stats/providers/stats_providers.dart';

/// Displays local listening Recap statistics with time-window filtering.
class StatsScreen extends ConsumerWidget {
  const StatsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final statsAsync = ref.watch(listeningStatsProvider);
    final historyAsync = ref.watch(listeningHistoryProvider);
    final filter = ref.watch(statsTimeFilterProvider);
    final sortBy = ref.watch(statsSortByProvider);
    final now = ref.watch(statsClockProvider)();
    final totalHistoryCount = historyAsync.value?.length ?? 0;

    return Scaffold(
      body: Column(
        children: [
          const SizedBox(height: 12),
          const StatsTimeRangeBar(),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    filter.formatDateRangeLabel(now),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                SegmentedButton<StatsSortBy>(
                  showSelectedIcon: false,
                  style: const ButtonStyle(
                    visualDensity: VisualDensity.compact,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  segments: const [
                    ButtonSegment(
                      value: StatsSortBy.plays,
                      label: Text('Plays'),
                    ),
                    ButtonSegment(
                      value: StatsSortBy.duration,
                      label: Text('Time'),
                    ),
                  ],
                  selected: {sortBy},
                  onSelectionChanged: (selection) {
                    ref
                        .read(statsSortByProvider.notifier)
                        .setSortBy(selection.first);
                  },
                ),
              ],
            ),
          ),
          Expanded(
            child: statsAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, _) => AppErrorView(
                icon: Icons.error_outline_rounded,
                iconColor: theme.colorScheme.error,
                title: 'Could Not Load Stats',
                message: AppErrorFormatter.format(
                  error,
                  fallback: 'Unable to read your local listening history.',
                ),
                actionLabel: 'Retry',
                actionIcon: Icons.refresh_rounded,
                onAction: () =>
                    ref.read(listeningHistoryProvider.notifier).reload(),
              ),
              data: (stats) {
                if (stats.isEmpty) {
                  return _EmptyStatsView(
                    hasAnyHistory: totalHistoryCount > 0,
                    onViewAllTime: () {
                      ref
                          .read(statsTimeFilterProvider.notifier)
                          .setFilter(
                            const StatsTimeFilter(
                              preset: StatsTimeRangePreset.allTime,
                            ),
                          );
                    },
                  );
                }
                return _PopulatedStatsView(stats: stats);
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _PopulatedStatsView extends StatelessWidget {
  const _PopulatedStatsView({required this.stats});

  final ListeningStats stats;

  @override
  Widget build(BuildContext context) {
    final topArtist = stats.topArtists.firstOrNull;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: [
        StatsOverviewCard(
          stats: stats,
          onShareTap: () =>
              showShareStatsStorySheet(context: context, stats: stats),
          onTopArtistTap: topArtist != null && topArtist.artistId > 0
              ? () {
                  Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => ArtistDetailScreen(
                        artistId: topArtist.artistId,
                        artistName: topArtist.name,
                      ),
                    ),
                  );
                }
              : null,
        ),
        const SizedBox(height: 20),
        TopArtistsSection(artists: stats.topArtists, sortBy: stats.sortBy),
        const SizedBox(height: 20),
        TopAlbumsSection(albums: stats.topAlbums, sortBy: stats.sortBy),
        const SizedBox(height: 20),
        TopTracksSection(tracks: stats.topTracks, sortBy: stats.sortBy),
      ],
    );
  }
}

class _EmptyStatsView extends StatelessWidget {
  const _EmptyStatsView({
    required this.hasAnyHistory,
    required this.onViewAllTime,
  });

  final bool hasAnyHistory;
  final VoidCallback onViewAllTime;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.bar_chart_rounded,
              size: 56,
              color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.6),
            ),
            const SizedBox(height: 16),
            Text(
              hasAnyHistory
                  ? 'No Plays in This Period'
                  : 'No Listening Stats Yet',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              hasAnyHistory
                  ? 'Try another time range to see your listening history.'
                  : 'Tracks you listen to for at least 30 seconds will automatically appear here.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
            if (hasAnyHistory) ...[
              const SizedBox(height: 16),
              FilledButton.tonal(
                onPressed: onViewAllTime,
                child: const Text('View All Time'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
