import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hoardlib/core/utils/error_formatter.dart';
import 'package:hoardlib/core/widgets/album_cover_image.dart';
import 'package:hoardlib/core/widgets/alphabetical_scrubber.dart';
import 'package:hoardlib/core/widgets/app_error_view.dart';
import 'package:hoardlib/core/widgets/server_unreachable_view.dart';
import 'package:hoardlib/features/downloads/providers/downloads_providers.dart';
import 'package:hoardlib/features/library/models/album.dart';
import 'package:hoardlib/features/library/models/artist.dart';
import 'package:hoardlib/features/library/presentation/screens/album_detail_screen.dart';
import 'package:hoardlib/features/library/presentation/widgets/album_card.dart';
import 'package:hoardlib/features/library/presentation/widgets/artist_profile_image.dart';
import 'package:hoardlib/features/library/presentation/widgets/random_album_sheet.dart';
import 'package:hoardlib/features/library/providers/library_providers.dart';
import 'package:hoardlib/features/player/providers/audio_providers.dart';
import 'package:hoardlib/features/settings/providers/settings_providers.dart';

enum _ArtistAlbumSort {
  newest('Newest'),
  oldest('Oldest'),
  title('Title (A–Z)');

  const _ArtistAlbumSort(this.label);

  final String label;
}

/// Displays an artist's hero profile, latest library release, and discography.
class ArtistDetailScreen extends ConsumerWidget {
  const ArtistDetailScreen({
    super.key,
    required this.artistId,
    required this.artistName,
    this.initialArtist,
  });

  final int artistId;
  final String artistName;
  final Artist? initialArtist;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final artistAsync = ref.watch(artistDetailProvider(artistId));
    final downloadedAlbums = ref.watch(downloadedAlbumsProvider);
    final pendingChanges = ref.watch(pendingListenedChangesProvider);

    final offlineArtistAlbums = downloadedAlbums
        .where((a) => a.artistId == artistId)
        .toList();
    final downloadedById = {for (final a in downloadedAlbums) a.id: a};

    final rawArtist =
        artistAsync.valueOrNull ??
        initialArtist ??
        (offlineArtistAlbums.isNotEmpty
            ? Artist(
                id: artistId,
                name: artistName,
                albums: offlineArtistAlbums,
              )
            : null);

    if (rawArtist == null && artistAsync.isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    if (rawArtist == null) {
      final err = artistAsync.error;
      return Scaffold(
        appBar: AppBar(title: Text(artistName)),
        body: AppErrorFormatter.isNotFound(err)
            ? AppErrorView(
                icon: Icons.person_off_rounded,
                title: 'Artist Not Found',
                message: 'This artist is no longer in your HoardLib library.',
                actionLabel: 'Go Back',
                actionIcon: Icons.arrow_back_rounded,
                onAction: () => Navigator.of(context).maybePop(),
              )
            : AppErrorFormatter.isNetworkError(err)
            ? ServerUnreachableView(
                onRetry: () => ref.invalidate(artistDetailProvider(artistId)),
              )
            : AppErrorView(
                icon: Icons.error_outline_rounded,
                iconColor: theme.colorScheme.error,
                title: 'Could Not Load Artist',
                message: AppErrorFormatter.format(
                  err,
                  fallback: 'Unable to load this artist right now.',
                ),
                actionLabel: 'Retry',
                actionIcon: Icons.refresh_rounded,
                onAction: () => ref.invalidate(artistDetailProvider(artistId)),
              ),
      );
    }

    final mergedAlbums = [
      for (final album in rawArtist.albums)
        _mergeOfflinePaths(album, downloadedById[album.id]),
    ];
    final albums = applyPendingListenedToAlbums(mergedAlbums, pendingChanges);

    if (albums.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: Text(rawArtist.name)),
        body: const AppErrorView(
          icon: Icons.album_outlined,
          title: 'No Albums Found',
          message: 'This artist currently has no albums in your library.',
        ),
      );
    }

    return _LoadedArtistView(
      artist: rawArtist.copyWith(albums: albums),
      downloadedById: downloadedById,
    );
  }
}

