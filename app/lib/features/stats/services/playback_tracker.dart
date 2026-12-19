import 'dart:async';

import 'package:hoardlib/features/library/models/album.dart';
import 'package:hoardlib/features/library/models/track.dart';
import 'package:hoardlib/features/player/models/player_models.dart';
import 'package:hoardlib/features/player/services/audio_player_service.dart';
import 'package:hoardlib/features/stats/models/play_event.dart';

/// Listens to [AudioPlayerService] streams and records qualifying track plays.
///
/// A play qualifies once active wall-clock listening reaches at least 30 seconds
/// (or 50% of [trackDurationMs] for tracks shorter than 60 seconds).
class PlaybackTracker {
  PlaybackTracker(
    this._service, {
    required this._getCurrentAlbum,
    required this._onPlayRecorded,
    this._clock = DateTime.now,
  });

  static const int _standardThresholdMs = 30000;
  static const int _shortTrackCutoffMs = 60000;
  static const int _loopPreviousPosMinMs = 10000;
  static const int _loopCurrentPosMaxMs = 2000;

  final AudioPlayerService _service;
  final Album? Function() _getCurrentAlbum;
  final Future<void> Function(PlayEvent event) _onPlayRecorded;
  final DateTime Function() _clock;

  final List<StreamSubscription<dynamic>> _subscriptions = [];
  _ActiveSession? _session;
  bool _started = false;
  bool _isPlaying = false;
  ProcessingState _processingState = ProcessingState.idle;
  int? _latestDurationMs;

  /// Returns the minimum active listening time in ms required to count a play.
  static int thresholdMsForDuration(int? durationMs) {
    if (durationMs != null &&
        durationMs > 0 &&
        durationMs < _shortTrackCutoffMs) {
      return (durationMs * 0.5).round();
    }
    return _standardThresholdMs;
  }

  /// Begins listening to playback streams. Safe to call multiple times.
  void start() {
    if (_started) return;
    _started = true;

    _subscriptions.addAll([
      _service.playerStateStream.listen(_handlePlayerState),
      _service.currentIndexStream.listen(_handleIndexChanged),
      _service.durationStream.listen(_handleDurationChanged),
      _service.positionStream.listen(_handlePositionChanged),
    ]);
  }

  /// Accumulates elapsed time and records the active track if it qualifies.
  Future<void> flush() async {
    final session = _session;
    if (session == null) return;
    _accumulateElapsed(
      session,
      keepRunning: _isPlaying && _processingState == ProcessingState.ready,
    );
    await _commitIfEligible(session);
  }

  void _handlePlayerState(PlayerState state) {
    _isPlaying = state.playing;
    _processingState = state.processingState;

    final activelyPlaying =
        state.playing && state.processingState == ProcessingState.ready;
    if (activelyPlaying) {
      final session = _ensureSession();
      if (session != null && session.playingSince == null) {
        session.playingSince = _clock();
      }
      return;
    }

    final session = _session;
    if (session != null) {
      _accumulateElapsed(session, keepRunning: false);
    }

    if (state.processingState == ProcessingState.completed ||
        state.processingState == ProcessingState.idle) {
      unawaited(_finalizeAndClearSession());
    }
  }

  void _handleIndexChanged(int? nextIndex) {
    final currentSession = _session;
    final resolved = _resolveTrackForIndex(nextIndex);

    if (currentSession != null &&
        resolved != null &&
        currentSession.trackIndex == nextIndex &&
        currentSession.track.id == resolved.track.id &&
        currentSession.album.id == resolved.album.id) {
      return;
    }

    if (currentSession != null) {
      _accumulateElapsed(currentSession, keepRunning: false);
      _session = null;
      unawaited(_commitIfEligible(currentSession));
    }

    _latestDurationMs = null;
    if (resolved != null) {
      final activelyPlaying =
          _isPlaying && _processingState == ProcessingState.ready;
      _session = _ActiveSession(
        album: resolved.album,
        track: resolved.track,
        trackIndex: resolved.index,
        playingSince: activelyPlaying ? _clock() : null,
      );
    }
  }

  void _handleDurationChanged(Duration? duration) {
    final ms = duration?.inMilliseconds;
    _latestDurationMs = (ms != null && ms > 0) ? ms : null;
    final session = _session;
    if (session != null && _latestDurationMs != null) {
      session.trackDurationMs = _latestDurationMs;
    }
  }

