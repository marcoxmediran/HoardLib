import 'package:flutter/material.dart';
import 'package:hoardlib/core/utils/formatters.dart';
import 'package:hoardlib/features/stats/models/listening_stats.dart';
import 'package:hoardlib/features/stats/models/stats_story_theme.dart';
import 'package:hoardlib/features/stats/models/stats_time_range.dart';
import 'package:intl/intl.dart';

/// Fixed 9:16 Apple Music Replay–inspired Recap story card in an always-light solid palette.
class StatsStoryCardWidget extends StatelessWidget {
  const StatsStoryCardWidget({
    super.key,
    required this.stats,
    required this.theme,
    this.albumImageProviders = const {},
    this.artistImageProviders = const {},
  });

  /// Logical width matching 1080px when rasterized at 3.0x pixel ratio.
  static const double logicalWidth = 360;

  /// Logical height matching 1920px when rasterized at 3.0x pixel ratio.
  static const double logicalHeight = 640;

  static const Duration _animationDuration = Duration(milliseconds: 220);

  /// Canonical lookup key for an [ArtistStat] in [artistImageProviders].
  static String artistKey(ArtistStat artist) => artist.artistId > 0
      ? 'id:${artist.artistId}'
      : 'name:${artist.name.trim().toLowerCase()}';

  final ListeningStats stats;
  final StatsStoryTheme theme;
  final Map<int, ImageProvider> albumImageProviders;
  final Map<String, ImageProvider> artistImageProviders;

