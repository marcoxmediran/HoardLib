import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

/// An auto-hiding, scrubbable scrollbar overlaid on the right edge of a
/// scrollable album list or grid.
///
/// Appears while scrolling or dragging the right edge, hides automatically after
/// inactivity, and shows a floating alphabetical indicator while scrubbing.
class AlphabeticalScrubber extends StatefulWidget {
  const AlphabeticalScrubber({
    super.key,
    required this.scrollController,
    required this.sliverKey,
    required this.itemLabels,
    required this.isGrid,
    required this.child,
    this.gridCrossAxisCount = 2,
    this.gridChildAspectRatio = 0.74,
    this.gridCrossAxisSpacing = 10.0,
    this.gridMainAxisSpacing = 10.0,
    this.gridHorizontalPadding = 12.0,
    this.gridTopPadding = 8.0,
    this.fallbackListItemExtent = 80.0,
    this.autoHideDelay = const Duration(milliseconds: 1500),
    this.enabled = true,
  });

  /// Scroll controller attached to the [CustomScrollView].
  final ScrollController scrollController;

  /// Key attached to the target [SliverGrid] (or its [SliverPadding]) or [SliverList].
  final GlobalKey sliverKey;

  /// Labels corresponding 1:1 to the items in the target sliver, in display order.
  final List<String> itemLabels;

  /// Whether the target sliver is a grid (`true`) or a list (`false`).
  final bool isGrid;

  /// The scrollable content (e.g., [RefreshIndicator] or [CustomScrollView]).
  final Widget child;

  final int gridCrossAxisCount;
  final double gridChildAspectRatio;
  final double gridCrossAxisSpacing;
  final double gridMainAxisSpacing;
  final double gridHorizontalPadding;
  final double gridTopPadding;
  final double fallbackListItemExtent;

  /// Duration of inactivity before the scrollbar thumb fades out.
  final Duration autoHideDelay;

  /// Whether alphabetical scrubbing is active.
  final bool enabled;

  static const List<String> letters = [
    '#',
    'A',
    'B',
    'C',
    'D',
    'E',
    'F',
    'G',
    'H',
    'I',
    'J',
    'K',
    'L',
    'M',
    'N',
    'O',
    'P',
    'Q',
    'R',
    'S',
    'T',
    'U',
    'V',
    'W',
    'X',
    'Y',
    'Z',
  ];

  /// Returns the normalized index bucket (`'#'` or `'A'`–`'Z'`) for [label].
  static String bucketFor(String label) {
    final trimmed = label.trimLeft();
    if (trimmed.isEmpty) return '#';
    final upper = trimmed[0].toUpperCase();
    final code = upper.codeUnitAt(0);
    if (code >= 65 && code <= 90) {
      return upper;
    }
    return '#';
  }

  /// Finds the first item index in [labels] for [targetLetter], or the nearest
  /// subsequent bucket if [targetLetter] has no items.
  static int? findTargetIndex(List<String> labels, String targetLetter) {
    if (labels.isEmpty) return null;

    final targetOrder = letters.indexOf(targetLetter);
    if (targetOrder < 0) return 0;

    int? firstGreaterOrEqual;
    for (var i = 0; i < labels.length; i++) {
      final bucket = bucketFor(labels[i]);
      if (bucket == targetLetter) {
        return i;
      }
      final bucketOrder = letters.indexOf(bucket);
      if (bucketOrder > targetOrder && firstGreaterOrEqual == null) {
        firstGreaterOrEqual = i;
      }
    }
    return firstGreaterOrEqual ?? labels.length - 1;
  }

  @override
  State<AlphabeticalScrubber> createState() => _AlphabeticalScrubberState();
}

class _AlphabeticalScrubberState extends State<AlphabeticalScrubber> {
  static const double _thumbHeight = 44.0;
  static const double _hitWidth = 28.0;

  final GlobalKey _trackKey = GlobalKey();
  Timer? _hideTimer;
  bool _isVisible = false;
  bool _isDragging = false;
  String? _activeLetter;
  double _scrollFraction = 0.0;
  double _bubbleDy = 0.0;

  @override
  void initState() {
    super.initState();
    widget.scrollController.addListener(_onScrollChanged);
  }

