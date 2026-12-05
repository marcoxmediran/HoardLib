import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:hoardlib/core/network/api_client.dart';
import 'package:hoardlib/features/library/models/album.dart';
import 'package:hoardlib/features/library/models/track.dart';
import 'package:hoardlib/features/player/models/player_models.dart';

/// Bridges Flutter playback controls to the native Android Media3 audio service.
class AudioPlayerService {
  AudioPlayerService() {
    _eventSubscription = _eventChannel.receiveBroadcastStream().listen(
      _handleNativeEvent,
      onError: (Object error) {
        debugPrint('Audio event stream error: $error');
      },
    );
  }

  static const MethodChannel _methodChannel = MethodChannel(
    'com.mmediran.hoardlib/audio',
  );
  static const EventChannel _eventChannel = EventChannel(
    'com.mmediran.hoardlib/audio_events',
  );

  StreamSubscription<dynamic>? _eventSubscription;

  final _playerStateController = StreamController<PlayerState>.broadcast();
  final _positionController = StreamController<Duration>.broadcast();
  final _durationController = StreamController<Duration?>.broadcast();
  final _bufferedPositionController = StreamController<Duration>.broadcast();
  final _currentIndexController = StreamController<int?>.broadcast();
  final _shuffleModeController = StreamController<bool>.broadcast();
  final _loopModeController = StreamController<LoopMode>.broadcast();
  final _audioOutputStatusController =
      StreamController<AudioOutputStatus>.broadcast();

  Album? _currentAlbum;
  List<Track> _currentPlaylist = [];
  int? _currentIndex;
  PlayerState _lastPlayerState = const PlayerState(
    playing: false,
    processingState: ProcessingState.idle,
  );
  AudioOutputStatus _lastOutputStatus = const AudioOutputStatus();

  Album? get currentAlbum => _currentAlbum;
  List<Track> get currentPlaylist => _currentPlaylist;
  AudioOutputStatus get currentAudioOutputStatus => _lastOutputStatus;

  Stream<PlayerState> get playerStateStream => _playerStateController.stream;
  Stream<Duration> get positionStream => _positionController.stream;
  Stream<Duration?> get durationStream => _durationController.stream;
  Stream<Duration> get bufferedPositionStream =>
      _bufferedPositionController.stream;
  Stream<int?> get currentIndexStream => _currentIndexController.stream;
  Stream<bool> get shuffleModeEnabledStream => _shuffleModeController.stream;
  Stream<LoopMode> get loopModeStream => _loopModeController.stream;
  Stream<AudioOutputStatus> get audioOutputStatusStream =>
      _audioOutputStatusController.stream;

  Track? get currentTrack {
    final index = _currentIndex;
    if (index != null && index >= 0 && index < _currentPlaylist.length) {
      return _currentPlaylist[index];
    }
    return null;
  }

  /// Loads [album] tracks as a playlist and starts playback at [initialIndex].
  Future<void> playAlbum({
    required Album album,
    int initialIndex = 0,
    required ApiClient apiClient,
  }) async {
    if (album.tracks.isEmpty) return;

    _currentAlbum = album;
    _currentPlaylist = List.from(album.tracks);

    final artUri =
        album.localCoverPath != null && File(album.localCoverPath!).existsSync()
        ? Uri.file(album.localCoverPath!).toString()
        : (album.hasCover ? apiClient.resolveUrl(album.coverUrl) : null);

    final items = <Map<String, dynamic>>[
      for (final track in album.tracks)
        {
          'id': track.id.toString(),
          'title': track.title,
          'artist': track.resolveArtistName(album.artistName),
          'album': album.title,
          'artUri': ?artUri,
          'uri':
              (track.localFilePath != null &&
                  File(track.localFilePath!).existsSync())
              ? Uri.file(track.localFilePath!).toString()
              : apiClient.resolveUrl(track.streamUrl),
        },
    ];

    final clampedIndex = initialIndex.clamp(0, items.length - 1);
    _currentIndex = clampedIndex;
    _currentIndexController.add(clampedIndex);

    try {
      await _methodChannel.invokeMethod<void>('setPlaylist', {
        'items': items,
        'initialIndex': clampedIndex,
        'initialPositionMs': 0,
      });
    } catch (e) {
      debugPrint('Error playing album: $e');
    }
  }