class _LoadedArtistView extends ConsumerStatefulWidget {
  const _LoadedArtistView({required this.artist, required this.downloadedById});

  final Artist artist;
  final Map<int, Album> downloadedById;

  @override
  ConsumerState<_LoadedArtistView> createState() => _LoadedArtistViewState();
}

class _LoadedArtistViewState extends ConsumerState<_LoadedArtistView> {
  static const List<Shadow> _heroTextShadows = [
    Shadow(color: Color(0x61000000), blurRadius: 12, offset: Offset(0, 2)),
  ];

  final ScrollController _scrollController = ScrollController();
  final ValueNotifier<double> _collapseOpacity = ValueNotifier<double>(0.0);

  _ArtistAlbumSort _sort = _ArtistAlbumSort.newest;
  bool _isGridView = true;
  bool _isLoadingPlay = false;

  @override
  void dispose() {
    _scrollController.dispose();
    _collapseOpacity.dispose();
    super.dispose();
  }

  void _updateCollapseOpacity(double offset, double collapseStart) {
    final nextOpacity = ((offset - collapseStart) / 56.0).clamp(0.0, 1.0);
    if ((nextOpacity - _collapseOpacity.value).abs() > 0.005 ||
        (nextOpacity == 0.0 && _collapseOpacity.value != 0.0) ||
        (nextOpacity == 1.0 && _collapseOpacity.value != 1.0)) {
      _collapseOpacity.value = nextOpacity;
    }
  }

