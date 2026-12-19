import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hoardlib/core/constants/app_constants.dart';
import 'package:hoardlib/core/storage/storage_service.dart';
import 'package:hoardlib/core/widgets/album_cover_image.dart';
import 'package:hoardlib/core/widgets/alphabetical_scrubber.dart';
import 'package:hoardlib/core/widgets/collection_search_sliver.dart';
import 'package:hoardlib/core/widgets/server_unreachable_view.dart';
import 'package:hoardlib/features/library/models/album.dart';
import 'package:hoardlib/features/library/models/album_sort.dart';
import 'package:hoardlib/features/library/models/artist.dart';
import 'package:hoardlib/features/library/models/artist_sort.dart';
import 'package:hoardlib/features/library/presentation/screens/album_detail_screen.dart';
import 'package:hoardlib/features/library/presentation/screens/artist_detail_screen.dart';
import 'package:hoardlib/features/library/presentation/widgets/album_card.dart';
import 'package:hoardlib/features/library/presentation/widgets/album_sort_button.dart';
import 'package:hoardlib/features/library/presentation/widgets/artist_sort_button.dart';
import 'package:hoardlib/features/library/presentation/widgets/random_album_sheet.dart';
import 'package:hoardlib/features/library/providers/library_providers.dart';
import 'package:hoardlib/features/settings/providers/settings_providers.dart';

enum LibraryViewType { albums, artists }

enum AlbumFilterType {
  all('All'),
  unlistened('Unlistened'),
  listened('Listened');

  const AlbumFilterType(this.label);

  final String label;
}