  /// Plays [track] within the context of [album].
  Future<void> playTrack({
    required Track track,
    required Album album,
    required ApiClient apiClient,
  }) async {
    final trackIndex = album.tracks.indexWhere((t) => t.id == track.id);
    await playAlbum(
      album: album,
      initialIndex: trackIndex >= 0 ? trackIndex : 0,
      apiClient: apiClient,
    );
  }

  Future<void> play() => _invoke('play');
  Future<void> pause() => _invoke('pause');
  Future<void> stop() => _invoke('stop');

  Future<void> seek(Duration position, {int? index}) =>
      _invoke('seek', {'positionMs': position.inMilliseconds, 'index': ?index});

  Future<void> seekToNext() => _invoke('seekToNext');
  Future<void> seekToPrevious() => _invoke('seekToPrevious');

  Future<void> setLoopMode(LoopMode loopMode) =>
      _invoke('setLoopMode', {'mode': loopMode.name});

  Future<void> setShuffleModeEnabled(bool enabled) =>
      _invoke('setShuffleModeEnabled', {'enabled': enabled});

  Future<void> _invoke(String method, [Map<String, dynamic>? args]) async {
    try {
      await _methodChannel.invokeMethod<void>(method, args);
    } catch (e) {
      debugPrint('AudioPlayerService.$method failed: $e');
    }
  }

  void _handleNativeEvent(dynamic rawEvent) {
    if (rawEvent is! Map) return;
    final type = rawEvent['type'] as String?;
    if (type == 'audioOutputStatus') {
      final status = AudioOutputStatus.fromMap(rawEvent);
      if (status != _lastOutputStatus) {
        _lastOutputStatus = status;
        _audioOutputStatusController.add(status);
      }
      return;
    }
    if (type != 'state') return;

    final playing = rawEvent['playing'] as bool? ?? false;
    final processingState = switch (rawEvent['processingState'] as String?) {
      'loading' => ProcessingState.loading,
      'buffering' => ProcessingState.buffering,
      'ready' => ProcessingState.ready,
      'completed' => ProcessingState.completed,
      _ => ProcessingState.idle,
    };
    final nextState = PlayerState(
      playing: playing,
      processingState: processingState,
    );
    if (nextState != _lastPlayerState) {
      _lastPlayerState = nextState;
      _playerStateController.add(nextState);
    }

    final positionMs = (rawEvent['positionMs'] as num?)?.toInt() ?? 0;
    _positionController.add(Duration(milliseconds: positionMs));

    final bufferedMs = (rawEvent['bufferedPositionMs'] as num?)?.toInt() ?? 0;
    _bufferedPositionController.add(Duration(milliseconds: bufferedMs));

    final durationMs = (rawEvent['durationMs'] as num?)?.toInt();
    _durationController.add(
      durationMs != null ? Duration(milliseconds: durationMs) : null,
    );

    final index = (rawEvent['currentIndex'] as num?)?.toInt();
    if (index != _currentIndex) {
      _currentIndex = index;
      _currentIndexController.add(index);
    }

    final shuffle = rawEvent['shuffleModeEnabled'] as bool? ?? false;
    _shuffleModeController.add(shuffle);

    final loopMode = switch (rawEvent['loopMode'] as String?) {
      'one' => LoopMode.one,
      'all' => LoopMode.all,
      _ => LoopMode.off,
    };
    _loopModeController.add(loopMode);
  }

  void dispose() {
    _eventSubscription?.cancel();
    _playerStateController.close();
    _positionController.close();
    _durationController.close();
    _bufferedPositionController.close();
    _currentIndexController.close();
    _shuffleModeController.close();
    _loopModeController.close();
    _audioOutputStatusController.close();
  }
}
