import 'package:flutter/material.dart';
import 'package:hoardlib/features/library/models/artist_sort.dart';

/// Popup sort menu button for the artists view.
class ArtistSortMenuButton extends StatelessWidget {
  const ArtistSortMenuButton({
    super.key,
    required this.sortBy,
    required this.onSelected,
    this.tooltip = 'Sort artists',
  });

  final ArtistSort sortBy;
  final ValueChanged<ArtistSort> onSelected;
  final String tooltip;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<ArtistSort>(
      icon: const Icon(Icons.sort_rounded),
      tooltip: tooltip,
      initialValue: sortBy,
      onSelected: onSelected,
      itemBuilder: (_) => [
        for (final option in ArtistSort.values)
          CheckedPopupMenuItem(
            value: option,
            checked: sortBy == option,
            child: Text(option.label),
          ),
      ],
    );
  }
}
