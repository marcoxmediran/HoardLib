import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hoardlib/core/widgets/alphabetical_scrubber.dart';
import 'package:hoardlib/features/downloads/models/download_item.dart';
import 'package:hoardlib/features/downloads/presentation/widgets/active_download_card.dart';
import 'package:hoardlib/features/downloads/presentation/widgets/delete_offline_album_dialog.dart';
import 'package:hoardlib/features/downloads/providers/downloads_providers.dart';
import 'package:hoardlib/features/library/models/album.dart';
import 'package:hoardlib/features/library/presentation/widgets/album_card.dart';

enum _DownloadSort { title, artist, year }

/// Displays offline-downloaded albums and active downloads.
class DownloadsScreen extends ConsumerStatefulWidget {
  const DownloadsScreen({super.key});

  @override
  ConsumerState<DownloadsScreen> createState() => _DownloadsScreenState();
}

class _DownloadsScreenState extends ConsumerState<DownloadsScreen> {
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final GlobalKey _albumsSliverKey = GlobalKey();
  String _searchQuery = '';
  _DownloadSort _sortBy = _DownloadSort.title;
  bool _showAlbumArt = true;

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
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
        _DownloadSort.title => AlphabeticalScrubber.compareLabels(
          a.title,
          b.title,
        ),
        _DownloadSort.artist => () {
          final artistCmp = AlphabeticalScrubber.compareLabels(
            a.artistName,
            b.artistName,
          );
          return artistCmp != 0
              ? artistCmp
              : AlphabeticalScrubber.compareLabels(a.title, b.title);
        }(),
        _DownloadSort.year => () {
          final yearCmp = (b.year ?? 0).compareTo(a.year ?? 0);
          return yearCmp != 0
              ? yearCmp
              : AlphabeticalScrubber.compareLabels(a.title, b.title);
        }(),
      };
    });

    return filtered;
  }

  void _confirmDelete(BuildContext context, Album album) {
    showDeleteOfflineAlbumDialog(context, ref, album);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final downloadedAlbums = ref.watch(downloadedAlbumsProvider);
    final activeDownloads = ref.watch(activeDownloadsProvider);

    final filteredAlbums = _filterAndSort(downloadedAlbums);

    final activeList = activeDownloads.values
        .where(
          (d) =>
              d.status == DownloadStatus.downloading ||
              d.status == DownloadStatus.extracting ||
              d.status == DownloadStatus.failed,
        )
        .toList();

    final itemLabels = switch (_sortBy) {
      _DownloadSort.title => filteredAlbums.map((a) => a.title).toList(),
      _DownloadSort.artist => filteredAlbums.map((a) => a.artistName).toList(),
      _DownloadSort.year =>
        filteredAlbums
            .map((a) => a.year != null && a.year! > 0 ? '${a.year}' : '?')
            .toList(),
    };

    return Scaffold(
      body: AlphabeticalScrubber(
        scrollController: _scrollController,
        sliverKey: _albumsSliverKey,
        itemLabels: itemLabels,
        mode: _sortBy == _DownloadSort.year
            ? ScrubberMode.exact
            : ScrubberMode.alphabetical,
        isGrid: _showAlbumArt,
        enabled: filteredAlbums.isNotEmpty,
        child: CustomScrollView(
          controller: _scrollController,
          slivers: [
            if (downloadedAlbums.isNotEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _searchController,
                          onChanged: (val) => setState(
                            () => _searchQuery = val.trim().toLowerCase(),
                          ),
                          decoration: InputDecoration(
                            hintText: 'Search offline music',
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
                        tooltip: 'Sort offline music',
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
                  (context, index) =>
                      ActiveDownloadCard(item: activeList[index]),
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
                          color: theme.colorScheme.primary.withValues(
                            alpha: 0.5,
                          ),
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
                      'No offline music matches "$_searchQuery"',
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
                key: _albumsSliverKey,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                sliver: SliverGrid(
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    childAspectRatio: 0.74,
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 10,
                  ),
                  delegate: SliverChildBuilderDelegate((context, index) {
                    final album = filteredAlbums[index];
                    return AlbumCard(
                      album: album,
                      showStatusBadges: false,
                      showQuickPlayButton: true,
                    );
                  }, childCount: filteredAlbums.length),
                ),
              )
            else
              SliverList(
                key: _albumsSliverKey,
                delegate: SliverChildBuilderDelegate((context, index) {
                  final album = filteredAlbums[index];
                  return AlbumCard(
                    album: album,
                    compact: true,
                    showStatusBadges: false,
                    onDeleteRequested: () => _confirmDelete(context, album),
                  );
                }, childCount: filteredAlbums.length),
              ),
            const SliverToBoxAdapter(child: SizedBox(height: 80)),
          ],
        ),
      ),
    );
  }
}
