import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hoardlib/core/utils/error_formatter.dart';
import 'package:hoardlib/core/utils/formatters.dart';
import 'package:hoardlib/core/widgets/album_cover_image.dart';
import 'package:hoardlib/core/widgets/app_error_view.dart';
import 'package:hoardlib/core/widgets/server_unreachable_view.dart';
import 'package:hoardlib/features/downloads/models/download_item.dart';
import 'package:hoardlib/features/downloads/presentation/widgets/delete_offline_album_dialog.dart';
import 'package:hoardlib/features/downloads/providers/downloads_providers.dart';
import 'package:hoardlib/features/library/models/album.dart';
import 'package:hoardlib/features/library/presentation/screens/artist_detail_screen.dart';
import 'package:hoardlib/features/library/presentation/widgets/track_list_tile.dart';
import 'package:hoardlib/features/library/providers/library_providers.dart';
import 'package:hoardlib/features/player/providers/audio_providers.dart';
import 'package:hoardlib/features/settings/providers/settings_providers.dart';

/// Displays album details, playback actions, offline download controls, and tracklist.
class AlbumDetailScreen extends ConsumerWidget {
  const AlbumDetailScreen({
    super.key,
    required this.albumId,
    this.initialAlbum,
  });

  final int albumId;
  final Album? initialAlbum;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final apiClient = ref.watch(apiClientProvider);
    final albumAsync = ref.watch(albumDetailProvider(albumId));
    final activeDownloads = ref.watch(activeDownloadsProvider);
    final downloadedAlbums = ref.watch(downloadedAlbumsProvider);
    final pendingChanges = ref.watch(pendingListenedChangesProvider);
    final downloadedAlbum = downloadedAlbums
        .where((a) => a.id == albumId)
        .firstOrNull;
    final isDownloaded = downloadedAlbum != null;
    final downloadItem = activeDownloads[albumId];

    final pendingListened = pendingChanges[albumId];
    final isPendingSync = pendingListened != null;

    final rawAlbum = albumAsync.valueOrNull ?? downloadedAlbum ?? initialAlbum;
    final mergedAlbum = rawAlbum != null
        ? _mergeOfflinePaths(rawAlbum, downloadedAlbum)
        : null;
    final album = mergedAlbum != null && pendingListened != null
        ? mergedAlbum.copyWith(listened: pendingListened)
        : mergedAlbum;

    if (album == null && albumAsync.isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    if (album == null) {
      final error = albumAsync.error;
      return Scaffold(
        appBar: AppBar(),
        body: AppErrorFormatter.isNotFound(error)
            ? AppErrorView(
                icon: Icons.album_outlined,
                title: 'Album Not Found',
                message: 'This album is no longer in your HoardLib library.',
                actionLabel: 'Go Back',
                actionIcon: Icons.arrow_back_rounded,
                onAction: () => Navigator.of(context).maybePop(),
              )
            : AppErrorFormatter.isNetworkError(error)
            ? ServerUnreachableView(
                onRetry: () => ref.invalidate(albumDetailProvider(albumId)),
              )
            : AppErrorView(
                icon: Icons.error_outline_rounded,
                iconColor: theme.colorScheme.error,
                title: 'Could Not Load Album',
                message: AppErrorFormatter.format(
                  error,
                  fallback: 'This album could not be loaded.',
                ),
                actionLabel: 'Retry',
                actionIcon: Icons.refresh_rounded,
                onAction: () => ref.invalidate(albumDetailProvider(albumId)),
              ),
      );
    }

    final resolvedCoverUrl = album.coverUrl.isNotEmpty
        ? apiClient.resolveUrl(album.coverUrl)
        : null;

    ref.listen<Map<int, DownloadItem>>(activeDownloadsProvider, (prev, next) {
      final prevStatus = prev?[albumId]?.status;
      final nextItem = next[albumId];
      if (nextItem != null &&
          nextItem.status == DownloadStatus.failed &&
          prevStatus != DownloadStatus.failed) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(nextItem.errorMessage ?? 'Download failed.'),
            backgroundColor: theme.colorScheme.error,
          ),
        );
      }
    });

    final downloadStatusText = _formatActiveDownloadStatus(downloadItem);

    return _LoadedAlbumView(
      album: album,
      resolvedCoverUrl: resolvedCoverUrl,
      isPendingSync: isPendingSync,
      downloadItem: downloadItem,
      isDownloaded: isDownloaded,
      downloadStatusText: downloadStatusText,
    );
  }
}

class _LoadedAlbumView extends StatefulWidget {
  const _LoadedAlbumView({
    required this.album,
    required this.resolvedCoverUrl,
    required this.isPendingSync,
    required this.downloadItem,
    required this.isDownloaded,
    required this.downloadStatusText,
  });

