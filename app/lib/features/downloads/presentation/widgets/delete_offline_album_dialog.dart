import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hoardlib/features/downloads/providers/downloads_providers.dart';
import 'package:hoardlib/features/library/models/album.dart';

/// Shows a confirmation dialog before deleting an offline-downloaded [album].
Future<void> showDeleteOfflineAlbumDialog(
  BuildContext context,
  WidgetRef ref,
  Album album,
) {
  return showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Delete Offline Album?'),
      content: Text('Remove "${album.title}" from local device storage?'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () {
            Navigator.pop(ctx);
            ref
                .read(downloadedAlbumsProvider.notifier)
                .deleteDownload(album.id);
          },
          style: TextButton.styleFrom(foregroundColor: Colors.red),
          child: const Text('Delete'),
        ),
      ],
    ),
  );
}
