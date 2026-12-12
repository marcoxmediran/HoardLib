import 'package:hoardlib/core/widgets/alphabetical_scrubber.dart';
import 'package:hoardlib/features/library/models/album.dart';

/// Sort options shared across album list and grid screens.
enum AlbumSort {
  title('Title (A–Z)'),
  artist('Artist (A–Z)'),
  year('Year (Newest)');

  const AlbumSort(this.label);

  /// Human-readable menu label for this sort option.
  final String label;

  /// Scrubber bucketing mode matching this sort order.
  ScrubberMode get scrubberMode =>
      this == AlbumSort.year ? ScrubberMode.exact : ScrubberMode.alphabetical;

  /// Compares [a] and [b] according to this sort option.
  int compare(Album a, Album b) {
    return switch (this) {
      AlbumSort.title => AlphabeticalScrubber.compareLabels(a.title, b.title),
      AlbumSort.artist => () {
        final artistCmp = AlphabeticalScrubber.compareLabels(
          a.artistName,
          b.artistName,
        );
        return artistCmp != 0
            ? artistCmp
            : AlphabeticalScrubber.compareLabels(a.title, b.title);
      }(),
      AlbumSort.year => () {
        final yearCmp = (b.year ?? 0).compareTo(a.year ?? 0);
        return yearCmp != 0
            ? yearCmp
            : AlphabeticalScrubber.compareLabels(a.title, b.title);
      }(),
    };
  }

  /// Returns scrubber labels corresponding 1:1 to [albums] sorted by this option.
  List<String> scrubberLabels(List<Album> albums) {
    return switch (this) {
      AlbumSort.title => albums.map((a) => a.title).toList(),
      AlbumSort.artist => albums.map((a) => a.artistName).toList(),
      AlbumSort.year =>
        albums
            .map((a) => a.year != null && a.year! > 0 ? '${a.year}' : '?')
            .toList(),
    };
  }
}
