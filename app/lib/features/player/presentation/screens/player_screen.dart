import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hoardlib/core/utils/formatters.dart';
import 'package:hoardlib/core/widgets/album_cover_image.dart';
import 'package:hoardlib/features/library/models/album.dart';
import 'package:hoardlib/features/library/models/track.dart';
import 'package:hoardlib/features/library/presentation/screens/album_detail_screen.dart';
import 'package:hoardlib/features/player/models/lyrics_data.dart';
import 'package:hoardlib/features/player/models/player_models.dart';
import 'package:hoardlib/features/player/presentation/widgets/lyrics_view.dart';
import 'package:hoardlib/features/player/presentation/widgets/queues_sheet.dart';
import 'package:hoardlib/features/player/presentation/widgets/share_story_sheet.dart';
import 'package:hoardlib/features/player/providers/audio_providers.dart';
import 'package:hoardlib/features/settings/providers/settings_providers.dart';

enum _PlayerSheetTab { queue, lyrics }

/// Full-screen modal audio player with seek bar, playback controls, and queue sheet.
class PlayerScreen extends ConsumerStatefulWidget {
  const PlayerScreen({
    super.key,
    this.onClose,
    this.onQueueOpenChanged,
    this.onOpenAlbum,
  });

  /// Optional callback invoked when closing the player; defaults to popping the route.
  final VoidCallback? onClose;

  /// Optional callback invoked when the playing queue opens or closes.
  final ValueChanged<bool>? onQueueOpenChanged;

  /// Optional callback invoked when the user taps the album header.
  final ValueChanged<Album>? onOpenAlbum;

  @override
  ConsumerState<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends ConsumerState<PlayerScreen>
    with SingleTickerProviderStateMixin {
  static const double _queueHeightFraction = 0.68;

  late final AnimationController _queueSheetController;
  late final ScrollController _queueScrollController;
  late final ScrollController _lyricsScrollController;
  VelocityTracker? _queueVelocityTracker;
  bool _isDraggingQueueFromList = false;
  bool _isQueueOpen = false;
  _PlayerSheetTab _activeSheetTab = _PlayerSheetTab.queue;

  @override
  void initState() {
    super.initState();
    _queueScrollController = ScrollController();
    _lyricsScrollController = ScrollController();
    _queueSheetController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
      reverseDuration: const Duration(milliseconds: 180),
    )..addListener(_onQueueSheetChanged);
  }

  void _onQueueSheetChanged() {
    final isOpen = _queueSheetController.value > 0.0;
    if (isOpen != _isQueueOpen) {
      setState(() => _isQueueOpen = isOpen);
      widget.onQueueOpenChanged?.call(isOpen);
    }
  }

  @override
  void dispose() {
    _queueScrollController.dispose();
    _lyricsScrollController.dispose();
    _queueSheetController
      ..removeListener(_onQueueSheetChanged)
      ..dispose();
    super.dispose();
  }

  ScrollController get _activeSheetScrollController =>
      _activeSheetTab == _PlayerSheetTab.lyrics
      ? _lyricsScrollController
      : _queueScrollController;

  void _openSheet(_PlayerSheetTab tab) {
    setState(() => _activeSheetTab = tab);
    _expandQueue();
  }

  void _expandQueue() {
    _queueSheetController.animateTo(
      1.0,
      duration: const Duration(milliseconds: 220),
      curve: Curves.fastOutSlowIn,
    );
  }

  void _collapseQueue() {
    _queueSheetController.animateTo(
      0.0,
      duration: const Duration(milliseconds: 180),
      curve: Curves.fastOutSlowIn,
    );
  }

  double get _queueSheetHeight =>
      MediaQuery.sizeOf(context).height * _queueHeightFraction;

  void _handleQueueDragUpdate(DragUpdateDetails details) {
    final height = _queueSheetHeight;
    if (height <= 0) return;
    _queueSheetController.value =
        (_queueSheetController.value - details.delta.dy / height).clamp(
          0.0,
          1.0,
        );
  }

