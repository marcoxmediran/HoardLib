import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoardlib/core/constants/app_constants.dart';
import 'package:hoardlib/core/storage/storage_service.dart';
import 'package:hoardlib/core/widgets/album_cover_image.dart';
import 'package:hoardlib/core/widgets/alphabetical_scrubber.dart';
import 'package:hoardlib/features/downloads/presentation/screens/downloads_screen.dart';
import 'package:hoardlib/features/downloads/providers/downloads_providers.dart';
import 'package:hoardlib/features/downloads/services/download_service.dart';
import 'package:hoardlib/features/library/models/album.dart';
import 'package:hoardlib/features/library/models/artist.dart';
import 'package:hoardlib/features/library/presentation/screens/library_screen.dart';
import 'package:hoardlib/features/library/providers/library_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeDownloadedAlbumsNotifier extends DownloadedAlbumsNotifier {
  _FakeDownloadedAlbumsNotifier(
    List<Album> albums,
    DownloadService service,
    Ref ref,
  ) : super(service, ref) {
    state = albums;
  }

  @override
  void loadDownloadedAlbums() {}
}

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
          artistsProvider.overrideWith(
            (ref) async => const [
              Artist(
                id: 1,
                name: 'Alpha Band',
                albums: [
                  Album(
                    id: 10,
                    title: 'One',
                    listened: true,
                    hasCover: false,
                    coverUrl: '',
                    downloadUrl: '',
                    artistName: 'Alpha Band',
                    artistId: 1,
                  ),
                ],
              ),
              Artist(
                id: 2,
                name: 'Beta Band',
                albums: [
                  Album(
                    id: 20,
                    title: 'Two',
                    listened: false,
                    hasCover: false,
                    coverUrl: '',
                    downloadUrl: '',
                    artistName: 'Beta Band',
                    artistId: 2,
                  ),
                  Album(
                    id: 21,
                    title: 'Three',
                    listened: false,
                    hasCover: false,
                    coverUrl: '',
                    downloadUrl: '',
                    artistName: 'Beta Band',
                    artistId: 2,
                  ),
                ],
              ),
            ],
          ),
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

    // Switching to Artists shows artist sort menu and sorts by album/unlistened counts.
    await tester.tap(find.text('Artists'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.sort_rounded), findsOneWidget);

    await tester.tap(find.byIcon(Icons.sort_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Most Albums'), warnIfMissed: false);
    await tester.pumpAndSettle();

    expect(
      tester.getTopLeft(find.text('Beta Band')).dy,
      lessThan(tester.getTopLeft(find.text('Alpha Band')).dy),
    );
    expect(
      tester
          .widget<AlphabeticalScrubber>(find.byType(AlphabeticalScrubber))
          .mode,
      ScrubberMode.exact,
    );
  });

  testWidgets('LibraryScreen aligns search bar top with DownloadsScreen', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final storageService = StorageService(prefs);

    await tester.pumpWidget(
      ProviderScope(
        key: const ValueKey('library_scope'),
        overrides: [
          storageServiceProvider.overrideWithValue(storageService),
          allAlbumsProvider.overrideWith((ref) async => const []),
          artistsProvider.overrideWith((ref) async => const []),
        ],
        child: const MaterialApp(home: Scaffold(body: LibraryScreen())),
      ),
    );
    await tester.pumpAndSettle();
    final librarySearchRect = tester.getRect(find.byType(TextField));

    const offlineAlbum = Album(
      id: 1,
      title: 'Offline Album',
      listened: false,
      hasCover: false,
      coverUrl: '',
      downloadUrl: '',
      artistName: 'Offline Artist',
      artistId: 1,
      isDownloaded: true,
    );

    await tester.pumpWidget(
      ProviderScope(
        key: const ValueKey('downloads_scope'),
        overrides: [
          storageServiceProvider.overrideWithValue(storageService),
          downloadedAlbumsProvider.overrideWith(
            (ref) => _FakeDownloadedAlbumsNotifier(
              const [offlineAlbum],
              ref.watch(downloadServiceProvider),
              ref,
            ),
          ),
        ],
        child: const MaterialApp(home: Scaffold(body: DownloadsScreen())),
      ),
    );
    await tester.pumpAndSettle();
    final downloadsSearchRect = tester.getRect(find.byType(TextField));

    expect(librarySearchRect.top, downloadsSearchRect.top);
    expect(librarySearchRect.height, downloadsSearchRect.height);
  });

  testWidgets(
    'LibraryScreen filters albums, updates live counts, and clears filters from empty state',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final storageService = StorageService(prefs);

      const albums = [
        Album(
          id: 1,
          title: 'Unheard Echoes',
          listened: false,
          hasCover: false,
          coverUrl: '',
          downloadUrl: '',
          artistName: 'Artist One',
          artistId: 1,
        ),
        Album(
          id: 2,
          title: 'Heard Echoes',
          listened: true,
          hasCover: false,
          coverUrl: '',
          downloadUrl: '',
          artistName: 'Artist Two',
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

      // Shows live album count of 2 initially.
      expect(find.text('2'), findsOneWidget);
      expect(find.text('Unheard Echoes'), findsOneWidget);
      expect(find.text('Heard Echoes'), findsOneWidget);

      // Filter to Unlistened.
      await tester.tap(find.text('All'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Unlistened'), warnIfMissed: false);
      await tester.pumpAndSettle();

      expect(find.text('1'), findsOneWidget);
      expect(find.text('Unheard Echoes'), findsOneWidget);
      expect(find.text('Heard Echoes'), findsNothing);

      // Search for something that matches nothing -> styled empty state with Clear filters.
      await tester.enterText(find.byType(TextField), 'Nonexistent');
      await tester.pumpAndSettle();

      expect(find.text('No matching albums'), findsOneWidget);
      expect(find.text('Clear filters'), findsOneWidget);

      // Tapping Clear filters restores both albums.
      await tester.tap(find.text('Clear filters'));
      await tester.pumpAndSettle();

      expect(find.text('Unheard Echoes'), findsOneWidget);
      expect(find.text('Heard Echoes'), findsOneWidget);
      expect(find.text('2'), findsOneWidget);
    },
  );

  testWidgets(
    'LibraryScreen renders artist cover art and sorts by Most Unlistened',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final storageService = StorageService(prefs);

      const artists = [
        Artist(
          id: 1,
          name: 'Finished Artist',
          albums: [
            Album(
              id: 1,
              title: 'Done Album 1',
              listened: true,
              hasCover: false,
              coverUrl: '',
              downloadUrl: '',
              artistName: 'Finished Artist',
              artistId: 1,
            ),
            Album(
              id: 2,
              title: 'Done Album 2',
              listened: true,
              hasCover: false,
              coverUrl: '',
              downloadUrl: '',
              artistName: 'Finished Artist',
              artistId: 1,
            ),
          ],
        ),
        Artist(
          id: 2,
          name: 'Backlog Artist',
          albums: [
            Album(
              id: 3,
              title: 'Pending Album',
              listened: false,
              hasCover: false,
              coverUrl: '',
              downloadUrl: '',
              artistName: 'Backlog Artist',
              artistId: 2,
            ),
          ],
        ),
      ];

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            storageServiceProvider.overrideWithValue(storageService),
            allAlbumsProvider.overrideWith((ref) async => const []),
            artistsProvider.overrideWith((ref) async => artists),
          ],
          child: const MaterialApp(home: Scaffold(body: LibraryScreen())),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Artists'));
      await tester.pumpAndSettle();

      // Shows AlbumCoverImage avatars and completed check icon for Finished Artist.
      expect(find.byType(AlbumCoverImage), findsNWidgets(2));
      expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);

      // Default is Name (A-Z): Backlog Artist before Finished Artist.
      expect(
        tester.getTopLeft(find.text('Backlog Artist')).dy,
        lessThan(tester.getTopLeft(find.text('Finished Artist')).dy),
      );

      // Sort by Most Albums: Finished Artist (2) before Backlog Artist (1).
      await tester.tap(find.byIcon(Icons.sort_rounded));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Most Albums'), warnIfMissed: false);
      await tester.pumpAndSettle();

      expect(
        tester.getTopLeft(find.text('Finished Artist')).dy,
        lessThan(tester.getTopLeft(find.text('Backlog Artist')).dy),
      );

      // Sort by Most Unlistened: Backlog Artist (1) before Finished Artist (0).
      await tester.tap(find.byIcon(Icons.sort_rounded));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Most Unlistened'), warnIfMissed: false);
      await tester.pumpAndSettle();

      expect(
        tester.getTopLeft(find.text('Backlog Artist')).dy,
        lessThan(tester.getTopLeft(find.text('Finished Artist')).dy),
      );
    },
  );

  testWidgets(
    'LibraryScreen persists album filter and shows All Caught Up when unlistened is empty',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final storageService = StorageService(prefs);

      const albums = [
        Album(
          id: 1,
          title: 'Completed Album',
          listened: true,
          hasCover: false,
          coverUrl: '',
          downloadUrl: '',
          artistName: 'Artist One',
          artistId: 1,
        ),
      ];

      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey('first_mount'),
          overrides: [
            storageServiceProvider.overrideWithValue(storageService),
            allAlbumsProvider.overrideWith((ref) async => albums),
            artistsProvider.overrideWith((ref) async => const []),
          ],
          child: const MaterialApp(home: Scaffold(body: LibraryScreen())),
        ),
      );
      await tester.pumpAndSettle();

      // Open filter menu and verify unlistened count (0) is displayed.
      await tester.tap(find.text('All'));
      await tester.pumpAndSettle();
      expect(find.text('(0)'), findsOneWidget);

      await tester.tap(find.text('Unlistened'), warnIfMissed: false);
      await tester.pumpAndSettle();

      expect(
        storageService.getString(AppConstants.keyLibraryAlbumFilter),
        'unlistened',
      );
      expect(find.text('All Caught Up!'), findsOneWidget);
      expect(find.text('Show all albums'), findsOneWidget);

      // Mount a fresh LibraryScreen and verify persisted Unlistened filter is restored.
      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey('second_mount'),
          overrides: [
            storageServiceProvider.overrideWithValue(storageService),
            allAlbumsProvider.overrideWith((ref) async => albums),
            artistsProvider.overrideWith((ref) async => const []),
          ],
          child: const MaterialApp(home: Scaffold(body: LibraryScreen())),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('All Caught Up!'), findsOneWidget);

      // Tapping Show all albums resets the persisted filter and reveals the album.
      await tester.tap(find.text('Show all albums'));
      await tester.pumpAndSettle();

      expect(
        storageService.getString(AppConstants.keyLibraryAlbumFilter),
        'all',
      );
      expect(find.text('Completed Album'), findsOneWidget);
    },
  );

  testWidgets(
    'LibraryScreen shows random unlistened button only when unlistened albums exist and opens sheet',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final storageService = StorageService(prefs);

      const listenedOnly = [
        Album(
          id: 1,
          title: 'Done Album',
          listened: true,
          hasCover: false,
          coverUrl: '',
          downloadUrl: '',
          artistName: 'Artist',
          artistId: 1,
        ),
      ];

      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey('all_listened'),
          overrides: [
            storageServiceProvider.overrideWithValue(storageService),
            allAlbumsProvider.overrideWith((ref) async => listenedOnly),
            artistsProvider.overrideWith((ref) async => const []),
          ],
          child: const MaterialApp(home: Scaffold(body: LibraryScreen())),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.casino_rounded), findsNothing);

      const mixed = [
        Album(
          id: 1,
          title: 'Done Album',
          listened: true,
          hasCover: false,
          coverUrl: '',
          downloadUrl: '',
          artistName: 'Artist',
          artistId: 1,
        ),
        Album(
          id: 2,
          title: 'Unheard Gem',
          listened: false,
          hasCover: false,
          coverUrl: '',
          downloadUrl: '',
          artistName: 'Artist',
          artistId: 1,
        ),
      ];

      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey('has_unlistened'),
          overrides: [
            storageServiceProvider.overrideWithValue(storageService),
            allAlbumsProvider.overrideWith((ref) async => mixed),
            artistsProvider.overrideWith((ref) async => const []),
          ],
          child: const MaterialApp(home: Scaffold(body: LibraryScreen())),
        ),
      );
      await tester.pumpAndSettle();

      final diceButton = find.byIcon(Icons.casino_rounded);
      expect(diceButton, findsOneWidget);

      await tester.tap(diceButton);
      await tester.pumpAndSettle();

      expect(find.text('Surprise Me'), findsOneWidget);
      expect(find.text('1 unlistened'), findsOneWidget);
      expect(find.text('Unheard Gem'), findsWidgets);
    },
  );
}
