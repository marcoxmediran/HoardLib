import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hoardlib/core/widgets/album_cover_image.dart';
import 'package:hoardlib/features/library/models/album.dart';
import 'package:hoardlib/features/library/providers/library_providers.dart';
import 'package:hoardlib/features/settings/providers/settings_providers.dart';

/// Displays an artist's cached profile photo, falling back to a library album cover or icon.
class ArtistProfileImage extends ConsumerWidget {
  const ArtistProfileImage({
    super.key,
    required this.artistName,
    this.fallbackAlbum,
    this.fallbackLocalCoverPath,
    this.fallbackHasCover = false,
    this.fallbackCoverUrl = '',
    this.fallbackIconSize = 48,
    this.alignment = const Alignment(0, -0.25),
    this.showLoadingSpinner = false,
  });

  final String artistName;
  final Album? fallbackAlbum;
  final String? fallbackLocalCoverPath;
  final bool fallbackHasCover;
  final String fallbackCoverUrl;
  final double fallbackIconSize;
  final Alignment alignment;
  final bool showLoadingSpinner;

  /// Selects the newest album with cover art from [albums], or the first album if none have art.
  static Album? selectRepresentativeAlbum(List<Album> albums) {
    if (albums.isEmpty) return null;

    final sorted = List<Album>.from(albums)
      ..sort((a, b) => (b.year ?? -1).compareTo(a.year ?? -1));

    for (final album in sorted) {
      final hasLocal =
          album.localCoverPath != null && album.localCoverPath!.isNotEmpty;
      final hasRemote = album.hasCover && album.coverUrl.isNotEmpty;
      if (hasLocal || hasRemote) return album;
    }

    return sorted.first;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final apiClient = ref.watch(apiClientProvider);
    final album = fallbackAlbum;
    final effectiveLocalCoverPath =
        album?.localCoverPath ?? fallbackLocalCoverPath;
    final effectiveHasCover = album?.hasCover ?? fallbackHasCover;
    final rawCoverUrl = album != null ? album.coverUrl : fallbackCoverUrl;
    final resolvedCoverUrl = rawCoverUrl.isNotEmpty
        ? apiClient.resolveUrl(rawCoverUrl)
        : null;

    final fallback = AlbumCoverImage(
      localCoverPath: effectiveLocalCoverPath,
      hasCover: effectiveHasCover,
      resolvedCoverUrl: resolvedCoverUrl,
      fallbackIcon: Icons.person_rounded,
      fallbackIconSize: fallbackIconSize,
      showLoadingSpinner: showLoadingSpinner,
    );

    final cachedUrl = ref
        .watch(artistImageServiceProvider)
        .getCachedUrl(artistName);
    final imageUrlAsync = ref.watch(artistImageUrlProvider(artistName));
    final effectiveUrl = imageUrlAsync.value ?? cachedUrl;

    if (effectiveUrl != null && effectiveUrl.isNotEmpty) {
      return CachedNetworkImage(
        imageUrl: effectiveUrl,
        fit: BoxFit.cover,
        alignment: alignment,
        placeholder: (context, url) => fallback,
        errorWidget: (context, url, error) => fallback,
      );
    }

    return fallback;
  }
}
