import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hoardlib/core/widgets/album_cover_image.dart';
import 'package:hoardlib/features/player/presentation/screens/player_screen.dart';
import 'package:hoardlib/features/player/providers/audio_providers.dart';
import 'package:hoardlib/features/settings/providers/settings_providers.dart';

/// Persistent mini player bar docked above the bottom navigation bar.
class MiniPlayerDock extends ConsumerWidget {
  const MiniPlayerDock({
    super.key,
    this.onTap,
    this.onVerticalDragUpdate,
    this.onVerticalDragEnd,
  });

  /// Called when the dock is tapped; defaults to opening [PlayerScreen] as a modal sheet.
  final VoidCallback? onTap;

  /// Called as the user drags vertically on the dock.
  final GestureDragUpdateCallback? onVerticalDragUpdate;

  /// Called when a vertical drag on the dock ends.
  final GestureDragEndCallback? onVerticalDragEnd;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final apiClient = ref.watch(apiClientProvider);
    final audioPlayerService = ref.watch(audioPlayerServiceProvider);
    final currentAlbum = ref.watch(currentAlbumProvider);
    final playerStateAsync = ref.watch(playerStateStreamProvider);
    final positionAsync = ref.watch(playerPositionStreamProvider);
    final durationAsync = ref.watch(playerDurationStreamProvider);
    final currentIndexAsync = ref.watch(playerIndexStreamProvider);

    final currentIndex = currentIndexAsync.valueOrNull ?? 0;
    final playlist = audioPlayerService.currentPlaylist;

    if (currentAlbum == null || playlist.isEmpty) {
      return const SizedBox.shrink();
    }

    final currentTrack = (currentIndex >= 0 && currentIndex < playlist.length)
        ? playlist[currentIndex]
        : null;

    final isPlaying = playerStateAsync.valueOrNull?.playing ?? false;
    final position = positionAsync.valueOrNull ?? Duration.zero;
    final duration = durationAsync.valueOrNull ?? Duration.zero;
    final progress = (duration.inMilliseconds > 0)
        ? (position.inMilliseconds / duration.inMilliseconds).clamp(0.0, 1.0)
        : 0.0;

    final resolvedCoverUrl = currentAlbum.coverUrl.isNotEmpty
        ? apiClient.resolveUrl(currentAlbum.coverUrl)
        : null;

    final navBarColor =
        theme.navigationBarTheme.backgroundColor ??
        theme.colorScheme.surfaceContainer;

    return Container(
      color: navBarColor,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Container(
        decoration: BoxDecoration(
          color: navBarColor,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.15),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onVerticalDragUpdate: onVerticalDragUpdate,
          onVerticalDragEnd: onVerticalDragEnd,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap:
                  onTap ??
                  () {
                    showModalBottomSheet<void>(
                      context: context,
                      isScrollControlled: true,
                      useSafeArea: true,
                      backgroundColor: theme.scaffoldBackgroundColor,
                      builder: (context) => const PlayerScreen(),
                    );
                  },
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 6,
                    ),
                    child: Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: SizedBox(
                            width: 46,
                            height: 46,
                            child: AlbumCoverImage(
                              localCoverPath: currentAlbum.localCoverPath,
                              hasCover: currentAlbum.hasCover,
                              resolvedCoverUrl: resolvedCoverUrl,
                              fallbackIcon: Icons.music_note_rounded,
                              fallbackIconSize: 20,
                              showLoadingSpinner: false,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                currentTrack?.title ?? currentAlbum.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                currentTrack?.resolveArtistName(
                                      currentAlbum.artistName,
                                    ) ??
                                    currentAlbum.artistName,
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
                        IconButton(
                          icon: Icon(
                            isPlaying
                                ? Icons.pause_rounded
                                : Icons.play_arrow_rounded,
                            size: 30,
                          ),
                          color: theme.colorScheme.primary,
                          onPressed: () {
                            if (isPlaying) {
                              ref.read(audioControllerProvider).pause();
                            } else {
                              ref.read(audioControllerProvider).play();
                            }
                          },
                        ),
                        IconButton(
                          icon: const Icon(Icons.skip_next_rounded, size: 28),
                          color: theme.colorScheme.onSurface,
                          onPressed: () {
                            ref.read(audioControllerProvider).seekToNext();
                          },
                        ),
                      ],
                    ),
                  ),
                  LinearProgressIndicator(
                    value: progress,
                    minHeight: 2.5,
                    backgroundColor: Colors.transparent,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      theme.colorScheme.primary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
