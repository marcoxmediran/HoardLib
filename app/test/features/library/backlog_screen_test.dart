import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoardlib/core/storage/storage_service.dart';
import 'package:hoardlib/core/widgets/alphabetical_scrubber.dart';
import 'package:hoardlib/features/library/models/album.dart';
import 'package:hoardlib/features/library/presentation/screens/backlog_screen.dart';
import 'package:hoardlib/features/library/providers/library_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('BacklogScreen scrubs alphabetically across albums', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final storageService = StorageService(prefs);

    final albums = [
      for (var i = 0; i < 26; i++)
        Album(
          id: i + 1,
          title: '${String.fromCharCode(65 + i)} Backlog',
          listened: false,
          hasCover: false,
          coverUrl: '',
          downloadUrl: '',
          artistName: 'Artist $i',
          artistId: i + 1,
        ),
    ];

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          storageServiceProvider.overrideWithValue(storageService),
          backlogAlbumsProvider.overrideWith((ref) async => albums),
        ],
        child: const MaterialApp(home: Scaffold(body: BacklogScreen())),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.byType(AlphabeticalScrubber), findsOneWidget);
    expect(find.text('A Backlog'), findsOneWidget);
    expect(find.text('Z Backlog'), findsNothing);
    expect(find.text('#'), findsNothing);

    final scrubberRect = tester.getRect(find.byType(AlphabeticalScrubber));
    final gesture = await tester.startGesture(
      Offset(scrubberRect.right - 10, scrubberRect.bottom - 16),
    );
    await tester.pumpAndSettle();
    await gesture.up();
    await tester.pumpAndSettle();

    expect(find.text('Z Backlog'), findsOneWidget);
  });

  testWidgets('BacklogScreen sorts by artist and year and updates scrubber', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final storageService = StorageService(prefs);

    final albums = [
      const Album(
        id: 1,
        title: 'Alpha',
        year: 2010,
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
        year: 2024,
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
          backlogAlbumsProvider.overrideWith((ref) async => albums),
        ],
        child: const MaterialApp(home: Scaffold(body: BacklogScreen())),
      ),
    );
    await tester.pumpAndSettle();

    // Default is Title (A–Z): Alpha before Zulu.
    expect(
      tester.getTopLeft(find.text('Alpha')).dx,
      lessThan(tester.getTopLeft(find.text('Zulu')).dx),
    );

    // Switch to Artist (A–Z): Aardvark (Zulu) before Zebra (Alpha).
    await tester.tap(find.byIcon(Icons.sort_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Artist (A–Z)'), warnIfMissed: false);
    await tester.pumpAndSettle();

    expect(
      tester.getTopLeft(find.text('Zulu')).dx,
      lessThan(tester.getTopLeft(find.text('Alpha')).dx),
    );

    // Switch to Year (Newest): 2024 (Zulu) before 2010 (Alpha), scrubber in exact mode.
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
  });
}