  Future<void> _playAlbum(Album target) async {
    if (_isLoadingPlay) return;
    setState(() => _isLoadingPlay = true);
    try {
      final downloadedAlbum = widget.downloadedById[target.id];
      final Album playable;
      if (downloadedAlbum != null && downloadedAlbum.tracks.isNotEmpty) {
        playable = _mergeOfflinePaths(target, downloadedAlbum);
      } else if (target.tracks.isNotEmpty) {
        playable = _mergeOfflinePaths(target, downloadedAlbum);
      } else {
        final fetched = await ref.read(albumDetailProvider(target.id).future);
        playable = _mergeOfflinePaths(fetched, downloadedAlbum);
      }

      if (playable.tracks.isEmpty) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No playable tracks found for this album.'),
          ),
        );
        return;
      }

      await ref.read(audioControllerProvider).playAlbum(playable);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppErrorFormatter.format(e, fallback: 'Could not start playback.'),
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isLoadingPlay = false);
      }
    }
  }

  Future<void> _refreshArtistPhoto() async {
    final artistName = widget.artist.name;
    final imageService = ref.read(artistImageServiceProvider);
    final oldUrl = imageService.getCachedUrl(artistName);
    if (oldUrl != null && oldUrl.isNotEmpty) {
      try {
        await CachedNetworkImage.evictFromCache(oldUrl);
      } catch (_) {
        // Best-effort cache eviction.
      }
    }

    final refreshedUrl = await imageService.refreshArtistImageUrl(artistName);
    ref.invalidate(artistImageUrlProvider(artistName));

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          refreshedUrl != null
              ? 'Artist photo updated'
              : 'No artist photo found',
        ),
      ),
    );
  }

  void _openRandomAlbumSheet(List<Album> albums) {
    final unlistened = albums.where((a) => !a.listened).toList();
    final hasUnlistened = unlistened.isNotEmpty;
    final pool = hasUnlistened ? unlistened : albums;

    RandomAlbumSheet.show(
      context,
      unlistenedAlbums: pool,
      badgeLabel: '${pool.length} ${hasUnlistened ? 'unlistened' : 'albums'}',
      onOpenAlbum: (album) {
        Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (_) =>
                AlbumDetailScreen(albumId: album.id, initialAlbum: album),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final artist = widget.artist;
    final albums = artist.albums;
    final topPadding = MediaQuery.paddingOf(context).top;

    final albumCount = albums.length;
    final listenedCount = albums.where((a) => a.listened).length;
    final listenedSummary = switch ((albumCount, listenedCount)) {
      (1, 1) => 'Listened',
      (1, 0) => 'Unlistened',
      (final total, final listened) when listened == total => 'All listened',
      (final total, final listened) => '$listened/$total listened',
    };
    final heroMetadata =
        '$albumCount ${albumCount == 1 ? 'album' : 'albums'} · $listenedSummary';

    final newestAlbums = _sortAlbums(albums, _ArtistAlbumSort.newest);
    final latestAlbum = newestAlbums.first;
    final featuredAlbum =
        newestAlbums.where((a) => !a.listened).firstOrNull ?? latestAlbum;
    final sortedAlbums = _sort == _ArtistAlbumSort.newest
        ? newestAlbums
        : _sortAlbums(albums, _sort);
    final representativeAlbum = ArtistProfileImage.selectRepresentativeAlbum(
      albums,
    );

    final appBarColor =
        theme.appBarTheme.backgroundColor ?? theme.scaffoldBackgroundColor;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final viewportHeight = constraints.maxHeight;
          final heroHeight = (viewportHeight * 0.74).clamp(340.0, 660.0);
          final collapseStart = (heroHeight - topPadding - kToolbarHeight - 64)
              .clamp(80.0, double.infinity);

          final scrollBody = NotificationListener<ScrollNotification>(
            onNotification: (notification) {
              if (notification.depth == 0) {
                _updateCollapseOpacity(
                  notification.metrics.pixels,
                  collapseStart,
                );
              }
              return false;
            },
            child: CustomScrollView(
              controller: _scrollController,
              slivers: [
                SliverToBoxAdapter(
                  child: SizedBox(
                    key: const ValueKey('artist_detail_hero'),
                    width: double.infinity,
                    height: heroHeight,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        ArtistProfileImage(
                          artistName: artist.name,
                          fallbackAlbum: representativeAlbum,
                          fallbackIconSize: 80,
                          alignment: const Alignment(0, -0.25),
                        ),
                        DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Colors.black.withValues(alpha: 0.32),
                                Colors.transparent,
                              ],
                              stops: const [0.0, 0.22],
                            ),
                          ),
                        ),
                        DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Colors.transparent,
                                Colors.black.withValues(alpha: 0.16),
                                Colors.black.withValues(alpha: 0.48),
                                Colors.black.withValues(alpha: 0.78),
                                Colors.black.withValues(alpha: 0.90),
                              ],
                              stops: const [0.48, 0.62, 0.76, 0.90, 1.0],
                            ),
                          ),
                        ),
                        Align(
                          alignment: Alignment.bottomCenter,
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(24, 0, 24, 22),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  artist.name,
                                  textAlign: TextAlign.center,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 28,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.45,
                                    height: 1.1,
                                    color: Colors.white,
                                    shadows: _heroTextShadows,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  heroMetadata,
                                  textAlign: TextAlign.center,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.white.withValues(alpha: 0.78),
                                  ),
                                ),
                                const SizedBox(height: 18),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Tooltip(
                                      message: _isGridView
                                          ? 'Switch to List'
                                          : 'Switch to Grid',
                                      child: _CircleActionButton(
                                        size: 46,
                                        fillColor: Colors.white.withValues(
                                          alpha: 0.18,
                                        ),
                                        onTap: () => setState(
                                          () => _isGridView = !_isGridView,
                                        ),
                                        child: Icon(
                                          _isGridView
                                              ? Icons.view_list_rounded
                                              : Icons.grid_view_rounded,
                                          color: Colors.white,
                                          size: 22,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 14),
                                    _ArtistPlayPillButton(
                                      isLoading: _isLoadingPlay,
                                      onPressed: () =>
                                          _playAlbum(featuredAlbum),
                                    ),
                                    const SizedBox(width: 14),
                                    Tooltip(
                                      message: 'Random album',
                                      child: _CircleActionButton(
                                        size: 46,
                                        fillColor: Colors.white.withValues(
                                          alpha: albums.length > 1
                                              ? 0.18
                                              : 0.10,
                                        ),
                                        onTap: albums.length > 1
                                            ? () =>
                                                  _openRandomAlbumSheet(albums)
                                            : null,
                                        child: Icon(
                                          Icons.casino_rounded,
                                          color: Colors.white.withValues(
                                            alpha: albums.length > 1
                                                ? 1.0
                                                : 0.38,
                                          ),
                                          size: 22,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (albums.length >= 2)
                  SliverToBoxAdapter(
                    child: _LatestAlbumCard(
                      album: latestAlbum,
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute<void>(
                            builder: (_) => AlbumDetailScreen(
                              albumId: latestAlbum.id,
                              initialAlbum: latestAlbum,
                            ),
                          ),
                        );
                      },
                      onPlay: () => _playAlbum(latestAlbum),
                    ),
                  ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 20, 16, 10),
                    child: Row(
                      children: [
                        Text(
                          'Albums',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: scheme.surfaceContainerHighest.withValues(
                              alpha: 0.75,
                            ),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            '$albumCount',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                        const Spacer(),
                        PopupMenuButton<_ArtistAlbumSort>(
                          initialValue: _sort,
                          tooltip: 'Sort albums',
                          onSelected: (sort) {
                            if (sort == _sort) return;
                            setState(() => _sort = sort);
                          },
                          itemBuilder: (_) => [
                            for (final option in _ArtistAlbumSort.values)
                              CheckedPopupMenuItem(
                                value: option,
                                checked: _sort == option,
                                child: Text(option.label),
                              ),
                          ],
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: scheme.surfaceContainerHighest.withValues(
                                alpha: 0.5,
                              ),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: scheme.outlineVariant.withValues(
                                  alpha: 0.5,
                                ),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.sort_rounded,
                                  size: 16,
                                  color: scheme.onSurfaceVariant,
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  _sort.label,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (_isGridView)
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    sliver: SliverGrid(
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            childAspectRatio: 0.74,
                            crossAxisSpacing: 10,
                            mainAxisSpacing: 10,
                          ),
                      delegate: SliverChildBuilderDelegate(
                        (context, index) => AlbumCard(
                          album: sortedAlbums[index],
                          showQuickPlayButton: true,
                        ),
                        childCount: sortedAlbums.length,
                      ),
                    ),
                  )
                else
                  SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, index) =>
                          AlbumCard(album: sortedAlbums[index], compact: true),
                      childCount: sortedAlbums.length,
                    ),
                  ),
                const SliverToBoxAdapter(child: SizedBox(height: 80)),
              ],
            ),
          );

          return ValueListenableBuilder<double>(
            valueListenable: _collapseOpacity,
            builder: (context, opacity, child) {
              final effectiveStatusBrightness = opacity > 0.5
                  ? theme.brightness
                  : Brightness.dark;
              final overlayStyle = SystemUiOverlayStyle(
                statusBarColor: Colors.transparent,
                statusBarIconBrightness:
                    effectiveStatusBrightness == Brightness.dark
                    ? Brightness.light
                    : Brightness.dark,
                statusBarBrightness: effectiveStatusBrightness,
              );

              final overlayFactor = (1.0 - opacity).clamp(0.0, 1.0);
              final buttonIconColor =
                  Color.lerp(Colors.white, scheme.onSurface, opacity) ??
                  Colors.white;
              final buttonFillColor = Colors.black.withValues(
                alpha: 0.36 * overlayFactor,
              );

              return AnnotatedRegion<SystemUiOverlayStyle>(
                value: overlayStyle,
                child: Stack(
                  children: [
                    child!,
                    Positioned(
                      top: 0,
                      left: 0,
                      right: 0,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: appBarColor.withValues(alpha: 0.96 * opacity),
                          border: Border(
                            bottom: BorderSide(
                              color: scheme.outlineVariant.withValues(
                                alpha: 0.6 * opacity,
                              ),
                              width: 0.6,
                            ),
                          ),
                        ),
                        child: Padding(
                          padding: EdgeInsets.only(top: topPadding),
                          child: SizedBox(
                            height: kToolbarHeight,
                            child: Stack(
                              children: [
                                Align(
                                  alignment: Alignment.centerLeft,
                                  child: Padding(
                                    padding: const EdgeInsets.only(left: 12),
                                    child: Tooltip(
                                      message: MaterialLocalizations.of(context)
                                          .backButtonTooltip,
                                      child: _CircleActionButton(
                                        size: 40,
                                        fillColor: buttonFillColor,
                                        onTap: () =>
                                            Navigator.of(context).maybePop(),
                                        child: Icon(
                                          Icons.arrow_back_rounded,
                                          color: buttonIconColor,
                                          size: 22,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                if (opacity > 0)
                                  IgnorePointer(
                                    child: Opacity(
                                      opacity: opacity,
                                      child: Center(
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 64,
                                          ),
                                          child: Text(
                                            artist.name,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            textAlign: TextAlign.center,
                                            style: TextStyle(
                                              fontSize: 17,
                                              fontWeight: FontWeight.w700,
                                              color: scheme.onSurface,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: Padding(
                                    padding: const EdgeInsets.only(right: 12),
                                    child: Material(
                                      color: buttonFillColor,
                                      shape: const CircleBorder(),
                                      clipBehavior: Clip.antiAlias,
                                      child: PopupMenuButton<String>(
                                        tooltip: 'More options',
                                        onSelected: (value) {
                                          if (value == 'refresh_photo') {
                                            _refreshArtistPhoto();
                                          }
                                        },
                                        itemBuilder: (_) => const [
                                          PopupMenuItem(
                                            value: 'refresh_photo',
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(
                                                  Icons.refresh_rounded,
                                                  size: 20,
                                                ),
                                                SizedBox(width: 10),
                                                Flexible(
                                                  child: Text(
                                                    'Refresh artist photo',
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                        child: SizedBox(
                                          width: 40,
                                          height: 40,
                                          child: Center(
                                            child: Icon(
                                              Icons.more_horiz_rounded,
                                              color: buttonIconColor,
                                              size: 22,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
            child: scrollBody,
          );
        },
      ),
    );
  }
}

class _LatestAlbumCard extends ConsumerWidget {
  const _LatestAlbumCard({
    required this.album,
    required this.onTap,
    required this.onPlay,
  });

  final Album album;
  final VoidCallback onTap;
  final VoidCallback onPlay;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final apiClient = ref.watch(apiClientProvider);
    final resolvedCoverUrl = album.coverUrl.isNotEmpty
        ? apiClient.resolveUrl(album.coverUrl)
        : null;

    final eyebrow = album.year != null
        ? 'LATEST IN LIBRARY · ${album.year}'
        : 'LATEST IN LIBRARY';

    final statusParts = <String>[
      if (album.tracks.isNotEmpty)
        '${album.tracks.length} ${album.tracks.length == 1 ? 'track' : 'tracks'}',
      album.listened ? 'Listened' : 'Unlistened',
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      child: Card(
        margin: EdgeInsets.zero,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: SizedBox(
                    width: 76,
                    height: 76,
                    child: AlbumCoverImage(
                      localCoverPath: album.localCoverPath,
                      hasCover: album.hasCover,
                      resolvedCoverUrl: resolvedCoverUrl,
                      fallbackIconSize: 32,
                      showLoadingSpinner: false,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        eyebrow,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.7,
                          color: scheme.primary,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        album.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          height: 1.2,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              statusParts.join(' · '),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12.5,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                          if (album.isDownloaded) ...[
                            const SizedBox(width: 6),
                            Icon(
                              Icons.download_done_rounded,
                              size: 14,
                              color: scheme.primary,
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filledTonal(
                  onPressed: onPlay,
                  tooltip: 'Play ${album.title}',
                  icon: const Icon(Icons.play_arrow_rounded),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ArtistPlayPillButton extends StatelessWidget {
  const _ArtistPlayPillButton({
    required this.isLoading,
    required this.onPressed,
  });

  final bool isLoading;
  final VoidCallback onPressed;

  static const Color _playInk = Color(0xFF121214);

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 156, minHeight: 46),
      child: FilledButton.icon(
        onPressed: isLoading ? null : onPressed,
        icon: isLoading
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2.2,
                  color: _playInk,
                ),
              )
            : const Icon(Icons.play_arrow_rounded, size: 24),
        label: const Text(
          'Play',
          style: TextStyle(
            fontSize: 15.5,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.1,
          ),
        ),
        style: FilledButton.styleFrom(
          shape: const StadiumBorder(),
          backgroundColor: Colors.white,
          foregroundColor: _playInk,
          disabledBackgroundColor: Colors.white.withValues(alpha: 0.72),
          disabledForegroundColor: _playInk.withValues(alpha: 0.7),
          elevation: 3,
          shadowColor: Colors.black.withValues(alpha: 0.28),
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 11),
        ),
      ),
    );
  }
}

class _CircleActionButton extends StatelessWidget {
  const _CircleActionButton({
    required this.size,
    required this.fillColor,
    required this.child,
    this.onTap,
  });

  final double size;
  final Color fillColor;
  final Widget child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final content = SizedBox(
      width: size,
      height: size,
      child: Center(child: child),
    );

    return Material(
      color: fillColor,
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: onTap == null ? content : InkWell(onTap: onTap, child: content),
    );
  }
}

List<Album> _sortAlbums(List<Album> albums, _ArtistAlbumSort sort) {
  final sorted = List<Album>.from(albums);
  sorted.sort((a, b) {
    switch (sort) {
      case _ArtistAlbumSort.newest:
        final yearA = a.year;
        final yearB = b.year;
        if (yearA != null && yearB != null && yearA != yearB) {
          return yearB.compareTo(yearA);
        }
        if (yearA != null && yearB == null) return -1;
        if (yearA == null && yearB != null) return 1;
        return AlphabeticalScrubber.compareLabels(a.title, b.title);
      case _ArtistAlbumSort.oldest:
        final yearA = a.year;
        final yearB = b.year;
        if (yearA != null && yearB != null && yearA != yearB) {
          return yearA.compareTo(yearB);
        }
        if (yearA != null && yearB == null) return -1;
        if (yearA == null && yearB != null) return 1;
        return AlphabeticalScrubber.compareLabels(a.title, b.title);
      case _ArtistAlbumSort.title:
        return AlphabeticalScrubber.compareLabels(a.title, b.title);
    }
  });
  return sorted;
}

Album _mergeOfflinePaths(Album album, Album? downloadedAlbum) {
  if (downloadedAlbum == null) return album;
  final localTrackPaths = {
    for (final track in downloadedAlbum.tracks)
      if (track.localFilePath != null) track.id: track.localFilePath,
  };
  return album.copyWith(
    isDownloaded: true,
    localCoverPath: album.localCoverPath ?? downloadedAlbum.localCoverPath,
    tracks: [
      for (final track in album.tracks)
        track.copyWith(
          localFilePath: track.localFilePath ?? localTrackPaths[track.id],
        ),
    ],
  );
}
