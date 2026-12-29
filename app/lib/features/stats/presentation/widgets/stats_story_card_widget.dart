import 'package:flutter/material.dart';
import 'package:hoardlib/core/utils/formatters.dart';
import 'package:hoardlib/features/stats/models/listening_stats.dart';
import 'package:hoardlib/features/stats/models/stats_story_theme.dart';
import 'package:hoardlib/features/stats/models/stats_time_range.dart';
import 'package:intl/intl.dart';

/// Fixed 9:16 Apple Music Replay–inspired Recap story card supporting Style A, Style B, and Style C layouts.
class StatsStoryCardWidget extends StatelessWidget {
  const StatsStoryCardWidget({
    super.key,
    required this.stats,
    required this.theme,
    this.layout = StatsStoryLayout.editorialAlbums,
    this.albumImageProviders = const {},
    this.artistImageProviders = const {},
    this.artistFallbackImageProviders = const {},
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
  final StatsStoryLayout layout;
  final Map<int, ImageProvider> albumImageProviders;
  final Map<String, ImageProvider> artistImageProviders;
  final Map<String, ImageProvider> artistFallbackImageProviders;

  @override
  Widget build(BuildContext context) {
    final numberFormat = NumberFormat.decimalPattern();
    final isSubMinute = stats.totalDuration.inSeconds < 60;
    final heroValue = isSubMinute
        ? '${stats.totalDuration.inSeconds}'
        : numberFormat.format((stats.totalListenedMs / 60000).round());
    final heroUnit = isSubMinute
        ? (stats.totalDuration.inSeconds == 1 ? 'second' : 'seconds')
        : ((stats.totalListenedMs / 60000).round() == 1 ? 'minute' : 'minutes');
    final playLabel = stats.totalPlays == 1 ? 'play' : 'plays';
    final playsSummary = '${numberFormat.format(stats.totalPlays)} $playLabel';
    final heroSummary = '$heroValue $heroUnit  •  $playsSummary';

    final isDetailed = layout == StatsStoryLayout.detailed;

    return SizedBox(
      width: logicalWidth,
      height: logicalHeight,
      child: ClipRect(
        child: Stack(
          fit: StackFit.expand,
          children: [
            _AtmosphericBackdrop(theme: theme, duration: _animationDuration),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 14),
              child: DefaultTextStyle.merge(
                style: TextStyle(
                  decoration: TextDecoration.none,
                  color: theme.onBackgroundPrimary,
                ),
                child: Column(
                  children: [
                    _buildTopBar(),
                    const SizedBox(height: 10),
                    _buildCenteredHero(heroSummary),
                    SizedBox(height: isDetailed ? 10 : 14),
                    Expanded(
                      child: switch (layout) {
                        StatsStoryLayout.editorial => _buildEditorialBody(),
                        StatsStoryLayout.editorialAlbums =>
                          _buildEditorialAlbumsBody(),
                        StatsStoryLayout.detailed => _buildDetailedBody(
                          numberFormat,
                        ),
                      },
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopBar() {
    return Row(
      children: [
        Text(
          'Recap',
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.4,
            color: theme.onBackgroundPrimary,
          ),
        ),
        const Spacer(),
        Image.asset(
          'assets/icon/app_icon_monochrome.png',
          width: 14,
          height: 14,
          color: theme.onBackgroundPrimary,
          colorBlendMode: BlendMode.srcIn,
          errorBuilder: (_, _, _) => Icon(
            Icons.album_rounded,
            size: 14,
            color: theme.onBackgroundPrimary,
          ),
        ),
        const SizedBox(width: 5),
        Text(
          'HoardLib',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.2,
            color: theme.onBackgroundPrimary,
          ),
        ),
      ],
    );
  }

  Widget _buildCenteredHero(String heroSummary) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: double.infinity,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              stats.dateRangeLabel,
              maxLines: 1,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w900,
                height: 1.08,
                letterSpacing: -0.9,
                color: theme.onBackgroundPrimary,
              ),
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          heroSummary,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            fontFeatures: const [FontFeature.tabularFigures()],
            color: theme.onBackgroundSecondary,
          ),
        ),
      ],
    );
  }

  Widget _buildEditorialBody() {
    final topArtists = stats.topArtists.take(3).toList();
    final topTracks = stats.topTracks.take(3).toList();
    final topAlbums = stats.topAlbums.take(3).toList();

    final sections = <Widget>[
      if (topArtists.isNotEmpty)
        _EditorialSectionBand(
          title: 'Top Artists',
          artworkSize: 126,
          circularArtwork: true,
          imageProvider: artistImageProviders[artistKey(topArtists.first)],
          fallbackImageProvider:
              artistFallbackImageProviders[artistKey(topArtists.first)],
          fallbackIcon: Icons.person_rounded,
          theme: theme,
          rows: [
            for (var i = 0; i < topArtists.length; i++)
              _EditorialRowData(
                rank: i + 1,
                title: topArtists[i].name,
                subtitle: _formatMetric(
                  playCount: topArtists[i].playCount,
                  duration: topArtists[i].totalDuration,
                ),
              ),
          ],
        ),
      if (topTracks.isNotEmpty)
        _EditorialSectionBand(
          title: 'Top Songs',
          artworkSize: 122,
          circularArtwork: false,
          imageProvider: albumImageProviders[topTracks.first.albumId],
          fallbackIcon: Icons.music_note_rounded,
          theme: theme,
          rows: [
            for (var i = 0; i < topTracks.length; i++)
              _EditorialRowData(
                rank: i + 1,
                title: topTracks[i].title,
                subtitle: topTracks[i].artistName,
              ),
          ],
        ),
      if (topAlbums.isNotEmpty)
        _EditorialSectionBand(
          title: 'Top Albums',
          artworkSize: 122,
          circularArtwork: false,
          imageProvider: albumImageProviders[topAlbums.first.albumId],
          fallbackIcon: Icons.album_rounded,
          theme: theme,
          rows: [
            for (var i = 0; i < topAlbums.length; i++)
              _EditorialRowData(
                rank: i + 1,
                title: topAlbums[i].title,
                subtitle: topAlbums[i].artistName,
              ),
          ],
        ),
    ];

    return Column(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: sections,
    );
  }

  Widget _buildEditorialAlbumsBody() {
    final topArtists = stats.topArtists.take(5).toList();
    final topAlbums = stats.topAlbums.take(5).toList();

    final sections = <Widget>[
      if (topArtists.isNotEmpty)
        _EditorialCascadeSectionBand(
          title: 'Top Artists',
          circularArtwork: true,
          fallbackIcon: Icons.person_rounded,
          theme: theme,
          artworks: [
            for (final artist in topArtists.take(3))
              _CascadeArtworkData(
                imageProvider: artistImageProviders[artistKey(artist)],
                fallbackImageProvider:
                    artistFallbackImageProviders[artistKey(artist)],
              ),
          ],
          rows: [
            for (var i = 0; i < topArtists.length; i++)
              _EditorialRowData(
                rank: i + 1,
                title: topArtists[i].name,
                subtitle: _formatMetric(
                  playCount: topArtists[i].playCount,
                  duration: topArtists[i].totalDuration,
                ),
              ),
          ],
        ),
      if (topAlbums.isNotEmpty)
        _EditorialCascadeSectionBand(
          title: 'Top Albums',
          circularArtwork: false,
          fallbackIcon: Icons.album_rounded,
          theme: theme,
          artworks: [
            for (final album in topAlbums.take(3))
              _CascadeArtworkData(
                imageProvider: albumImageProviders[album.albumId],
              ),
          ],
          rows: [
            for (var i = 0; i < topAlbums.length; i++)
              _EditorialRowData(
                rank: i + 1,
                title: topAlbums[i].title,
                subtitle: topAlbums[i].artistName,
              ),
          ],
        ),
    ];

    return Column(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: sections,
    );
  }

  Widget _buildDetailedBody(NumberFormat numberFormat) {
    final topAlbums = stats.topAlbums.take(3).toList();
    final topArtists = stats.topArtists.take(5).toList();
    final topTracks = stats.topTracks.take(5).toList();

    final sections = <Widget>[
      if (topAlbums.isNotEmpty)
        _buildDetailedAlbumsSection(topAlbums, numberFormat),
      if (topArtists.isNotEmpty)
        _buildDetailedRankedSection(
          title: 'Top Artists',
          totalLabel:
              '${numberFormat.format(stats.uniqueArtists)} ${stats.uniqueArtists == 1 ? 'artist' : 'artists'}',
          items: [
            for (var i = 0; i < topArtists.length; i++)
              _DetailedRowData(
                rank: i + 1,
                title: topArtists[i].name,
                metric: _formatMetric(
                  playCount: topArtists[i].playCount,
                  duration: topArtists[i].totalDuration,
                ),
                imageProvider: artistImageProviders[artistKey(topArtists[i])],
                fallbackImageProvider:
                    artistFallbackImageProviders[artistKey(topArtists[i])],
                circularThumbnail: true,
                fallbackIcon: Icons.person_rounded,
              ),
          ],
        ),
      if (topTracks.isNotEmpty)
        _buildDetailedRankedSection(
          title: 'Top Songs',
          totalLabel:
              '${numberFormat.format(stats.uniqueTracks)} ${stats.uniqueTracks == 1 ? 'song' : 'songs'}',
          items: [
            for (var i = 0; i < topTracks.length; i++)
              _DetailedRowData(
                rank: i + 1,
                title: topTracks[i].title,
                subtitle: topTracks[i].artistName,
                metric: _formatMetric(
                  playCount: topTracks[i].playCount,
                  duration: topTracks[i].totalDuration,
                ),
                imageProvider: albumImageProviders[topTracks[i].albumId],
                circularThumbnail: false,
                fallbackIcon: Icons.music_note_rounded,
              ),
          ],
        ),
    ];

    return Column(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: sections,
    );
  }

  Widget _buildDetailedAlbumsSection(
    List<AlbumStat> albums,
    NumberFormat numberFormat,
  ) {
    return _DetailedPosterSection(
      theme: theme,
      title: 'Top Albums',
      totalLabel:
          '${numberFormat.format(stats.uniqueAlbums)} ${stats.uniqueAlbums == 1 ? 'album' : 'albums'}',
      headerSpacing: 7,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < 3; i++) ...[
            if (i > 0) const SizedBox(width: 14),
            Expanded(
              child: i < albums.length
                  ? _buildDetailedAlbumTile(rank: i + 1, album: albums[i])
                  : const SizedBox.shrink(),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildDetailedAlbumTile({
    required int rank,
    required AlbumStat album,
  }) {
    final imageProvider = albumImageProviders[album.albumId];
    final isDark = theme.brightness == Brightness.dark;
    final borderRadius = BorderRadius.circular(10);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        AspectRatio(
          aspectRatio: 1,
          child: Container(
            decoration: BoxDecoration(
              borderRadius: borderRadius,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.38 : 0.14),
                  blurRadius: 12,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            foregroundDecoration: BoxDecoration(
              borderRadius: borderRadius,
              border: Border.all(
                color: theme.onBackgroundPrimary.withValues(
                  alpha: isDark ? 0.12 : 0.08,
                ),
                width: 0.75,
              ),
            ),
            child: ClipRRect(
              borderRadius: borderRadius,
              child: _StoryThumbnailImage(
                imageProvider: imageProvider,
                fallbackIcon: Icons.album_rounded,
                fallbackIconSize: 28,
                theme: theme,
              ),
            ),
          ),
        ),
        const SizedBox(height: 5),
        Row(
          children: [
            Text(
              '$rank.',
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                fontFeatures: const [FontFeature.tabularFigures()],
                color: theme.onBackgroundMuted,
              ),
            ),
            const SizedBox(width: 3),
            Expanded(
              child: Text(
                album.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  height: 1.15,
                  color: theme.onBackgroundPrimary,
                ),
              ),
            ),
          ],
        ),
        Text(
          album.artistName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 9.5,
            fontWeight: FontWeight.w500,
            height: 1.15,
            color: theme.onBackgroundMuted,
          ),
        ),
      ],
    );
  }

