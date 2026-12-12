import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hoardlib/core/widgets/alphabetical_scrubber.dart';
import 'package:hoardlib/core/widgets/server_unreachable_view.dart';
import 'package:hoardlib/features/library/models/album.dart';
import 'package:hoardlib/features/library/models/album_sort.dart';
import 'package:hoardlib/features/library/models/artist.dart';
import 'package:hoardlib/features/library/presentation/screens/artist_detail_screen.dart';
import 'package:hoardlib/features/library/presentation/widgets/album_card.dart';
import 'package:hoardlib/features/library/presentation/widgets/album_sort_button.dart';
import 'package:hoardlib/features/library/providers/library_providers.dart';

enum LibraryViewType { albums, artists }

enum AlbumFilterType { all, unlistened, listened }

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
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final GlobalKey _contentSliverKey = GlobalKey();
  String _searchQuery = '';
  bool _isGridView = true;

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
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
    filtered.sort((a, b) => AlphabeticalScrubber.compareLabels(a.name, b.name));
    return filtered;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final allAlbumsAsync = ref.watch(allAlbumsProvider);
    final artistsAsync = ref.watch(artistsProvider);

    final itemLabels = switch (_viewType) {
      LibraryViewType.albums => switch (allAlbumsAsync.valueOrNull) {
        final albums? => _albumSort.scrubberLabels(
          _filterAndSortAlbums(albums),
        ),
        null => const <String>[],
      },
      LibraryViewType.artists => switch (artistsAsync.valueOrNull) {
        final artists? => _filterAndSortArtists(
          artists,
        ).map((a) => a.name).toList(),
        null => const <String>[],
      },
    };

    return Scaffold(
      body: AlphabeticalScrubber(
        scrollController: _scrollController,
        sliverKey: _contentSliverKey,
        itemLabels: itemLabels,
        mode: _viewType == LibraryViewType.albums
            ? _albumSort.scrubberMode
            : ScrubberMode.alphabetical,
        isGrid: _viewType == LibraryViewType.albums && _isGridView,
        enabled: itemLabels.isNotEmpty,
        child: RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(allAlbumsProvider);
            ref.invalidate(artistsProvider);
          },
          child: CustomScrollView(
            controller: _scrollController,
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                  child: Column(
                    children: [
                      SizedBox(
                        width: double.infinity,
                        child: SegmentedButton<LibraryViewType>(
                          segments: const [
                            ButtonSegment(
                              value: LibraryViewType.albums,
                              icon: Icon(Icons.album_rounded),
                              label: Text('Albums'),
                            ),
                            ButtonSegment(
                              value: LibraryViewType.artists,
                              icon: Icon(Icons.person_rounded),
                              label: Text('Artists'),
                            ),
                          ],
                          selected: {_viewType},
                          onSelectionChanged: (set) {
                            setState(() => _viewType = set.first);
                          },
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _searchController,
                              onChanged: (val) => setState(
                                () => _searchQuery = val.trim().toLowerCase(),
                              ),
                              decoration: InputDecoration(
                                hintText: _viewType == LibraryViewType.albums
                                    ? 'Search albums & artists'
                                    : 'Search artists',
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
                                fillColor: theme
                                    .colorScheme
                                    .surfaceContainerHighest
                                    .withValues(alpha: 0.5),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide.none,
                                ),
                              ),
                            ),
                          ),
                          if (_viewType == LibraryViewType.albums) ...[
                            const SizedBox(width: 8),
                            AlbumSortMenuButton(
                              sortBy: _albumSort,
                              onSelected: (sort) =>
                                  setState(() => _albumSort = sort),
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
                          ],
                        ],
                      ),
                      if (_viewType == LibraryViewType.albums) ...[
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            ChoiceChip(
                              label: const Text('All'),
                              selected: _albumFilter == AlbumFilterType.all,
                              onSelected: (_) => setState(
                                () => _albumFilter = AlbumFilterType.all,
                              ),
                            ),
                            const SizedBox(width: 6),
                            ChoiceChip(
                              label: const Text('Unlistened'),
                              selected:
                                  _albumFilter == AlbumFilterType.unlistened,
                              onSelected: (_) => setState(
                                () => _albumFilter = AlbumFilterType.unlistened,
                              ),
                            ),
                            const SizedBox(width: 6),
                            ChoiceChip(
                              label: const Text('Listened'),
                              selected:
                                  _albumFilter == AlbumFilterType.listened,
                              onSelected: (_) => setState(
                                () => _albumFilter = AlbumFilterType.listened,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              if (_viewType == LibraryViewType.albums)
                allAlbumsAsync.when(
                  data: (albums) {
                    final filtered = _filterAndSortAlbums(albums);

                    if (filtered.isEmpty) {
                      return const SliverFillRemaining(
                        hasScrollBody: false,
                        child: Center(child: Text('No albums found')),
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
                    final filtered = _filterAndSortArtists(artists);

                    if (filtered.isEmpty) {
                      return const SliverFillRemaining(
                        hasScrollBody: false,
                        child: Center(child: Text('No artists found')),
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

                        return ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 4,
                          ),
                          leading: CircleAvatar(
                            backgroundColor: theme.colorScheme.primaryContainer,
                            foregroundColor:
                                theme.colorScheme.onPrimaryContainer,
                            child: const Icon(Icons.person_rounded),
                          ),
                          title: Text(
                            artist.name,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(
                            '$albumsCount ${albumsCount == 1 ? 'album' : 'albums'} • $listenedCount listened',
                            style: TextStyle(
                              fontSize: 13,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                          trailing: const Icon(Icons.chevron_right_rounded),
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
