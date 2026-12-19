import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hoardlib/core/utils/error_formatter.dart';
import 'package:hoardlib/core/widgets/app_error_view.dart';
import 'package:hoardlib/core/widgets/server_unreachable_view.dart';
import 'package:hoardlib/features/library/presentation/widgets/album_card.dart';
import 'package:hoardlib/features/library/providers/library_providers.dart';

/// Displays an artist's discography and listened progress.
class ArtistDetailScreen extends ConsumerWidget {
  const ArtistDetailScreen({
    super.key,
    required this.artistId,
    required this.artistName,
  });

  final int artistId;
  final String artistName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final artistAsync = ref.watch(artistDetailProvider(artistId));
    final pendingChanges = ref.watch(pendingListenedChangesProvider);

    return Scaffold(
      appBar: AppBar(title: Text(artistName)),
      body: artistAsync.when(
        data: (artist) {
          final albums = applyPendingListenedToAlbums(
            artist.albums,
            pendingChanges,
          );
          if (albums.isEmpty) {
            return const AppErrorView(
              icon: Icons.album_outlined,
              title: 'No Albums Found',
              message: 'This artist currently has no albums in your library.',
            );
          }

          final listenedCount = albums.where((a) => a.listened).length;

          return CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'DISCOGRAPHY (${albums.length} ALBUMS)',
                        style: TextStyle(
                          fontSize: 12,
                          letterSpacing: 1.1,
                          fontWeight: FontWeight.bold,
                          color: theme.colorScheme.primary,
                        ),
                      ),
                      Text(
                        '$listenedCount / ${albums.length} Listened',
                        style: TextStyle(
                          fontSize: 12,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                sliver: SliverGrid(
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    childAspectRatio: 0.74,
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 10,
                  ),
                  delegate: SliverChildBuilderDelegate((context, index) {
                    return AlbumCard(album: albums[index]);
                  }, childCount: albums.length),
                ),
              ),
              const SliverToBoxAdapter(child: SizedBox(height: 80)),
            ],
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) {
          if (AppErrorFormatter.isNotFound(err)) {
            return AppErrorView(
              icon: Icons.person_off_rounded,
              title: 'Artist Not Found',
              message: 'This artist is no longer in your HoardLib library.',
              actionLabel: 'Go Back',
              actionIcon: Icons.arrow_back_rounded,
              onAction: () => Navigator.of(context).maybePop(),
            );
          }
          if (AppErrorFormatter.isNetworkError(err)) {
            return ServerUnreachableView(
              onRetry: () => ref.invalidate(artistDetailProvider(artistId)),
            );
          }
          return AppErrorView(
            icon: Icons.error_outline_rounded,
            iconColor: theme.colorScheme.error,
            title: 'Could Not Load Artist',
            message: AppErrorFormatter.format(
              err,
              fallback: 'Unable to load this artist right now.',
            ),
            actionLabel: 'Retry',
            actionIcon: Icons.refresh_rounded,
            onAction: () => ref.invalidate(artistDetailProvider(artistId)),
          );
        },
      ),
    );
  }
}