  Widget _buildDetailedRankedSection({
    required String title,
    required String totalLabel,
    required List<_DetailedRowData> items,
  }) {
    return _DetailedPosterSection(
      theme: theme,
      title: title,
      totalLabel: totalLabel,
      headerSpacing: 5,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [for (final item in items) _buildDetailedRow(item)],
      ),
    );
  }

  Widget _buildDetailedRow(_DetailedRowData item) {
    final hasSubtitle = item.subtitle != null && item.subtitle!.isNotEmpty;
    const thumbSize = 24.0;
    final isDark = theme.brightness == Brightness.dark;
    final rimColor = theme.onBackgroundPrimary.withValues(
      alpha: isDark ? 0.12 : 0.08,
    );
    final borderRadius = item.circularThumbnail
        ? null
        : BorderRadius.circular(5);

    final image = _StoryThumbnailImage(
      imageProvider: item.imageProvider,
      fallbackImageProvider: item.fallbackImageProvider,
      alignment: item.circularThumbnail
          ? const Alignment(0, -0.2)
          : Alignment.center,
      fallbackIcon: item.fallbackIcon,
      fallbackIconSize: 13,
      theme: theme,
    );

    final thumbnail = Container(
      width: thumbSize,
      height: thumbSize,
      foregroundDecoration: BoxDecoration(
        shape: item.circularThumbnail ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: borderRadius,
        border: Border.all(color: rimColor, width: 0.75),
      ),
      child: item.circularThumbnail
          ? ClipOval(child: image)
          : ClipRRect(borderRadius: borderRadius!, child: image),
    );

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          SizedBox(
            width: 16,
            child: Text(
              '${item.rank}',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                fontFeatures: const [FontFeature.tabularFigures()],
                color: theme.onBackgroundMuted,
              ),
            ),
          ),
          thumbnail,
          const SizedBox(width: 9),
          Expanded(
            child: hasSubtitle
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        item.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          height: 1.12,
                          color: theme.onBackgroundPrimary,
                        ),
                      ),
                      Text(
                        item.subtitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w500,
                          height: 1.12,
                          color: theme.onBackgroundMuted,
                        ),
                      ),
                    ],
                  )
                : Text(
                    item.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      height: 1.15,
                      color: theme.onBackgroundPrimary,
                    ),
                  ),
          ),
          const SizedBox(width: 6),
          Text(
            item.metric,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              fontFeatures: const [FontFeature.tabularFigures()],
              color: theme.onBackgroundMuted,
            ),
          ),
        ],
      ),
    );
  }

  String _formatMetric({required int playCount, required Duration duration}) {
    return switch (stats.sortBy) {
      StatsSortBy.plays => '$playCount ${playCount == 1 ? 'play' : 'plays'}',
      StatsSortBy.duration => Formatters.formatListeningTime(duration),
    };
  }
}

