import 'package:hoardlib/core/widgets/alphabetical_scrubber.dart';
import 'package:hoardlib/features/library/models/artist.dart';

/// Sort options for the artists list view.
enum ArtistSort {
  name('Name (A–Z)'),
  albumCount('Most Albums'),
  unlistenedCount('Most Unlistened');

  const ArtistSort(this.label);

  /// Human-readable menu label for this sort option.
  final String label;

  /// Scrubber bucketing mode matching this sort order.
  ScrubberMode get scrubberMode =>
      this == ArtistSort.name ? ScrubberMode.alphabetical : ScrubberMode.exact;

  /// Compares [a] and [b] according to this sort option.
  int compare(Artist a, Artist b) {
    return switch (this) {
      ArtistSort.name => AlphabeticalScrubber.compareLabels(a.name, b.name),
      ArtistSort.albumCount => () {
        final countCmp = b.albums.length.compareTo(a.albums.length);
        return countCmp != 0
            ? countCmp
            : AlphabeticalScrubber.compareLabels(a.name, b.name);
      }(),
      ArtistSort.unlistenedCount => () {
        final aUnlistened = a.albums.where((album) => !album.listened).length;
        final bUnlistened = b.albums.where((album) => !album.listened).length;
        final countCmp = bUnlistened.compareTo(aUnlistened);
        return countCmp != 0
            ? countCmp
            : AlphabeticalScrubber.compareLabels(a.name, b.name);
      }(),
    };
  }

  /// Returns scrubber labels corresponding 1:1 to [artists] sorted by this option.
  List<String> scrubberLabels(List<Artist> artists) {
    return switch (this) {
      ArtistSort.name => artists.map((a) => a.name).toList(),
      ArtistSort.albumCount =>
        artists.map((a) => '${a.albums.length}').toList(),
      ArtistSort.unlistenedCount =>
        artists
            .map((a) => '${a.albums.where((album) => !album.listened).length}')
            .toList(),
    };
  }
}
