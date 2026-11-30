import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hoardlib/core/utils/formatters.dart';
import 'package:hoardlib/features/downloads/models/download_item.dart';
import 'package:hoardlib/features/downloads/presentation/widgets/active_download_card.dart';
import 'package:hoardlib/features/downloads/presentation/widgets/downloaded_album_tile.dart';
import 'package:hoardlib/features/downloads/providers/downloads_providers.dart';
import 'package:hoardlib/features/library/models/album.dart';

enum _DownloadSort { title, artist, year }

/// Displays offline-downloaded albums, active downloads, and storage usage.
class DownloadsScreen extends ConsumerStatefulWidget {
  const DownloadsScreen({super.key});

  @override
  ConsumerState<DownloadsScreen> createState() => _DownloadsScreenState();
}

class _DownloadsScreenState extends ConsumerState<DownloadsScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  _DownloadSort _sortBy = _DownloadSort.title;
  bool _showAlbumArt = true;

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
      return switch (_sortBy) {
        _DownloadSort.title => a.title.toLowerCase().compareTo(
          b.title.toLowerCase(),
        ),
        _DownloadSort.artist => () {
          final artistCmp = a.artistName.toLowerCase().compareTo(
            b.artistName.toLowerCase(),
          );
          return artistCmp != 0
              ? artistCmp
              : a.title.toLowerCase().compareTo(b.title.toLowerCase());
        }(),
        _DownloadSort.year => () {
          final yearCmp = (b.year ?? 0).compareTo(a.year ?? 0);
          return yearCmp != 0
              ? yearCmp
              : a.title.toLowerCase().compareTo(b.title.toLowerCase());
        }(),
      };
    });

    return filtered;
  }

  void _confirmDelete(BuildContext context, Album album) {
    showDialog<void>(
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final downloadedAlbums = ref.watch(downloadedAlbumsProvider);
    final activeDownloads = ref.watch(activeDownloadsProvider);
    final storageUsageAsync = ref.watch(storageUsageProvider);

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
              delegate: SliverChildBuilderDelegate(
                (context, index) => ActiveDownloadCard(item: activeList[index]),
                childCount: activeList.length,
              ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 12)),
          ],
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
                  return DownloadedAlbumTile(
                    album: album,
                    showAlbumArt: true,
                    onDeleteRequested: () => _confirmDelete(context, album),
                  );
                }, childCount: filteredAlbums.length),
              ),
            )
          else
            SliverList(
              delegate: SliverChildBuilderDelegate((context, index) {
                final album = filteredAlbums[index];
                return DownloadedAlbumTile(
                  album: album,
                  showAlbumArt: false,
                  onDeleteRequested: () => _confirmDelete(context, album),
                );
              }, childCount: filteredAlbums.length),
            ),
          const SliverToBoxAdapter(child: SizedBox(height: 80)),
        ],
      ),
    );
  }
}