class _AtmosphericBackdrop extends StatelessWidget {
  const _AtmosphericBackdrop({required this.theme, required this.duration});

  final StatsStoryTheme theme;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    final isLight = theme.brightness == Brightness.light;
    final topLeftAlpha = isLight ? 0.56 : 0.72;
    final topRightAlpha = isLight ? 0.54 : 0.68;
    final bottomAlpha = isLight ? 0.40 : 0.58;

    return Stack(
      fit: StackFit.expand,
      children: [
        AnimatedContainer(
          duration: duration,
          curve: Curves.easeOutCubic,
          color: theme.backgroundColor,
        ),
        Positioned(
          top: -110,
          left: -120,
          width: 340,
          height: 340,
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  theme.glowTopLeft.withValues(alpha: topLeftAlpha),
                  theme.glowTopLeft.withValues(alpha: 0),
                ],
              ),
            ),
          ),
        ),
        Positioned(
          top: -90,
          right: -110,
          width: 320,
          height: 320,
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  theme.glowTopRight.withValues(alpha: topRightAlpha),
                  theme.glowTopRight.withValues(alpha: 0),
                ],
              ),
            ),
          ),
        ),
        if (isLight)
          Positioned(
            top: 120,
            left: -170,
            width: 260,
            height: 380,
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    theme.glowTopLeft.withValues(alpha: 0.36),
                    theme.glowTopLeft.withValues(alpha: 0),
                  ],
                ),
              ),
            ),
          ),
        Positioned(
          bottom: -150,
          left: -60,
          right: -60,
          height: 300,
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  theme.glowBottom.withValues(alpha: bottomAlpha),
                  theme.glowBottom.withValues(alpha: 0),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _EditorialSectionBand extends StatelessWidget {
  const _EditorialSectionBand({
    required this.title,
    required this.artworkSize,
    required this.circularArtwork,
    required this.imageProvider,
    this.fallbackImageProvider,
    required this.fallbackIcon,
    required this.theme,
    required this.rows,
  });

  final String title;
  final double artworkSize;
  final bool circularArtwork;
  final ImageProvider? imageProvider;
  final ImageProvider? fallbackImageProvider;
  final IconData fallbackIcon;
  final StatsStoryTheme theme;
  final List<_EditorialRowData> rows;

  @override
  Widget build(BuildContext context) {
    final shadowAlpha = theme.brightness == Brightness.dark ? 0.42 : 0.16;
    final artworkChild = Container(
      width: artworkSize,
      height: artworkSize,
      decoration: BoxDecoration(
        shape: circularArtwork ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: circularArtwork ? null : BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: shadowAlpha),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: circularArtwork
          ? ClipOval(
              child: _StoryThumbnailImage(
                imageProvider: imageProvider,
                fallbackImageProvider: fallbackImageProvider,
                alignment: const Alignment(0, -0.2),
                fallbackIcon: fallbackIcon,
                fallbackIconSize: 38,
                theme: theme,
              ),
            )
          : ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: _StoryThumbnailImage(
                imageProvider: imageProvider,
                fallbackImageProvider: fallbackImageProvider,
                fallbackIcon: fallbackIcon,
                fallbackIconSize: 38,
                theme: theme,
              ),
            ),
    );

    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.centerLeft,
      children: [
        Positioned(right: -42, child: artworkChild),
        Padding(
          padding: const EdgeInsets.only(right: 100),
          child: _EditorialRankedList(
            title: title,
            rows: rows,
            theme: theme,
            titleSpacing: 6,
            rowSpacing: 5,
          ),
        ),
      ],
    );
  }
}

