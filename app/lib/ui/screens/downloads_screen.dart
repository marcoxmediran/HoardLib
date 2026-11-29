import 'dart:io';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hoardlib/core/network/api_client.dart';
import 'package:hoardlib/core/utils/formatters.dart';
import 'package:hoardlib/models/album.dart';
import 'package:hoardlib/models/download_item.dart';
import 'package:hoardlib/providers/audio_provider.dart';
import 'package:hoardlib/providers/downloads_provider.dart';
import 'package:hoardlib/providers/settings_provider.dart';
import 'package:hoardlib/ui/screens/album_detail_screen.dart';

enum _DownloadSort { title, artist, year }

class DownloadsScreen extends ConsumerStatefulWidget {
  const DownloadsScreen({super.key});

  @override
  ConsumerState<DownloadsScreen> createState() => _DownloadsScreenState();
}

class _DownloadsScreenState extends ConsumerState<DownloadsScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  _DownloadSort _sortBy = _DownloadSort.title;
  bool _showAlbumArt = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<Album> _filterAndSort(List<Album> albums) {
    final filtered = albums.where((a) {
      if (_searchQuery.isEmpty) return true;
      return a.title.toLowerCase().contains(_searchQuery) ||
          a.artistName.toLowerCase().contains(_searchQuery);
    }).toList();

    filtered.sort((a, b) {
      switch (_sortBy) {
        case _DownloadSort.title:
          return a.title.toLowerCase().compareTo(b.title.toLowerCase());
        case _DownloadSort.artist:
          final artistCmp = a.artistName.toLowerCase().compareTo(
            b.artistName.toLowerCase(),
          );
          if (artistCmp != 0) return artistCmp;
          return a.title.toLowerCase().compareTo(b.title.toLowerCase());
        case _DownloadSort.year:
          final yearCmp = (b.year ?? 0).compareTo(a.year ?? 0);
          if (yearCmp != 0) return yearCmp;
          return a.title.toLowerCase().compareTo(b.title.toLowerCase());
      }
    });

    return filtered;
  }

  void _confirmDelete(BuildContext context, Album album) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Offline Album?'),
        content: Text('Remove "${album.title}" from local device storage?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              ref
                  .read(downloadedAlbumsProvider.notifier)
                  .deleteDownload(album.id);
            },
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  Widget _buildAlbumCover(Album album, ApiClient apiClient, ThemeData theme) {
    if (album.localCoverPath != null &&
        File(album.localCoverPath!).existsSync()) {
      return Image.file(File(album.localCoverPath!), fit: BoxFit.cover);
    }
    if (album.hasCover && album.coverUrl.isNotEmpty) {
      return CachedNetworkImage(
        imageUrl: apiClient.resolveUrl(album.coverUrl),
        fit: BoxFit.cover,
        placeholder: (context, url) => Container(
          color: theme.colorScheme.surfaceContainerHighest,
          child: const Center(
            child: SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          ),
        ),
        errorWidget: (context, url, error) => Container(
          color: theme.colorScheme.surfaceContainerHighest,
          child: Icon(
            Icons.album_rounded,
            size: 48,
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      );
    }
    return Container(
      color: theme.colorScheme.surfaceContainerHighest,
      child: Center(
        child: Icon(
          Icons.album_rounded,
          size: 48,
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final downloadedAlbums = ref.watch(downloadedAlbumsProvider);
    final activeDownloads = ref.watch(activeDownloadsProvider);
    final storageUsageAsync = ref.watch(storageUsageProvider);
    final apiClient = ref.watch(apiClientProvider);

    final filteredAlbums = _filterAndSort(downloadedAlbums);

    final activeList = activeDownloads.values
        .where(
          (d) =>
              d.status == DownloadStatus.downloading ||
              d.status == DownloadStatus.extracting ||
              d.status == DownloadStatus.failed,
        )
        .toList();

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          // Header Card with Storage Stat
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Card(
                color: theme.colorScheme.surfaceContainerHigh,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: theme.colorScheme.primaryContainer,
                        ),
                        child: Icon(
                          Icons.download_done_rounded,
                          color: theme.colorScheme.onPrimaryContainer,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Offline Music Collection',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 15,
                              ),
                            ),
                            const SizedBox(height: 2),
                            storageUsageAsync.when(
                              data: (bytes) => Text(
                                '${downloadedAlbums.length} albums • ${Formatters.formatBytes(bytes)} used',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                              loading: () => const Text(
                                'Calculating storage...',
                                style: TextStyle(fontSize: 13),
                              ),
                              error: (_, _) => Text(
                                '${downloadedAlbums.length} albums offline',
                                style: const TextStyle(fontSize: 13),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),

          // Search, Sort & Album Art Toggle Bar
          if (downloadedAlbums.isNotEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _searchController,
                        onChanged: (val) => setState(
                          () => _searchQuery = val.trim().toLowerCase(),
                        ),
                        decoration: InputDecoration(
                          hintText: 'Search downloads...',
                          prefixIcon: const Icon(
                            Icons.search_rounded,
                            size: 20,
                          ),
                          suffixIcon: _searchQuery.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(
                                    Icons.clear_rounded,
                                    size: 18,
                                  ),
                                  onPressed: () {
                                    _searchController.clear();
                                    setState(() => _searchQuery = '');
                                  },
                                )
                              : null,
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          filled: true,
                          fillColor: theme.colorScheme.surfaceContainerHighest
                              .withValues(alpha: 0.5),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    PopupMenuButton<_DownloadSort>(
                      icon: const Icon(Icons.sort_rounded),
                      tooltip: 'Sort downloads',
                      initialValue: _sortBy,
                      onSelected: (sort) => setState(() => _sortBy = sort),
                      itemBuilder: (_) => [
                        CheckedPopupMenuItem(
                          value: _DownloadSort.title,
                          checked: _sortBy == _DownloadSort.title,
                          child: const Text('Title (A–Z)'),
                        ),
                        CheckedPopupMenuItem(
                          value: _DownloadSort.artist,
                          checked: _sortBy == _DownloadSort.artist,
                          child: const Text('Artist (A–Z)'),
                        ),
                        CheckedPopupMenuItem(
                          value: _DownloadSort.year,
                          checked: _sortBy == _DownloadSort.year,
                          child: const Text('Year (Newest)'),
                        ),
                      ],
                    ),
                    IconButton.filledTonal(
                      icon: Icon(
                        _showAlbumArt
                            ? Icons.view_list_rounded
                            : Icons.grid_view_rounded,
                      ),
                      tooltip: _showAlbumArt
                          ? 'Compact List'
                          : 'Show Album Art',
                      onPressed: () =>
                          setState(() => _showAlbumArt = !_showAlbumArt),
                    ),
                  ],
                ),
              ),
            ),

          // Active Downloads Section
          if (activeList.isNotEmpty) ...[
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
                child: Text(
                  'DOWNLOADING NOW',
                  style: TextStyle(
                    fontSize: 11,
                    letterSpacing: 1.1,
                    fontWeight: FontWeight.bold,
                    color: theme.colorScheme.primary,
                  ),
                ),
              ),
            ),
            SliverList(
              delegate: SliverChildBuilderDelegate((context, index) {
                final item = activeList[index];
                final isExtracting = item.status == DownloadStatus.extracting;
                final isFailed = item.status == DownloadStatus.failed;
                return Card(
                  margin: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 4,
                  ),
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
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            if (isFailed) ...[
                              Text(
                                'Failed',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: theme.colorScheme.error,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ] else ...[
                              Text(
                                isExtracting
                                    ? 'Extracting zip...'
                                    : item.isIndeterminate
                                    ? (item.receivedBytes > 0
                                          ? Formatters.formatBytes(
                                              item.receivedBytes,
                                            )
                                          : 'Downloading...')
                                    : item.totalBytes > 0
                                    ? '${item.progressPercent}% • ${Formatters.formatBytes(item.receivedBytes)} / ${Formatters.formatBytes(item.totalBytes)}'
                                    : '${item.progressPercent}%',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: theme.colorScheme.primary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ],
                        ),
                        if (isFailed) ...[
                          const SizedBox(height: 6),
                          Text(
                            item.errorMessage ?? 'Download failed.',
                            style: TextStyle(
                              fontSize: 12,
                              color: theme.colorScheme.error,
                            ),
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
              }, childCount: activeList.length),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 12)),
          ],

          // Downloaded Albums List / Grid
          if (downloadedAlbums.isEmpty && activeList.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.cloud_download_rounded,
                        size: 64,
                        color: theme.colorScheme.primary.withValues(alpha: 0.5),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'No Offline Albums',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Tap the download button on any album to download the entire zip for offline playback.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 14,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            )
          else if (filteredAlbums.isEmpty && downloadedAlbums.isNotEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Text(
                    'No downloads match "$_searchQuery"',
                    style: TextStyle(
                      fontSize: 14,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
            )
          else if (_showAlbumArt)
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              sliver: SliverGrid(
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  childAspectRatio: 0.72,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                ),
                delegate: SliverChildBuilderDelegate((context, index) {
                  final album = filteredAlbums[index];
                  return Card(
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => AlbumDetailScreen(
                              albumId: album.id,
                              initialAlbum: album,
                            ),
                          ),
                        );
                      },
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                _buildAlbumCover(album, apiClient, theme),
                                Positioned(
                                  top: 4,
                                  right: 4,
                                  child: Material(
                                    color: Colors.black.withValues(alpha: 0.55),
                                    shape: const CircleBorder(),
                                    child: IconButton(
                                      icon: const Icon(
                                        Icons.delete_outline_rounded,
                                        color: Colors.white,
                                        size: 18,
                                      ),
                                      visualDensity: VisualDensity.compact,
                                      tooltip: 'Remove from Device',
                                      onPressed: () =>
                                          _confirmDelete(context, album),
                                    ),
                                  ),
                                ),
                                Positioned(
                                  bottom: 6,
                                  right: 6,
                                  child: Material(
                                    color: theme.colorScheme.primaryContainer,
                                    shape: const CircleBorder(),
                                    child: IconButton(
                                      icon: Icon(
                                        Icons.play_arrow_rounded,
                                        color:
                                            theme.colorScheme.onPrimaryContainer,
                                      ),
                                      visualDensity: VisualDensity.compact,
                                      onPressed: () {
                                        ref
                                            .read(audioControllerProvider)
                                            .playAlbum(album);
                                      },
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.all(10),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  album.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${album.artistName} • ${album.tracks.length} tracks',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }, childCount: filteredAlbums.length),
              ),
            )
          else
            SliverList(
              delegate: SliverChildBuilderDelegate((context, index) {
                final album = filteredAlbums[index];
                return Card(
                  margin: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 4,
                  ),
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 4,
                    ),
                    leading: CircleAvatar(
                      backgroundColor: theme.colorScheme.primaryContainer,
                      child: const Icon(Icons.album_rounded),
                    ),
                    title: Text(
                      album.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Text(
                      '${album.artistName} • ${album.tracks.length} tracks',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.play_circle_fill_rounded),
                          iconSize: 32,
                          color: theme.colorScheme.primary,
                          onPressed: () {
                            ref.read(audioControllerProvider).playAlbum(album);
                          },
                        ),
                        PopupMenuButton<String>(
                          icon: const Icon(Icons.more_vert_rounded),
                          onSelected: (val) {
                            if (val == 'delete') {
                              _confirmDelete(context, album);
                            }
                          },
                          itemBuilder: (_) => [
                            const PopupMenuItem(
                              value: 'delete',
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.delete_outline_rounded,
                                    color: Colors.red,
                                  ),
                                  SizedBox(width: 8),
                                  Text(
                                    'Remove from Device',
                                    style: TextStyle(color: Colors.red),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => AlbumDetailScreen(
                            albumId: album.id,
                            initialAlbum: album,
                          ),
                        ),
                      );
                    },
                  ),
                );
              }, childCount: filteredAlbums.length),
            ),
          const SliverToBoxAdapter(child: SizedBox(height: 80)),
        ],
      ),
    );
  }
}
