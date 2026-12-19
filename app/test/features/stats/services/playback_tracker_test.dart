import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:hoardlib/features/library/models/album.dart';
import 'package:hoardlib/features/library/models/track.dart';
import 'package:hoardlib/features/player/models/player_models.dart';
import 'package:hoardlib/features/player/services/audio_player_service.dart';
import 'package:hoardlib/features/stats/models/play_event.dart';
import 'package:hoardlib/features/stats/services/playback_tracker.dart';

class _FakeTrackerAudioService implements AudioPlayerService {
  final playerStateController = StreamController<PlayerState>.broadcast();
  final positionController = StreamController<Duration>.broadcast();
  final durationController = StreamController<Duration?>.broadcast();
  final indexController = StreamController<int?>.broadcast();

  List<Track> _playlist = [];
  int? _currentIndex;

  void setQueue(List<Track> tracks, int? index) {
    _playlist = tracks;
    _currentIndex = index;
    indexController.add(index);
  }

  @override
  List<Track> get currentPlaylist => _playlist;

  @override
  int? get currentIndex => _currentIndex;

  @override
  Stream<PlayerState> get playerStateStream => playerStateController.stream;

  @override
  Stream<Duration> get positionStream => positionController.stream;

  @override
  Stream<Duration?> get durationStream => durationController.stream;

  @override
  Stream<int?> get currentIndexStream => indexController.stream;

