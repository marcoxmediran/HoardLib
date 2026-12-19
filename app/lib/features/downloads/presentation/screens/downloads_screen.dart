import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hoardlib/core/widgets/alphabetical_scrubber.dart';
import 'package:hoardlib/core/widgets/collection_search_sliver.dart';
import 'package:hoardlib/features/downloads/models/download_item.dart';
import 'package:hoardlib/features/downloads/presentation/widgets/active_download_card.dart';
import 'package:hoardlib/features/downloads/presentation/widgets/delete_offline_album_dialog.dart';
import 'package:hoardlib/features/downloads/providers/downloads_providers.dart';
import 'package:hoardlib/features/library/models/album.dart';
import 'package:hoardlib/features/library/models/album_sort.dart';
import 'package:hoardlib/features/library/presentation/screens/album_detail_screen.dart';
import 'package:hoardlib/features/library/presentation/widgets/album_card.dart';
import 'package:hoardlib/features/library/presentation/widgets/album_sort_button.dart';
import 'package:hoardlib/features/library/presentation/widgets/random_album_sheet.dart';
import 'package:hoardlib/features/library/providers/library_providers.dart';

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
  AlbumSort _sortBy = AlbumSort.title;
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

    filtered.sort(_sortBy.compare);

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
    final pendingChanges = ref.watch(pendingListenedChangesProvider);

    final effectiveDownloaded = applyPendingListenedToAlbums(
      downloadedAlbums,
      pendingChanges,
    );
    final unlistenedOffline = effectiveDownloaded
        .where((a) => !a.listened)
        .toList();
    final hasUnlistenedOffline = unlistenedOffline.isNotEmpty;
    final randomPool = hasUnlistenedOffline
        ? unlistenedOffline
        : effectiveDownloaded;
    final randomBadgeLabel = hasUnlistenedOffline
        ? '${unlistenedOffline.length} unlistened'
        : '${effectiveDownloaded.length} offline';
    final randomTooltip = hasUnlistenedOffline
        ? 'Random unlistened album'
        : 'Random offline album';

    final filteredAlbums = _filterAndSort(effectiveDownloaded);

    final activeList = activeDownloads.values
        .where(
          (d) =>
              d.status == DownloadStatus.downloading ||
              d.status == DownloadStatus.extracting ||
              d.status == DownloadStatus.failed,
        )
        .toList();

    final itemLabels = _sortBy.scrubberLabels(filteredAlbums);

    return Scaffold(
      body: AlphabeticalScrubber(
        scrollController: _scrollController,
        sliverKey: _albumsSliverKey,
        itemLabels: itemLabels,
        mode: _sortBy.scrubberMode,
        isGrid: _showAlbumArt,
        enabled: filteredAlbums.isNotEmpty,
        child: CustomScrollView(
          controller: _scrollController,
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          slivers: [
            if (downloadedAlbums.isNotEmpty)
              CollectionSearchSliver(
                controller: _searchController,
                hintText: 'Search offline music',
                searchQuery: _searchQuery,
                onChanged: (val) =>
                    setState(() => _searchQuery = val.trim().toLowerCase()),
                onClear: () {
                  _searchController.clear();
                  setState(() => _searchQuery = '');
                },
                trailing: [
                  IconButton.filledTonal(
                    icon: const Icon(Icons.casino_rounded),
                    tooltip: randomTooltip,
                    onPressed: () => RandomAlbumSheet.show(
                      context,
                      unlistenedAlbums: randomPool,
                      badgeLabel: randomBadgeLabel,
                      onOpenAlbum: (album) {
                        Navigator.push(
                          context,
                          MaterialPageRoute<void>(
                            builder: (_) => AlbumDetailScreen(
                              albumId: album.id,
                              initialAlbum: album,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  AlbumSortMenuButton(
                    sortBy: _sortBy,
                    tooltip: 'Sort offline music',
                    onSelected: (sort) => setState(() => _sortBy = sort),
                  ),
                  IconButton.filledTonal(
                    icon: Icon(
                      _showAlbumArt
                          ? Icons.view_list_rounded
                          : Icons.grid_view_rounded,
                    ),
                    tooltip: _showAlbumArt ? 'Compact List' : 'Show Album Art',
                    onPressed: () =>
                        setState(() => _showAlbumArt = !_showAlbumArt),
                  ),
                ],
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
