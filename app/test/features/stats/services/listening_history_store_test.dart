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

  test('encodeJsonl sorts events chronologically and handles empty list', () {
    expect(ListeningHistoryStore.encodeJsonl(const []), isEmpty);

    const newer = PlayEvent(
      playedAtMs: 2000,
      trackId: 2,
      trackTitle: 'B',
      albumId: 10,
      albumTitle: 'Album',
      artistId: 1,
      artistName: 'Artist',
      listenedMs: 30000,
    );
    const older = PlayEvent(
      playedAtMs: 1000,
      trackId: 1,
      trackTitle: 'A',
      albumId: 10,
      albumTitle: 'Album',
      artistId: 1,
      artistName: 'Artist',
      listenedMs: 40000,
    );

    final encoded = ListeningHistoryStore.encodeJsonl([newer, older]);
    expect(encoded.endsWith('\n'), isTrue);
    final parsed = ListeningHistoryStore.parseImportContent(encoded);
    expect(parsed.skippedCount, 0);
    expect(parsed.events, [older, newer]);
  });

  test('parseImportContent parses JSONL and JSON arrays while skipping invalid entries', () {
    const jsonlRaw = '''
{"playedAtMs":2000,"trackId":2,"trackTitle":"B","albumId":10,"albumTitle":"Album","artistId":1,"artistName":"Artist","listenedMs":30000}

{not valid json}
{"foo":"bar"}
{"playedAtMs":0,"trackId":3,"listenedMs":30000}
{"playedAtMs":1000,"trackId":1,"trackTitle":"A","albumId":10,"albumTitle":"Album","artistId":1,"artistName":"Artist","listenedMs":45000}
''';

    final jsonlResult = ListeningHistoryStore.parseImportContent(jsonlRaw);
    expect(jsonlResult.events.map((e) => e.trackId).toList(), [1, 2]);
    expect(jsonlResult.skippedCount, 3);

    const arrayRaw = '''
[
  {"playedAtMs":3000,"trackId":3,"trackTitle":"C","albumId":11,"albumTitle":"Album 2","artistId":2,"artistName":"Artist 2","listenedMs":50000},
  "bad-item",
  {"playedAtMs":1500,"trackId":4,"trackTitle":"D","albumId":11,"albumTitle":"Album 2","artistId":2,"artistName":"Artist 2","listenedMs":-5}
]
''';

    final arrayResult = ListeningHistoryStore.parseImportContent(arrayRaw);
    expect(arrayResult.events.map((e) => e.trackId).toList(), [3]);
    expect(arrayResult.skippedCount, 2);
  });

  test(
    'mergeEvents deduplicates against existing and incoming events and sorts',
    () {
      const e1 = PlayEvent(
        playedAtMs: 1000,
        trackId: 1,
        trackTitle: 'One',
        albumId: 10,
        albumTitle: 'Album',
        artistId: 1,
        artistName: 'Artist',
        listenedMs: 30000,
      );
      const e2 = PlayEvent(
        playedAtMs: 2000,
        trackId: 2,
        trackTitle: 'Two',
        albumId: 10,
        albumTitle: 'Album',
        artistId: 1,
        artistName: 'Artist',
        listenedMs: 40000,
      );
      const e3 = PlayEvent(
        playedAtMs: 1500,
        trackId: 3,
        trackTitle: 'Three',
        albumId: 10,
        albumTitle: 'Album',
        artistId: 1,
        artistName: 'Artist',
        listenedMs: 35000,
      );

      final result = ListeningHistoryStore.mergeEvents([e1, e2], [e2, e3, e3]);
      expect(result.merged, [e1, e3, e2]);
      expect(result.addedCount, 1);
      expect(result.duplicateCount, 2);
    },
  );

  test('replaceAll overwrites file sorted and deletes when empty', () async {
    const e1 = PlayEvent(
      playedAtMs: 1000,
      trackId: 1,
      trackTitle: 'One',
      albumId: 10,
      albumTitle: 'Album',
      artistId: 1,
      artistName: 'Artist',
      listenedMs: 30000,
    );
    const e2 = PlayEvent(
      playedAtMs: 2000,
      trackId: 2,
      trackTitle: 'Two',
      albumId: 10,
      albumTitle: 'Album',
      artistId: 1,
      artistName: 'Artist',
      listenedMs: 40000,
    );

    await store.append(e2);
    await store.replaceAll([e2, e1]);
    expect(await store.loadAll(), [e1, e2]);

    await store.replaceAll(const []);
    expect(historyFile.existsSync(), isFalse);
    expect(await store.loadAll(), isEmpty);
  });
}
