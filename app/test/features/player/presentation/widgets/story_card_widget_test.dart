import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoardlib/features/library/models/album.dart';
import 'package:hoardlib/features/library/models/track.dart';
import 'package:hoardlib/core/story/story_palette.dart';
import 'package:hoardlib/features/player/presentation/widgets/story_card_widget.dart';
import 'package:hoardlib/features/player/presentation/widgets/swirled_story_backdrop.dart';

void main() {
  const baseAlbum = Album(
    id: 1,
    title: 'Midnight Signals',
    year: 2024,
    listened: false,
    hasCover: false,
    coverUrl: '',
    downloadUrl: '/albums/1/download',
    artistName: 'Album Collective',
    artistId: 10,
  );

  testWidgets(
    'StoryCardWidget renders title, track artist, and HoardLib branding without album, year, or format badge',
    (WidgetTester tester) async {
      const track = Track(
        id: 11,
        title: 'Neon Drift',
        trackNumber: 1,
        fileSizeBytes: 1024,
        extension: 'flac',
        streamUrl: '/tracks/11/stream',
        artistName: 'Featured Artist',
      );

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: FittedBox(
                child: StoryCardWidget(
                  track: track,
                  album: baseAlbum,
                  palette: StoryPalette.fallback,
                ),
              ),
            ),
          ),
        ),
      );

      expect(find.text('Neon Drift'), findsOneWidget);
      expect(find.text('Featured Artist'), findsOneWidget);
      expect(find.text('HoardLib'), findsOneWidget);
      expect(find.text('Midnight Signals • 2024'), findsNothing);
      expect(find.text('Midnight Signals'), findsNothing);
      expect(find.text('FLAC'), findsNothing);
      expect(find.byIcon(Icons.music_note_rounded), findsOneWidget);
      expect(find.byType(ImageFiltered), findsNothing);
    },
  );

  testWidgets(
    'StoryCardWidget renders blurred swirled backdrop when coverImageProvider is provided',
    (WidgetTester tester) async {
      // Valid 1x1 transparent PNG.
      final pngBytes = Uint8List.fromList(const [
        0x89,
        0x50,
        0x4E,
        0x47,
        0x0D,
        0x0A,
        0x1A,
        0x0A,
        0x00,
        0x00,
        0x00,
        0x0D,
        0x49,
        0x48,
        0x44,
        0x52,
        0x00,
        0x00,
        0x00,
        0x01,
        0x00,
        0x00,
        0x00,
        0x01,
        0x08,
        0x06,
        0x00,
        0x00,
        0x00,
        0x1F,
        0x15,
        0xC4,
        0x89,
        0x00,
        0x00,
        0x00,
        0x0A,
        0x49,
        0x44,
        0x41,
        0x54,
        0x78,
        0x9C,
        0x63,
        0x00,
        0x01,
        0x00,
        0x00,
        0x05,
        0x00,
        0x01,
        0x0D,
        0x0A,
        0x2D,
        0xB4,
        0x00,
        0x00,
        0x00,
        0x00,
        0x49,
        0x45,
        0x4E,
        0x44,
        0xAE,
        0x42,
        0x60,
        0x82,
      ]);

      const track = Track(
        id: 14,
        title: 'Blurred Sky',
        trackNumber: 1,
        fileSizeBytes: 1024,
        extension: 'flac',
        streamUrl: '/tracks/14/stream',
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: FittedBox(
                child: StoryCardWidget(
                  track: track,
                  album: baseAlbum,
                  palette: StoryPalette.fallback,
                  coverImageProvider: MemoryImage(pngBytes),
                ),
              ),
            ),
          ),
        ),
      );

      expect(find.byType(ImageFiltered), findsOneWidget);
      expect(find.byIcon(Icons.music_note_rounded), findsNothing);
    },
  );

  testWidgets(
    'StoryCardWidget prefers displayTitle and displayArtist overrides when provided',
    (WidgetTester tester) async {
      const track = Track(
        id: 13,
        title: 'Sanitized Title',
        trackNumber: 1,
        fileSizeBytes: 1024,
        extension: 'mp3',
        streamUrl: '/tracks/13/stream',
        artistName: 'Sanitized Artist',
      );

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: FittedBox(
                child: StoryCardWidget(
                  track: track,
                  album: baseAlbum,
                  palette: StoryPalette.fallback,
                  displayTitle: 'Why? A:B/C*',
                  displayArtist: 'True/Artist?',
                ),
              ),
            ),
          ),
        ),
      );

      expect(find.text('Why? A:B/C*'), findsOneWidget);
      expect(find.text('True/Artist?'), findsOneWidget);
      expect(find.text('Sanitized Title'), findsNothing);
      expect(find.text('Sanitized Artist'), findsNothing);
      expect(find.text('MP3'), findsNothing);
    },
  );

  testWidgets('StoryCardWidget falls back to album artist when empty', (
    WidgetTester tester,
  ) async {
    const albumNoYear = Album(
      id: 2,
      title: 'Timeless Tape',
      listened: false,
      hasCover: false,
      coverUrl: '',
      downloadUrl: '/albums/2/download',
      artistName: 'Main Album Artist',
      artistId: 20,
    );
    const trackNoArtist = Track(
      id: 12,
      title: 'Untitled B-Side',
      trackNumber: 2,
      fileSizeBytes: 2048,
      extension: 'mp3',
      streamUrl: '/tracks/12/stream',
      artistName: '',
    );

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: FittedBox(
              child: StoryCardWidget(
                track: trackNoArtist,
                album: albumNoYear,
                palette: StoryPalette.fallback,
              ),
            ),
          ),
        ),
      ),
    );

    expect(find.text('Untitled B-Side'), findsOneWidget);
    expect(find.text('Main Album Artist'), findsOneWidget);
    expect(find.text('Timeless Tape'), findsNothing);
    expect(find.text('MP3'), findsNothing);
    expect(find.textContaining('•'), findsNothing);
  });

  testWidgets(
    'SwirledStoryBackdrop applies stronger blur filter and activates swirl shader',
    (WidgetTester tester) async {
      // Valid 1x1 transparent PNG.
      final pngBytes = Uint8List.fromList(const [
        0x89,
        0x50,
        0x4E,
        0x47,
        0x0D,
        0x0A,
        0x1A,
        0x0A,
        0x00,
        0x00,
        0x00,
        0x0D,
        0x49,
        0x48,
        0x44,
        0x52,
        0x00,
        0x00,
        0x00,
        0x01,
        0x00,
        0x00,
        0x00,
        0x01,
        0x08,
        0x06,
        0x00,
        0x00,
        0x00,
        0x1F,
        0x15,
        0xC4,
        0x89,
        0x00,
        0x00,
        0x00,
        0x0A,
        0x49,
        0x44,
        0x41,
        0x54,
        0x78,
        0x9C,
        0x63,
        0x00,
        0x01,
        0x00,
        0x00,
        0x05,
        0x00,
        0x01,
        0x0D,
        0x0A,
        0x2D,
        0xB4,
        0x00,
        0x00,
        0x00,
        0x00,
        0x49,
        0x45,
        0x4E,
        0x44,
        0xAE,
        0x42,
        0x60,
        0x82,
      ]);

      const track = Track(
        id: 15,
        title: 'Swirl Test',
        trackNumber: 1,
        fileSizeBytes: 1024,
        extension: 'flac',
        streamUrl: '/tracks/15/stream',
      );

      final imageProvider = MemoryImage(pngBytes);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: FittedBox(
                child: StoryCardWidget(
                  track: track,
                  album: baseAlbum,
                  palette: StoryPalette.fallback,
                  coverImageProvider: imageProvider,
                ),
              ),
            ),
          ),
        ),
      );

      expect(find.byType(SwirledStoryBackdrop), findsOneWidget);
      expect(SwirledStoryBackdrop.blurSigma, greaterThanOrEqualTo(60.0));

      final imageFiltered = tester.widget<ImageFiltered>(
        find.byType(ImageFiltered),
      );
      expect(
        imageFiltered.imageFilter,
        ui.ImageFilter.blur(
          sigmaX: SwirledStoryBackdrop.blurSigma,
          sigmaY: SwirledStoryBackdrop.blurSigma,
          tileMode: ui.TileMode.mirror,
        ),
      );

      final shaderFinder = find.byKey(SwirledStoryBackdrop.shaderPaintKey);
      final deadline = DateTime.now().add(const Duration(seconds: 2));
      while (shaderFinder.evaluate().isEmpty &&
          DateTime.now().isBefore(deadline)) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump();
      }

      expect(shaderFinder, findsOneWidget);
      expect(tester.takeException(), isNull);

      // Unmount to ensure shader and image resources dispose cleanly.
      await tester.pumpWidget(const SizedBox.shrink());
      expect(tester.takeException(), isNull);
    },
  );
}