  void _handleQueueDragEnd(DragEndDetails details) {
    final velocity = details.primaryVelocity ?? 0.0;
    final height = _queueSheetHeight;
    final normalizedVelocity = height > 0 ? -velocity / height : 0.0;

    if (velocity < -300) {
      _queueSheetController.fling(velocity: normalizedVelocity.clamp(2.0, 6.0));
    } else if (velocity > 300) {
      _queueSheetController.fling(
        velocity: normalizedVelocity.clamp(-6.0, -2.0),
      );
    } else if (_queueSheetController.value >= 0.35) {
      _expandQueue();
    } else {
      _collapseQueue();
    }
  }

  void _handleListPointerDown(PointerDownEvent event) {
    _queueVelocityTracker = VelocityTracker.withKind(event.kind)
      ..addPosition(event.timeStamp, event.position);
  }

  void _handleListPointerMove(PointerMoveEvent event) {
    _queueVelocityTracker?.addPosition(event.timeStamp, event.position);
    final activeController = _activeSheetScrollController;
    final atTop =
        !activeController.hasClients || activeController.offset <= 0.0;
    if (!atTop && !_isDraggingQueueFromList) return;

    if (event.delta.dy > 0 || _isDraggingQueueFromList) {
      if (!_isDraggingQueueFromList) {
        setState(() => _isDraggingQueueFromList = true);
      }
      _handleQueueDragUpdate(
        DragUpdateDetails(
          globalPosition: event.position,
          delta: Offset(0, event.delta.dy),
          primaryDelta: event.delta.dy,
        ),
      );
      if (_queueSheetController.value >= 1.0 && event.delta.dy < 0) {
        setState(() => _isDraggingQueueFromList = false);
      }
    }
  }

