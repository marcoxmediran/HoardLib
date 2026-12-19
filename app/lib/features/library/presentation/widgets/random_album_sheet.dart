import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hoardlib/core/utils/error_formatter.dart';
import 'package:hoardlib/core/widgets/album_cover_image.dart';
import 'package:hoardlib/features/downloads/providers/downloads_providers.dart';
import 'package:hoardlib/features/library/models/album.dart';
import 'package:hoardlib/features/library/presentation/widgets/album_card.dart';
import 'package:hoardlib/features/library/providers/library_providers.dart';
import 'package:hoardlib/features/player/providers/audio_providers.dart';
import 'package:hoardlib/features/settings/providers/settings_providers.dart';

/// Modal bottom sheet that previews a randomly selected unlistened album.
class RandomAlbumSheet extends ConsumerStatefulWidget {
  const RandomAlbumSheet({
    super.key,
    required this.unlistenedAlbums,
    required this.onOpenAlbum,
    this.badgeLabel,
    this.random,
  });

  /// Non-empty pool of albums to choose from.
  final List<Album> unlistenedAlbums;

  /// Callback invoked when the user chooses to view the selected album's details.
  final ValueChanged<Album> onOpenAlbum;

  /// Optional custom badge label shown in the sheet header.
  final String? badgeLabel;

  /// Optional random generator for deterministic testing.
  final Random? random;

  /// Opens [RandomAlbumSheet] as a modal bottom sheet.
  static Future<void> show(
    BuildContext context, {
    required List<Album> unlistenedAlbums,
    required ValueChanged<Album> onOpenAlbum,
    String? badgeLabel,
    Random? random,
  }) {
    assert(unlistenedAlbums.isNotEmpty);
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => RandomAlbumSheet(
        unlistenedAlbums: unlistenedAlbums,
        onOpenAlbum: onOpenAlbum,
        badgeLabel: badgeLabel,
        random: random,
      ),
    );
  }

  @override
  ConsumerState<RandomAlbumSheet> createState() => _RandomAlbumSheetState();
}

class _RandomAlbumSheetState extends ConsumerState<RandomAlbumSheet> {
  late final Random _random;
  late Album _selectedAlbum;
  bool _isLoadingPlay = false;

  @override
  void initState() {
    super.initState();
    _random = widget.random ?? Random();
    _selectedAlbum = widget
        .unlistenedAlbums[_random.nextInt(widget.unlistenedAlbums.length)];
  }

  void _rollAgain() {
    if (widget.unlistenedAlbums.length <= 1) return;
    final candidates = widget.unlistenedAlbums
        .where((album) => album.id != _selectedAlbum.id)
        .toList();
    if (candidates.isEmpty) return;
    setState(() {
      _selectedAlbum = candidates[_random.nextInt(candidates.length)];
    });
  }

  Future<void> _playSelected() async {
    setState(() => _isLoadingPlay = true);
    try {
      final downloadedAlbum = ref
          .read(downloadedAlbumsProvider)
          .where((album) => album.id == _selectedAlbum.id)
          .firstOrNull;

      final Album playable;
      if (downloadedAlbum != null && downloadedAlbum.tracks.isNotEmpty) {
        playable = downloadedAlbum;
      } else if (_selectedAlbum.tracks.isNotEmpty) {
        playable = _selectedAlbum;
      } else {
        playable = await ref.read(
          albumDetailProvider(_selectedAlbum.id).future,
        );
      }

      if (playable.tracks.isEmpty) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No playable tracks found for this album.'),
          ),
        );
        return;
      }

      await ref.read(audioControllerProvider).playAlbum(playable);
      if (mounted) {
        Navigator.pop(context);
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppErrorFormatter.format(e, fallback: 'Could not start playback.'),
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isLoadingPlay = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final apiClient = ref.watch(apiClientProvider);
    final downloadedAlbum = ref
        .watch(downloadedAlbumsProvider)
        .where((album) => album.id == _selectedAlbum.id)
        .firstOrNull;
    final resolvedCoverUrl = _selectedAlbum.coverUrl.isNotEmpty
        ? apiClient.resolveUrl(_selectedAlbum.coverUrl)
        : null;
    final localCoverPath =
        downloadedAlbum?.localCoverPath ?? _selectedAlbum.localCoverPath;
    final count = widget.unlistenedAlbums.length;

    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(
                Icons.casino_rounded,
                size: 20,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(width: 8),
              Text(
                'Surprise Me',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: theme.colorScheme.secondaryContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  widget.badgeLabel ?? '$count unlistened',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: theme.colorScheme.onSecondaryContainer,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: SizedBox(
              width: 180,
              height: 180,
              child: AlbumCoverImage(
                localCoverPath: localCoverPath,
                hasCover: _selectedAlbum.hasCover,
                resolvedCoverUrl: resolvedCoverUrl,
                fallbackIconSize: 64,
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            _selectedAlbum.title,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            AlbumCard.formatSubtitle(_selectedAlbum),
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 14,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: _isLoadingPlay ? null : _playSelected,
                  icon: _isLoadingPlay
                      ? SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        )
                      : const Icon(Icons.play_arrow_rounded),
                  label: const Text('Play Now'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _isLoadingPlay
                      ? null
                      : () {
                          final album = _selectedAlbum;
                          Navigator.pop(context);
                          widget.onOpenAlbum(album);
                        },
                  icon: const Icon(Icons.album_outlined),
                  label: const Text('View Album'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: widget.unlistenedAlbums.length > 1 && !_isLoadingPlay
                ? _rollAgain
                : null,
            icon: const Icon(Icons.casino_rounded),
            label: const Text('Roll Again'),
          ),
        ],
      ),
    );
  }
}
