import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoardlib/core/storage/storage_service.dart';
import 'package:hoardlib/core/widgets/alphabetical_scrubber.dart';
import 'package:hoardlib/features/downloads/presentation/screens/downloads_screen.dart';
import 'package:hoardlib/features/downloads/providers/downloads_providers.dart';
import 'package:hoardlib/features/downloads/services/download_service.dart';
import 'package:hoardlib/features/library/models/album.dart';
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
    'DownloadsScreen scrubs alphabetically by title/artist and by year when sorted by year',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final storageService = StorageService(prefs);

      final albums = [
        for (var i = 0; i < 26; i++)
          Album(
            id: i + 1,
            title: '${String.fromCharCode(65 + i)} Offline',
            year: 2000 + i,
            listened: false,
            hasCover: false,
            coverUrl: '',
            downloadUrl: '',
            artistName: 'Artist $i',
            artistId: i + 1,
            isDownloaded: true,
          ),
      ];

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            storageServiceProvider.overrideWithValue(storageService),
            downloadedAlbumsProvider.overrideWith(
              (ref) => _FakeDownloadedAlbumsNotifier(
                albums,
                ref.watch(downloadServiceProvider),
                ref,
              ),
            ),
          ],
          child: const MaterialApp(home: Scaffold(body: DownloadsScreen())),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.byType(AlphabeticalScrubber), findsOneWidget);
      expect(find.text('A Offline'), findsOneWidget);
      expect(find.text('Z Offline'), findsNothing);
      expect(find.text('#'), findsNothing);

      final scrubberRect = tester.getRect(find.byType(AlphabeticalScrubber));
      final gesture = await tester.startGesture(
        Offset(scrubberRect.right - 10, scrubberRect.bottom - 16),
      );
      await tester.pumpAndSettle();
      await gesture.up();
      await tester.pumpAndSettle();

      expect(find.text('Z Offline'), findsOneWidget);

      // Scroll back to the top so the sort button in the header is visible.
      tester
          .widget<CustomScrollView>(find.byType(CustomScrollView))
          .controller!
          .jumpTo(0);
      await tester.pumpAndSettle();

      // Switching sort to Year (Newest) enables exact-mode year scrubbing.
      await tester.tap(find.byIcon(Icons.sort_rounded));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Year (Newest)'), warnIfMissed: false);
      await tester.pumpAndSettle();

      final yearScrubber = tester.widget<AlphabeticalScrubber>(
        find.byType(AlphabeticalScrubber),
      );
      expect(yearScrubber.enabled, isTrue);
      expect(yearScrubber.mode, ScrubberMode.exact);

      // Scrubbing to the bottom reaches the oldest year (2000 -> A Offline).
      final yearGesture = await tester.startGesture(
        Offset(scrubberRect.right - 10, scrubberRect.bottom - 16),
      );
      await tester.pumpAndSettle();
      await yearGesture.up();
      await tester.pumpAndSettle();

      expect(find.text('A Offline'), findsOneWidget);
    },
  );

  testWidgets(
    'DownloadsScreen random button prefers unlistened offline albums and falls back to all offline',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final storageService = StorageService(prefs);

      const mixedOffline = [
        Album(
          id: 1,
          title: 'Done Offline',
          listened: true,
          hasCover: false,
          coverUrl: '',
          downloadUrl: '',
          artistName: 'Artist',
          artistId: 1,
          isDownloaded: true,
        ),
        Album(
          id: 2,
          title: 'Unheard Offline',
          listened: false,
          hasCover: false,
          coverUrl: '',
          downloadUrl: '',
          artistName: 'Artist',
          artistId: 1,
          isDownloaded: true,
        ),
      ];

      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey('mixed_offline'),
          overrides: [
            storageServiceProvider.overrideWithValue(storageService),
            downloadedAlbumsProvider.overrideWith(
              (ref) => _FakeDownloadedAlbumsNotifier(
                mixedOffline,
                ref.watch(downloadServiceProvider),
                ref,
              ),
            ),
          ],
          child: const MaterialApp(home: Scaffold(body: DownloadsScreen())),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.casino_rounded));
      await tester.pumpAndSettle();

      expect(find.text('Surprise Me'), findsOneWidget);
      expect(find.text('1 unlistened'), findsOneWidget);
      expect(find.text('Unheard Offline'), findsWidgets);

      // Dismiss bottom sheet before rebuilding with all-listened offline albums.
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();

      const allListenedOffline = [
        Album(
          id: 1,
          title: 'Done Offline A',
          listened: true,
          hasCover: false,
          coverUrl: '',
          downloadUrl: '',
          artistName: 'Artist',
          artistId: 1,
          isDownloaded: true,
        ),
        Album(
          id: 2,
          title: 'Done Offline B',
          listened: true,
          hasCover: false,
          coverUrl: '',
          downloadUrl: '',
          artistName: 'Artist',
          artistId: 1,
          isDownloaded: true,
        ),
      ];

      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey('all_listened_offline'),
          overrides: [
            storageServiceProvider.overrideWithValue(storageService),
            downloadedAlbumsProvider.overrideWith(
              (ref) => _FakeDownloadedAlbumsNotifier(
                allListenedOffline,
                ref.watch(downloadServiceProvider),
                ref,
              ),
            ),
          ],
          child: const MaterialApp(home: Scaffold(body: DownloadsScreen())),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.casino_rounded));
      await tester.pumpAndSettle();

      expect(find.text('Surprise Me'), findsOneWidget);
      expect(find.text('2 offline'), findsOneWidget);
    },
  );
}
