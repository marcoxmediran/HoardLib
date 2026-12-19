import 'package:cached_network_image/cached_network_image.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoardlib/core/storage/storage_service.dart';
import 'package:hoardlib/core/widgets/album_cover_image.dart';
import 'package:hoardlib/features/library/models/album.dart';
import 'package:hoardlib/features/library/models/artist.dart';
import 'package:hoardlib/features/library/presentation/screens/artist_detail_screen.dart';
import 'package:hoardlib/features/library/presentation/widgets/album_card.dart';
import 'package:hoardlib/features/library/providers/library_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const albumOlder = Album(
    id: 1,
    title: 'Alpha Debut',
    year: 2018,
    listened: true,
    hasCover: false,
    coverUrl: '',
    downloadUrl: '/api/albums/1/download',
    artistName: 'Test Artist',
    artistId: 10,
  );

  const albumNewest = Album(
    id: 2,
    title: 'Zebra Return',
    year: 2024,
    listened: false,
    hasCover: false,
    coverUrl: '',
    downloadUrl: '/api/albums/2/download',
    artistName: 'Test Artist',
    artistId: 10,
  );

  const albumMiddle = Album(
    id: 3,
    title: 'Beta Waves',
    year: 2021,
    listened: false,
    hasCover: false,
    coverUrl: '',
    downloadUrl: '/api/albums/3/download',
    artistName: 'Test Artist',
    artistId: 10,
  );

  const testArtist = Artist(
    id: 10,
    name: 'Test Artist',
    albums: [albumOlder, albumMiddle, albumNewest],
  );

  Future<StorageService> createStorage() async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    return StorageService(prefs);
  }

  testWidgets('shows friendly Artist Not Found view on HTTP 404', (
    WidgetTester tester,
  ) async {
    final storage = await createStorage();
    final requestOptions = RequestOptions(path: '/api/artists/99');

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          storageServiceProvider.overrideWithValue(storage),
          artistDetailProvider(99).overrideWith(
            (ref) => Future.error(
              DioException(
                requestOptions: requestOptions,
                type: DioExceptionType.badResponse,
                response: Response<dynamic>(
                  requestOptions: requestOptions,
                  statusCode: 404,
                ),
              ),
            ),
          ),
        ],
        child: const MaterialApp(
          home: ArtistDetailScreen(artistId: 99, artistName: 'Orphaned Artist'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Artist Not Found'), findsOneWidget);
    expect(
      find.text('This artist is no longer in your HoardLib library.'),
      findsOneWidget,
    );
    expect(find.text('Go Back'), findsOneWidget);
    expect(find.textContaining('DioException'), findsNothing);
  });

  testWidgets('shows ServerUnreachableView on network error', (
    WidgetTester tester,
  ) async {
    final storage = await createStorage();
    final requestOptions = RequestOptions(path: '/api/artists/12');

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          storageServiceProvider.overrideWithValue(storage),
          artistDetailProvider(12).overrideWith(
            (ref) => Future.error(
              DioException(
                requestOptions: requestOptions,
                type: DioExceptionType.connectionError,
              ),
            ),
          ),
        ],
        child: const MaterialApp(
          home: ArtistDetailScreen(artistId: 12, artistName: 'Offline Artist'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.cloud_off_rounded), findsOneWidget);
    expect(find.text('Cannot reach HoardLib Server'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
  });

  testWidgets('shows clean empty state when artist has no albums', (
    WidgetTester tester,
  ) async {
    final storage = await createStorage();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          storageServiceProvider.overrideWithValue(storage),
          artistDetailProvider(5).overrideWith(
            (ref) async => const Artist(id: 5, name: 'Empty Artist'),
          ),
        ],
        child: const MaterialApp(
          home: ArtistDetailScreen(artistId: 5, artistName: 'Empty Artist'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('No Albums Found'), findsOneWidget);
    expect(
      find.text('This artist currently has no albums in your library.'),
      findsOneWidget,
    );
  });

  testWidgets(
    'renders unified tall hero with artist summary and white Play pill in light and dark themes',
    (WidgetTester tester) async {
      final storage = await createStorage();
      final lightTheme = ThemeData.light();
      final darkTheme = ThemeData.dark();

      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey('light_artist'),
          overrides: [
            storageServiceProvider.overrideWithValue(storage),
            artistDetailProvider(testArtist.id)
                .overrideWith((ref) async => testArtist),
            artistImageUrlProvider(testArtist.name)
                .overrideWith((ref) async => null),
          ],
          child: MaterialApp(
            theme: lightTheme,
            home: const ArtistDetailScreen(
              artistId: 10,
              artistName: 'Test Artist',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(SliverAppBar), findsNothing);
      expect(find.byKey(const ValueKey('artist_detail_hero')), findsOneWidget);
      expect(
        tester.getSize(find.byKey(const ValueKey('artist_detail_hero'))).height,
        greaterThanOrEqualTo(390),
      );
      expect(find.text('Test Artist'), findsOneWidget);
      expect(find.text('3 albums · 1/3 listened'), findsOneWidget);

      final lightScaffold = tester.widget<Scaffold>(find.byType(Scaffold));
      expect(lightScaffold.backgroundColor, lightTheme.scaffoldBackgroundColor);

      final playButton = tester.widget<FilledButton>(
        find.ancestor(
          of: find.text('Play'),
          matching: find.byType(FilledButton),
        ),
      );
      expect(playButton.style?.backgroundColor?.resolve({}), Colors.white);
      expect(
        playButton.style?.foregroundColor?.resolve({}),
        const Color(0xFF121214),
      );

      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey('dark_artist'),
          overrides: [
            storageServiceProvider.overrideWithValue(storage),
            artistDetailProvider(testArtist.id)
                .overrideWith((ref) async => testArtist),
            artistImageUrlProvider(testArtist.name)
                .overrideWith((ref) async => null),
          ],
          child: MaterialApp(
            theme: darkTheme,
            home: const ArtistDetailScreen(
              artistId: 10,
              artistName: 'Test Artist',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final darkScaffold = tester.widget<Scaffold>(find.byType(Scaffold));
      expect(darkScaffold.backgroundColor, darkTheme.scaffoldBackgroundColor);
    },
  );

  testWidgets(
    'reveals pinned artist title when scrolling past hero and keeps back button visible',
    (WidgetTester tester) async {
      final storage = await createStorage();
      final manyAlbums = List.generate(
        10,
        (i) => Album(
          id: 100 + i,
          title: 'Record ${i + 1}',
          year: 2015 + i,
          listened: i.isEven,
          hasCover: false,
          coverUrl: '',
          downloadUrl: '/api/albums/${100 + i}/download',
          artistName: 'Scrolling Artist',
          artistId: 20,
        ),
      );
      final artist = Artist(
        id: 20,
        name: 'Scrolling Artist',
        albums: manyAlbums,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            storageServiceProvider.overrideWithValue(storage),
            artistDetailProvider(artist.id).overrideWith((ref) async => artist),
            artistImageUrlProvider(artist.name)
                .overrideWith((ref) async => null),
          ],
          child: const MaterialApp(
            home: ArtistDetailScreen(
              artistId: 20,
              artistName: 'Scrolling Artist',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.arrow_back_rounded), findsOneWidget);

      await tester.drag(find.byType(CustomScrollView), const Offset(0, -550));
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byType(Opacity),
          matching: find.text('Scrolling Artist'),
        ),
        findsOneWidget,
      );
      expect(tester.widget<Opacity>(find.byType(Opacity)).opacity, 1.0);
      expect(find.byIcon(Icons.arrow_back_rounded), findsOneWidget);
    },
  );

  testWidgets(
    'shows Latest in Library card only when artist has 2 or more albums',
    (WidgetTester tester) async {
      final storage = await createStorage();

      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey('multi_album'),
          overrides: [
            storageServiceProvider.overrideWithValue(storage),
            artistDetailProvider(testArtist.id)
                .overrideWith((ref) async => testArtist),
            artistImageUrlProvider(testArtist.name)
                .overrideWith((ref) async => null),
          ],
          child: const MaterialApp(
            home: ArtistDetailScreen(artistId: 10, artistName: 'Test Artist'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('LATEST IN LIBRARY · 2024'), findsOneWidget);

      const singleArtist = Artist(
        id: 11,
        name: 'Solo Artist',
        albums: [albumNewest],
      );
      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey('single_album'),
          overrides: [
            storageServiceProvider.overrideWithValue(storage),
            artistDetailProvider(singleArtist.id)
                .overrideWith((ref) async => singleArtist),
            artistImageUrlProvider(singleArtist.name)
                .overrideWith((ref) async => null),
          ],
          child: const MaterialApp(
            home: ArtistDetailScreen(artistId: 11, artistName: 'Solo Artist'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('LATEST IN LIBRARY'), findsNothing);
    },
  );

  testWidgets(
    'sorts albums (Newest default, Oldest, Title) and toggles Grid/List view',
    (WidgetTester tester) async {
      final storage = await createStorage();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            storageServiceProvider.overrideWithValue(storage),
            artistDetailProvider(testArtist.id)
                .overrideWith((ref) async => testArtist),
            artistImageUrlProvider(testArtist.name)
                .overrideWith((ref) async => null),
          ],
          child: const MaterialApp(
            home: ArtistDetailScreen(artistId: 10, artistName: 'Test Artist'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Switch to List view so all 3 album cards are laid out vertically.
      await tester.tap(find.byTooltip('Switch to List'));
      await tester.pumpAndSettle();

      // Scroll past the hero and Latest card so all 3 compact cards are built.
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -550));
      await tester.pumpAndSettle();

      final listCards = tester.widgetList<AlbumCard>(find.byType(AlbumCard));
      expect(listCards.map((c) => c.album.title).toList(), [
        'Zebra Return',
        'Beta Waves',
        'Alpha Debut',
      ]);
      expect(listCards.every((c) => c.compact), isTrue);

      // Sort by Oldest.
      await tester.ensureVisible(find.byTooltip('Sort albums'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Sort albums'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Oldest'), warnIfMissed: false);
      await tester.pumpAndSettle();

      final oldestCards = tester.widgetList<AlbumCard>(find.byType(AlbumCard));
      expect(oldestCards.map((c) => c.album.title).toList(), [
        'Alpha Debut',
        'Beta Waves',
        'Zebra Return',
      ]);

      // Sort by Title (A–Z).
      await tester.tap(find.byTooltip('Sort albums'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Title (A–Z)'), warnIfMissed: false);
      await tester.pumpAndSettle();

      final titleCards = tester.widgetList<AlbumCard>(find.byType(AlbumCard));
      expect(titleCards.map((c) => c.album.title).toList(), [
        'Alpha Debut',
        'Beta Waves',
        'Zebra Return',
      ]);

      // Toggle back to Grid view.
      await tester.drag(find.byType(CustomScrollView), const Offset(0, 700));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Switch to Grid'));
      await tester.pumpAndSettle();

      final gridCards = tester.widgetList<AlbumCard>(find.byType(AlbumCard));
      expect(gridCards.every((c) => !c.compact), isTrue);
    },
  );

  testWidgets(
    'Random album button opens RandomAlbumSheet scoped to the artist',
    (WidgetTester tester) async {
      final storage = await createStorage();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            storageServiceProvider.overrideWithValue(storage),
            artistDetailProvider(testArtist.id)
                .overrideWith((ref) async => testArtist),
            artistImageUrlProvider(testArtist.name)
                .overrideWith((ref) async => null),
          ],
          child: const MaterialApp(
            home: ArtistDetailScreen(artistId: 10, artistName: 'Test Artist'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Random album'));
      await tester.pumpAndSettle();

      expect(find.text('Surprise Me'), findsOneWidget);
      expect(find.text('2 unlistened'), findsOneWidget);
    },
  );

  testWidgets('overflow menu shows Refresh artist photo action', (
    WidgetTester tester,
  ) async {
    final storage = await createStorage();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          storageServiceProvider.overrideWithValue(storage),
          artistDetailProvider(testArtist.id)
              .overrideWith((ref) async => testArtist),
          artistImageUrlProvider(testArtist.name)
              .overrideWith((ref) async => null),
        ],
        child: const MaterialApp(
          home: ArtistDetailScreen(artistId: 10, artistName: 'Test Artist'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('More options'));
    await tester.pumpAndSettle();

    expect(find.text('Refresh artist photo'), findsOneWidget);
  });

  testWidgets(
    'renders CachedNetworkImage when artist photo URL resolves and falls back when null',
    (WidgetTester tester) async {
      final storage = await createStorage();

      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey('with_photo'),
          overrides: [
            storageServiceProvider.overrideWithValue(storage),
            artistDetailProvider(testArtist.id)
                .overrideWith((ref) async => testArtist),
            artistImageUrlProvider(testArtist.name).overrideWith(
              (ref) async => 'https://cdn.example.com/test-artist.jpg',
            ),
          ],
          child: const MaterialApp(
            home: ArtistDetailScreen(artistId: 10, artistName: 'Test Artist'),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();

      expect(find.byType(CachedNetworkImage), findsOneWidget);

      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey('without_photo'),
          overrides: [
            storageServiceProvider.overrideWithValue(storage),
            artistDetailProvider(testArtist.id)
                .overrideWith((ref) async => testArtist),
            artistImageUrlProvider(testArtist.name)
                .overrideWith((ref) async => null),
          ],
          child: const MaterialApp(
            home: ArtistDetailScreen(artistId: 10, artistName: 'Test Artist'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(CachedNetworkImage), findsNothing);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('artist_detail_hero')),
          matching: find.byType(AlbumCoverImage),
        ),
        findsOneWidget,
      );
    },
  );
}