  @override
  void dispose() {
    playerStateController.close();
    positionController.close();
    durationController.close();
    indexController.close();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  const track1 = Track(
    id: 1,
    title: 'Long Track',
    trackNumber: 1,
    fileSizeBytes: 5000000,
    extension: 'flac',
    streamUrl: '/tracks/1/stream',
    artistName: 'Track Artist',
    artistId: 12,
  );
  const track2 = Track(
    id: 2,
    title: 'Short Interlude',
    trackNumber: 2,
    fileSizeBytes: 1000000,
    extension: 'flac',
    streamUrl: '/tracks/2/stream',
  );
  const testAlbum = Album(
    id: 10,
    title: 'Test Album',
    year: 2026,
    listened: false,
    hasCover: true,
    coverUrl: '/albums/10/cover',
    downloadUrl: '/albums/10/download',
    artistName: 'Album Artist',
    artistId: 9,
    localCoverPath: '/offline/cover.jpg',
    tracks: [track1, track2],
  );

  late _FakeTrackerAudioService service;
  late DateTime now;
  late List<PlayEvent> recorded;
  late PlaybackTracker tracker;

  setUp(() {
    service = _FakeTrackerAudioService();
    now = DateTime(2026, 12, 13, 12, 0, 0);
    recorded = <PlayEvent>[];
    tracker = PlaybackTracker(
      service,
      getCurrentAlbum: () => testAlbum,
      onPlayRecorded: (event) async => recorded.add(event),
      clock: () => now,
    )..start();
  });

  tearDown(() {
    tracker.dispose();
    service.dispose();
  });

  test('does not record play when skipped before 30 seconds', () async {
    service.setQueue(testAlbum.tracks, 0);
    service.durationController.add(const Duration(minutes: 4));
    service.playerStateController.add(
      const PlayerState(playing: true, processingState: ProcessingState.ready),
    );
    await Future<void>.delayed(Duration.zero);

    now = now.add(const Duration(seconds: 25));
    service.setQueue(testAlbum.tracks, 1);
    await Future<void>.delayed(Duration.zero);

    expect(recorded, isEmpty);
  });

  test('records play after 30 seconds on track transition', () async {
    service.setQueue(testAlbum.tracks, 0);
    service.durationController.add(const Duration(minutes: 4));
    service.playerStateController.add(
      const PlayerState(playing: true, processingState: ProcessingState.ready),
    );
    await Future<void>.delayed(Duration.zero);

    now = now.add(const Duration(seconds: 35));
    service.setQueue(testAlbum.tracks, 1);
    await Future<void>.delayed(Duration.zero);

    expect(recorded, hasLength(1));
    expect(recorded.first.trackId, 1);
    expect(recorded.first.artistName, 'Track Artist');
    expect(recorded.first.artistId, 12);
    expect(recorded.first.albumArtistName, 'Album Artist');
    expect(recorded.first.albumArtistId, 9);
    expect(recorded.first.listenedMs, 35000);
    expect(recorded.first.albumLocalCoverPath, '/offline/cover.jpg');
  });

  test('uses 50% threshold for tracks shorter than 60 seconds', () async {
    service.setQueue(testAlbum.tracks, 1);
    service.durationController.add(const Duration(seconds: 40));
    service.playerStateController.add(
      const PlayerState(playing: true, processingState: ProcessingState.ready),
    );
    await Future<void>.delayed(Duration.zero);

    // 18s < 20s threshold -> not recorded
    now = now.add(const Duration(seconds: 18));
    await tracker.flush();
    expect(recorded, isEmpty);

    // +4s = 22s >= 20s threshold -> recorded
    now = now.add(const Duration(seconds: 4));
    await tracker.flush();
    expect(recorded, hasLength(1));
    expect(recorded.first.trackId, 2);
    expect(recorded.first.artistName, 'Album Artist');
    expect(recorded.first.artistId, 9);
    expect(recorded.first.listenedMs, 22000);
  });

  test('seeking forward does not inflate wall-clock listening time', () async {
    service.setQueue(testAlbum.tracks, 0);
    service.durationController.add(const Duration(minutes: 5));
    service.playerStateController.add(
      const PlayerState(playing: true, processingState: ProcessingState.ready),
    );
    await Future<void>.delayed(Duration.zero);

    // User seeks to 3:00 after only 5 wall-clock seconds.
    now = now.add(const Duration(seconds: 5));
    service.positionController.add(const Duration(minutes: 3));
    await tracker.flush();

    expect(recorded, isEmpty);
  });

  test('records each qualifying loop under LoopMode.one', () async {
    service.setQueue(testAlbum.tracks, 0);
    service.durationController.add(const Duration(seconds: 45));
    service.playerStateController.add(
      const PlayerState(playing: true, processingState: ProcessingState.ready),
    );
    await Future<void>.delayed(Duration.zero);

    now = now.add(const Duration(seconds: 40));
    service.positionController.add(const Duration(seconds: 40));
    await Future<void>.delayed(Duration.zero);

    // Loop restarts near 0s
    service.positionController.add(const Duration(milliseconds: 500));
    await Future<void>.delayed(Duration.zero);

    expect(recorded, hasLength(1));
    expect(recorded.first.listenedMs, 40000);

    // Second loop completes
    now = now.add(const Duration(seconds: 32));
    service.playerStateController.add(
      const PlayerState(
        playing: false,
        processingState: ProcessingState.completed,
      ),
    );
    await Future<void>.delayed(Duration.zero);

    expect(recorded, hasLength(2));
    expect(recorded[1].listenedMs, 32000);
  });

  test(
    'flush does not double-count on subsequent flush or track switch',
    () async {
      service.setQueue(testAlbum.tracks, 0);
      service.durationController.add(const Duration(minutes: 3));
      service.playerStateController.add(
        const PlayerState(
          playing: true,
          processingState: ProcessingState.ready,
        ),
      );
      await Future<void>.delayed(Duration.zero);

      now = now.add(const Duration(seconds: 35));
      await tracker.flush();
      expect(recorded, hasLength(1));

      now = now.add(const Duration(seconds: 15));
      await tracker.flush();
      service.setQueue(testAlbum.tracks, 1);
      await Future<void>.delayed(Duration.zero);

      expect(recorded, hasLength(1));
    },
  );

  group('compilation artist ID resolution', () {
    test(
      'records artistId 0 when distinct track artist has null artistId',
      () async {
        const compTrack = Track(
          id: 201,
          title: 'Compilation Track',
          trackNumber: 1,
          fileSizeBytes: 3000000,
          extension: 'flac',
          streamUrl: '/tracks/201/stream',
          artistName: 'Guest Artist',
        );
        const compAlbum = Album(
          id: 50,
          title: 'Summer Hits',
          year: 2026,
          listened: false,
          hasCover: true,
          coverUrl: '/albums/50/cover',
          downloadUrl: '/albums/50/download',
          artistName: 'Compilations',
          artistId: 42,
          tracks: [compTrack],
        );

        final compTracker = PlaybackTracker(
          service,
          getCurrentAlbum: () => compAlbum,
          onPlayRecorded: (event) async => recorded.add(event),
          clock: () => now,
        )..start();
        addTearDown(compTracker.dispose);

        service.setQueue(compAlbum.tracks, 0);
        service.durationController.add(const Duration(minutes: 3));
        service.playerStateController.add(
          const PlayerState(
            playing: true,
            processingState: ProcessingState.ready,
          ),
        );
        await Future<void>.delayed(Duration.zero);

        now = now.add(const Duration(seconds: 35));
        await compTracker.flush();

        // Both the group-level tracker and compTracker observe service events;
        // assert on the event recorded for compAlbum.
        final event = recorded.singleWhere((e) => e.albumId == 50);
        expect(event.artistId, 0);
        expect(event.artistName, 'Guest Artist');
        expect(event.albumArtistId, 42);
        expect(event.albumArtistName, 'Compilations');
      },
    );

    test(
      'records artistId 0 when distinct track artist shares album artistId',
      () async {
        const compTrack = Track(
          id: 202,
          title: 'Shared ID Track',
          trackNumber: 1,
          fileSizeBytes: 3000000,
          extension: 'flac',
          streamUrl: '/tracks/202/stream',
          artistName: 'Another Artist',
          artistId: 42,
        );
        const compAlbum = Album(
          id: 51,
          title: 'Winter Hits',
          year: 2026,
          listened: false,
          hasCover: true,
          coverUrl: '/albums/51/cover',
          downloadUrl: '/albums/51/download',
          artistName: 'Compilations',
          artistId: 42,
          tracks: [compTrack],
        );

        final compTracker = PlaybackTracker(
          service,
          getCurrentAlbum: () => compAlbum,
          onPlayRecorded: (event) async => recorded.add(event),
          clock: () => now,
        )..start();
        addTearDown(compTracker.dispose);

        service.setQueue(compAlbum.tracks, 0);
        service.durationController.add(const Duration(minutes: 3));
        service.playerStateController.add(
          const PlayerState(
            playing: true,
            processingState: ProcessingState.ready,
          ),
        );
        await Future<void>.delayed(Duration.zero);

        now = now.add(const Duration(seconds: 35));
        await compTracker.flush();

        final event = recorded.singleWhere((e) => e.albumId == 51);
        expect(event.artistId, 0);
        expect(event.artistName, 'Another Artist');
        expect(event.albumArtistId, 42);
        expect(event.albumArtistName, 'Compilations');
      },
    );

    test('keeps album artistId when track artist matches album artist case-insensitively', () async {
      const matchingTrack = Track(
        id: 203,
        title: 'Matching Artist Track',
        trackNumber: 1,
        fileSizeBytes: 3000000,
        extension: 'flac',
        streamUrl: '/tracks/203/stream',
        artistName: 'compilations',
      );
      const compAlbum = Album(
        id: 52,
        title: 'House Mix',
        year: 2026,
        listened: false,
        hasCover: true,
        coverUrl: '/albums/52/cover',
        downloadUrl: '/albums/52/download',
        artistName: 'Compilations',
        artistId: 42,
        tracks: [matchingTrack],
      );

      final compTracker = PlaybackTracker(
        service,
        getCurrentAlbum: () => compAlbum,
        onPlayRecorded: (event) async => recorded.add(event),
        clock: () => now,
      )..start();
      addTearDown(compTracker.dispose);

      service.setQueue(compAlbum.tracks, 0);
      service.durationController.add(const Duration(minutes: 3));
      service.playerStateController.add(
        const PlayerState(
          playing: true,
          processingState: ProcessingState.ready,
        ),
      );
      await Future<void>.delayed(Duration.zero);

      now = now.add(const Duration(seconds: 35));
      await compTracker.flush();

      final event = recorded.singleWhere((e) => e.albumId == 52);
      expect(event.artistId, 42);
      expect(event.artistName, 'compilations');
      expect(event.albumArtistId, 42);
      expect(event.albumArtistName, 'Compilations');
    });
  });
}