  final Album album;
  final String? resolvedCoverUrl;
  final bool isPendingSync;
  final DownloadItem? downloadItem;
  final bool isDownloaded;
  final String? downloadStatusText;

  @override
  State<_LoadedAlbumView> createState() => _LoadedAlbumViewState();
}

class _LoadedAlbumViewState extends State<_LoadedAlbumView> {
  static const List<Shadow> _heroTextShadows = [
    Shadow(color: Color(0x61000000), blurRadius: 12, offset: Offset(0, 2)),
  ];

  final ScrollController _scrollController = ScrollController();
  final ValueNotifier<double> _collapseOpacity = ValueNotifier<double>(0.0);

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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final album = widget.album;
    final topPadding = MediaQuery.paddingOf(context).top;

    final metadataParts = <String>[
      if (album.year != null) '${album.year}',
      '${album.tracks.length} ${album.tracks.length == 1 ? 'track' : 'tracks'}',
      Formatters.formatBytes(album.totalSizeBytes),
    ];

    final appBarColor =
        theme.appBarTheme.backgroundColor ?? theme.scaffoldBackgroundColor;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final viewportHeight = constraints.maxHeight;
          final heroArtHeight = (viewportHeight * 0.74).clamp(340.0, 660.0);
          final collapseStart =
              (heroArtHeight - topPadding - kToolbarHeight - 64).clamp(
                80.0,
                double.infinity,
              );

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
                    key: const ValueKey('album_detail_hero'),
                    width: double.infinity,
                    height: heroArtHeight,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        AlbumCoverImage(
                          localCoverPath: album.localCoverPath,
                          hasCover: album.hasCover,
                          resolvedCoverUrl: widget.resolvedCoverUrl,
                          fallbackIconSize: 80,
                          showLoadingSpinner: false,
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
                                  album.title,
                                  textAlign: TextAlign.center,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 25,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.35,
                                    height: 1.12,
                                    color: Colors.white,
                                    shadows: _heroTextShadows,
                                  ),
                                ),
                                const SizedBox(height: 5),
                                InkWell(
                                  borderRadius: BorderRadius.circular(8),
                                  onTap: () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute<void>(
                                        builder: (_) => ArtistDetailScreen(
                                          artistId: album.artistId,
                                          artistName: album.artistName,
                                        ),
                                      ),
                                    );
                                  },
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 2,
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Flexible(
                                          child: Text(
                                            album.artistName,
                                            textAlign: TextAlign.center,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 17,
                                              fontWeight: FontWeight.w600,
                                              color: Colors.white.withValues(
                                                alpha: 0.90,
                                              ),
                                              shadows: _heroTextShadows,
                                            ),
                                          ),
                                        ),
                                        Icon(
                                          Icons.chevron_right_rounded,
                                          size: 18,
                                          color: Colors.white.withValues(
                                            alpha: 0.68,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  metadataParts.join(' · '),
                                  textAlign: TextAlign.center,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.white.withValues(alpha: 0.72),
                                  ),
                                ),
                                const SizedBox(height: 18),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    _ListenedActionButton(
                                      album: album,
                                      isPendingSync: widget.isPendingSync,
                                    ),
                                    const SizedBox(width: 14),
                                    _PlayPillButton(album: album),
                                    const SizedBox(width: 14),
                                    _DownloadActionButton(
                                      album: album,
                                      downloadItem: widget.downloadItem,
                                      isDownloaded: widget.isDownloaded,
                                    ),
                                  ],
                                ),
                                if (widget.downloadStatusText != null) ...[
                                  const SizedBox(height: 10),
                                  Text(
                                    widget.downloadStatusText!,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                      color: Colors.white.withValues(
                                        alpha: 0.85,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SliverToBoxAdapter(child: SizedBox(height: 8)),
                SliverList(
                  delegate: SliverChildBuilderDelegate((context, index) {
                    final track = album.tracks[index];
                    return TrackListTile(
                      track: track,
                      album: album,
                      index: index,
                      showDivider: index < album.tracks.length - 1,
                    );
                  }, childCount: album.tracks.length),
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
              final backButtonIconColor =
                  Color.lerp(Colors.white, scheme.onSurface, opacity) ??
                  Colors.white;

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
                                        fillColor: Colors.black.withValues(
                                          alpha: 0.36 * overlayFactor,
                                        ),
                                        onTap: () =>
                                            Navigator.of(context).maybePop(),
                                        child: Icon(
                                          Icons.arrow_back_rounded,
                                          color: backButtonIconColor,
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
                                            album.title,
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

class _PlayPillButton extends ConsumerWidget {
  const _PlayPillButton({required this.album});

  final Album album;

  static const Color _playInk = Color(0xFF121214);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 156, minHeight: 46),
      child: FilledButton.icon(
        onPressed: album.tracks.isEmpty
            ? null
            : () {
                ref.read(audioControllerProvider).playAlbum(album);
              },
        icon: const Icon(Icons.play_arrow_rounded, size: 24),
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
          disabledBackgroundColor: Colors.white.withValues(alpha: 0.35),
          disabledForegroundColor: _playInk.withValues(alpha: 0.55),
          elevation: 3,
          shadowColor: Colors.black.withValues(alpha: 0.28),
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 11),
        ),
      ),
    );
  }
}