class _EditorialCascadeSectionBand extends StatelessWidget {
  const _EditorialCascadeSectionBand({
    required this.title,
    required this.circularArtwork,
    required this.fallbackIcon,
    required this.theme,
    required this.artworks,
    required this.rows,
  });

  final String title;
  final bool circularArtwork;
  final IconData fallbackIcon;
  final StatsStoryTheme theme;
  final List<_CascadeArtworkData> artworks;
  final List<_EditorialRowData> rows;

  @override
  Widget build(BuildContext context) {
    final clusterHeight = artworks.length >= 3
        ? 176.0
        : (artworks.length == 2 ? 142.0 : 118.0);

    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: clusterHeight),
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.centerLeft,
        children: [
          Positioned(
            right: -28,
            child: _CascadeArtworkStack(
              artworks: artworks,
              clusterHeight: clusterHeight,
              circularArtwork: circularArtwork,
              fallbackIcon: fallbackIcon,
              theme: theme,
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 112),
            child: _EditorialRankedList(
              title: title,
              rows: rows,
              theme: theme,
              titleSpacing: 8,
              rowSpacing: 6,
            ),
          ),
        ],
      ),
    );
  }
}

class _CascadeArtworkStack extends StatelessWidget {
  const _CascadeArtworkStack({
    required this.artworks,
    required this.clusterHeight,
    required this.circularArtwork,
    required this.fallbackIcon,
    required this.theme,
  });

