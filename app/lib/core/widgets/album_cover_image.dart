import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

/// Displays album cover art from a local file, a cached network URL, or a fallback icon.
class AlbumCoverImage extends StatelessWidget {
  const AlbumCoverImage({
    super.key,
    required this.localCoverPath,
    required this.hasCover,
    required this.resolvedCoverUrl,
    this.fallbackIcon = Icons.album_rounded,
    this.fallbackIconSize = 48,
    this.showLoadingSpinner = true,
  });

  final String? localCoverPath;
  final bool hasCover;
  final String? resolvedCoverUrl;
  final IconData fallbackIcon;
  final double fallbackIconSize;
  final bool showLoadingSpinner;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final localPath = localCoverPath;

    if (localPath != null && File(localPath).existsSync()) {
      return Image.file(File(localPath), fit: BoxFit.cover);
    }

    final coverUrl = resolvedCoverUrl;
    if (hasCover && coverUrl != null && coverUrl.isNotEmpty) {
      return CachedNetworkImage(
        imageUrl: coverUrl,
        fit: BoxFit.cover,
        placeholder: (context, url) => Container(
          color: theme.colorScheme.surfaceContainerHighest,
          child: showLoadingSpinner
              ? const Center(
                  child: SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                )
              : null,
        ),
        errorWidget: (context, url, error) => _buildFallback(theme),
      );
    }

    return _buildFallback(theme);
  }

  Widget _buildFallback(ThemeData theme) {
    return Container(
      color: theme.colorScheme.surfaceContainerHighest,
      child: Center(
        child: Icon(
          fallbackIcon,
          size: fallbackIconSize,
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}
