import 'package:flutter/material.dart';
import 'package:hoardlib/features/library/models/album_sort.dart';

/// Popup sort menu button shared across album screens.
class AlbumSortMenuButton extends StatelessWidget {
  const AlbumSortMenuButton({
    super.key,
    required this.sortBy,
    required this.onSelected,
    this.tooltip = 'Sort albums',
  });

  final AlbumSort sortBy;
  final ValueChanged<AlbumSort> onSelected;
  final String tooltip;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<AlbumSort>(
      icon: const Icon(Icons.sort_rounded),
      tooltip: tooltip,
      initialValue: sortBy,
      onSelected: onSelected,
      itemBuilder: (_) => [
        for (final option in AlbumSort.values)
          CheckedPopupMenuItem(
            value: option,
            checked: sortBy == option,
            child: Text(option.label),
          ),
      ],
    );
  }
}
