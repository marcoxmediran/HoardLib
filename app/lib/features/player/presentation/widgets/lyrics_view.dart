import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hoardlib/features/player/models/lyrics_data.dart';
import 'package:hoardlib/features/player/providers/audio_providers.dart';

/// Displays embedded [LyricsData] in either synced LRC or unsynced plain-text mode.
class LyricsView extends ConsumerStatefulWidget {
  const LyricsView({
    super.key,
    required this.lyrics,
    required this.scrollController,
    required this.physics,
  });

  /// Parsed lyrics to display.
  final LyricsData lyrics;

  /// Scroll controller shared with the parent sheet for drag-to-dismiss.
  final ScrollController scrollController;

  /// Scroll physics controlled by the parent sheet's drag state.
  final ScrollPhysics physics;

  @override
  ConsumerState<LyricsView> createState() => _LyricsViewState();
}

class _LyricsViewState extends ConsumerState<LyricsView> {
  static const double _lyricsFontSize = 22;

  List<GlobalKey> _lineKeys = [];
  int _lastActiveIndex = -1;
  bool _isUserScrolling = false;
  Timer? _userScrollResetTimer;

  @override
  void initState() {
    super.initState();
    _syncLineKeys();
  }

  @override
  void didUpdateWidget(covariant LyricsView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.lyrics != widget.lyrics) {
      _lastActiveIndex = -1;
      _syncLineKeys();
    }
  }

  @override
  void dispose() {
    _userScrollResetTimer?.cancel();
    super.dispose();
  }

  void _syncLineKeys() {
    _lineKeys = switch (widget.lyrics) {
      SyncedLyrics(:final lines) => List.generate(
        lines.length,
        (_) => GlobalKey(),
      ),
      UnsyncedLyrics() => const [],
    };
  }

  int _findActiveLineIndex(List<SyncedLyricLine> lines, Duration position) {
    var active = -1;
    for (var i = 0; i < lines.length; i++) {
      if (lines[i].timestamp <= position) {
        active = i;
      } else {
        break;
      }
    }
    return active;
  }

  void _scheduleAutoScroll(int activeIndex) {
    if (_isUserScrolling ||
        activeIndex < 0 ||
        activeIndex >= _lineKeys.length) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _isUserScrolling) return;
      final keyContext = _lineKeys[activeIndex].currentContext;
      if (keyContext == null) return;
      Scrollable.ensureVisible(
        keyContext,
        alignment: 0.35,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    });
  }

  void _startUserScrollResetTimer() {
    _userScrollResetTimer?.cancel();
    _userScrollResetTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) {
        _isUserScrolling = false;
      }
    });
  }

  bool _handleScrollNotification(UserScrollNotification notification) {
    if (notification.direction != ScrollDirection.idle) {
      _isUserScrolling = true;
      _startUserScrollResetTimer();
    } else if (_isUserScrolling) {
      _startUserScrollResetTimer();
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return switch (widget.lyrics) {
      SyncedLyrics(:final lines) => _buildSyncedLyrics(context, theme, lines),
      UnsyncedLyrics(:final text) => _buildUnsyncedLyrics(theme, text),
    };
  }

  Widget _buildSyncedLyrics(
    BuildContext context,
    ThemeData theme,
    List<SyncedLyricLine> lines,
  ) {
    final activeIndex = ref.watch(
      playerPositionStreamProvider.select(
        (asyncPosition) => _findActiveLineIndex(
          lines,
          asyncPosition.valueOrNull ?? Duration.zero,
        ),
      ),
    );

    if (activeIndex != _lastActiveIndex) {
      _lastActiveIndex = activeIndex;
      _scheduleAutoScroll(activeIndex);
    }

    return NotificationListener<UserScrollNotification>(
      onNotification: _handleScrollNotification,
      child: SingleChildScrollView(
        controller: widget.scrollController,
        physics: widget.physics,
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 40),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var index = 0; index < lines.length; index++)
              InkWell(
                key: _lineKeys[index],
                borderRadius: BorderRadius.circular(10),
                onTap: () {
                  _userScrollResetTimer?.cancel();
                  _isUserScrolling = false;
                  ref
                      .read(audioControllerProvider)
                      .seek(lines[index].timestamp);
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 10,
                  ),
                  child: AnimatedDefaultTextStyle(
                    duration: const Duration(milliseconds: 180),
                    style: theme.textTheme.titleMedium!.copyWith(
                      fontSize: _lyricsFontSize,
                      fontWeight: FontWeight.w600,
                      height: 1.35,
                      color: index == activeIndex
                          ? theme.colorScheme.primary
                          : theme.colorScheme.onSurfaceVariant.withValues(
                              alpha: 0.55,
                            ),
                    ),
                    child: Text(
                      lines[index].text.isEmpty ? '♪' : lines[index].text,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildUnsyncedLyrics(ThemeData theme, String text) {
    return SingleChildScrollView(
      controller: widget.scrollController,
      physics: widget.physics,
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 40),
      child: SizedBox(
        width: double.infinity,
        child: Text(
          text,
          style: theme.textTheme.bodyLarge?.copyWith(
            fontSize: _lyricsFontSize,
            fontWeight: FontWeight.w500,
            height: 1.5,
            color: theme.colorScheme.onSurface,
          ),
        ),
      ),
    );
  }
}
