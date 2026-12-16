import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hoardlib/features/stats/models/play_event.dart';
import 'package:hoardlib/features/stats/services/listening_history_store.dart';

void main() {
  late Directory tempDir;
  late File historyFile;
  late ListeningHistoryStore store;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('hoardlib_stats_test_');
    historyFile = File('${tempDir.path}/listening_history.jsonl');
    store = ListeningHistoryStore(fileResolver: () async => historyFile);
  });

  tearDown(() async {
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('returns empty list when history file does not exist', () async {
    expect(await store.loadAll(), isEmpty);
  });

  test('appends and reloads PlayEvents in chronological order', () async {
    const newer = PlayEvent(
      playedAtMs: 2000000,
      trackId: 2,
      trackTitle: 'Second Track',
      albumId: 10,
      albumTitle: 'Album A',
      artistId: 5,
      artistName: 'Artist X',
      albumArtistId: 99,
      albumArtistName: 'Various Artists',
      listenedMs: 180000,
      trackDurationMs: 200000,
      albumHasCover: true,
      albumCoverUrl: '/albums/10/cover',
      albumLocalCoverPath: '/tmp/cover.jpg',
    );
    const older = PlayEvent(
      playedAtMs: 1000000,
      trackId: 1,
      trackTitle: 'First Track',
      albumId: 10,
      albumTitle: 'Album A',
      artistId: 5,
      artistName: 'Artist X',
      listenedMs: 45000,
    );

    await store.append(newer);
    await store.append(older);

    final loaded = await store.loadAll();
    expect(loaded, [older, newer]);
    expect(loaded.first.albumArtistId, isNull);
    expect(loaded.first.albumArtistName, isNull);
    expect(loaded.last.albumArtistId, 99);
    expect(loaded.last.albumArtistName, 'Various Artists');
  });

  test('skips malformed lines without losing valid events', () async {
    const valid = PlayEvent(
      playedAtMs: 1500000,
      trackId: 3,
      trackTitle: 'Valid Track',
      albumId: 11,
      albumTitle: 'Album B',
      artistId: 6,
      artistName: 'Artist Y',
      listenedMs: 60000,
    );

    await store.append(valid);
    await historyFile.writeAsString(
      '{"corrupted_json\n\n"not-an-object"\n',
      mode: FileMode.append,
    );

    final loaded = await store.loadAll();
    expect(loaded, [valid]);
  });

  test('clear deletes persisted history', () async {
    const event = PlayEvent(
      playedAtMs: 1500000,
      trackId: 3,
      trackTitle: 'Track',
      albumId: 11,
      albumTitle: 'Album',
      artistId: 6,
      artistName: 'Artist',
      listenedMs: 60000,
    );
    await store.append(event);
    expect(await store.loadAll(), hasLength(1));

    await store.clear();
    expect(historyFile.existsSync(), isFalse);
    expect(await store.loadAll(), isEmpty);
  });
}
