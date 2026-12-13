import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hoardlib/core/network/api_client.dart';
import 'package:hoardlib/core/story/story_providers.dart';
import 'package:hoardlib/features/settings/providers/settings_providers.dart';
import 'package:hoardlib/features/stats/models/listening_stats.dart';
import 'package:hoardlib/features/stats/models/stats_story_theme.dart';
import 'package:hoardlib/features/stats/presentation/widgets/stats_story_card_widget.dart';

/// Opens a modal bottom sheet previewing the 9:16 Recap story card for [stats].
Future<void> showShareStatsStorySheet({
  required BuildContext context,
  required ListeningStats stats,
}) {
  final theme = Theme.of(context);
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: theme.colorScheme.surfaceContainerLow,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (context) => ShareStatsStorySheet(stats: stats),
  );
}

/// Preview, solid-color picker, and export modal sheet for sharing Recap stats to a story.
class ShareStatsStorySheet extends ConsumerStatefulWidget {
  const ShareStatsStorySheet({super.key, required this.stats});

  final ListeningStats stats;

  @override
  ConsumerState<ShareStatsStorySheet> createState() =>
      _ShareStatsStorySheetState();
}

class _ShareStatsStorySheetState extends ConsumerState<ShareStatsStorySheet> {
  final GlobalKey _cardKey = GlobalKey();
  StatsStoryTheme _selectedTheme = StatsStoryTheme.presets.first;
  bool _isSharing = false;
  late final Map<int, ImageProvider> _albumImageProviders;
  late final Map<String, ImageProvider> _artistImageProviders;

  @override
  void initState() {
    super.initState();
    final apiClient = ref.read(apiClientProvider);
    _albumImageProviders = _buildAlbumImageProviders(apiClient);
    _artistImageProviders = _buildArtistImageProviders(apiClient);
  }

  Map<int, ImageProvider> _buildAlbumImageProviders(ApiClient apiClient) {
    final providers = <int, ImageProvider>{};

    for (final album in widget.stats.topAlbums.take(3)) {
      final provider = _resolveCoverProvider(
        apiClient: apiClient,
        localCoverPath: album.localCoverPath,
        hasCover: album.hasCover,
        coverUrl: album.coverUrl,
      );
      if (provider != null) {
        providers[album.albumId] = provider;
      }
    }

    for (final track in widget.stats.topTracks.take(5)) {
      if (providers.containsKey(track.albumId)) continue;
      final provider = _resolveCoverProvider(
        apiClient: apiClient,
        localCoverPath: track.albumLocalCoverPath,
        hasCover: track.albumHasCover,
        coverUrl: track.albumCoverUrl,
      );
      if (provider != null) {
        providers[track.albumId] = provider;
      }
    }

    return providers;
  }

  Map<String, ImageProvider> _buildArtistImageProviders(ApiClient apiClient) {
    final providers = <String, ImageProvider>{};

    for (final artist in widget.stats.topArtists.take(5)) {
      final provider = _resolveCoverProvider(
        apiClient: apiClient,
        localCoverPath: artist.topAlbumLocalCoverPath,
        hasCover: artist.topAlbumHasCover,
        coverUrl: artist.topAlbumCoverUrl,
      );
      if (provider != null) {
        providers[StatsStoryCardWidget.artistKey(artist)] = provider;
      }
    }

    return providers;
  }

  ImageProvider? _resolveCoverProvider({
    required ApiClient apiClient,
    required String? localCoverPath,
    required bool hasCover,
    required String coverUrl,
  }) {
    if (localCoverPath != null &&
        localCoverPath.isNotEmpty &&
        File(localCoverPath).existsSync()) {
      return FileImage(File(localCoverPath));
    }

    if (hasCover && coverUrl.isNotEmpty) {
      final resolvedUrl = apiClient.resolveUrl(coverUrl);
      if (resolvedUrl.isNotEmpty) {
        return CachedNetworkImageProvider(resolvedUrl);
      }
    }

    return null;
  }

  Future<void> _handleShare() async {
    if (_isSharing) return;
    setState(() => _isSharing = true);

    try {
      final shareService = ref.read(storyShareServiceProvider);
      final pngBytes = await shareService.captureWidget(_cardKey);
      await shareService.shareStoryImage(
        pngBytes: pngBytes,
        subject: 'HoardLib Recap — ${widget.stats.dateRangeLabel}',
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to generate story image')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSharing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final maxHeight = MediaQuery.sizeOf(context).height * 0.88;

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: Column(
        children: [
          Center(
            child: Container(
              margin: const EdgeInsets.only(top: 12, bottom: 4),
              width: 32,
              height: 4,
              decoration: BoxDecoration(
                color: theme.colorScheme.onSurfaceVariant.withValues(
                  alpha: 0.4,
                ),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 8, 4),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Share Recap to Story',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded),
                  tooltip: 'Close',
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
              child: Center(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: FittedBox(
                    fit: BoxFit.contain,
                    child: RepaintBoundary(
                      key: _cardKey,
                      child: StatsStoryCardWidget(
                        stats: widget.stats,
                        theme: _selectedTheme,
                        albumImageProviders: _albumImageProviders,
                        artistImageProviders: _artistImageProviders,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (final preset in StatsStoryTheme.presets)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 5),
                      child: _ColorSwatchButton(
                        preset: preset,
                        isSelected: preset == _selectedTheme,
                        onTap: () => setState(() => _selectedTheme = preset),
                      ),
                    ),
                ],
              ),
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _isSharing ? null : _handleShare,
                  icon: _isSharing
                      ? SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: theme.colorScheme.onPrimary,
                          ),
                        )
                      : const Icon(Icons.share_rounded),
                  label: Text(_isSharing ? 'Preparing...' : 'Share'),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ColorSwatchButton extends StatelessWidget {
  const _ColorSwatchButton({
    required this.preset,
    required this.isSelected,
    required this.onTap,
  });

  final StatsStoryTheme preset;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Semantics(
      label: preset.label,
      selected: isSelected,
      button: true,
      child: Tooltip(
        message: preset.label,
        child: InkResponse(
          onTap: onTap,
          radius: 22,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: preset.backgroundColor,
              shape: BoxShape.circle,
              border: Border.all(
                color: isSelected
                    ? preset.accentColor
                    : colorScheme.outline.withValues(alpha: 0.45),
                width: isSelected ? 2.5 : 1.2,
              ),
            ),
            child: isSelected
                ? Icon(Icons.check_rounded, size: 16, color: preset.accentColor)
                : null,
          ),
        ),
      ),
    );
  }
}