  void _handleListPointerUp(PointerEvent event) {
    if (_isDraggingQueueFromList) {
      final velocityY =
          _queueVelocityTracker?.getVelocity().pixelsPerSecond.dy ?? 0.0;
      setState(() => _isDraggingQueueFromList = false);
      _handleQueueDragEnd(
        DragEndDetails(
          velocity: Velocity(pixelsPerSecond: Offset(0, velocityY)),
          primaryVelocity: velocityY,
        ),
      );
    }
    _queueVelocityTracker = null;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final apiClient = ref.watch(apiClientProvider);
    final audioPlayerService = ref.watch(audioPlayerServiceProvider);
    final currentAlbum = ref.watch(currentAlbumProvider);
    final queueState = ref.watch(playbackQueuesProvider);
    final playerStateAsync = ref.watch(playerStateStreamProvider);
    final positionAsync = ref.watch(playerPositionStreamProvider);
    final durationAsync = ref.watch(playerDurationStreamProvider);
    final currentIndexAsync = ref.watch(playerIndexStreamProvider);
    final outputStatus =
        ref.watch(audioOutputStatusStreamProvider).valueOrNull ??
        audioPlayerService.currentAudioOutputStatus;
    final lyrics = ref.watch(currentTrackLyricsProvider).valueOrNull;
    final hasLyrics = lyrics != null;
    final effectiveTab = hasLyrics ? _activeSheetTab : _PlayerSheetTab.queue;

    final currentIndex = currentIndexAsync.valueOrNull ?? 0;
    final playlist = audioPlayerService.currentPlaylist;
    final currentTrack = (currentIndex >= 0 && currentIndex < playlist.length)
        ? playlist[currentIndex]
        : null;

    final isPlaying = playerStateAsync.valueOrNull?.playing ?? false;
    final processingState = playerStateAsync.valueOrNull?.processingState;
    final isBuffering =
        processingState == ProcessingState.buffering ||
        processingState == ProcessingState.loading;

    final position = positionAsync.valueOrNull ?? Duration.zero;
    final duration = durationAsync.valueOrNull ?? Duration.zero;

    final hasOutputBadge =
        outputStatus.isUsbConnected ||
        (outputStatus.deviceName?.trim().isNotEmpty ?? false) ||
        outputStatus.formatLabel != null;

    final resolvedCoverUrl =
        currentAlbum != null && currentAlbum.coverUrl.isNotEmpty
        ? apiClient.resolveUrl(currentAlbum.coverUrl)
        : null;
    final showQueuesButton =
        queueState.queues.isNotEmpty || currentAlbum != null;

    return PopScope(
      canPop: !_isQueueOpen,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _isQueueOpen) {
          _collapseQueue();
        }
      },
      child: Stack(
        children: [
          Scaffold(
            appBar: AppBar(
              leadingWidth: showQueuesButton ? 96.0 : kToolbarHeight,
              leading: Align(
                alignment: Alignment.centerLeft,
                child: SizedBox(
                  width: kToolbarHeight,
                  child: IconButton(
                    icon: const Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 30,
                    ),
                    onPressed: widget.onClose ?? () => Navigator.pop(context),
                  ),
                ),
              ),
              actions: [
                if (showQueuesButton) ...[
                  SizedBox(
                    width: 48,
                    child: IconButton(
                      tooltip: 'Queues',
                      icon: Badge.count(
                        count: queueState.length,
                        isLabelVisible: queueState.queues.isNotEmpty,
                        child: const Icon(Icons.layers_rounded),
                      ),
                      onPressed: () {
                        showQueuesSheet(
                          context,
                          onAllQueuesClosed: () {
                            if (!mounted) return;
                            if (widget.onClose != null) {
                              widget.onClose!();
                            } else if (Navigator.of(context).canPop()) {
                              Navigator.of(context).pop();
                            }
                          },
                        );
                      },
                    ),
                  ),
                  SizedBox(
                    width: 48,
                    child: (currentTrack != null && currentAlbum != null)
                        ? IconButton(
                            icon: const Icon(Icons.share_rounded),
                            tooltip: 'Share song',
                            onPressed: () {
                              showShareStorySheet(
                                context: context,
                                track: currentTrack,
                                album: currentAlbum,
                                resolvedCoverUrl: resolvedCoverUrl,
                              );
                            },
                          )
                        : const SizedBox.shrink(),
                  ),
                ] else
                  const SizedBox(width: kToolbarHeight),
              ],
              title: InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: currentAlbum == null
                    ? null
                    : () {
                        final onOpenAlbum = widget.onOpenAlbum;
                        if (onOpenAlbum != null) {
                          onOpenAlbum(currentAlbum);
                        } else {
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => AlbumDetailScreen(
                                albumId: currentAlbum.id,
                                initialAlbum: currentAlbum,
                              ),
                            ),
                          );
                        }
                      },
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'PLAYING FROM ALBUM',
                        style: TextStyle(
                          fontSize: 10,
                          letterSpacing: 1.2,
                          fontWeight: FontWeight.bold,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      Text(
                        currentAlbum?.title ?? 'HoardLib',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              centerTitle: true,
            ),
            body: SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 8,
                ),
                child: Column(
                  children: [
                    Expanded(
                      child: Center(
                        child: Hero(
                          tag: 'current_playing_art',
                          child: Container(
                            constraints: const BoxConstraints(
                              maxHeight: 380,
                              maxWidth: 380,
                            ),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.25),
                                  blurRadius: 20,
                                  offset: const Offset(0, 10),
                                ),
                              ],
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: AspectRatio(
                                aspectRatio: 1,
                                child: AlbumCoverImage(
                                  localCoverPath: currentAlbum?.localCoverPath,
                                  hasCover: currentAlbum?.hasCover ?? false,
                                  resolvedCoverUrl: resolvedCoverUrl,
                                  fallbackIcon: Icons.music_note_rounded,
                                  fallbackIconSize: 80,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              currentTrack?.title ?? 'No Track Selected',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${currentTrack?.resolveArtistName(currentAlbum?.artistName ?? 'Unknown Artist') ?? currentAlbum?.artistName ?? 'Unknown Artist'}${currentAlbum?.year != null ? ' • ${currentAlbum!.year}' : ''}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 16,
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                            if (hasOutputBadge) ...[
                              const SizedBox(height: 8),
                              _AudioOutputBadge(status: outputStatus),
                            ],
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Column(
                      children: [
                        Slider(
                          value: position.inMilliseconds.toDouble().clamp(
                            0.0,
                            duration.inMilliseconds.toDouble() > 0
                                ? duration.inMilliseconds.toDouble()
                                : 0.0,
                          ),
                          max: duration.inMilliseconds.toDouble() > 0
                              ? duration.inMilliseconds.toDouble()
                              : 1.0,
                          onChanged: (val) {
                            ref
                                .read(audioControllerProvider)
                                .seek(Duration(milliseconds: val.toInt()));
                          },
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                Formatters.formatDuration(position),
                                style: TextStyle(
                                  fontSize: 12,
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                              Text(
                                Formatters.formatDuration(duration),
                                style: TextStyle(
                                  fontSize: 12,
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        StreamBuilder<bool>(
                          stream: audioPlayerService.shuffleModeEnabledStream,
                          builder: (context, snapshot) {
                            final shuffleEnabled = snapshot.data ?? false;
                            return IconButton(
                              icon: Icon(
                                Icons.shuffle_rounded,
                                color: shuffleEnabled
                                    ? theme.colorScheme.primary
                                    : theme.colorScheme.outline,
                              ),
                              onPressed: () {
                                ref
                                    .read(audioControllerProvider)
                                    .setShuffleMode(!shuffleEnabled);
                              },
                            );
                          },
                        ),
                        IconButton(
                          iconSize: 38,
                          icon: const Icon(Icons.skip_previous_rounded),
                          onPressed: () {
                            ref.read(audioControllerProvider).seekToPrevious();
                          },
                        ),
                        Container(
                          width: 68,
                          height: 68,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: theme.colorScheme.primary,
                          ),
                          child: isBuffering
                              ? Center(
                                  child: SizedBox(
                                    width: 28,
                                    height: 28,
                                    child: CircularProgressIndicator(
                                      color: theme.colorScheme.onPrimary,
                                      strokeWidth: 3,
                                    ),
                                  ),
                                )
                              : IconButton(
                                  iconSize: 36,
                                  icon: Icon(
                                    isPlaying
                                        ? Icons.pause_rounded
                                        : Icons.play_arrow_rounded,
                                    color: theme.colorScheme.onPrimary,
                                  ),
                                  onPressed: () {
                                    if (isPlaying) {
                                      ref.read(audioControllerProvider).pause();
                                    } else {
                                      ref.read(audioControllerProvider).play();
                                    }
                                  },
                                ),
                        ),
                        IconButton(
                          iconSize: 38,
                          icon: const Icon(Icons.skip_next_rounded),
                          onPressed: () {
                            ref.read(audioControllerProvider).seekToNext();
                          },
                        ),
                        StreamBuilder<LoopMode>(
                          stream: audioPlayerService.loopModeStream,
                          builder: (context, snapshot) {
                            final loopMode = snapshot.data ?? LoopMode.off;
                            final (loopIcon, loopColor) = switch (loopMode) {
                              LoopMode.one => (
                                Icons.repeat_one_rounded,
                                theme.colorScheme.primary,
                              ),
                              LoopMode.all => (
                                Icons.repeat_rounded,
                                theme.colorScheme.primary,
                              ),
                              LoopMode.off => (
                                Icons.repeat_rounded,
                                theme.colorScheme.outline,
                              ),
                            };
                            return IconButton(
                              icon: Icon(loopIcon, color: loopColor),
                              onPressed: () {
                                final nextMode = switch (loopMode) {
                                  LoopMode.off => LoopMode.all,
                                  LoopMode.all => LoopMode.one,
                                  LoopMode.one => LoopMode.off,
                                };
                                ref
                                    .read(audioControllerProvider)
                                    .setLoopMode(nextMode);
                              },
                            );
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onVerticalDragUpdate: _handleQueueDragUpdate,
                      onVerticalDragEnd: _handleQueueDragEnd,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          TextButton.icon(
                            style: TextButton.styleFrom(
                              foregroundColor:
                                  theme.colorScheme.onSurfaceVariant,
                            ),
                            onPressed: () => _openSheet(_PlayerSheetTab.queue),
                            icon: const Icon(Icons.queue_music_rounded),
                            label: Text(
                              playlist.isNotEmpty
                                  ? 'Queue (${playlist.length})'
                                  : 'Queue',
                            ),
                          ),
                          const SizedBox(width: 16),
                          TextButton.icon(
                            style: TextButton.styleFrom(
                              foregroundColor:
                                  theme.colorScheme.onSurfaceVariant,
                              disabledForegroundColor: theme
                                  .colorScheme
                                  .onSurfaceVariant
                                  .withValues(alpha: 0.38),
                            ),
                            onPressed: hasLyrics
                                ? () => _openSheet(_PlayerSheetTab.lyrics)
                                : null,
                            icon: const Icon(Icons.lyrics_rounded),
                            label: const Text('Lyrics'),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                ),
              ),
            ),
          ),
          AnimatedBuilder(
            animation: _queueSheetController,
            builder: (context, child) {
              if (_queueSheetController.value == 0.0) {
                return const SizedBox.shrink();
              }
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                // Claim vertical drags so MainShellScreen cannot dismiss PlayerScreen
                // while the queue sheet is open.
                onVerticalDragUpdate: (_) {},
                onVerticalDragEnd: (_) {},
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: GestureDetector(
                        onTap: _collapseQueue,
                        onVerticalDragUpdate: _handleQueueDragUpdate,
                        onVerticalDragEnd: _handleQueueDragEnd,
                        child: ColoredBox(
                          color: Colors.black.withValues(
                            alpha: 0.45 * _queueSheetController.value,
                          ),
                        ),
                      ),
                    ),
                    Align(
                      alignment: Alignment.bottomCenter,
                      child: FractionalTranslation(
                        translation: Offset(
                          0,
                          1.0 - _queueSheetController.value,
                        ),
                        child: child,
                      ),
                    ),
                  ],
                ),
              );
            },
            child: _buildQueueSheet(
              context,
              theme,
              playlist,
              currentIndex,
              currentAlbum,
              effectiveTab,
              lyrics,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQueueSheet(
    BuildContext context,
    ThemeData theme,
    List<Track> playlist,
    int currentIndex,
    Album? album,
    _PlayerSheetTab activeTab,
    LyricsData? lyrics,
  ) {
    final hasLyrics = lyrics != null;
    final sheetColor =
        theme.bottomSheetTheme.backgroundColor ??
        theme.colorScheme.surfaceContainerLow;

    return Material(
      color: sheetColor,
      elevation: 8,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        height: _queueSheetHeight,
        width: double.infinity,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onVerticalDragUpdate: _handleQueueDragUpdate,
              onVerticalDragEnd: _handleQueueDragEnd,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      margin: const EdgeInsets.only(top: 12, bottom: 8),
                      width: 32,
                      height: 4,
                      decoration: BoxDecoration(
                        color: theme.colorScheme.onSurfaceVariant.withValues(
                          alpha: 0.4,
                        ),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 8,
                    ),
                    child: SizedBox(
                      width: double.infinity,
                      child: SegmentedButton<_PlayerSheetTab>(
                        showSelectedIcon: false,
                        segments: [
                          ButtonSegment<_PlayerSheetTab>(
                            value: _PlayerSheetTab.queue,
                            icon: const Icon(
                              Icons.queue_music_rounded,
                              size: 18,
                            ),
                            label: Text(
                              playlist.isNotEmpty
                                  ? 'Queue (${playlist.length})'
                                  : 'Queue',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          ButtonSegment<_PlayerSheetTab>(
                            value: _PlayerSheetTab.lyrics,
                            enabled: hasLyrics,
                            icon: const Icon(Icons.lyrics_rounded, size: 18),
                            label: const Text(
                              'Lyrics',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                        selected: {activeTab},
                        onSelectionChanged: (selection) {
                          final selected = selection.first;
                          if (selected == _PlayerSheetTab.lyrics &&
                              !hasLyrics) {
                            return;
                          }
                          setState(() => _activeSheetTab = selected);
                        },
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Material(
                type: MaterialType.transparency,
                clipBehavior: Clip.hardEdge,
                child: Listener(
                  onPointerDown: _handleListPointerDown,
                  onPointerMove: _handleListPointerMove,
                  onPointerUp: _handleListPointerUp,
                  onPointerCancel: _handleListPointerUp,
                  child: switch (activeTab) {
                    _PlayerSheetTab.lyrics when lyrics != null => LyricsView(
                      lyrics: lyrics,
                      scrollController: _lyricsScrollController,
                      physics: _isDraggingQueueFromList
                          ? const NeverScrollableScrollPhysics()
                          : const ClampingScrollPhysics(),
                    ),
                    _ => ListView.builder(
                      controller: _queueScrollController,
                      physics: _isDraggingQueueFromList
                          ? const NeverScrollableScrollPhysics()
                          : const ClampingScrollPhysics(),
                      itemCount: playlist.length,
                      itemBuilder: (context, index) {
                        final track = playlist[index];
                        final isCurrent = index == currentIndex;
                        final colorScheme = theme.colorScheme;
                        return ListTile(
                          selected: isCurrent,
                          selectedTileColor: colorScheme.primaryContainer,
                          selectedColor: colorScheme.onPrimaryContainer,
                          leading: Text(
                            '${index + 1}',
                            style: TextStyle(
                              fontWeight: isCurrent
                                  ? FontWeight.bold
                                  : FontWeight.normal,
                            ),
                          ),
                          title: Text(
                            track.title,
                            style: TextStyle(
                              fontWeight: isCurrent
                                  ? FontWeight.bold
                                  : FontWeight.normal,
                            ),
                          ),
                          subtitle: Text(
                            '${track.resolveArtistName(album?.artistName ?? 'Unknown Artist')} • ${track.extension.toUpperCase()}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          onTap: () {
                            if (album != null) {
                              ref
                                  .read(audioControllerProvider)
                                  .playTrack(track, album);
                              _collapseQueue();
                            }
                          },
                        );
                      },
                    ),
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AudioOutputBadge extends StatelessWidget {
  const _AudioOutputBadge({required this.status});

  final AudioOutputStatus status;

  @override
  Widget build(BuildContext context) {
    final effectiveType =
        status.outputType ??
        (status.isUsbConnected ? AudioOutputType.usb : null);
    final trimmedName = status.deviceName?.trim();
    final deviceLabel = (trimmedName != null && trimmedName.isNotEmpty)
        ? trimmedName
        : (effectiveType == AudioOutputType.usb ? 'USB DAC' : null);

    final label = [
      deviceLabel,
      status.formatLabel,
    ].whereType<String>().join(' • ');
    if (label.isEmpty) return const SizedBox.shrink();

    final icon = switch (effectiveType) {
      AudioOutputType.usb => Icons.usb_rounded,
      AudioOutputType.bluetooth => Icons.bluetooth_audio_rounded,
      AudioOutputType.wired => Icons.headphones_rounded,
      AudioOutputType.hdmi => Icons.tv_rounded,
      AudioOutputType.speaker => Icons.speaker_rounded,
      AudioOutputType.other || null => Icons.graphic_eq_rounded,
    };

    return _PlayerMetaBadge(
      icon: icon,
      label: label,
      highlighted: effectiveType == AudioOutputType.usb,
    );
  }
}

class _PlayerMetaBadge extends StatelessWidget {
  const _PlayerMetaBadge({
    required this.icon,
    required this.label,
    this.highlighted = false,
  });

  final IconData icon;
  final String label;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accentColor = highlighted
        ? theme.colorScheme.primary
        : theme.colorScheme.onSurfaceVariant;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: highlighted
            ? theme.colorScheme.primaryContainer.withValues(alpha: 0.45)
            : theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: accentColor),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: accentColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