/// Displays the full music library with Albums and Artists views, search, and filters.
class LibraryScreen extends ConsumerStatefulWidget {
  const LibraryScreen({super.key});

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen> {
  LibraryViewType _viewType = LibraryViewType.albums;
  AlbumFilterType _albumFilter = AlbumFilterType.all;
  AlbumSort _albumSort = AlbumSort.title;
  ArtistSort _artistSort = ArtistSort.name;
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final GlobalKey _contentSliverKey = GlobalKey();
  String _searchQuery = '';
  bool _isGridView = true;

  @override
  void initState() {
    super.initState();
    final savedFilter = ref
        .read(storageServiceProvider)
        .getString(AppConstants.keyLibraryAlbumFilter);
    _albumFilter = AlbumFilterType.values.firstWhere(
      (f) => f.name == savedFilter,
      orElse: () => AlbumFilterType.all,
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _resetScrollPosition() {
    if (_scrollController.hasClients && _scrollController.offset > 0) {
      _scrollController.jumpTo(0);
    }
  }

  void _setAlbumFilter(AlbumFilterType filter) {
    setState(() => _albumFilter = filter);
    ref
        .read(storageServiceProvider)
        .setString(AppConstants.keyLibraryAlbumFilter, filter.name);
    _resetScrollPosition();
  }

  void _clearSearch() {
    _searchController.clear();
    setState(() => _searchQuery = '');
  }

  void _clearFilters() {
    _searchController.clear();
    setState(() => _searchQuery = '');
    _setAlbumFilter(AlbumFilterType.all);
  }

  List<Album> _filterAndSortAlbums(List<Album> albums) {
    final filtered = albums.where((a) {
      if (_searchQuery.isNotEmpty) {
        if (!a.title.toLowerCase().contains(_searchQuery) &&
            !a.artistName.toLowerCase().contains(_searchQuery)) {
          return false;
        }
      }
      return switch (_albumFilter) {
        AlbumFilterType.unlistened => !a.listened,
        AlbumFilterType.listened => a.listened,
        AlbumFilterType.all => true,
      };
    }).toList();
    filtered.sort(_albumSort.compare);
    return filtered;
  }

  List<Artist> _filterAndSortArtists(List<Artist> artists) {
    final filtered = artists.where((a) {
      if (_searchQuery.isEmpty) return true;
      return a.name.toLowerCase().contains(_searchQuery);
    }).toList();
    filtered.sort(_artistSort.compare);
    return filtered;
  }

  Album? _representativeAlbum(Artist artist) {
    for (final album in artist.albums) {
      final hasLocal =
          album.localCoverPath != null && album.localCoverPath!.isNotEmpty;
      final hasRemote = album.hasCover && album.coverUrl.isNotEmpty;
      if (hasLocal || hasRemote) return album;
    }
    return artist.albums.isEmpty ? null : artist.albums.first;
  }

  Widget _buildControlBar({
    required ThemeData theme,
    required int? albumCount,
    required int? artistCount,
    required int? unlistenedCount,
    required List<Album> unlistenedAlbums,
  }) {
    final isFiltered = _albumFilter != AlbumFilterType.all;
    final filterFg = isFiltered
        ? theme.colorScheme.onSecondaryContainer
        : theme.colorScheme.onSurfaceVariant;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: SizedBox(
        height: 36,
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest.withValues(
                  alpha: 0.5,
                ),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _ViewToggleSegment(
                    label: 'Albums',
                    count: albumCount,
                    selected: _viewType == LibraryViewType.albums,
                    onTap: () {
                      if (_viewType == LibraryViewType.albums) return;
                      setState(() => _viewType = LibraryViewType.albums);
                      _resetScrollPosition();
                    },
                  ),
                  _ViewToggleSegment(
                    label: 'Artists',
                    count: artistCount,
                    selected: _viewType == LibraryViewType.artists,
                    onTap: () {
                      if (_viewType == LibraryViewType.artists) return;
                      setState(() => _viewType = LibraryViewType.artists);
                      _resetScrollPosition();
                    },
                  ),
                ],
              ),
            ),
            const Spacer(),
            if (_viewType == LibraryViewType.albums) ...[
              if (unlistenedAlbums.isNotEmpty) ...[
                Tooltip(
                  message: 'Random unlistened album',
                  child: Material(
                    color: theme.colorScheme.surfaceContainerHighest.withValues(
                      alpha: 0.5,
                    ),
                    borderRadius: BorderRadius.circular(10),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () => RandomAlbumSheet.show(
                        context,
                        unlistenedAlbums: unlistenedAlbums,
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
                      child: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: theme.colorScheme.outlineVariant.withValues(
                              alpha: 0.5,
                            ),
                          ),
                        ),
                        child: Icon(
                          Icons.casino_rounded,
                          size: 18,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
              ],
              PopupMenuButton<AlbumFilterType>(
                initialValue: _albumFilter,
                tooltip: 'Filter albums',
                onSelected: (filter) {
                  if (filter == _albumFilter) return;
                  _setAlbumFilter(filter);
                },
                itemBuilder: (_) => [
                  for (final option in AlbumFilterType.values)
                    CheckedPopupMenuItem(
                      value: option,
                      checked: _albumFilter == option,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(option.label),
                          if (option == AlbumFilterType.unlistened &&
                              unlistenedCount != null) ...[
                            const SizedBox(width: 6),
                            Text(
                              '($unlistenedCount)',
                              style: TextStyle(
                                fontSize: 12,
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                ],
                child: Container(
                  height: 34,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    color: isFiltered
                        ? theme.colorScheme.secondaryContainer
                        : theme.colorScheme.surfaceContainerHighest.withValues(
                            alpha: 0.5,
                          ),
                    borderRadius: BorderRadius.circular(10),
                    border: isFiltered
                        ? null
                        : Border.all(
                            color: theme.colorScheme.outlineVariant.withValues(
                              alpha: 0.5,
                            ),
                          ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.filter_list_rounded,
                        size: 16,
                        color: filterFg,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        _albumFilter.label,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: isFiltered
                              ? FontWeight.w600
                              : FontWeight.w500,
                          color: filterFg,
                        ),
                      ),
                      const SizedBox(width: 2),
                      Icon(
                        Icons.arrow_drop_down_rounded,
                        size: 18,
                        color: filterFg,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState({
    required ThemeData theme,
    required IconData icon,
    required String title,
    required String subtitle,
    String? clearLabel,
    VoidCallback? onClear,
  }) {
    return SliverFillRemaining(
      hasScrollBody: false,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 64,
                color: theme.colorScheme.primary.withValues(alpha: 0.6),
              ),
              const SizedBox(height: 16),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              if (clearLabel != null && onClear != null) ...[
                const SizedBox(height: 16),
                FilledButton.tonalIcon(
                  onPressed: onClear,
                  icon: const Icon(Icons.filter_alt_off_rounded, size: 18),
                  label: Text(clearLabel),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final apiClient = ref.watch(apiClientProvider);
    final allAlbumsAsync = ref.watch(allAlbumsProvider);
    final artistsAsync = ref.watch(artistsProvider);
    final pendingChanges = ref.watch(pendingListenedChangesProvider);

    final effectiveAlbums = switch (allAlbumsAsync.valueOrNull) {
      final albums? => applyPendingListenedToAlbums(albums, pendingChanges),
      null => null,
    };
    final effectiveArtists = switch (artistsAsync.valueOrNull) {
      final artists? => applyPendingListenedToArtists(artists, pendingChanges),
      null => null,
    };

    final filteredAlbums = switch (effectiveAlbums) {
      final albums? => _filterAndSortAlbums(albums),
      null => null,
    };
    final unlistenedAlbums = switch (effectiveAlbums) {
      final albums? => albums.where((a) => !a.listened).toList(),
      null => const <Album>[],
    };
    final unlistenedCount = effectiveAlbums == null
        ? null
        : unlistenedAlbums.length;
    final filteredArtists = switch (effectiveArtists) {
      final artists? => _filterAndSortArtists(artists),
      null => null,
    };

    final itemLabels = switch (_viewType) {
      LibraryViewType.albums => switch (filteredAlbums) {
        final albums? => _albumSort.scrubberLabels(albums),
        null => const <String>[],
      },
      LibraryViewType.artists => switch (filteredArtists) {
        final artists? => _artistSort.scrubberLabels(artists),
        null => const <String>[],
      },
    };

    final hasAlbumFilters =
        _searchQuery.isNotEmpty || _albumFilter != AlbumFilterType.all;

    return Scaffold(
      body: AlphabeticalScrubber(
        scrollController: _scrollController,
        sliverKey: _contentSliverKey,
        itemLabels: itemLabels,
        mode: _viewType == LibraryViewType.albums
            ? _albumSort.scrubberMode
            : _artistSort.scrubberMode,
        isGrid: _viewType == LibraryViewType.albums && _isGridView,
        enabled: itemLabels.isNotEmpty,
        child: RefreshIndicator(
          onRefresh: () =>
              ref.read(libraryNotifierProvider.notifier).refreshLibrary(),
          child: CustomScrollView(
            controller: _scrollController,
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            slivers: [
              CollectionSearchSliver(
                controller: _searchController,
                hintText: _viewType == LibraryViewType.albums
                    ? 'Search albums & artists'
                    : 'Search artists',
                searchQuery: _searchQuery,
                onChanged: (val) =>
                    setState(() => _searchQuery = val.trim().toLowerCase()),
                onClear: _clearSearch,
                trailing: _viewType == LibraryViewType.albums
                    ? [
                        AlbumSortMenuButton(
                          sortBy: _albumSort,
                          onSelected: (sort) {
                            setState(() => _albumSort = sort);
                            _resetScrollPosition();
                          },
                        ),
                        IconButton.filledTonal(
                          icon: Icon(
                            _isGridView
                                ? Icons.view_list_rounded
                                : Icons.grid_view_rounded,
                          ),
                          tooltip: _isGridView
                              ? 'Switch to List'
                              : 'Switch to Grid',
                          onPressed: () =>
                              setState(() => _isGridView = !_isGridView),
                        ),
                      ]
                    : [
                        ArtistSortMenuButton(
                          sortBy: _artistSort,
                          onSelected: (sort) {
                            setState(() => _artistSort = sort);
                            _resetScrollPosition();
                          },
                        ),
                      ],
                bottomHeight: 44,
                bottom: _buildControlBar(
                  theme: theme,
                  albumCount: filteredAlbums?.length,
                  artistCount: filteredArtists?.length,
                  unlistenedCount: unlistenedCount,
                  unlistenedAlbums: unlistenedAlbums,
                ),
              ),
              if (_viewType == LibraryViewType.albums)
                allAlbumsAsync.when(
                  data: (albums) {
                    final resolvedAlbums = applyPendingListenedToAlbums(
                      albums,
                      pendingChanges,
                    );
                    final filtered =
                        filteredAlbums ?? _filterAndSortAlbums(resolvedAlbums);

                    if (filtered.isEmpty) {
                      final isCaughtUp =
                          resolvedAlbums.isNotEmpty &&
                          _albumFilter == AlbumFilterType.unlistened &&
                          _searchQuery.isEmpty;
                      if (isCaughtUp) {
                        return _buildEmptyState(
                          theme: theme,
                          icon: Icons.task_alt_rounded,
                          title: 'All Caught Up!',
                          subtitle: 'You have listened to all albums in your collection.',
                          clearLabel: 'Show all albums',
                          onClear: _clearFilters,
                        );
                      }
                      return _buildEmptyState(
                        theme: theme,
                        icon: hasAlbumFilters
                            ? Icons.search_off_rounded
                            : Icons.library_music_rounded,
                        title: hasAlbumFilters
                            ? 'No matching albums'
                            : 'No Albums Yet',
                        subtitle: hasAlbumFilters
                            ? 'Try adjusting your search or filter.'
                            : 'Scan your music library on the server to see albums here.',
                        clearLabel: hasAlbumFilters ? 'Clear filters' : null,
                        onClear: hasAlbumFilters ? _clearFilters : null,
                      );
                    }

                    if (_isGridView) {
                      return SliverPadding(
                        key: _contentSliverKey,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        sliver: SliverGrid(
                          gridDelegate:
                              const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 2,
                                childAspectRatio: 0.74,
                                crossAxisSpacing: 10,
                                mainAxisSpacing: 10,
                              ),
                          delegate: SliverChildBuilderDelegate(
                            (context, index) => AlbumCard(
                              album: filtered[index],
                              showQuickPlayButton: true,
                            ),
                            childCount: filtered.length,
                          ),
                        ),
                      );
                    }
                    return SliverList(
                      key: _contentSliverKey,
                      delegate: SliverChildBuilderDelegate(
                        (context, index) =>
                            AlbumCard(album: filtered[index], compact: true),
                        childCount: filtered.length,
                      ),
                    );
                  },
                  loading: () => const SliverFillRemaining(
                    child: Center(child: CircularProgressIndicator()),
                  ),
                  error: (_, _) => SliverFillRemaining(
                    hasScrollBody: false,
                    child: ServerUnreachableView(
                      onRetry: () => ref.invalidate(allAlbumsProvider),
                    ),
                  ),
                )
              else
                artistsAsync.when(
                  data: (artists) {
                    final resolvedArtists = applyPendingListenedToArtists(
                      artists,
                      pendingChanges,
                    );
                    final filtered =
                        filteredArtists ??
                        _filterAndSortArtists(resolvedArtists);

                    if (filtered.isEmpty) {
                      final hasSearch = _searchQuery.isNotEmpty;
                      return _buildEmptyState(
                        theme: theme,
                        icon: hasSearch
                            ? Icons.search_off_rounded
                            : Icons.person_off_rounded,
                        title: hasSearch
                            ? 'No matching artists'
                            : 'No Artists Yet',
                        subtitle: hasSearch
                            ? 'Try adjusting your search query.'
                            : 'Scan your music library on the server to see artists here.',
                        clearLabel: hasSearch ? 'Clear search' : null,
                        onClear: hasSearch ? _clearSearch : null,
                      );
                    }

                    return SliverList(
                      key: _contentSliverKey,
                      delegate: SliverChildBuilderDelegate((context, index) {
                        final artist = filtered[index];
                        final albumsCount = artist.albums.length;
                        final listenedCount = artist.albums
                            .where((a) => a.listened)
                            .length;
                        final allListened =
                            albumsCount > 0 && listenedCount == albumsCount;
                        final coverAlbum = _representativeAlbum(artist);
                        final resolvedCoverUrl =
                            coverAlbum != null && coverAlbum.coverUrl.isNotEmpty
                            ? apiClient.resolveUrl(coverAlbum.coverUrl)
                            : null;

                        return ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 4,
                          ),
                          leading: ClipOval(
                            child: SizedBox(
                              width: 44,
                              height: 44,
                              child: AlbumCoverImage(
                                localCoverPath: coverAlbum?.localCoverPath,
                                hasCover: coverAlbum?.hasCover ?? false,
                                resolvedCoverUrl: resolvedCoverUrl,
                                fallbackIcon: Icons.person_rounded,
                                fallbackIconSize: 22,
                                showLoadingSpinner: false,
                              ),
                            ),
                          ),
                          title: Text(
                            artist.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(
                            '$albumsCount ${albumsCount == 1 ? 'album' : 'albums'} • $listenedCount listened',
                            style: TextStyle(
                              fontSize: 13,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (allListened) ...[
                                Icon(
                                  Icons.check_circle_rounded,
                                  size: 16,
                                  color: theme.colorScheme.primary,
                                ),
                                const SizedBox(width: 4),
                              ],
                              const Icon(Icons.chevron_right_rounded),
                            ],
                          ),
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute<void>(
                                builder: (_) => ArtistDetailScreen(
                                  artistId: artist.id,
                                  artistName: artist.name,
                                ),
                              ),
                            );
                          },
                        );
                      }, childCount: filtered.length),
                    );
                  },
                  loading: () => const SliverFillRemaining(
                    child: Center(child: CircularProgressIndicator()),
                  ),
                  error: (_, _) => SliverFillRemaining(
                    hasScrollBody: false,
                    child: ServerUnreachableView(
                      onRetry: () => ref.invalidate(artistsProvider),
                    ),
                  ),
                ),
              const SliverToBoxAdapter(child: SizedBox(height: 80)),
            ],
          ),
        ),
      ),
    );
  }
}

class _ViewToggleSegment extends StatelessWidget {
  const _ViewToggleSegment({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int? count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final textColor = selected
        ? theme.colorScheme.onSecondaryContainer
        : theme.colorScheme.onSurfaceVariant;
    final countColor = selected
        ? theme.colorScheme.onSecondaryContainer.withValues(alpha: 0.75)
        : theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.75);

    return Material(
      color: selected
          ? theme.colorScheme.secondaryContainer
          : Colors.transparent,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  color: textColor,
                ),
              ),
              if (count != null) ...[
                const SizedBox(width: 5),
                Text(
                  '$count',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: countColor,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
