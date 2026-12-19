import 'package:flutter/material.dart';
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

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 280,
            pinned: true,
            flexibleSpace: FlexibleSpaceBar(
              background: Stack(
                fit: StackFit.expand,
                children: [
                  AlbumCoverImage(
                    localCoverPath: album.localCoverPath,
                    hasCover: album.hasCover,
                    resolvedCoverUrl: resolvedCoverUrl,
                    fallbackIconSize: 80,
                    showLoadingSpinner: false,
                  ),
                  Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.black.withValues(alpha: 0.2),
                          Colors.black.withValues(alpha: 0.8),
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    bottom: 16,
                    left: 20,
                    right: 20,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          album.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 4),
                        InkWell(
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
                          child: Text(
                            album.artistName,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w500,
                              color: Colors.white70,
                              decoration: TextDecoration.underline,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      if (album.year != null) ...[
                        Text(
                          '${album.year}',
                          style: TextStyle(
                            fontSize: 13,
                            color: theme.colorScheme.onSurfaceVariant,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          ' • ',
                          style: TextStyle(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                      Text(
                        '${album.tracks.length} tracks',
                        style: TextStyle(
                          fontSize: 13,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      Text(
                        ' • ',
                        style: TextStyle(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      Text(
                        Formatters.formatBytes(album.totalSizeBytes),
                        style: TextStyle(
                          fontSize: 13,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const Spacer(),
                      FilterChip(
                        tooltip: isPendingSync
                            ? 'Pending sync to server'
                            : (album.listened
                                  ? 'Mark as Unlistened'
                                  : 'Mark as Listened'),
                        selected: album.listened,
                        label: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              album.listened ? 'Listened' : 'Mark as Listened',
                            ),
                            if (isPendingSync) ...[
                              const SizedBox(width: 4),
                              const Icon(Icons.cloud_upload_outlined, size: 14),
                            ],
                          ],
                        ),
                        avatar: Icon(
                          album.listened
                              ? Icons.check_circle_rounded
                              : Icons.radio_button_unchecked,
                          color: album.listened ? Colors.green : null,
                          size: 18,
                        ),
                        onSelected: (_) async {
                          await ref
                              .read(libraryNotifierProvider.notifier)
                              .toggleListened(
                                album.id,
                                currentListened: album.listened,
                              );
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: album.tracks.isEmpty
                              ? null
                              : () {
                                  ref
                                      .read(audioControllerProvider)
                                      .playAlbum(album);
                                },
                          icon: const Icon(Icons.play_arrow_rounded),
                          label: const Text('Play Album'),
                          style: FilledButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      _DownloadActionButton(
                        album: album,
                        downloadItem: downloadItem,
                        isDownloaded: isDownloaded,
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'TRACKS',
                    style: TextStyle(
                      fontSize: 12,
                      letterSpacing: 1.2,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ),
          SliverList(
            delegate: SliverChildBuilderDelegate((context, index) {
              final track = album.tracks[index];
              return TrackListTile(track: track, album: album, index: index);
            }, childCount: album.tracks.length),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 80)),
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
    final theme = Theme.of(context);
    final status = downloadItem?.status;

    if (status == DownloadStatus.downloading ||
        status == DownloadStatus.extracting) {
      final item = downloadItem!;
      final isDownloading = status == DownloadStatus.downloading;
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                value: (isDownloading && !item.isIndeterminate)
                    ? item.progress
                    : null,
                strokeWidth: 2,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              isDownloading
                  ? (item.isIndeterminate
                        ? (item.receivedBytes > 0
                              ? Formatters.formatBytes(item.receivedBytes)
                              : 'Downloading...')
                        : '${item.progressPercent}%')
                  : 'Extracting...',
              style: const TextStyle(fontSize: 12),
            ),
          ],
        ),
      );
    }

    if (status == DownloadStatus.failed) {
      return IconButton.filledTonal(
        icon: Icon(Icons.error_outline_rounded, color: theme.colorScheme.error),
        tooltip: downloadItem?.errorMessage ?? 'Download failed (Tap to retry)',
        onPressed: () {
          ref.read(downloadedAlbumsProvider.notifier).startDownload(album);
        },
      );
    }

    if (isDownloaded) {
      return IconButton.filledTonal(
        icon: const Icon(Icons.download_done_rounded, color: Colors.green),
        tooltip: 'Downloaded (Tap to remove)',
        onPressed: () {
          showDeleteOfflineAlbumDialog(context, ref, album);
        },
      );
    }

    return IconButton.filledTonal(
      icon: const Icon(Icons.download_rounded),
      tooltip: 'Download Album Zip',
      onPressed: () {
        ref.read(downloadedAlbumsProvider.notifier).startDownload(album);
      },
    );
  }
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