  final List<_CascadeArtworkData> artworks;
  final double clusterHeight;
  final bool circularArtwork;
  final IconData fallbackIcon;
  final StatsStoryTheme theme;

  @override
  Widget build(BuildContext context) {
    final children = switch (artworks.length) {
      0 => const <Widget>[],
      1 => [
        Positioned(
          top: 0,
          right: 0,
          child: _buildArtworkTile(
            artwork: artworks[0],
            size: 118,
            fallbackIconSize: 38,
          ),
        ),
      ],
      2 => [
        Positioned(
          top: 66,
          left: 0,
          child: _buildArtworkTile(
            artwork: artworks[1],
            size: 76,
            fallbackIconSize: 26,
          ),
        ),
        Positioned(
          top: 0,
          right: 0,
          child: _buildArtworkTile(
            artwork: artworks[0],
            size: 102,
            fallbackIconSize: 34,
          ),
        ),
      ],
      _ => [
        Positioned(
          top: 114,
          right: 6,
          child: _buildArtworkTile(
            artwork: artworks[2],
            size: 62,
            fallbackIconSize: 22,
          ),
        ),
        Positioned(
          top: 66,
          left: 0,
          child: _buildArtworkTile(
            artwork: artworks[1],
            size: 76,
            fallbackIconSize: 26,
          ),
        ),
        Positioned(
          top: 0,
          right: 0,
          child: _buildArtworkTile(
            artwork: artworks[0],
            size: 102,
            fallbackIconSize: 34,
          ),
        ),
      ],
    };

    return SizedBox(
      width: 128,
      height: clusterHeight,
      child: Stack(clipBehavior: Clip.none, children: children),
    );
  }