class _ListenedActionButton extends ConsumerWidget {
  const _ListenedActionButton({
    required this.album,
    required this.isPendingSync,
  });

  final Album album;
  final bool isPendingSync;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tooltip = isPendingSync
        ? 'Pending sync to server'
        : (album.listened ? 'Mark as Unlistened' : 'Mark as Listened');

    return Tooltip(
      message: tooltip,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          _CircleActionButton(
            size: 46,
            fillColor: Colors.white.withValues(
              alpha: album.listened ? 0.30 : 0.18,
            ),
            onTap: () async {
              await ref
                  .read(libraryNotifierProvider.notifier)
                  .toggleListened(album.id, currentListened: album.listened);
            },
            child: Icon(
              album.listened
                  ? Icons.check_circle_rounded
                  : Icons.check_circle_outline_rounded,
              color: Colors.white,
              size: 22,
            ),
          ),
          if (isPendingSync)
            Positioned(
              top: 0,
              right: 0,
              child: Container(
                width: 18,
                height: 18,
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.cloud_upload_outlined,
                  size: 11,
                  color: Color(0xFF121214),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _DownloadActionButton extends ConsumerWidget {
  const _DownloadActionButton({
    required this.album,
    required this.downloadItem,
    required this.isDownloaded,
  });

  final Album album;
  final DownloadItem? downloadItem;
  final bool isDownloaded;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = downloadItem?.status;

    if (status == DownloadStatus.downloading ||
        status == DownloadStatus.extracting) {
      final item = downloadItem!;
      final isDownloading = status == DownloadStatus.downloading;
      return _CircleActionButton(
        size: 46,
        fillColor: Colors.white.withValues(alpha: 0.18),
        child: Stack(
          alignment: Alignment.center,
          children: [
            SizedBox(
              width: 34,
              height: 34,
              child: CircularProgressIndicator(
                value: (isDownloading && !item.isIndeterminate)
                    ? item.progress
                    : null,
                strokeWidth: 2.5,
                color: Colors.white,
              ),
            ),
            if (isDownloading && !item.isIndeterminate)
              Text(
                '${item.progressPercent}%',
                style: const TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              )
            else if (!isDownloading)
              const Icon(
                Icons.unarchive_rounded,
                size: 16,
                color: Colors.white,
              ),
          ],
        ),
      );
    }

    if (status == DownloadStatus.failed) {
      return Tooltip(
        message: downloadItem?.errorMessage ?? 'Download failed (Tap to retry)',
        child: _CircleActionButton(
          size: 46,
          fillColor: Colors.redAccent.withValues(alpha: 0.28),
          onTap: () {
            ref.read(downloadedAlbumsProvider.notifier).startDownload(album);
          },
          child: const Icon(
            Icons.error_outline_rounded,
            color: Color(0xFFFFB4AB),
            size: 22,
          ),
        ),
      );
    }

    if (isDownloaded) {
      return Tooltip(
        message: 'Downloaded (Tap to remove)',
        child: _CircleActionButton(
          size: 46,
          fillColor: Colors.white.withValues(alpha: 0.30),
          onTap: () {
            showDeleteOfflineAlbumDialog(context, ref, album);
          },
          child: const Icon(
            Icons.download_done_rounded,
            color: Colors.white,
            size: 22,
          ),
        ),
      );
    }

    return Tooltip(
      message: 'Download Album Zip',
      child: _CircleActionButton(
        size: 46,
        fillColor: Colors.white.withValues(alpha: 0.18),
        onTap: () {
          ref.read(downloadedAlbumsProvider.notifier).startDownload(album);
        },
        child: const Icon(
          Icons.download_rounded,
          color: Colors.white,
          size: 22,
        ),
      ),
    );
  }
}

String? _formatActiveDownloadStatus(DownloadItem? item) {
  if (item == null) return null;
  return switch (item.status) {
    DownloadStatus.downloading when !item.isIndeterminate =>
      'Downloading · ${item.progressPercent}%',
    DownloadStatus.downloading when item.receivedBytes > 0 =>
      'Downloading · ${Formatters.formatBytes(item.receivedBytes)}',
    DownloadStatus.downloading => 'Downloading...',
    DownloadStatus.extracting => 'Extracting...',
    _ => null,
  };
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
