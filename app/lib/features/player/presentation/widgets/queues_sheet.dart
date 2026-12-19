import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hoardlib/core/utils/formatters.dart';
import 'package:hoardlib/core/widgets/album_cover_image.dart';
import 'package:hoardlib/features/player/models/player_models.dart';
import 'package:hoardlib/features/player/providers/audio_providers.dart';
import 'package:hoardlib/features/settings/providers/settings_providers.dart';

/// Opens the modal bottom sheet listing all open album queues.
Future<void> showQueuesSheet(
  BuildContext context, {
  VoidCallback? onAllQueuesClosed,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (sheetContext) =>
        QueuesSheet(onAllQueuesClosed: onAllQueuesClosed),
  );
}

/// Modal bottom sheet displaying open album queues for switching or closing.
class QueuesSheet extends ConsumerWidget {
  const QueuesSheet({super.key, this.onAllQueuesClosed});

  /// Invoked after the sheet is dismissed when closing removes the final queue.
  final VoidCallback? onAllQueuesClosed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final queueState = ref.watch(playbackQueuesProvider);
    final apiClient = ref.watch(apiClientProvider);
    final audioPlayerService = ref.watch(audioPlayerServiceProvider);
    final livePosition = ref.watch(playerPositionStreamProvider).valueOrNull;
    final liveIndex = ref.watch(playerIndexStreamProvider).valueOrNull;

    final maxListHeight = MediaQuery.sizeOf(context).height * 0.6;

    return SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
            child: Row(
              children: [
                Text(
                  'Queues',
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  '${queueState.length} open',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          if (queueState.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
              child: Text(
                'No active queues',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            )
          else
            ConstrainedBox(
              constraints: BoxConstraints(maxHeight: maxListHeight),
              child: ListView.separated(
                shrinkWrap: true,
                padding: const EdgeInsets.only(bottom: 12),
                itemCount: queueState.queues.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (context, index) {
                  final queue = queueState.queues[index];
                  final isActive = index == queueState.activeIndex;
                  final tracks = queue.album.tracks;
                  final rawIndex = isActive
                      ? (liveIndex ??
                            audioPlayerService.currentIndex ??
                            queue.trackIndex)
                      : queue.trackIndex;
                  final trackIndex = tracks.isEmpty
                      ? 0
                      : rawIndex.clamp(0, tracks.length - 1);
                  final trackTitle = tracks.isNotEmpty
                      ? tracks[trackIndex].title
                      : '';
                  final position = isActive
                      ? (livePosition ?? audioPlayerService.currentPosition)
                      : Duration(milliseconds: queue.positionMs);
                  final loopMode = isActive
                      ? audioPlayerService.currentLoopMode
                      : queue.loopMode;
                  final shuffleEnabled = isActive
                      ? audioPlayerService.shuffleModeEnabled
                      : queue.shuffleModeEnabled;

                  final resolvedCoverUrl = queue.album.coverUrl.isNotEmpty
                      ? apiClient.resolveUrl(queue.album.coverUrl)
                      : null;

                  final trackLabel = tracks.isNotEmpty
                      ? 'Track ${trackIndex + 1}/${tracks.length} • $trackTitle'
                      : queue.album.artistName;

                  return ListTile(
                    selected: isActive,
                    selectedTileColor: colorScheme.primaryContainer.withValues(
                      alpha: 0.45,
                    ),
                    contentPadding: const EdgeInsets.fromLTRB(16, 6, 8, 6),
                    leading: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: SizedBox(
                        width: 48,
                        height: 48,
                        child: AlbumCoverImage(
                          localCoverPath: queue.album.localCoverPath,
                          hasCover: queue.album.hasCover,
                          resolvedCoverUrl: resolvedCoverUrl,
                          fallbackIcon: Icons.album_rounded,
                          fallbackIconSize: 24,
                          showLoadingSpinner: false,
                        ),
                      ),
                    ),
                    title: Text(
                      queue.album.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: isActive
                            ? FontWeight.bold
                            : FontWeight.w600,
                        color: isActive
                            ? colorScheme.onPrimaryContainer
                            : colorScheme.onSurface,
                      ),
                    ),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          trackLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            Text(
                              Formatters.formatDuration(position),
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: isActive
                                    ? FontWeight.w600
                                    : FontWeight.normal,
                                color: isActive
                                    ? colorScheme.primary
                                    : colorScheme.onSurfaceVariant,
                              ),
                            ),
                            if (shuffleEnabled) ...[
                              const SizedBox(width: 8),
                              Icon(
                                Icons.shuffle_rounded,
                                size: 13,
                                color: colorScheme.primary,
                              ),
                            ],
                            if (loopMode != LoopMode.off) ...[
                              const SizedBox(width: 6),
                              Icon(
                                loopMode == LoopMode.one
                                    ? Icons.repeat_one_rounded
                                    : Icons.repeat_rounded,
                                size: 13,
                                color: colorScheme.primary,
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                    trailing: IconButton(
                      icon: const Icon(Icons.close_rounded),
                      tooltip: 'Close queue',
                      onPressed: () async {
                        await ref
                            .read(audioControllerProvider)
                            .closeQueue(index);
                        if (!context.mounted) return;
                        if (ref.read(playbackQueuesProvider).isEmpty) {
                          Navigator.of(context).pop();
                          onAllQueuesClosed?.call();
                        }
                      },
                    ),
                    onTap: () async {
                      await ref
                          .read(audioControllerProvider)
                          .switchToQueue(index);
                      if (context.mounted) {
                        Navigator.of(context).pop();
                      }
                    },
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}