  Widget _buildArtworkTile({
    required _CascadeArtworkData artwork,
    required double size,
    required double fallbackIconSize,
  }) {
    final isDark = theme.brightness == Brightness.dark;
    final shadowAlpha = isDark ? 0.42 : 0.16;
    final borderRadius = circularArtwork
        ? null
        : BorderRadius.circular(size * 0.15);
    final borderColor = theme.backgroundColor.withValues(
      alpha: isDark ? 0.55 : 0.75,
    );

    final image = _StoryThumbnailImage(
      imageProvider: artwork.imageProvider,
      fallbackImageProvider: artwork.fallbackImageProvider,
      alignment: circularArtwork ? const Alignment(0, -0.2) : Alignment.center,
      fallbackIcon: fallbackIcon,
      fallbackIconSize: fallbackIconSize,
      theme: theme,
    );

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: circularArtwork ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: borderRadius,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: shadowAlpha),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      foregroundDecoration: BoxDecoration(
        shape: circularArtwork ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: borderRadius,
        border: Border.all(color: borderColor, width: 1.5),
      ),
      child: circularArtwork
          ? ClipOval(child: image)
          : ClipRRect(borderRadius: borderRadius!, child: image),
    );
  }
}

class _EditorialRankedList extends StatelessWidget {
  const _EditorialRankedList({
    required this.title,
    required this.rows,
    required this.theme,
    required this.titleSpacing,
    required this.rowSpacing,
  });

