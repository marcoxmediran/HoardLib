import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hoardlib/core/widgets/album_cover_image.dart';
import 'package:hoardlib/features/library/models/album.dart';
import 'package:hoardlib/features/library/presentation/screens/album_detail_screen.dart';
import 'package:hoardlib/features/player/providers/audio_providers.dart';
import 'package:hoardlib/features/settings/providers/settings_providers.dart';

/// Displays an offline-downloaded [Album] in either grid or compact list mode.
class DownloadedAlbumTile extends ConsumerWidget {
  const DownloadedAlbumTile({
    super.key,
    required this.album,
    required this.showAlbumArt,
    required this.onDeleteRequested,
  });

  final Album album;
  final bool showAlbumArt;
  final VoidCallback onDeleteRequested;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final apiClient = ref.watch(apiClientProvider);

    void openAlbumDetail() {
      Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) =>
              AlbumDetailScreen(albumId: album.id, initialAlbum: album),
        ),
      );
    }

    if (!showAlbumArt) {
      return Card(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 4,
          ),
          leading: CircleAvatar(
            backgroundColor: theme.colorScheme.primaryContainer,
            child: const Icon(Icons.album_rounded),
          ),
          title: Text(
            album.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          subtitle: Text(
            '${album.artistName} • ${album.tracks.length} tracks',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                icon: const Icon(Icons.play_circle_fill_rounded),
                iconSize: 32,
                color: theme.colorScheme.primary,
                onPressed: () {
                  ref.read(audioControllerProvider).playAlbum(album);
                },
              ),
              PopupMenuButton<String>(
                icon: const Icon(Icons.more_vert_rounded),
                onSelected: (val) {
                  if (val == 'delete') {
                    onDeleteRequested();
                  }
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(
                    value: 'delete',
                    child: Row(
                      children: [
                        Icon(Icons.delete_outline_rounded, color: Colors.red),
                        SizedBox(width: 8),
                        Text(
                          'Remove from Device',
                          style: TextStyle(color: Colors.red),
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

    final resolvedCoverUrl = album.coverUrl.isNotEmpty
        ? apiClient.resolveUrl(album.coverUrl)
        : null;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: openAlbumDetail,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  AlbumCoverImage(
                    localCoverPath: album.localCoverPath,
                    hasCover: album.hasCover,
                    resolvedCoverUrl: resolvedCoverUrl,
                  ),
                  Positioned(
                    top: 4,
                    right: 4,
                    child: Material(
                      color: Colors.black.withValues(alpha: 0.55),
                      shape: const CircleBorder(),
                      child: IconButton(
                        icon: const Icon(
                          Icons.delete_outline_rounded,
                          color: Colors.white,
                          size: 18,
                        ),
                        visualDensity: VisualDensity.compact,
                        tooltip: 'Remove from Device',
                        onPressed: onDeleteRequested,
                      ),
                    ),
                  ),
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
                ],
              ),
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
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${album.artistName} • ${album.tracks.length} tracks',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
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
}
