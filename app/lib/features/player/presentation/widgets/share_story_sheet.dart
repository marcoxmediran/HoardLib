import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hoardlib/core/story/story_palette.dart';
import 'package:hoardlib/core/story/story_providers.dart';
import 'package:hoardlib/features/library/models/album.dart';
import 'package:hoardlib/features/library/models/track.dart';
import 'package:hoardlib/features/player/presentation/widgets/story_card_widget.dart';
import 'package:hoardlib/features/player/providers/audio_providers.dart';

/// Opens a modal bottom sheet previewing the 9:16 story card for [track] and [album].
Future<void> showShareStorySheet({
  required BuildContext context,
  required Track track,
  required Album album,
  required String? resolvedCoverUrl,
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
    builder: (context) => ShareStorySheet(
      track: track,
      album: album,
      resolvedCoverUrl: resolvedCoverUrl,
    ),
  );
}

/// Preview and export modal sheet for sharing the currently playing song to a story.
class ShareStorySheet extends ConsumerStatefulWidget {
  const ShareStorySheet({
    super.key,
    required this.track,
    required this.album,
    required this.resolvedCoverUrl,
  });

  final Track track;
  final Album album;
  final String? resolvedCoverUrl;

  @override
  ConsumerState<ShareStorySheet> createState() => _ShareStorySheetState();
}

class _ShareStorySheetState extends ConsumerState<ShareStorySheet> {
  final GlobalKey _cardKey = GlobalKey();
  late final ImageProvider? _coverImageProvider;
  StoryPalette _palette = StoryPalette.fallback;
  String? _displayTitle;
  String? _displayArtist;
  bool _isSharing = false;

  @override
  void initState() {
    super.initState();
    _coverImageProvider = _resolveCoverImageProvider();
    _extractPalette();
    _loadEmbeddedMetadata();
  }

  ImageProvider? _resolveCoverImageProvider() {
    final localPath = widget.album.localCoverPath;
    if (localPath != null && File(localPath).existsSync()) {
      return FileImage(File(localPath));
    }

    final coverUrl = widget.resolvedCoverUrl;
    if (widget.album.hasCover && coverUrl != null && coverUrl.isNotEmpty) {
      return CachedNetworkImageProvider(coverUrl);
    }

    return null;
  }

  Future<void> _extractPalette() async {
    final provider = _coverImageProvider;
    if (provider == null) return;

    final extracted = await ref
        .read(storyColorExtractorProvider)
        .extractFromImageProvider(provider);
    if (mounted) {
      setState(() => _palette = extracted);
    }
  }

  Future<void> _loadEmbeddedMetadata() async {
    final localMetadata = await ref
        .read(trackMetadataServiceProvider)
        .readFromLocalFile(widget.track.localFilePath);

    String? title = localMetadata?.title;
    String? artist = localMetadata?.artist;

    if (title == null || artist == null) {
      final audioService = ref.read(audioPlayerServiceProvider);
      if (audioService.currentTrack?.id == widget.track.id) {
        final outputStatus = audioService.currentAudioOutputStatus;
        title ??= outputStatus.embeddedTitle;
        artist ??= outputStatus.embeddedArtist;
      }
    }

    if (mounted && (title != null || artist != null)) {
      setState(() {
        _displayTitle = title;
        _displayArtist = artist;
      });
    }
  }

  Future<void> _handleShare() async {
    if (_isSharing) return;
    setState(() => _isSharing = true);

    try {
      final shareService = ref.read(storyShareServiceProvider);
      final pngBytes = await shareService.captureWidget(_cardKey);
      final title = _displayTitle ?? widget.track.title;
      final artist =
          _displayArtist ??
          widget.track.resolveArtistName(widget.album.artistName);
      await shareService.shareStoryImage(
        pngBytes: pngBytes,
        subject: '$title — $artist',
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
    final maxHeight = MediaQuery.sizeOf(context).height * 0.86;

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
                    'Share to Story',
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
                      child: StoryCardWidget(
                        track: widget.track,
                        album: widget.album,
                        palette: _palette,
                        coverImageProvider: _coverImageProvider,
                        displayTitle: _displayTitle,
                        displayArtist: _displayArtist,
                      ),
                    ),
                  ),
                ),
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