  final String title;
  final List<_EditorialRowData> rows;
  final StatsStoryTheme theme;
  final double titleSpacing;
  final double rowSpacing;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.3,
            color: theme.onBackgroundPrimary,
          ),
        ),
        SizedBox(height: titleSpacing),
        for (var i = 0; i < rows.length; i++) ...[
          if (i > 0) SizedBox(height: rowSpacing),
          _buildRow(rows[i]),
        ],
      ],
    );
  }

  Widget _buildRow(_EditorialRowData row) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 15,
          child: Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Text(
              '${row.rank}',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                fontFeatures: const [FontFeature.tabularFigures()],
                color: theme.onBackgroundMuted,
              ),
            ),
          ),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                row.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  height: 1.15,
                  letterSpacing: -0.2,
                  color: theme.onBackgroundPrimary,
                ),
              ),
              if (row.subtitle != null && row.subtitle!.isNotEmpty)
                Text(
                  row.subtitle!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w500,
                    height: 1.15,
                    color: theme.onBackgroundMuted,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _DetailedPosterSection extends StatelessWidget {
  const _DetailedPosterSection({
    required this.theme,
    required this.title,
    required this.totalLabel,
    required this.headerSpacing,
    required this.child,
  });

  final StatsStoryTheme theme;
  final String title;
  final String totalLabel;
  final double headerSpacing;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Text(
              title,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.25,
                color: theme.onBackgroundPrimary,
              ),
            ),
            const Spacer(),
            Text(
              totalLabel,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                fontFeatures: const [FontFeature.tabularFigures()],
                color: theme.onBackgroundMuted,
              ),
            ),
          ],
        ),
        SizedBox(height: headerSpacing),
        child,
      ],
    );
  }
}

class _StoryThumbnailImage extends StatelessWidget {
  const _StoryThumbnailImage({
    required this.imageProvider,
    this.fallbackImageProvider,
    this.alignment = Alignment.center,
    required this.fallbackIcon,
    required this.fallbackIconSize,
    required this.theme,
  });

  final ImageProvider? imageProvider;
  final ImageProvider? fallbackImageProvider;
  final AlignmentGeometry alignment;
  final IconData fallbackIcon;
  final double fallbackIconSize;
  final StatsStoryTheme theme;

  @override
  Widget build(BuildContext context) {
    final primary = imageProvider;
    final secondary = fallbackImageProvider;

    if (primary != null) {
      return Image(
        image: primary,
        fit: BoxFit.cover,
        alignment: alignment,
        errorBuilder: (_, _, _) => secondary != null && secondary != primary
            ? Image(
                image: secondary,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => _buildFallback(),
              )
            : _buildFallback(),
      );
    }
    if (secondary != null) {
      return Image(
        image: secondary,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _buildFallback(),
      );
    }
    return _buildFallback();
  }

  Widget _buildFallback() {
    return ColoredBox(
      color: theme.brightness == Brightness.dark
          ? const Color(0x1EFFFFFF)
          : const Color(0x10000000),
      child: Center(
        child: Icon(
          fallbackIcon,
          size: fallbackIconSize,
          color: theme.onBackgroundMuted,
        ),
      ),
    );
  }
}

class _CascadeArtworkData {
  const _CascadeArtworkData({
    required this.imageProvider,
    this.fallbackImageProvider,
  });

  final ImageProvider? imageProvider;
  final ImageProvider? fallbackImageProvider;
}

class _EditorialRowData {
  const _EditorialRowData({
    required this.rank,
    required this.title,
    this.subtitle,
  });

  final int rank;
  final String title;
  final String? subtitle;
}

class _DetailedRowData {
  const _DetailedRowData({
    required this.rank,
    required this.title,
    this.subtitle,
    required this.metric,
    required this.imageProvider,
    this.fallbackImageProvider,
    required this.circularThumbnail,
    required this.fallbackIcon,
  });

  final int rank;
  final String title;
  final String? subtitle;
  final String metric;
  final ImageProvider? imageProvider;
  final ImageProvider? fallbackImageProvider;
  final bool circularThumbnail;
  final IconData fallbackIcon;
}
