import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hoardlib/features/downloads/presentation/screens/downloads_screen.dart';
import 'package:hoardlib/features/library/models/album.dart';
import 'package:hoardlib/features/library/presentation/screens/album_detail_screen.dart';
import 'package:hoardlib/features/library/presentation/screens/artist_detail_screen.dart';
import 'package:hoardlib/features/library/presentation/screens/library_screen.dart';
import 'package:hoardlib/features/library/providers/library_providers.dart';
import 'package:hoardlib/features/player/presentation/screens/player_screen.dart';
import 'package:hoardlib/features/player/presentation/widgets/mini_player_dock.dart';
import 'package:hoardlib/features/player/providers/audio_providers.dart';
import 'package:hoardlib/features/player/services/audio_player_service.dart';
import 'package:hoardlib/features/settings/presentation/widgets/server_status_badge.dart';
import 'package:hoardlib/features/settings/presentation/widgets/settings_dialog.dart';
import 'package:hoardlib/features/settings/providers/settings_providers.dart';
import 'package:hoardlib/features/stats/presentation/screens/stats_screen.dart';
import 'package:hoardlib/features/stats/providers/stats_providers.dart';

/// Root navigation shell hosting Offline, Library, and Stats tabs with the mini player dock.
class MainShellScreen extends ConsumerStatefulWidget {
  const MainShellScreen({super.key});

  @override
  ConsumerState<MainShellScreen> createState() => _MainShellScreenState();
}

