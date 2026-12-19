import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hoardlib/core/utils/formatters.dart';
import 'package:hoardlib/features/library/models/album.dart';
import 'package:hoardlib/features/library/models/track.dart';
import 'package:hoardlib/features/player/providers/audio_providers.dart';

/// Displays a streamlined [Track] row within an [Album] tracklist.
class TrackListTile extends ConsumerWidget {
  const TrackListTile({
    super.key,
    required this.track,
    required this.album,
    required this.index,
    this.showDivider = true,
  });

  final Track track;
  final Album album;
  final int index;
  final bool showDivider;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final currentAlbum = ref.watch(currentAlbumProvider);
    final playerStateAsync = ref.watch(playerStateStreamProvider);
    final currentIndexAsync = ref.watch(playerIndexStreamProvider);

    final isThisAlbum = currentAlbum?.id == album.id;
    final isCurrentTrack =
        isThisAlbum && currentIndexAsync.valueOrNull == index;
    final isPlayingThisTrack =
        isCurrentTrack && (playerStateAsync.valueOrNull?.playing ?? false);

    final showDistinctArtist =
        track.artistName != null &&
        track.artistName!.isNotEmpty &&
        track.artistName != album.artistName;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Material(
            color: isCurrentTrack
                ? scheme.primary.withValues(alpha: isDark ? 0.12 : 0.08)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () {
                if (isPlayingThisTrack) {
                  ref.read(audioControllerProvider).pause();
                } else if (isCurrentTrack) {
                  ref.read(audioControllerProvider).play();
                } else {
                  ref.read(audioControllerProvider).playTrack(track, album);
                }
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 11,
                ),
                child: Row(
                  children: [
                    SizedBox(
                      width: 28,
                      child: Center(
                        child: isPlayingThisTrack
                            ? Icon(
                                Icons.graphic_eq_rounded,
                                color: scheme.primary,
                                size: 20,
                              )
                            : isCurrentTrack
                            ? Icon(
                                Icons.pause_rounded,
                                color: scheme.primary,
                                size: 20,
                              )
                            : Text(
                                Formatters.formatTrackNumber(
                                  track.trackNumber ?? index + 1,
                                ),
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                  color: scheme.onSurfaceVariant,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            track.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: isCurrentTrack
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: isCurrentTrack
                                  ? scheme.primary
                                  : scheme.onSurface,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Row(
                            children: [
                              if (showDistinctArtist) ...[
                                Flexible(
                                  child: Text(
                                    track.artistName!,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                              ],
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 5,
                                  vertical: 1,
                                ),
                                decoration: BoxDecoration(
                                  color: scheme.surfaceContainerHigh,
                                  borderRadius: BorderRadius.circular(4),
                                  border: Border.all(
                                    color: scheme.outlineVariant.withValues(
                                      alpha: 0.45,
                                    ),
                                    width: 0.6,
                                  ),
                                ),
                                child: Text(
                                  track.extension.toUpperCase(),
                                  style: TextStyle(
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.4,
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                Formatters.formatBytes(track.fileSizeBytes),
                                style: TextStyle(
                                  fontSize: 12,
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    if (track.localFilePath != null)
                      Padding(
                        padding: const EdgeInsets.only(left: 12),
                        child: Icon(
                          Icons.download_done_rounded,
                          size: 16,
                          color: scheme.primary.withValues(alpha: 0.78),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (showDivider)
          Divider(
            height: 1,
            thickness: 0.6,
            indent: 56,
            endIndent: 16,
            color: scheme.outlineVariant.withValues(alpha: 0.6),
          ),
      ],
    );
  }
}
