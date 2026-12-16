import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:hoardlib/features/player/services/track_metadata_service.dart';

Uint8List _id3v23TextFrame(String frameId, String value) {
  final textBytes = utf8.encode(value);
  final payload = BytesBuilder()
    ..addByte(0x03) // UTF-8 encoding
    ..add(textBytes);
  final payloadBytes = payload.toBytes();
  final size = payloadBytes.length;

  final frame = BytesBuilder()
    ..add(ascii.encode(frameId))
    ..add([
      (size >> 24) & 0xFF,
      (size >> 16) & 0xFF,
      (size >> 8) & 0xFF,
      size & 0xFF,
    ])
    ..add([0x00, 0x00]) // flags
    ..add(payloadBytes);
  return frame.toBytes();
}

Uint8List _buildId3v23Mp3(Map<String, String> textFrames) {
  final framesBuilder = BytesBuilder();
  for (final entry in textFrames.entries) {
    framesBuilder.add(_id3v23TextFrame(entry.key, entry.value));
  }
  final framesBytes = framesBuilder.toBytes();
  final tagSize = framesBytes.length;

  final header = [
    0x49, 0x44, 0x33, // 'ID3'
    0x03, 0x00, // v2.3.0
    0x00, // flags
    (tagSize >> 21) & 0x7F,
    (tagSize >> 14) & 0x7F,
    (tagSize >> 7) & 0x7F,
    tagSize & 0x7F,
  ];

  return Uint8List.fromList([...header, ...framesBytes]);
}

void main() {
  late Directory tempDir;
  late TrackMetadataService service;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('track_metadata_test_');
    service = TrackMetadataService();
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  group('TrackMetadataService', () {
    test('returns null for missing, empty, or invalid paths', () async {
      expect(await service.readFromLocalFile(null), isNull);
      expect(await service.readFromLocalFile(''), isNull);
      expect(
        await service.readFromLocalFile('${tempDir.path}/missing.mp3'),
        isNull,
      );

      final invalidFile = File('${tempDir.path}/not_audio.mp3');
      await invalidFile.writeAsString('plain text content');
      expect(await service.readFromLocalFile(invalidFile.path), isNull);
    });

    test('reads true ID3v2 title with special characters and prefers TPE1 over TPE2', () async {
      final mp3File = File('${tempDir.path}/01_Why_A_B_C.mp3');
      await mp3File.writeAsBytes(
        _buildId3v23Mp3({
          'TIT2': 'Why? A:B/C*',
          'TPE1': 'True Track Artist',
          'TPE2': 'Album Collective',
        }),
      );

      final metadata = await service.readFromLocalFile(mp3File.path);

      expect(
        metadata,
        const EmbeddedTrackMetadata(
          title: 'Why? A:B/C*',
          artist: 'True Track Artist',
        ),
      );
    });
  });
}
