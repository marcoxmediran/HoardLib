import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hoardlib/core/utils/formatters.dart';
import 'package:hoardlib/core/widgets/album_cover_image.dart';
import 'package:hoardlib/features/downloads/models/download_item.dart';
import 'package:hoardlib/features/downloads/providers/downloads_providers.dart';
import 'package:hoardlib/features/library/models/album.dart';
import 'package:hoardlib/features/library/presentation/screens/album_detail_screen.dart';
import 'package:hoardlib/features/library/providers/library_providers.dart';
import 'package:hoardlib/features/player/providers/audio_providers.dart';
import 'package:hoardlib/features/settings/providers/settings_providers.dart';

/// Displays an [Album] as either a grid card or a compact list tile.
///
/// Used across Library and Offline screens.
class AlbumCard extends ConsumerWidget {
  const AlbumCard({
    super.key,
    required this.album,
    this.compact = false,
    this.showStatusBadges = true,
    this.showQuickPlayButton = false,
    this.onDeleteRequested,
  });

  final Album album;
  final bool compact;
  final bool showStatusBadges;
  final bool showQuickPlayButton;
  final VoidCallback? onDeleteRequested;

  /// Formats the album subtitle as `Artist • Year` (or `Artist` if year is null).
  static String formatSubtitle(Album album) {
    return [
      album.artistName,
      if (album.year != null) '${album.year}',
    ].join(' • ');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final apiClient = ref.watch(apiClientProvider);
    final activeDownloads = ref.watch(activeDownloadsProvider);
    final pendingChanges = ref.watch(pendingListenedChangesProvider);
    final effectiveListened = pendingChanges[album.id] ?? album.listened;
    final isPendingSync = pendingChanges.containsKey(album.id);
    final isDownloaded = ref
        .watch(downloadedAlbumsProvider.notifier)
        .isAlbumDownloaded(album.id);
    final currentDownload = activeDownloads[album.id];
    final theme = Theme.of(context);

    final resolvedCoverUrl = album.coverUrl.isNotEmpty
        ? apiClient.resolveUrl(album.coverUrl)
        : null;

    final coverArt = AlbumCoverImage(
      localCoverPath: album.localCoverPath,
      hasCover: album.hasCover,
      resolvedCoverUrl: resolvedCoverUrl,
      fallbackIconSize: compact ? 32 : 48,
    );

    void openAlbumDetail() {
      Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) =>
              AlbumDetailScreen(albumId: album.id, initialAlbum: album),
        ),
      );
    }

    final isActiveDownload =
        currentDownload != null &&
        (currentDownload.status == DownloadStatus.downloading ||
            currentDownload.status == DownloadStatus.extracting);

    if (compact) {
      return Card(
        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 4,
          ),
          leading: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(width: 52, height: 52, child: coverArt),
          ),
          title: Text(
            album.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          subtitle: Row(
            children: [
              Expanded(
                child: Text(
                  formatSubtitle(album),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              if (showStatusBadges && isDownloaded)
                Padding(
                  padding: const EdgeInsets.only(left: 4),
                  child: Icon(
                    Icons.download_done_rounded,
                    size: 16,
                    color: theme.colorScheme.primary,
                  ),
                ),
            ],
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (isActiveDownload)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                          value:
                              (currentDownload.status ==
                                      DownloadStatus.downloading &&
                                  !currentDownload.isIndeterminate)
                              ? currentDownload.progress
                              : null,
                          strokeWidth: 2,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        _downloadBadgeLabel(currentDownload, compact: true),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: theme.colorScheme.primary,
                        ),
                      ),
                    ],
                  ),
                ),
              if (showStatusBadges)
                IconButton(
                  icon: isPendingSync
                      ? Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Icon(
                              effectiveListened
                                  ? Icons.check_circle_rounded
                                  : Icons.radio_button_unchecked_rounded,
                              color: effectiveListened
                                  ? Colors.green
                                  : theme.colorScheme.outline,
                            ),
                            Positioned(
                              right: -4,
                              bottom: -3,
                              child: Icon(
                                Icons.cloud_upload_outlined,
                                size: 12,
                                color: theme.colorScheme.primary,
                              ),
                            ),
                          ],
                        )
                      : Icon(
                          effectiveListened
                              ? Icons.check_circle_rounded
                              : Icons.radio_button_unchecked_rounded,
                          color: effectiveListened
                              ? Colors.green
                              : theme.colorScheme.outline,
                        ),
                  tooltip:
                      '${effectiveListened ? 'Mark as Unlistened' : 'Mark as Listened'}'
                      '${isPendingSync ? ' (Pending sync)' : ''}',
                  onPressed: () {
                    ref
                        .read(libraryNotifierProvider.notifier)
                        .toggleListened(
                          album.id,
                          currentListened: effectiveListened,
                        );
                  },
                ),
              IconButton(
                icon: const Icon(Icons.play_circle_fill_rounded),
                iconSize: 34,
                color: theme.colorScheme.primary,
                onPressed: () {
                  ref.read(audioControllerProvider).playAlbum(album);
                },
              ),
              if (onDeleteRequested != null)
                PopupMenuButton<String>(
                  icon: const Icon(Icons.more_vert_rounded),
                  onSelected: (val) {
                    if (val == 'delete') {
                      onDeleteRequested!();
                    }
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(
                      value: 'delete',
                      child: Row(
                        children: [
                          Icon(Icons.delete_outline_rounded, color: Colors.red),
                          SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              'Remove from Device',
                              style: TextStyle(color: Colors.red),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
            ],
          ),
          onTap: openAlbumDetail,
        ),
      );
    }

    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: openAlbumDetail,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                AspectRatio(
                  aspectRatio: 1,
                  child: ClipRRect(
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(16),
                    ),
                    child: coverArt,
                  ),
                ),
                if (showStatusBadges)
                  Positioned(
                    top: 8,
                    right: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.65),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (isDownloaded)
                            const Padding(
                              padding: EdgeInsets.only(right: 4),
                              child: Icon(
                                Icons.download_done_rounded,
                                size: 12,
                                color: Colors.lightGreenAccent,
                              ),
                            ),
                          if (isPendingSync)
                            const Padding(
                              padding: EdgeInsets.only(right: 4),
                              child: Icon(
                                Icons.cloud_upload_outlined,
                                size: 12,
                                color: Colors.amberAccent,
                              ),
                            ),
                          Icon(
                            effectiveListened
                                ? Icons.check_circle
                                : Icons.fiber_new,
                            size: 13,
                            color: effectiveListened
                                ? Colors.greenAccent
                                : Colors.orangeAccent,
                          ),
                        ],
                      ),
                    ),
                  ),
                if (showQuickPlayButton)
                  Positioned(
                    bottom: 6,
                    right: 6,
                    child: Material(
                      color: theme.colorScheme.primaryContainer,
                      shape: const CircleBorder(),
                      child: IconButton(
                        icon: Icon(
                          Icons.play_arrow_rounded,
                          color: theme.colorScheme.onPrimaryContainer,
                        ),
                        visualDensity: VisualDensity.compact,
                        onPressed: () {
                          ref.read(audioControllerProvider).playAlbum(album);
                        },
                      ),
                    ),
                  ),
                if (isActiveDownload) ...[
                  Positioned(
                    bottom: 8,
                    right: 6,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.72),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        _downloadBadgeLabel(currentDownload, compact: false),
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    bottom: 0,
                    left: 0,
                    right: 0,
                    child: LinearProgressIndicator(
                      value:
                          (currentDownload.status ==
                                  DownloadStatus.extracting ||
                              currentDownload.isIndeterminate)
                          ? null
                          : currentDownload.progress,
                      backgroundColor: Colors.black45,
                    ),
                  ),
                ],
              ],
            ),
            Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    album.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    formatSubtitle(album),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _downloadBadgeLabel(
    DownloadItem item, {
    required bool compact,
  }) {
    if (item.status == DownloadStatus.extracting) {
      return compact ? 'Zip...' : 'Extracting...';
    }
    if (item.isIndeterminate) {
      if (item.receivedBytes > 0) {
        return Formatters.formatBytes(item.receivedBytes);
      }
      return compact ? '...' : 'Downloading...';
    }
    return '${item.progressPercent}%';
  }
}
