import 'package:flutter_test/flutter_test.dart';
import 'package:hoardlib/features/library/models/track.dart';
import 'package:hoardlib/features/player/models/lyrics_data.dart';
import 'package:hoardlib/features/player/services/lyrics_service.dart';

void main() {
  late LyricsService service;

  setUp(() {
    service = LyricsService();
  });

  group('LyricsService.parseLyrics', () {
    test('returns null for null or whitespace-only input', () {
      expect(service.parseLyrics(null), isNull);
      expect(service.parseLyrics('   \n\t  '), isNull);
    });

    test('parses unsynced plain-text lyrics', () {
      const raw = 'First line\nSecond line\n\nChorus line';
      final result = service.parseLyrics(raw);

      expect(result, isA<UnsyncedLyrics>());
      expect((result! as UnsyncedLyrics).text, raw);
    });

    test('parses synced LRC lyrics with multi-timestamp and sorted lines', () {
      const raw = '''
[ar:Test Artist]
[ti:Test Song]
[00:15.50]Second verse
[00:05.00][00:30.250]Chorus line
[00:01.2]Opening line
''';
      final result = service.parseLyrics(raw);

      expect(result, isA<SyncedLyrics>());
      final lines = (result! as SyncedLyrics).lines;
      expect(lines, hasLength(4));

      expect(lines[0].timestamp, const Duration(seconds: 1, milliseconds: 200));
      expect(lines[0].text, 'Opening line');

      expect(lines[1].timestamp, const Duration(seconds: 5));
      expect(lines[1].text, 'Chorus line');

      expect(
        lines[2].timestamp,
        const Duration(seconds: 15, milliseconds: 500),
      );
      expect(lines[2].text, 'Second verse');

      expect(
        lines[3].timestamp,
        const Duration(seconds: 30, milliseconds: 250),
      );
      expect(lines[3].text, 'Chorus line');
    });

    test('applies LRC offset tag and strips enhanced inline word tags', () {
      const raw = '''
[offset:500]
[00:01.00]<00:01.00>Hello <00:01.30>world
[00:00.20]Clamped to zero
''';
      final result = service.parseLyrics(raw);

      expect(result, isA<SyncedLyrics>());
      final lines = (result! as SyncedLyrics).lines;
      expect(lines, hasLength(2));
      expect(lines[0].timestamp, Duration.zero);
      expect(lines[0].text, 'Clamped to zero');
      expect(lines[1].timestamp, const Duration(milliseconds: 500));
      expect(lines[1].text, 'Hello world');
    });
  });

  group('LyricsService.loadLyrics', () {
    test('returns null for streamed track without localFilePath', () async {
      const streamedTrack = Track(
        id: 1,
        title: 'Streamed',
        fileSizeBytes: 1000,
        extension: 'mp3',
        streamUrl: '/tracks/1/stream',
      );

      expect(await service.loadLyrics(streamedTrack), isNull);
    });

    test('returns null when localFilePath does not exist on disk', () async {
      const missingFileTrack = Track(
        id: 2,
        title: 'Missing',
        fileSizeBytes: 1000,
        extension: 'mp3',
        streamUrl: '/tracks/2/stream',
        localFilePath: '/nonexistent/path/track.mp3',
      );

      expect(await service.loadLyrics(missingFileTrack), isNull);
    });
  });
}