class _MainShellScreenState extends ConsumerState<MainShellScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  int _currentIndex = 0;
  late final AnimationController _playerSheetController;
  bool _isPlayerOpen = false;
  bool _isQueueOpen = false;
  bool _isHandlingPlayerBackGesture = false;
  StreamSubscription<WidgetLaunchAction>? _launchActionSubscription;

  bool get _hasModalRouteAbove =>
      mounted && Navigator.of(context, rootNavigator: true).canPop();

  final List<GlobalKey<NavigatorState>> _navigatorKeys = List.generate(
    3,
    (_) => GlobalKey<NavigatorState>(),
  );
  late final List<NavigatorObserver> _navigatorObservers = List.generate(
    3,
    (_) => _TabNavigatorObserver(_handleTabRouteChanged),
  );

  final List<Widget> _screens = const [
    DownloadsScreen(),
    LibraryScreen(),
    StatsScreen(),
  ];

  bool get _canPopCurrentTab =>
      _navigatorKeys[_currentIndex].currentState?.canPop() ?? false;

  void _handleTabRouteChanged() {
    if (!mounted) return;
    if (SchedulerBinding.instance.schedulerPhase == SchedulerPhase.idle) {
      setState(() {});
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() {});
      });
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _playerSheetController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
      reverseDuration: const Duration(milliseconds: 180),
    )..addListener(_onPlayerSheetChanged);
    _launchActionSubscription = ref
        .read(audioPlayerServiceProvider)
        .launchActionStream
        .listen(_handleLaunchAction);
    Future.microtask(() async {
      if (!mounted) return;
      ref.read(playbackTrackerProvider).start();
      final launchAction = await ref
          .read(audioPlayerServiceProvider)
          .consumePendingLaunchAction();
      if (!mounted) return;
      await ref
          .read(audioControllerProvider)
          .restoreLastPlayback(autoPlay: launchAction?.autoPlay ?? false);
      if (launchAction?.openPlayer == true &&
          mounted &&
          ref.read(currentAlbumProvider) != null) {
        _expandPlayer();
      }
      if (mounted) {
        ref.read(pendingListenedChangesProvider.notifier).syncPendingChanges();
      }
    });
  }

  Future<void> _handleLaunchAction(WidgetLaunchAction action) async {
    if (!mounted) return;
    if (action.autoPlay) {
      await ref
          .read(audioControllerProvider)
          .restoreLastPlayback(autoPlay: true);
    }
    if (action.openPlayer &&
        mounted &&
        ref.read(currentAlbumProvider) != null) {
      _expandPlayer();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final pendingNotifier = ref.read(pendingListenedChangesProvider.notifier);
    if (state == AppLifecycleState.resumed) {
      pendingNotifier.setForeground(true);
      pendingNotifier.syncPendingChanges();
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached ||
        state == AppLifecycleState.inactive) {
      pendingNotifier.setForeground(false);
      ref.read(playbackTrackerProvider).flush();
      ref.read(audioControllerProvider).saveCurrentPlaybackState();
    }
  }

  void _onPlayerSheetChanged() {
    final isOpen = _playerSheetController.value > 0.0;
    if (isOpen != _isPlayerOpen) {
      setState(() => _isPlayerOpen = isOpen);
    }
  }

  @override
  void dispose() {
    _launchActionSubscription?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _playerSheetController
      ..removeListener(_onPlayerSheetChanged)
      ..dispose();
    super.dispose();
  }

  @override
  bool handleStartBackGesture(PredictiveBackEvent backEvent) {
    if (backEvent.isButtonEvent || !_isPlayerOpen || _hasModalRouteAbove) {
      _isHandlingPlayerBackGesture = false;
      return false;
    }
    _isHandlingPlayerBackGesture = true;
    return true;
  }

  @override
  void handleUpdateBackGestureProgress(PredictiveBackEvent backEvent) {
    if (!_isHandlingPlayerBackGesture || !_isPlayerOpen || _isQueueOpen) {
      return;
    }
    _playerSheetController.value = (1.0 - backEvent.progress * 0.35).clamp(
      0.65,
      1.0,
    );
  }

  @override
  void handleCancelBackGesture() {
    if (!_isHandlingPlayerBackGesture) return;
    _isHandlingPlayerBackGesture = false;
    if (!_isPlayerOpen || _isQueueOpen) return;
    _expandPlayer();
  }

  @override
  void handleCommitBackGesture() {
    if (!_isHandlingPlayerBackGesture) return;
    _isHandlingPlayerBackGesture = false;
    if (!_isPlayerOpen) return;
    Navigator.of(context).maybePop();
  }

  void _expandPlayer() {
    _playerSheetController.animateTo(
      1.0,
      duration: const Duration(milliseconds: 220),
      curve: Curves.fastOutSlowIn,
    );
  }

  void _collapsePlayer() {
    _playerSheetController.animateTo(
      0.0,
      duration: const Duration(milliseconds: 180),
      curve: Curves.fastOutSlowIn,
    );
  }

  void _openAlbumFromPlayer(Album album) {
    _collapsePlayer();
    _navigatorKeys[_currentIndex].currentState?.push(
      MaterialPageRoute<void>(
        builder: (_) =>
            AlbumDetailScreen(albumId: album.id, initialAlbum: album),
      ),
    );
  }

  void _openArtistFromPlayer(int artistId, String artistName) {
    _collapsePlayer();
    _navigatorKeys[_currentIndex].currentState?.push(
      MaterialPageRoute<void>(
        builder: (_) =>
            ArtistDetailScreen(artistId: artistId, artistName: artistName),
      ),
    );
  }

  void _handlePlayerDragUpdate(DragUpdateDetails details) {
    final height = MediaQuery.sizeOf(context).height;
    if (height <= 0) return;
    _playerSheetController.value =
        (_playerSheetController.value - details.delta.dy / height).clamp(
          0.0,
          1.0,
        );
  }

  void _handlePlayerDragEnd(DragEndDetails details) {
    final velocity = details.primaryVelocity ?? 0.0;
    final height = MediaQuery.sizeOf(context).height;
    final normalizedVelocity = height > 0 ? -velocity / height : 0.0;

    if (velocity < -300) {
      _playerSheetController.fling(
        velocity: normalizedVelocity.clamp(2.0, 6.0),
      );
    } else if (velocity > 300) {
      _playerSheetController.fling(
        velocity: normalizedVelocity.clamp(-6.0, -2.0),
      );
    } else if (_playerSheetController.value >= 0.35) {
      _expandPlayer();
    } else {
      _collapsePlayer();
    }
  }

  @override
  Widget build(BuildContext context) {
    final canPopCurrentTab = _canPopCurrentTab;

    // Pre-extract and keep the current album palette cached while the player is collapsed.
    ref.listen<AsyncValue<dynamic>>(currentAlbumPaletteProvider, (_, _) {});

    ref.listen<AsyncValue<bool>>(serverStatusProvider, (prev, next) {
      if (next.valueOrNull == true &&
          ref.read(pendingListenedChangesProvider).isNotEmpty) {
        ref.read(pendingListenedChangesProvider.notifier).syncPendingChanges();
      }
    });

    return PopScope(
      canPop: !_isPlayerOpen && !_isQueueOpen && !canPopCurrentTab,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_isPlayerOpen && !_isQueueOpen) {
          _collapsePlayer();
        } else if (!_isPlayerOpen && canPopCurrentTab) {
          _navigatorKeys[_currentIndex].currentState?.maybePop();
        }
      },
      child: Stack(
        children: [
          Scaffold(
            appBar: canPopCurrentTab
                ? null
                : AppBar(
                    title: Row(
                      children: [
                        Icon(
                          Icons.music_note_rounded,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                        const SizedBox(width: 8),
                        const Text(
                          'HoardLib',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ],
                    ),
                    actions: [
                      const ServerStatusBadge(),
                      IconButton(
                        icon: const Icon(Icons.refresh_rounded),
                        tooltip: 'Refresh Library',
                        onPressed: () {
                          ref
                              .read(libraryNotifierProvider.notifier)
                              .refreshLibrary();
                        },
                      ),
                      IconButton(
                        icon: const Icon(Icons.settings_rounded),
                        tooltip: 'Settings',
                        onPressed: () => SettingsDialog.show(context),
                      ),
                      const SizedBox(width: 4),
                    ],
                  ),
            body: IndexedStack(
              index: _currentIndex,
              children: [
                for (var i = 0; i < _screens.length; i++)
                  Navigator(
                    key: _navigatorKeys[i],
                    observers: [_navigatorObservers[i]],
                    onGenerateRoute: (settings) => MaterialPageRoute<void>(
                      settings: settings,
                      builder: (_) => _screens[i],
                    ),
                  ),
              ],
            ),
            bottomNavigationBar: SafeArea(
              top: false,
              bottom: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  MiniPlayerDock(
                    onTap: _expandPlayer,
                    onVerticalDragUpdate: _handlePlayerDragUpdate,
                    onVerticalDragEnd: _handlePlayerDragEnd,
                  ),
                  NavigationBar(
                    selectedIndex: _currentIndex,
                    onDestinationSelected: (index) {
                      if (index == _currentIndex) {
                        _navigatorKeys[index].currentState?.popUntil(
                          (route) => route.isFirst,
                        );
                      } else {
                        setState(() => _currentIndex = index);
                      }
                    },
                    destinations: const [
                      NavigationDestination(
                        icon: Icon(Icons.offline_pin_outlined),
                        selectedIcon: Icon(Icons.offline_pin_rounded),
                        label: 'Offline',
                      ),
                      NavigationDestination(
                        icon: Icon(Icons.library_music_outlined),
                        selectedIcon: Icon(Icons.library_music_rounded),
                        label: 'Library',
                      ),
                      NavigationDestination(
                        icon: Icon(Icons.bar_chart_outlined),
                        selectedIcon: Icon(Icons.bar_chart_rounded),
                        label: 'Stats',
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          AnimatedBuilder(
            animation: _playerSheetController,
            builder: (context, child) {
              if (_playerSheetController.value == 0.0) {
                return const SizedBox.shrink();
              }
              return Stack(
                children: [
                  Positioned.fill(
                    child: IgnorePointer(
                      child: ColoredBox(
                        color: Colors.black.withValues(
                          alpha: 0.4 * _playerSheetController.value,
                        ),
                      ),
                    ),
                  ),
                  FractionalTranslation(
                    translation: Offset(0, 1.0 - _playerSheetController.value),
                    child: child,
                  ),
                ],
              );
            },
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onVerticalDragUpdate: _handlePlayerDragUpdate,
              onVerticalDragEnd: _handlePlayerDragEnd,
              child: PlayerScreen(
                onClose: _collapsePlayer,
                onOpenAlbum: _openAlbumFromPlayer,
                onOpenArtist: _openArtistFromPlayer,
                onQueueOpenChanged: (isOpen) {
                  if (isOpen != _isQueueOpen) {
                    setState(() => _isQueueOpen = isOpen);
                  }
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TabNavigatorObserver extends NavigatorObserver {
  _TabNavigatorObserver(this.onRouteChanged);

  final VoidCallback onRouteChanged;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (previousRoute != null) {
      onRouteChanged();
    }
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    onRouteChanged();
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    onRouteChanged();
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    onRouteChanged();
  }
}
