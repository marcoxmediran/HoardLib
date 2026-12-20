import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hoardlib/core/story/story_palette.dart';
import 'package:hoardlib/core/utils/formatters.dart';
import 'package:hoardlib/core/widgets/album_cover_image.dart';
import 'package:hoardlib/features/library/models/album.dart';
import 'package:hoardlib/features/library/models/track.dart';
import 'package:hoardlib/features/library/presentation/screens/album_detail_screen.dart';
import 'package:hoardlib/features/library/presentation/screens/artist_detail_screen.dart';
import 'package:hoardlib/features/player/models/lyrics_data.dart';
import 'package:hoardlib/features/player/models/player_models.dart';
import 'package:hoardlib/features/player/presentation/widgets/audio_details_sheet.dart';
import 'package:hoardlib/features/player/presentation/widgets/lyrics_view.dart';
import 'package:hoardlib/features/player/presentation/widgets/marquee_text.dart';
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
    this.onOpenArtist,
  });

  /// Optional callback invoked when closing the player; defaults to popping the route.
  final VoidCallback? onClose;

  /// Optional callback invoked when the playing queue opens or closes.
  final ValueChanged<bool>? onQueueOpenChanged;

  /// Optional callback invoked when the user taps the album header.
  final ValueChanged<Album>? onOpenAlbum;

  /// Optional callback invoked when the user taps the artist line.
  final void Function(int artistId, String artistName)? onOpenArtist;

  @override
  ConsumerState<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends ConsumerState<PlayerScreen>
    with SingleTickerProviderStateMixin {
  static const double _queueHeightFraction = 0.68;
  static const double _bottomGestureSafetyBuffer = 12.0;
  static const double _collapsedOpenDragDeadzone = 28.0;
  static const double _collapsedOpenMinDistance = 48.0;
  static const double _collapsedOpenFlingVelocity = -750.0;
  static const double _collapsedOpenProgressThreshold = 0.45;

  late final AnimationController _queueSheetController;
  late final ScrollController _queueScrollController;
  late final ScrollController _lyricsScrollController;
  VelocityTracker? _queueVelocityTracker;
  double? _collapsedDragDownY;
  bool _ignoreCollapsedQueueDrag = false;
  bool _isCollapsedDockDragActive = false;
  double _collapsedDragCumulativeDy = 0.0;
  bool _isOpenQueueDragActive = false;
  bool _queueDragStartedOpen = false;
  bool _isDraggingQueueFromList = false;
  bool _isQueueOpen = false;
  _PlayerSheetTab _activeSheetTab = _PlayerSheetTab.queue;
  double? _dragPositionMs;
  bool _showRemainingTime = false;
  double _artworkDragOffset = 0.0;
  bool _isDraggingArtwork = false;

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

  double get _bottomSystemGestureExclusion {
    final mediaQuery = MediaQuery.of(context);
    final baseInset = math.max(
      mediaQuery.systemGestureInsets.bottom,
      mediaQuery.padding.bottom,
    );
    return baseInset > 0 ? baseInset + _bottomGestureSafetyBuffer : 0.0;
  }

  bool _isInBottomSystemGestureZone(double globalY) {
    final exclusion = _bottomSystemGestureExclusion;
    return exclusion > 0 &&
        globalY >= MediaQuery.sizeOf(context).height - exclusion;
  }

  void _handleCollapsedDockDragDown(DragDownDetails details) {
    _collapsedDragDownY = details.globalPosition.dy;
    _ignoreCollapsedQueueDrag = _isInBottomSystemGestureZone(
      details.globalPosition.dy,
    );
    _isCollapsedDockDragActive = false;
    _collapsedDragCumulativeDy = 0.0;
    _queueDragStartedOpen = false;
  }

  void _handleCollapsedDockDragStart(DragStartDetails details) {
    final startY = _collapsedDragDownY ?? details.globalPosition.dy;
    _ignoreCollapsedQueueDrag = _isInBottomSystemGestureZone(startY);
    _isCollapsedDockDragActive = true;
    _collapsedDragCumulativeDy = 0.0;
    _queueDragStartedOpen = false;
  }

  void _handleCollapsedDockDragUpdate(DragUpdateDetails details) {
    if (_ignoreCollapsedQueueDrag || !_isCollapsedDockDragActive) return;
    final height = _queueSheetHeight;
    if (height <= 0) return;

    _collapsedDragCumulativeDy += details.delta.dy;
    final upwardDistance = -_collapsedDragCumulativeDy;
    if (upwardDistance <= _collapsedOpenDragDeadzone) {
      _queueSheetController.value = 0.0;
      return;
    }

    _queueSheetController.value =
        ((upwardDistance - _collapsedOpenDragDeadzone) / height).clamp(
          0.0,
          1.0,
        );
  }

  void _handleCollapsedDockDragEnd(DragEndDetails details) {
    final ignored = _ignoreCollapsedQueueDrag;
    final wasActive = _isCollapsedDockDragActive;
    final upwardDistance = -_collapsedDragCumulativeDy;
    _collapsedDragDownY = null;
    _ignoreCollapsedQueueDrag = false;
    _isCollapsedDockDragActive = false;
    _collapsedDragCumulativeDy = 0.0;

    if (ignored || !wasActive || _queueSheetController.value == 0.0) return;

    final velocity = details.primaryVelocity ?? 0.0;
    final height = _queueSheetHeight;
    final normalizedVelocity = height > 0 ? -velocity / height : 0.0;

    if (velocity < _collapsedOpenFlingVelocity &&
        upwardDistance >= _collapsedOpenMinDistance) {
      _queueSheetController.fling(velocity: normalizedVelocity.clamp(2.0, 6.0));
    } else if (_queueSheetController.value >= _collapsedOpenProgressThreshold) {
      _expandQueue();
    } else {
      _collapseQueue();
    }
  }

  void _handleCollapsedDockDragCancel() {
    final wasActive = _isCollapsedDockDragActive;
    _collapsedDragDownY = null;
    _ignoreCollapsedQueueDrag = false;
    _isCollapsedDockDragActive = false;
    _collapsedDragCumulativeDy = 0.0;

    if (wasActive && _queueSheetController.value != 0.0) {
      _queueSheetController.value = 0.0;
    }
  }

  void _handleOpenQueueDragStart(DragStartDetails details) {
    _isOpenQueueDragActive = true;
    _queueDragStartedOpen = _queueSheetController.value >= 0.5;
  }

  void _handleQueueDragCancel() {
    if (!_isOpenQueueDragActive) return;
    _isOpenQueueDragActive = false;
    if (_queueDragStartedOpen) {
      _expandQueue();
    } else {
      _queueSheetController.value = 0.0;
    }
  }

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
    _isOpenQueueDragActive = false;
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
      if (event is PointerCancelEvent) {
        setState(() => _isDraggingQueueFromList = false);
        _expandQueue();
      } else {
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
    }
    _queueVelocityTracker = null;
  }

  void _handleArtworkDragUpdate(DragUpdateDetails details) {
    setState(() {
      _isDraggingArtwork = true;
      _artworkDragOffset = (_artworkDragOffset + details.delta.dx).clamp(
        -110.0,
        110.0,
      );
    });
  }

  void _handleArtworkDragEnd(DragEndDetails details) {
    final velocity = details.primaryVelocity ?? 0.0;
    final offset = _artworkDragOffset;
    setState(() {
      _isDraggingArtwork = false;
      _artworkDragOffset = 0.0;
    });

    if (velocity < -350 || offset < -64) {
      ref.read(audioControllerProvider).seekToNext();
    } else if (velocity > 350 || offset > 64) {
      ref.read(audioControllerProvider).seekToPrevious();
    }
  }

  void _handleArtworkDragCancel() {
    if (!_isDraggingArtwork && _artworkDragOffset == 0.0) return;
    setState(() {
      _isDraggingArtwork = false;
      _artworkDragOffset = 0.0;
    });
  }

  BoxDecoration _buildBackdropDecoration(
    ThemeData theme,
    StoryPalette? palette,
  ) {
    final baseColor = theme.scaffoldBackgroundColor;
    final isDark = theme.brightness == Brightness.dark;
    final tint = palette?.gradientTop;
    final topColor = tint != null
        ? (Color.lerp(baseColor, tint, isDark ? 0.42 : 0.14) ?? baseColor)
        : baseColor;
    final midColor = tint != null
        ? (Color.lerp(baseColor, tint, isDark ? 0.16 : 0.05) ?? baseColor)
        : baseColor;
    final bottomStop = isDark ? 0.78 : 0.68;
    final midStop = isDark ? 0.48 : 0.42;

    return BoxDecoration(
      color: baseColor,
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [topColor, midColor, baseColor],
        stops: [0.0, midStop, bottomStop],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final apiClient = ref.watch(apiClientProvider);
    final audioPlayerService = ref.watch(audioPlayerServiceProvider);
    final currentAlbum = ref.watch(currentAlbumProvider);
    final queueState = ref.watch(playbackQueuesProvider);
    final playerStateAsync = ref.watch(playerStateStreamProvider);
    final positionAsync = ref.watch(playerPositionStreamProvider);
    final durationAsync = ref.watch(playerDurationStreamProvider);
    final currentIndexAsync = ref.watch(playerIndexStreamProvider);
    final outputStatus =
        ref.watch(audioOutputStatusStreamProvider).value ??
        audioPlayerService.currentAudioOutputStatus;
    final lyrics = ref.watch(currentTrackLyricsProvider).value;
    final hasLyrics = lyrics != null;
    final effectiveTab = _activeSheetTab;

    final currentIndex = currentIndexAsync.value ?? 0;
    final playlist = audioPlayerService.currentPlaylist;
    final currentTrack = (currentIndex >= 0 && currentIndex < playlist.length)
        ? playlist[currentIndex]
        : null;

    final isPlaying = playerStateAsync.value?.playing ?? false;
    final processingState = playerStateAsync.value?.processingState;
    final isBuffering =
        processingState == ProcessingState.buffering ||
        processingState == ProcessingState.loading;

    final position = positionAsync.value ?? Duration.zero;
    final duration = durationAsync.value ?? Duration.zero;
    final effectivePosition = _dragPositionMs != null
        ? Duration(milliseconds: _dragPositionMs!.round())
        : position;
    final durationMs = duration.inMilliseconds.toDouble();
    final sliderMax = durationMs > 0 ? durationMs : 1.0;
    final sliderValue = effectivePosition.inMilliseconds.toDouble().clamp(
      0.0,
      durationMs > 0 ? durationMs : 0.0,
    );
    final remaining = duration > effectivePosition
        ? duration - effectivePosition
        : Duration.zero;

    final hasOutputBadge =
        outputStatus.isUsbConnected ||
        (outputStatus.deviceName?.trim().isNotEmpty ?? false) ||
        outputStatus.formatLabel != null;

    final resolvedCoverUrl =
        currentAlbum != null && currentAlbum.coverUrl.isNotEmpty
        ? apiClient.resolveUrl(currentAlbum.coverUrl)
        : null;
    final palette = ref.watch(currentAlbumPaletteProvider).value;

    final showQueuesButton =
        queueState.queues.isNotEmpty || currentAlbum != null;

    final resolvedArtistName =
        currentTrack?.resolveArtistName(
          currentAlbum?.artistName ?? 'Unknown Artist',
        ) ??
        currentAlbum?.artistName ??
        'Unknown Artist';
    final artistSubtitle =
        '$resolvedArtistName${currentAlbum?.year != null ? ' • ${currentAlbum!.year}' : ''}';
    final trackHasDistinctArtist =
        currentTrack?.artistName != null &&
        currentTrack!.artistName!.isNotEmpty &&
        currentAlbum != null &&
        currentTrack.artistName != currentAlbum.artistName;
    final navigableArtistId = trackHasDistinctArtist
        ? currentTrack.artistId
        : (currentTrack?.artistId ?? currentAlbum?.artistId);
    final canOpenArtist = navigableArtistId != null && navigableArtistId > 0;
    final isScrubbing = _dragPositionMs != null;

    return PopScope(
      canPop: !_isQueueOpen,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _isQueueOpen) {
          _collapseQueue();
        }
      },
      child: Stack(
        children: [
          ColoredBox(
            color: theme.scaffoldBackgroundColor,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 500),
              curve: Curves.easeOut,
              decoration: _buildBackdropDecoration(theme, palette),
              child: Scaffold(
                backgroundColor: Colors.transparent,
                appBar: AppBar(
                  backgroundColor: Colors.transparent,
                  surfaceTintColor: Colors.transparent,
                  titleSpacing: 0,
                  leadingWidth: showQueuesButton ? 88.0 : kToolbarHeight,
                  leading: Padding(
                    padding: EdgeInsets.only(left: showQueuesButton ? 4 : 0),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: SizedBox(
                        width: 48,
                        child: IconButton(
                          icon: const Icon(
                            Icons.keyboard_arrow_down_rounded,
                            size: 30,
                          ),
                          onPressed:
                              widget.onClose ?? () => Navigator.pop(context),
                        ),
                      ),
                    ),
                  ),
                  actions: [
                    if (showQueuesButton) ...[
                      SizedBox(
                        width: 40,
                        child: IconButton(
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints.tightFor(
                            width: 40,
                            height: 40,
                          ),
                          tooltip: 'Queues',
                          icon: Badge.count(
                            count: queueState.length,
                            isLabelVisible: queueState.queues.isNotEmpty,
                            backgroundColor: theme.colorScheme.primary,
                            textColor: theme.colorScheme.onPrimary,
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
                        width: 40,
                        child: (currentTrack != null && currentAlbum != null)
                            ? IconButton(
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints.tightFor(
                                  width: 40,
                                  height: 40,
                                ),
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
                      const SizedBox(width: 8),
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
                        horizontal: 6,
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
                body: Column(
                  children: [
                    Expanded(
                      child: SafeArea(
                        bottom: false,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
                          child: Column(
                            children: [
                              Expanded(
                                child: Center(
                                  child: GestureDetector(
                                    behavior: HitTestBehavior.opaque,
                                    onHorizontalDragUpdate:
                                        _handleArtworkDragUpdate,
                                    onHorizontalDragEnd: _handleArtworkDragEnd,
                                    onHorizontalDragCancel:
                                        _handleArtworkDragCancel,
                                    child: TweenAnimationBuilder<double>(
                                      tween: Tween<double>(
                                        end: _artworkDragOffset,
                                      ),
                                      duration: _isDraggingArtwork
                                          ? Duration.zero
                                          : const Duration(milliseconds: 220),
                                      curve: Curves.easeOutCubic,
                                      builder: (context, dx, child) {
                                        return Transform.translate(
                                          offset: Offset(dx, 0),
                                          child: child,
                                        );
                                      },
                                      child: AnimatedScale(
                                        scale: isPlaying ? 1.0 : 0.94,
                                        duration: const Duration(
                                          milliseconds: 280,
                                        ),
                                        curve: Curves.easeOutCubic,
                                        child: Hero(
                                          tag: 'current_playing_art',
                                          child: Container(
                                            constraints: const BoxConstraints(
                                              maxHeight: 380,
                                              maxWidth: 380,
                                            ),
                                            decoration: BoxDecoration(
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                              boxShadow: [
                                                BoxShadow(
                                                  color: Colors.black
                                                      .withValues(
                                                        alpha: isDark
                                                            ? 0.45
                                                            : 0.18,
                                                      ),
                                                  blurRadius: 28,
                                                  offset: const Offset(0, 14),
                                                ),
                                              ],
                                            ),
                                            foregroundDecoration: BoxDecoration(
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                              border: Border.all(
                                                color: isDark
                                                    ? Colors.white.withValues(
                                                        alpha: 0.10,
                                                      )
                                                    : Colors.black.withValues(
                                                        alpha: 0.08,
                                                      ),
                                              ),
                                            ),
                                            child: ClipRRect(
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                              child: AspectRatio(
                                                aspectRatio: 1,
                                                child: AlbumCoverImage(
                                                  localCoverPath: currentAlbum
                                                      ?.localCoverPath,
                                                  hasCover:
                                                      currentAlbum?.hasCover ??
                                                      false,
                                                  resolvedCoverUrl:
                                                      resolvedCoverUrl,
                                                  fallbackIcon:
                                                      Icons.music_note_rounded,
                                                  fallbackIconSize: 80,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 16),
                              Align(
                                alignment: Alignment.centerLeft,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    MarqueeText(
                                      text:
                                          currentTrack?.title ??
                                          'No Track Selected',
                                      style: const TextStyle(
                                        fontSize: 22,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    InkWell(
                                      borderRadius: BorderRadius.circular(6),
                                      onTap: canOpenArtist
                                          ? () {
                                              final onOpenArtist =
                                                  widget.onOpenArtist;
                                              if (onOpenArtist != null) {
                                                onOpenArtist(
                                                  navigableArtistId,
                                                  resolvedArtistName,
                                                );
                                              } else {
                                                Navigator.of(context).push(
                                                  MaterialPageRoute<void>(
                                                    builder: (_) =>
                                                        ArtistDetailScreen(
                                                          artistId:
                                                              navigableArtistId,
                                                          artistName:
                                                              resolvedArtistName,
                                                        ),
                                                  ),
                                                );
                                              }
                                            }
                                          : null,
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 2,
                                        ),
                                        child: MarqueeText(
                                          text: artistSubtitle,
                                          style: TextStyle(
                                            fontSize: 16,
                                            color: theme
                                                .colorScheme
                                                .onSurfaceVariant,
                                          ),
                                        ),
                                      ),
                                    ),
                                    if (hasOutputBadge) ...[
                                      const SizedBox(height: 8),
                                      _AudioOutputBadge(
                                        status: outputStatus,
                                        onTap: () => showAudioDetailsSheet(
                                          context: context,
                                          outputStatus: outputStatus,
                                          track: currentTrack,
                                          album: currentAlbum,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              const SizedBox(height: 16),
                              Column(
                                children: [
                                  SliderTheme(
                                    data: theme.sliderTheme.copyWith(
                                      trackShape:
                                          const _EdgeAlignedSliderTrackShape(),
                                      trackHeight: isScrubbing ? 6 : 4,
                                      thumbShape: RoundSliderThumbShape(
                                        enabledThumbRadius: isScrubbing
                                            ? 7.5
                                            : 5.5,
                                      ),
                                    ),
                                    child: Slider(
                                      value: sliderValue,
                                      max: sliderMax,
                                      onChangeStart: (val) {
                                        setState(() => _dragPositionMs = val);
                                      },
                                      onChanged: (val) {
                                        setState(() => _dragPositionMs = val);
                                      },
                                      onChangeEnd: (val) {
                                        setState(() => _dragPositionMs = null);
                                        ref
                                            .read(audioControllerProvider)
                                            .seek(
                                              Duration(
                                                milliseconds: val.round(),
                                              ),
                                            );
                                      },
                                    ),
                                  ),
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        Formatters.formatDuration(
                                          effectivePosition,
                                        ),
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: theme
                                              .colorScheme
                                              .onSurfaceVariant,
                                          fontFeatures: const [
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                      ),
                                      GestureDetector(
                                        behavior: HitTestBehavior.opaque,
                                        onTap: () {
                                          setState(
                                            () => _showRemainingTime =
                                                !_showRemainingTime,
                                          );
                                        },
                                        child: Text(
                                          _showRemainingTime
                                              ? '-${Formatters.formatDuration(remaining)}'
                                              : Formatters.formatDuration(
                                                  duration,
                                                ),
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: theme
                                                .colorScheme
                                                .onSurfaceVariant,
                                            fontFeatures: const [
                                              FontFeature.tabularFigures(),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  StreamBuilder<bool>(
                                    stream: audioPlayerService
                                        .shuffleModeEnabledStream,
                                    builder: (context, snapshot) {
                                      final shuffleEnabled =
                                          snapshot.data ?? false;
                                      return _ToggleControlButton(
                                        icon: Icons.shuffle_rounded,
                                        isActive: shuffleEnabled,
                                        tooltip: 'Shuffle',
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
                                    icon: const Icon(
                                      Icons.skip_previous_rounded,
                                    ),
                                    onPressed: () {
                                      ref
                                          .read(audioControllerProvider)
                                          .seekToPrevious();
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
                                                color:
                                                    theme.colorScheme.onPrimary,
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
                                              color:
                                                  theme.colorScheme.onPrimary,
                                            ),
                                            onPressed: () {
                                              if (isPlaying) {
                                                ref
                                                    .read(
                                                      audioControllerProvider,
                                                    )
                                                    .pause();
                                              } else {
                                                ref
                                                    .read(
                                                      audioControllerProvider,
                                                    )
                                                    .play();
                                              }
                                            },
                                          ),
                                  ),
                                  IconButton(
                                    iconSize: 38,
                                    icon: const Icon(Icons.skip_next_rounded),
                                    onPressed: () {
                                      ref
                                          .read(audioControllerProvider)
                                          .seekToNext();
                                    },
                                  ),
                                  StreamBuilder<LoopMode>(
                                    stream: audioPlayerService.loopModeStream,
                                    builder: (context, snapshot) {
                                      final loopMode =
                                          snapshot.data ?? LoopMode.off;
                                      final loopIcon = switch (loopMode) {
                                        LoopMode.one =>
                                          Icons.repeat_one_rounded,
                                        LoopMode.all ||
                                        LoopMode.off => Icons.repeat_rounded,
                                      };
                                      return _ToggleControlButton(
                                        icon: loopIcon,
                                        isActive: loopMode != LoopMode.off,
                                        tooltip: 'Repeat',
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
                            ],
                          ),
                        ),
                      ),
                    ),
                    Material(
                      color:
                          theme.bottomSheetTheme.backgroundColor ??
                          theme.colorScheme.surfaceContainerLow,
                      elevation: 8,
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(24),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Container(
                        width: double.infinity,
                        decoration: BoxDecoration(
                          border: Border(
                            top: BorderSide(
                              color: theme.colorScheme.outlineVariant
                                  .withValues(alpha: 0.35),
                            ),
                          ),
                        ),
                        child: SafeArea(
                          top: false,
                          child: Listener(
                            onPointerCancel: (_) {
                              if (_isCollapsedDockDragActive) {
                                _handleCollapsedDockDragCancel();
                              }
                            },
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onVerticalDragDown: _handleCollapsedDockDragDown,
                              onVerticalDragStart:
                                  _handleCollapsedDockDragStart,
                              onVerticalDragUpdate:
                                  _handleCollapsedDockDragUpdate,
                              onVerticalDragEnd: _handleCollapsedDockDragEnd,
                              onVerticalDragCancel:
                                  _handleCollapsedDockDragCancel,
                              child: Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  16,
                                  10,
                                  16,
                                  8,
                                ),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      width: 32,
                                      height: 4,
                                      decoration: BoxDecoration(
                                        color: theme
                                            .colorScheme
                                            .onSurfaceVariant
                                            .withValues(alpha: 0.4),
                                        borderRadius: BorderRadius.circular(2),
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: TextButton.icon(
                                            style: TextButton.styleFrom(
                                              foregroundColor: theme
                                                  .colorScheme
                                                  .onSurfaceVariant,
                                            ),
                                            onPressed: () => _openSheet(
                                              _PlayerSheetTab.queue,
                                            ),
                                            icon: const Icon(
                                              Icons.queue_music_rounded,
                                            ),
                                            label: const Text('Up Next'),
                                          ),
                                        ),
                                        Expanded(
                                          child: TextButton.icon(
                                            style: TextButton.styleFrom(
                                              foregroundColor: hasLyrics
                                                  ? theme
                                                        .colorScheme
                                                        .onSurfaceVariant
                                                  : theme
                                                        .colorScheme
                                                        .onSurfaceVariant
                                                        .withValues(
                                                          alpha: 0.45,
                                                        ),
                                            ),
                                            onPressed: () => _openSheet(
                                              _PlayerSheetTab.lyrics,
                                            ),
                                            icon: const Icon(
                                              Icons.lyrics_rounded,
                                            ),
                                            label: const Text('Lyrics'),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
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
                        onVerticalDragStart: _handleOpenQueueDragStart,
                        onVerticalDragUpdate: _handleQueueDragUpdate,
                        onVerticalDragEnd: _handleQueueDragEnd,
                        onVerticalDragCancel: _handleQueueDragCancel,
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
              onVerticalDragStart: _handleOpenQueueDragStart,
              onVerticalDragUpdate: _handleQueueDragUpdate,
              onVerticalDragEnd: _handleQueueDragEnd,
              onVerticalDragCancel: _handleQueueDragCancel,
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
                          const ButtonSegment<_PlayerSheetTab>(
                            value: _PlayerSheetTab.queue,
                            icon: Icon(Icons.queue_music_rounded, size: 18),
                            label: Text(
                              'Up Next',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const ButtonSegment<_PlayerSheetTab>(
                            value: _PlayerSheetTab.lyrics,
                            icon: Icon(Icons.lyrics_rounded, size: 18),
                            label: Text(
                              'Lyrics',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                        selected: {activeTab},
                        onSelectionChanged: (selection) {
                          setState(() => _activeSheetTab = selection.first);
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
                    _PlayerSheetTab.lyrics => ListView(
                      controller: _lyricsScrollController,
                      physics: _isDraggingQueueFromList
                          ? const NeverScrollableScrollPhysics()
                          : const ClampingScrollPhysics(),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 32,
                        vertical: 48,
                      ),
                      children: [
                        Icon(
                          Icons.lyrics_outlined,
                          size: 48,
                          color: theme.colorScheme.onSurfaceVariant.withValues(
                            alpha: 0.6,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'No lyrics available',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                            color: theme.colorScheme.onSurface,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Embedded lyrics were not found for this track.',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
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

class _EdgeAlignedSliderTrackShape extends RoundedRectSliderTrackShape {
  const _EdgeAlignedSliderTrackShape();

  @override
  Rect getPreferredRect({
    required RenderBox parentBox,
    Offset offset = Offset.zero,
    required SliderThemeData sliderTheme,
    bool isEnabled = false,
    bool isDiscrete = false,
  }) {
    final trackHeight = sliderTheme.trackHeight ?? 4.0;
    final trackTop = offset.dy + (parentBox.size.height - trackHeight) / 2;
    return Rect.fromLTWH(
      offset.dx,
      trackTop,
      parentBox.size.width,
      trackHeight,
    );
  }
}

class _ToggleControlButton extends StatelessWidget {
  const _ToggleControlButton({
    required this.icon,
    required this.isActive,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final bool isActive;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final color = isActive ? colorScheme.primary : colorScheme.onSurfaceVariant;

    return SizedBox(
      width: 48,
      height: 56,
      child: Stack(
        alignment: Alignment.center,
        children: [
          IconButton(
            tooltip: tooltip,
            icon: Icon(icon, color: color),
            onPressed: onPressed,
          ),
          Positioned(
            bottom: 4,
            child: IgnorePointer(
              child: AnimatedOpacity(
                opacity: isActive ? 1.0 : 0.0,
                duration: const Duration(milliseconds: 180),
                child: Container(
                  width: 4,
                  height: 4,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: colorScheme.primary,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AudioOutputBadge extends StatelessWidget {
  const _AudioOutputBadge({required this.status, this.onTap});

  final AudioOutputStatus status;
  final VoidCallback? onTap;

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
      onTap: onTap,
    );
  }
}

class _PlayerMetaBadge extends StatelessWidget {
  const _PlayerMetaBadge({
    required this.icon,
    required this.label,
    this.highlighted = false,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final bool highlighted;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accentColor = highlighted
        ? theme.colorScheme.primary
        : theme.colorScheme.onSurfaceVariant;
    final backgroundColor = highlighted
        ? theme.colorScheme.primaryContainer.withValues(alpha: 0.45)
        : theme.colorScheme.surfaceContainerHighest;

    return Material(
      color: backgroundColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: theme.colorScheme.outlineVariant.withValues(alpha: 0.6),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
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
              if (onTap != null) ...[
                const SizedBox(width: 2),
                Icon(Icons.chevron_right_rounded, size: 14, color: accentColor),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