  @override
  void didUpdateWidget(covariant AlphabeticalScrubber oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scrollController != widget.scrollController) {
      oldWidget.scrollController.removeListener(_onScrollChanged);
      widget.scrollController.addListener(_onScrollChanged);
    }
  }

  @override
  void dispose() {
    _hideTimer?.cancel();
    widget.scrollController.removeListener(_onScrollChanged);
    super.dispose();
  }

  void _onScrollChanged() {
    if (!widget.scrollController.hasClients) return;
    final position = widget.scrollController.position;
    if (!position.hasContentDimensions || position.maxScrollExtent <= 0) {
      return;
    }

    final fraction = (position.pixels / position.maxScrollExtent).clamp(
      0.0,
      1.0,
    );

    if (!_isDragging) {
      _scheduleHide();
      if (!_isVisible || (fraction - _scrollFraction).abs() > 0.001) {
        setState(() {
          _isVisible = true;
          _scrollFraction = fraction;
        });
      }
    }
  }

  void _scheduleHide() {
    _hideTimer?.cancel();
    _hideTimer = Timer(widget.autoHideDelay, () {
      if (!mounted || _isDragging) return;
      setState(() => _isVisible = false);
    });
  }

  void _handleDrag(Offset globalPosition) {
    final trackBox = _trackKey.currentContext?.findRenderObject() as RenderBox?;
    if (trackBox == null || !trackBox.hasSize) return;

    final local = trackBox.globalToLocal(globalPosition);
    final height = trackBox.size.height;
    if (height <= 0) return;

    _hideTimer?.cancel();

    final clampedY = local.dy.clamp(0.0, height);
    final fraction = (clampedY / height).clamp(0.0, 1.0);
    final index = (fraction * AlphabeticalScrubber.letters.length)
        .floor()
        .clamp(0, AlphabeticalScrubber.letters.length - 1);
    final letter = AlphabeticalScrubber.letters[index];

    if (letter != _activeLetter) {
      HapticFeedback.selectionClick();
      _scrollToLetter(letter);
    }

    setState(() {
      _isVisible = true;
      _isDragging = true;
      _activeLetter = letter;
      _scrollFraction = fraction;
      _bubbleDy = clampedY;
    });
  }

  void _endDrag() {
    if (!_isDragging && _activeLetter == null) return;
    setState(() {
      _isDragging = false;
      _activeLetter = null;
    });
    _scheduleHide();
  }

  void _scrollToLetter(String letter) {
    if (!widget.scrollController.hasClients) return;
    final targetIndex = AlphabeticalScrubber.findTargetIndex(
      widget.itemLabels,
      letter,
    );
    if (targetIndex == null) return;

    final position = widget.scrollController.position;
    final renderObject = widget.sliverKey.currentContext?.findRenderObject();

    double sliverStartOffset = 0.0;
    double itemExtent = widget.fallbackListItemExtent;
    double crossAxisExtent = MediaQuery.sizeOf(context).width;

    if (renderObject is RenderSliver) {
      sliverStartOffset = renderObject.constraints.precedingScrollExtent;
      crossAxisExtent = renderObject.constraints.crossAxisExtent;

      if (!widget.isGrid && renderObject is RenderSliverMultiBoxAdaptor) {
        final firstChild = renderObject.firstChild;
        if (firstChild != null && firstChild.hasSize) {
          itemExtent = firstChild.size.height;
        }
      }
    }

    final double offsetInSliver;
    if (widget.isGrid) {
      final contentWidth = crossAxisExtent - (widget.gridHorizontalPadding * 2);
      final totalSpacing =
          widget.gridCrossAxisSpacing * (widget.gridCrossAxisCount - 1);
      final itemWidth =
          (contentWidth - totalSpacing) / widget.gridCrossAxisCount;
      final itemHeight = itemWidth / widget.gridChildAspectRatio;
      final rowIndex = targetIndex ~/ widget.gridCrossAxisCount;
      offsetInSliver =
          widget.gridTopPadding +
          rowIndex * (itemHeight + widget.gridMainAxisSpacing);
    } else {
      offsetInSliver = targetIndex * itemExtent;
    }

    final targetOffset = (sliverStartOffset + offsetInSliver).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );

    widget.scrollController.jumpTo(targetOffset);
  }

  @override
  Widget build(BuildContext context) {
    final showScrubber = widget.enabled && widget.itemLabels.isNotEmpty;
    if (!showScrubber) {
      return widget.child;
    }

    final theme = Theme.of(context);

    return Stack(
      children: [
        widget.child,
        Positioned(
          top: 8,
          bottom: 8,
          right: 2,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final trackHeight = constraints.maxHeight;
              final availableTravel = (trackHeight - _thumbHeight).clamp(
                0.0,
                double.infinity,
              );
              final thumbTop = _scrollFraction * availableTravel;

              return Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (_isDragging && _activeLetter != null)
                    Padding(
                      padding: EdgeInsets.only(
                        top: (_bubbleDy - 24).clamp(
                          0.0,
                          (trackHeight - 48).clamp(0.0, double.infinity),
                        ),
                        right: 8,
                      ),
                      child: Material(
                        elevation: 4,
                        color: theme.colorScheme.primary,
                        borderRadius: BorderRadius.circular(24),
                        child: SizedBox(
                          width: 48,
                          height: 48,
                          child: Center(
                            child: Text(
                              _activeLetter!,
                              style: TextStyle(
                                color: theme.colorScheme.onPrimary,
                                fontSize: 22,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  GestureDetector(
                    behavior: HitTestBehavior.translucent,
                    onVerticalDragDown: (details) =>
                        _handleDrag(details.globalPosition),
                    onVerticalDragStart: (details) =>
                        _handleDrag(details.globalPosition),
                    onVerticalDragUpdate: (details) =>
                        _handleDrag(details.globalPosition),
                    onVerticalDragEnd: (_) => _endDrag(),
                    onVerticalDragCancel: _endDrag,
                    child: SizedBox(
                      key: _trackKey,
                      width: _hitWidth,
                      height: trackHeight,
                      child: AnimatedOpacity(
                        opacity: _isVisible ? 1.0 : 0.0,
                        duration: const Duration(milliseconds: 200),
                        child: Stack(
                          children: [
                            Positioned(
                              top: thumbTop,
                              right: 2,
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 100),
                                width: _isDragging ? 8 : 5,
                                height: _thumbHeight,
                                decoration: BoxDecoration(
                                  color: _isDragging
                                      ? theme.colorScheme.primary
                                      : theme.colorScheme.onSurface.withValues(
                                          alpha: 0.4,
                                        ),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}
