import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoardlib/features/library/models/album.dart';
import 'package:hoardlib/features/library/models/track.dart';
import 'package:hoardlib/features/player/models/story_palette.dart';
import 'package:hoardlib/features/player/presentation/widgets/story_card_widget.dart';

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
    'StoryCardWidget renders title, track artist, album with year, and HoardLib branding',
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
      expect(find.text('Midnight Signals • 2024'), findsOneWidget);
      expect(find.text('HoardLib'), findsOneWidget);
      expect(find.text('FLAC'), findsOneWidget);
      expect(find.byIcon(Icons.music_note_rounded), findsOneWidget);
    },
  );

  testWidgets(
    'StoryCardWidget omits year when null and falls back to album artist',
    (WidgetTester tester) async {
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
      expect(find.text('Timeless Tape'), findsOneWidget);
      expect(find.text('MP3'), findsOneWidget);
      expect(find.textContaining('•'), findsNothing);
    },
  );
}