  @override
  Widget build(BuildContext context) {
    final numberFormat = NumberFormat.decimalPattern();
    final topAlbums = stats.topAlbums.take(3).toList();
    final topArtists = stats.topArtists.take(5).toList();
    final topTracks = stats.topTracks.take(5).toList();

    final isSubMinute = stats.totalDuration.inSeconds < 60;
    final heroValue = isSubMinute
        ? '${stats.totalDuration.inSeconds}'
        : numberFormat.format((stats.totalListenedMs / 60000).round());
    final heroUnit = isSubMinute ? 'SECONDS LISTENED' : 'MINUTES LISTENED';
    final playLabel = stats.totalPlays == 1 ? 'play' : 'plays';
    final playsSummary = '${numberFormat.format(stats.totalPlays)} $playLabel';

    return SizedBox(
      width: logicalWidth,
      height: logicalHeight,
      child: AnimatedContainer(
        duration: _animationDuration,
        curve: Curves.easeOutCubic,
        color: theme.backgroundColor,
        padding: const EdgeInsets.fromLTRB(20, 26, 20, 18),
        child: DefaultTextStyle.merge(
          style: TextStyle(
            decoration: TextDecoration.none,
            color: theme.onBackgroundPrimary,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHeader(),
              const SizedBox(height: 8),
              Text(
                heroValue,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 36,
                  fontWeight: FontWeight.w900,
                  height: 1.0,
                  letterSpacing: -1.2,
                  fontFeatures: const [FontFeature.tabularFigures()],
                  color: theme.onBackgroundPrimary,
                ),
              ),
              const SizedBox(height: 3),
              Row(
                children: [
                  Text(
                    heroUnit,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.0,
                      color: theme.onBackgroundSecondary,
                    ),
                  ),
                  Text(
                    '  •  $playsSummary',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      color: theme.onBackgroundMuted,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (topAlbums.isNotEmpty) ...[
                _buildTopAlbumsCard(topAlbums),
                const SizedBox(height: 8),
              ],
              if (topArtists.isNotEmpty) ...[
                _buildRankedListCard(
                  title: 'TOP ARTISTS',
                  items: [
                    for (var i = 0; i < topArtists.length; i++)
                      _RankedRowData(
                        rank: i + 1,
                        title: topArtists[i].name,
                        metric: _formatMetric(
                          playCount: topArtists[i].playCount,
                          duration: topArtists[i].totalDuration,
                        ),
                        imageProvider:
                            artistImageProviders[artistKey(topArtists[i])],
                        circularThumbnail: true,
                        fallbackIcon: Icons.person_rounded,
                      ),
                  ],
                ),
                const SizedBox(height: 8),
              ],
              if (topTracks.isNotEmpty)
                _buildRankedListCard(
                  title: 'TOP SONGS',
                  items: [
                    for (var i = 0; i < topTracks.length; i++)
                      _RankedRowData(
                        rank: i + 1,
                        title: topTracks[i].title,
                        metric: _formatMetric(
                          playCount: topTracks[i].playCount,
                          duration: topTracks[i].totalDuration,
                        ),
                        imageProvider:
                            albumImageProviders[topTracks[i].albumId],
                        circularThumbnail: false,
                        fallbackIcon: Icons.music_note_rounded,
                      ),
                  ],
                ),
              const Spacer(),
              _buildFooter(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Row(
      children: [
        Image.asset(
          'assets/icon/app_icon_monochrome.png',
          width: 16,
          height: 16,
          color: theme.accentColor,
          colorBlendMode: BlendMode.srcIn,
          errorBuilder: (_, _, _) =>
              Icon(Icons.album_rounded, size: 15, color: theme.accentColor),
        ),
        const SizedBox(width: 6),
        Text(
          'HOARDLIB RECAP',
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.1,
            color: theme.accentColor,
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Align(
            alignment: Alignment.centerRight,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: theme.accentContainer,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                stats.dateRangeLabel.toUpperCase(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.4,
                  color: theme.accentColor,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTopAlbumsCard(List<AlbumStat> albums) {
    return _StorySectionCard(
      theme: theme,
      title: 'TOP ALBUMS',
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < 3; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            Expanded(
              child: i < albums.length
                  ? _buildAlbumTile(rank: i + 1, album: albums[i])
                  : const SizedBox.shrink(),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildAlbumTile({required int rank, required AlbumStat album}) {
    final imageProvider = albumImageProviders[album.albumId];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Stack(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: SizedBox(
                width: 76,
                height: 76,
                child: _buildThumbnailImage(
                  imageProvider: imageProvider,
                  fallbackIcon: Icons.album_rounded,
                  fallbackIconSize: 28,
                ),
              ),
            ),
            Positioned(
              top: 4,
              left: 4,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 5,
                  vertical: 1.5,
                ),
                decoration: BoxDecoration(
                  color: rank == 1
                      ? theme.accentColor
                      : const Color(0xCC141416),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  '#$rank',
                  style: const TextStyle(
                    fontSize: 8.5,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          album.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w700,
            height: 1.15,
            color: theme.onBackgroundPrimary,
          ),
        ),
        Text(
          album.artistName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 9,
            fontWeight: FontWeight.w500,
            height: 1.15,
            color: theme.onBackgroundMuted,
          ),
        ),
      ],
    );
  }

  Widget _buildRankedListCard({
    required String title,
    required List<_RankedRowData> items,
  }) {
    return _StorySectionCard(
      theme: theme,
      title: title,
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [for (final item in items) _buildRankedRow(item)],
      ),
    );
  }

  Widget _buildRankedRow(_RankedRowData item) {
    final thumbnail = SizedBox.square(
      dimension: 18,
      child: _buildThumbnailImage(
        imageProvider: item.imageProvider,
        fallbackIcon: item.fallbackIcon,
        fallbackIconSize: 11,
      ),
    );

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          SizedBox(
            width: 15,
            child: Text(
              '${item.rank}',
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
                fontFeatures: const [FontFeature.tabularFigures()],
                color: item.rank == 1
                    ? theme.accentColor
                    : theme.onBackgroundMuted,
              ),
            ),
          ),
          if (item.circularThumbnail)
            ClipOval(child: thumbnail)
          else
            ClipRRect(borderRadius: BorderRadius.circular(4), child: thumbnail),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              item.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                height: 1.15,
                color: theme.onBackgroundPrimary,
              ),
            ),
          ),
          const SizedBox(width: 6),
          Text(
            item.metric,
            style: TextStyle(
              fontSize: 9.5,
              fontWeight: FontWeight.w600,
              fontFeatures: const [FontFeature.tabularFigures()],
              color: theme.onBackgroundMuted,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildThumbnailImage({
    required ImageProvider? imageProvider,
    required IconData fallbackIcon,
    required double fallbackIconSize,
  }) {
    if (imageProvider != null) {
      return Image(
        image: imageProvider,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _buildImageFallback(
          fallbackIcon: fallbackIcon,
          fallbackIconSize: fallbackIconSize,
        ),
      );
    }
    return _buildImageFallback(
      fallbackIcon: fallbackIcon,
      fallbackIconSize: fallbackIconSize,
    );
  }

  Widget _buildImageFallback({
    required IconData fallbackIcon,
    required double fallbackIconSize,
  }) {
    return ColoredBox(
      color: const Color(0x10000000),
      child: Center(
        child: Icon(
          fallbackIcon,
          size: fallbackIconSize,
          color: theme.onBackgroundMuted,
        ),
      ),
    );
  }

  Widget _buildFooter() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Image.asset(
          'assets/icon/app_icon_monochrome.png',
          width: 13,
          height: 13,
          color: theme.onBackgroundMuted,
          colorBlendMode: BlendMode.srcIn,
          errorBuilder: (_, _, _) => Icon(
            Icons.album_rounded,
            size: 12,
            color: theme.onBackgroundMuted,
          ),
        ),
        const SizedBox(width: 5),
        Text(
          'HoardLib',
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.3,
            color: theme.onBackgroundMuted,
          ),
        ),
      ],
    );
  }

  String _formatMetric({required int playCount, required Duration duration}) {
    return switch (stats.sortBy) {
      StatsSortBy.plays => '$playCount ${playCount == 1 ? 'play' : 'plays'}',
      StatsSortBy.duration => Formatters.formatListeningTime(duration),
    };
  }
}

class _StorySectionCard extends StatelessWidget {
  const _StorySectionCard({
    required this.theme,
    required this.title,
    required this.padding,
    required this.child,
  });

  final StatsStoryTheme theme;
  final String title;
  final EdgeInsets padding;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: theme.cardSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: theme.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 9.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.0,
              color: theme.accentColor,
            ),
          ),
          const SizedBox(height: 6),
          child,
        ],
      ),
    );
  }
}

class _RankedRowData {
  const _RankedRowData({
    required this.rank,
    required this.title,
    required this.metric,
    required this.imageProvider,
    required this.circularThumbnail,
    required this.fallbackIcon,
  });

  final int rank;
  final String title;
  final String metric;
  final ImageProvider? imageProvider;
  final bool circularThumbnail;
  final IconData fallbackIcon;
}
