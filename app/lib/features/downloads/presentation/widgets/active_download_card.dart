import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hoardlib/core/utils/formatters.dart';
import 'package:hoardlib/features/downloads/models/download_item.dart';
import 'package:hoardlib/features/downloads/providers/downloads_providers.dart';

/// Displays progress or failure controls for an active or failed [DownloadItem].
class ActiveDownloadCard extends ConsumerWidget {
  const ActiveDownloadCard({super.key, required this.item});

  final DownloadItem item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final isExtracting = item.status == DownloadStatus.extracting;
    final isFailed = item.status == DownloadStatus.failed;

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    item.album.title,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                if (isFailed)
                  Text(
                    'Failed',
                    style: TextStyle(
                      fontSize: 12,
                      color: theme.colorScheme.error,
                      fontWeight: FontWeight.w600,
                    ),
                  )
                else
                  Text(
                    _progressLabel(isExtracting),
                    style: TextStyle(
                      fontSize: 12,
                      color: theme.colorScheme.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
              ],
            ),
            if (isFailed) ...[
              const SizedBox(height: 6),
              Text(
                item.errorMessage ?? 'Download failed.',
                style: TextStyle(fontSize: 12, color: theme.colorScheme.error),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () {
                      ref
                          .read(activeDownloadsProvider.notifier)
                          .removeDownload(item.album.id);
                    },
                    child: const Text('Dismiss'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.tonalIcon(
                    onPressed: () {
                      ref
                          .read(downloadedAlbumsProvider.notifier)
                          .startDownload(item.album);
                    },
                    icon: const Icon(Icons.refresh_rounded, size: 16),
                    label: const Text('Retry'),
                  ),
                ],
              ),
            ] else ...[
              const SizedBox(height: 8),
              LinearProgressIndicator(
                value: (isExtracting || item.isIndeterminate)
                    ? null
                    : item.progress,
                borderRadius: BorderRadius.circular(4),
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _progressLabel(bool isExtracting) {
    if (isExtracting) return 'Extracting zip...';
    if (item.isIndeterminate) {
      return item.receivedBytes > 0
          ? Formatters.formatBytes(item.receivedBytes)
          : 'Downloading...';
    }
    if (item.totalBytes > 0) {
      return '${item.progressPercent}% • ${Formatters.formatBytes(item.receivedBytes)} / ${Formatters.formatBytes(item.totalBytes)}';
    }
    return '${item.progressPercent}%';
  }
}
