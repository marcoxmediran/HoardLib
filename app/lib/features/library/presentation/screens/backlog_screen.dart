import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hoardlib/core/widgets/alphabetical_scrubber.dart';
import 'package:hoardlib/core/widgets/server_unreachable_view.dart';
import 'package:hoardlib/features/library/models/album.dart';
import 'package:hoardlib/features/library/models/album_sort.dart';
import 'package:hoardlib/features/library/presentation/widgets/album_card.dart';
import 'package:hoardlib/features/library/presentation/widgets/album_sort_button.dart';
import 'package:hoardlib/features/library/providers/library_providers.dart';

/// Displays unlistened albums in the user's backlog with search and view toggles.
class BacklogScreen extends ConsumerStatefulWidget {
  const BacklogScreen({super.key});

  @override
  ConsumerState<BacklogScreen> createState() => _BacklogScreenState();
}

class _BacklogScreenState extends ConsumerState<BacklogScreen> {
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final GlobalKey _albumsSliverKey = GlobalKey();
  bool _isGridView = true;
  AlbumSort _sortBy = AlbumSort.title;
  String _searchQuery = '';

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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final backlogAsync = ref.watch(backlogAlbumsProvider);
    final filteredLabels = switch (backlogAsync.valueOrNull) {
      final albums? => _sortBy.scrubberLabels(_filterAndSort(albums)),
      null => const <String>[],
    };

    return Scaffold(
      body: AlphabeticalScrubber(
        scrollController: _scrollController,
        sliverKey: _albumsSliverKey,
        itemLabels: filteredLabels,
        mode: _sortBy.scrubberMode,
        isGrid: _isGridView,
        enabled: filteredLabels.isNotEmpty,
        child: RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(backlogAlbumsProvider);
          },
          child: CustomScrollView(
            controller: _scrollController,
            slivers: [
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
                            hintText: 'Search backlog albums & artists',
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
                      AlbumSortMenuButton(
                        sortBy: _sortBy,
                        onSelected: (sort) => setState(() => _sortBy = sort),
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
                  ),
                ),
              ),
              backlogAsync.when(
                data: (albums) {
                  final filtered = _filterAndSort(albums);

                  if (filtered.isEmpty) {
                    return SliverFillRemaining(
                      hasScrollBody: false,
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.all(32),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                _searchQuery.isEmpty
                                    ? Icons.task_alt_rounded
                                    : Icons.search_off_rounded,
                                size: 64,
                                color: theme.colorScheme.primary.withValues(
                                  alpha: 0.6,
                                ),
                              ),
                              const SizedBox(height: 16),
                              Text(
                                _searchQuery.isEmpty
                                    ? 'All Caught Up!'
                                    : 'No matching albums',
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                _searchQuery.isEmpty
                                    ? 'You have listened to all albums in your collection.'
                                    : 'Try adjusting your search query.',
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
                    );
                  }

                  if (_isGridView) {
                    return SliverPadding(
                      key: _albumsSliverKey,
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
                        delegate: SliverChildBuilderDelegate((context, index) {
                          return AlbumCard(
                            album: filtered[index],
                            showQuickPlayButton: true,
                          );
                        }, childCount: filtered.length),
                      ),
                    );
                  }
                  return SliverList(
                    key: _albumsSliverKey,
                    delegate: SliverChildBuilderDelegate((context, index) {
                      return AlbumCard(album: filtered[index], compact: true);
                    }, childCount: filtered.length),
                  );
                },
                loading: () => const SliverFillRemaining(
                  child: Center(child: CircularProgressIndicator()),
                ),
                error: (_, _) => SliverFillRemaining(
                  hasScrollBody: false,
                  child: ServerUnreachableView(
                    onRetry: () => ref.invalidate(backlogAlbumsProvider),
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
