import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoardlib/core/storage/storage_service.dart';
import 'package:hoardlib/core/widgets/alphabetical_scrubber.dart';
import 'package:hoardlib/features/library/models/album.dart';
import 'package:hoardlib/features/library/presentation/screens/library_screen.dart';
import 'package:hoardlib/features/library/providers/library_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets(
    'LibraryScreen shows unified server unreachable state on Albums and Artists errors',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final storageService = StorageService(prefs);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            storageServiceProvider.overrideWithValue(storageService),
            allAlbumsProvider.overrideWith(
              (ref) => Future.error(Exception('Connection refused')),
            ),
            artistsProvider.overrideWith(
              (ref) => Future.error(Exception('Connection refused')),
            ),
          ],
          child: const MaterialApp(home: Scaffold(body: LibraryScreen())),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.cloud_off_rounded), findsOneWidget);
      expect(find.text('Cannot reach HoardLib Server'), findsOneWidget);
      expect(
        find.text('Check your network and server URL in Settings.'),
        findsOneWidget,
      );
      expect(find.text('Retry'), findsOneWidget);

      await tester.tap(find.text('Artists'));
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.cloud_off_rounded), findsOneWidget);
      expect(find.text('Cannot reach HoardLib Server'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
    },
  );

  testWidgets('LibraryScreen scrubs alphabetically across albums', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final storageService = StorageService(prefs);

    final albums = [
      for (var i = 0; i < 26; i++)
        Album(
          id: i + 1,
          title: '${String.fromCharCode(65 + i)} Album',
          listened: false,
          hasCover: false,
          coverUrl: '',
          downloadUrl: '',
          artistName: 'Artist $i',
          artistId: i + 1,
        ),
      const Album(
        id: 27,
        title: '日本語アルバム',
        listened: false,
        hasCover: false,
        coverUrl: '',
        downloadUrl: '',
        artistName: 'Artist JP',
        artistId: 27,
      ),
    ];

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          storageServiceProvider.overrideWithValue(storageService),
          allAlbumsProvider.overrideWith((ref) async => albums),
          artistsProvider.overrideWith((ref) async => const []),
        ],
        child: const MaterialApp(home: Scaffold(body: LibraryScreen())),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.byType(AlphabeticalScrubber), findsOneWidget);
    expect(find.text('A Album'), findsOneWidget);
    expect(find.text('Z Album'), findsNothing);
    expect(find.text('#'), findsNothing);

    final scrubberRect = tester.getRect(find.byType(AlphabeticalScrubber));
    final trackHeight = scrubberRect.height - 16;

    // Scrubbing to Z (~25.5 / 27 of track) shows Z Album.
    final zGesture = await tester.startGesture(
      Offset(
        scrubberRect.right - 10,
        scrubberRect.top + 8 + trackHeight * (25.5 / 27),
      ),
    );
    await tester.pumpAndSettle();
    await zGesture.up();
    await tester.pumpAndSettle();

    expect(find.text('Z Album'), findsOneWidget);

    // Scrubbing to the bottom (#) snaps to the Japanese-titled album.
    final hashGesture = await tester.startGesture(
      Offset(scrubberRect.right - 10, scrubberRect.bottom - 16),
    );
    await tester.pumpAndSettle();
    await hashGesture.up();
    await tester.pumpAndSettle();

    expect(find.text('日本語アルバム'), findsOneWidget);
  });

  testWidgets('LibraryScreen sorts albums by artist and year', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final storageService = StorageService(prefs);

    final albums = [
      const Album(
        id: 1,
        title: 'Alpha',
        year: 2012,
        listened: false,
        hasCover: false,
        coverUrl: '',
        downloadUrl: '',
        artistName: 'Zebra',
        artistId: 1,
      ),
      const Album(
        id: 2,
        title: 'Zulu',
        year: 2025,
        listened: false,
        hasCover: false,
        coverUrl: '',
        downloadUrl: '',
        artistName: 'Aardvark',
        artistId: 2,
      ),
    ];

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          storageServiceProvider.overrideWithValue(storageService),
          allAlbumsProvider.overrideWith((ref) async => albums),
          artistsProvider.overrideWith((ref) async => const []),
        ],
        child: const MaterialApp(home: Scaffold(body: LibraryScreen())),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.sort_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Year (Newest)'), warnIfMissed: false);
    await tester.pumpAndSettle();

    expect(
      tester.getTopLeft(find.text('Zulu')).dx,
      lessThan(tester.getTopLeft(find.text('Alpha')).dx),
    );
    expect(
      tester
          .widget<AlphabeticalScrubber>(find.byType(AlphabeticalScrubber))
          .mode,
      ScrubberMode.exact,
    );

    // Sort button is hidden when switching to Artists view.
    await tester.tap(find.text('Artists'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.sort_rounded), findsNothing);
  });
}