  void _handlePositionChanged(Duration position) {
    final session = _session;
    if (session == null) return;

    final posMs = position.inMilliseconds;
    final activelyPlaying =
        _isPlaying && _processingState == ProcessingState.ready;

    if (activelyPlaying &&
        session.lastPositionMs >= _loopPreviousPosMinMs &&
        posMs <= _loopCurrentPosMaxMs) {
      final now = _clock();
      final inFlightMs = session.playingSince != null
          ? now.difference(session.playingSince!).inMilliseconds
          : 0;
      final totalMs = session.accumulatedMs + (inFlightMs > 0 ? inFlightMs : 0);

      if (totalMs >= thresholdMsForDuration(session.trackDurationMs)) {
        session.accumulatedMs = totalMs;
        session.playingSince = null;
        _session = _ActiveSession(
          album: session.album,
          track: session.track,
          trackIndex: session.trackIndex,
          trackDurationMs: session.trackDurationMs,
          lastPositionMs: posMs,
          playingSince: now,
        );
        unawaited(_commitIfEligible(session));
        return;
      }
    }

    session.lastPositionMs = posMs;
  }

  _ActiveSession? _ensureSession() {
    if (_session != null) return _session;
    final resolved = _resolveTrackForIndex(_service.currentIndex);
    if (resolved == null) return null;
    final newSession = _ActiveSession(
      album: resolved.album,
      track: resolved.track,
      trackIndex: resolved.index,
      trackDurationMs: _latestDurationMs,
    );
    _session = newSession;
    return newSession;
  }

  ({Album album, Track track, int index})? _resolveTrackForIndex(int? index) {
    if (index == null) return null;
    final album = _getCurrentAlbum();
    if (album == null) return null;
    final playlist = _service.currentPlaylist.isNotEmpty
        ? _service.currentPlaylist
        : album.tracks;
    if (index < 0 || index >= playlist.length) return null;
    return (album: album, track: playlist[index], index: index);
  }

  void _accumulateElapsed(_ActiveSession session, {required bool keepRunning}) {
    final startedAt = session.playingSince;
    if (startedAt == null) return;

    final now = _clock();
    final elapsedMs = now.difference(startedAt).inMilliseconds;
    if (elapsedMs > 0) {
      session.accumulatedMs += elapsedMs;
    }
    session.playingSince = keepRunning ? now : null;
  }

  Future<void> _finalizeAndClearSession() async {
    final session = _session;
    if (session == null) return;
    _accumulateElapsed(session, keepRunning: false);
    _session = null;
    await _commitIfEligible(session);
  }

  Future<void> _commitIfEligible(_ActiveSession session) async {
    if (session.committed) return;
    final threshold = thresholdMsForDuration(session.trackDurationMs);
    if (session.accumulatedMs < threshold) return;

    session.committed = true;
    final resolvedArtistName = session.track.resolveArtistName(
      session.album.artistName,
    );
    final matchesAlbumArtist =
        resolvedArtistName.trim().toLowerCase() ==
        session.album.artistName.trim().toLowerCase();
    final resolvedArtistId = matchesAlbumArtist
        ? (session.track.artistId ?? session.album.artistId)
        : (session.track.artistId != null &&
                  session.track.artistId != session.album.artistId
              ? session.track.artistId!
              : 0);
    final event = PlayEvent(
      playedAtMs: _clock().toUtc().millisecondsSinceEpoch,
      trackId: session.track.id,
      trackTitle: session.track.title,
      albumId: session.album.id,
      albumTitle: session.album.title,
      artistId: resolvedArtistId,
      artistName: resolvedArtistName,
      albumArtistId: session.album.artistId,
      albumArtistName: session.album.artistName,
      listenedMs: session.accumulatedMs,
      trackDurationMs: session.trackDurationMs,
      albumHasCover: session.album.hasCover,
      albumCoverUrl: session.album.coverUrl,
      albumLocalCoverPath: session.album.localCoverPath,
    );
    await _onPlayRecorded(event);
  }

  /// Cancels stream subscriptions and flushes any pending qualifying session.
  void dispose() {
    for (final subscription in _subscriptions) {
      subscription.cancel();
    }
    _subscriptions.clear();
    final pending = _session;
    _session = null;
    if (pending != null) {
      _accumulateElapsed(pending, keepRunning: false);
      unawaited(_commitIfEligible(pending));
    }
    _started = false;
  }
}

class _ActiveSession {
  _ActiveSession({
    required this.album,
    required this.track,
    required this.trackIndex,
    this.trackDurationMs,
    this.lastPositionMs = 0,
    this.playingSince,
  });

  final Album album;
  final Track track;
  final int trackIndex;
  int? trackDurationMs;
  int accumulatedMs = 0;
  int lastPositionMs;
  bool committed = false;
  DateTime? playingSince;
}
