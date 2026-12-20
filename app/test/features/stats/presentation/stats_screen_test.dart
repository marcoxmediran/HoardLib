import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoardlib/core/storage/storage_service.dart';
import 'package:hoardlib/core/theme/app_theme.dart';
import 'package:hoardlib/core/widgets/album_cover_image.dart';
import 'package:hoardlib/features/library/providers/library_providers.dart';
import 'package:hoardlib/features/stats/models/play_event.dart';
import 'package:hoardlib/features/stats/models/stats_story_theme.dart';
import 'package:hoardlib/features/stats/presentation/screens/stats_screen.dart';
import 'package:hoardlib/features/stats/presentation/widgets/share_stats_story_sheet.dart';
import 'package:hoardlib/features/stats/presentation/widgets/stats_overview_card.dart';
import 'package:hoardlib/features/stats/presentation/widgets/stats_story_card_widget.dart';
import 'package:hoardlib/features/stats/presentation/widgets/top_artists_section.dart';
import 'package:hoardlib/features/stats/providers/stats_providers.dart';
import 'package:hoardlib/features/stats/services/listening_history_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _InMemoryHistoryStore extends ListeningHistoryStore {
  _InMemoryHistoryStore(this.events)
    : super(fileResolver: () async => File('/nonexistent'));

  final List<PlayEvent> events;

  @override
  Future<List<PlayEvent>> loadAll() async => List.of(events);

  @override
  Future<void> append(PlayEvent event) async {
    events.add(event);
  }

  @override
  Future<void> clear() async {
    events.clear();
  }
}

void main() {
  Future<StorageService> createStorage() async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    return StorageService(prefs);
  }

  testWidgets('renders empty state when no plays exist', (
    WidgetTester tester,
  ) async {
    final storage = await createStorage();
    final store = _InMemoryHistoryStore([]);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          storageServiceProvider.overrideWithValue(storage),
          listeningHistoryStoreProvider.overrideWithValue(store),
          artistImageUrlProvider('Artist Alpha')
              .overrideWith((ref) async => null),
          artistImageUrlProvider('Artist Beta')
              .overrideWith((ref) async => null),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme(),
          home: const StatsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('No Listening Stats Yet'), findsOneWidget);
    expect(find.byType(StatsOverviewCard), findsNothing);
    expect(find.byTooltip('Share Recap'), findsNothing);
  });

  testWidgets('displays Recap metrics, filters time ranges, and toggles sort', (
    WidgetTester tester,
  ) async {
    final storage = await createStorage();
    final now = DateTime.now();
    final store = _InMemoryHistoryStore([
      // Two short plays for Artist A (last 7 days)
      PlayEvent(
        playedAtMs: now
            .subtract(const Duration(days: 1))
            .toUtc()
            .millisecondsSinceEpoch,
        trackId: 1,
        trackTitle: 'Short Hit',
        albumId: 10,
        albumTitle: 'Fast Album',
        artistId: 100,
        artistName: 'Artist Alpha',
        listenedMs: 60000,
      ),
      PlayEvent(
        playedAtMs: now
            .subtract(const Duration(days: 2))
            .toUtc()
            .millisecondsSinceEpoch,
        trackId: 1,
        trackTitle: 'Short Hit',
        albumId: 10,
        albumTitle: 'Fast Album',
        artistId: 100,
        artistName: 'Artist Alpha',
        listenedMs: 60000,
      ),
      // One long play for Artist B (20 days ago -> outside Last 7 Days)
      PlayEvent(
        playedAtMs: now
            .subtract(const Duration(days: 20))
            .toUtc()
            .millisecondsSinceEpoch,
        trackId: 2,
        trackTitle: 'Long Epic',
        albumId: 20,
        albumTitle: 'Marathon Album',
        artistId: 200,
        artistName: 'Artist Beta',
        listenedMs: 900000,
      ),
    ]);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          storageServiceProvider.overrideWithValue(storage),
          listeningHistoryStoreProvider.overrideWithValue(store),
          artistImageUrlProvider('Artist Alpha')
              .overrideWith((ref) async => null),
          artistImageUrlProvider('Artist Beta')
              .overrideWith((ref) async => null),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme(),
          home: const StatsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Default filter is Last 30 Days: 3 plays total, 17m listened.
    expect(find.byType(StatsOverviewCard), findsOneWidget);
    expect(find.text('3 plays'), findsOneWidget);
    expect(find.text('17m'), findsOneWidget);
    expect(find.text('Artist Alpha'), findsWidgets);
    expect(find.text('Artist Beta'), findsWidgets);

    // Filter to Last 7 Days: only Artist Alpha's 2 plays remain.
    await tester.tap(find.text('Last 7 Days'));
    await tester.pumpAndSettle();

    expect(find.text('2 plays'), findsWidgets);
    expect(find.text('2m'), findsOneWidget);
    expect(find.text('Artist Beta'), findsNothing);

    // Switch back to Last 30 Days and sort by Time -> Artist Beta becomes #1.
    await tester.tap(find.text('Last 30 Days'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Time'));
    await tester.pumpAndSettle();

    final topArtistCard = find.descendant(
      of: find.byType(StatsOverviewCard),
      matching: find.text('Artist Beta'),
    );
    expect(topArtistCard, findsOneWidget);

    // Share Recap button opens the story preview sheet with solid color picker.
    final shareButton = find.byTooltip('Share Recap');
    expect(shareButton, findsOneWidget);
    await tester.tap(shareButton);
    await tester.pumpAndSettle();

    expect(find.byType(ShareStatsStorySheet), findsOneWidget);
    expect(find.byType(StatsStoryCardWidget), findsOneWidget);

    // Selecting another theme swatch and layout updates the rendered card.
    await tester.tap(find.byTooltip('Midnight'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Detailed'));
    await tester.pumpAndSettle();

    final cardWidget = tester.widget<StatsStoryCardWidget>(
      find.byType(StatsStoryCardWidget),
    );
    expect(cardWidget.theme.id, 'midnight');
    expect(cardWidget.layout, StatsStoryLayout.detailed);
  });

  testWidgets(
    'displays resolved Deezer artist images in overview, top artists, and story sheet with fallback',
    (WidgetTester tester) async {
      final storage = await createStorage();
      final now = DateTime.now();
      const artistAlphaImageUrl = 'https://cdn.example.com/artist-alpha.jpg';
      final store = _InMemoryHistoryStore([
        PlayEvent(
          playedAtMs: now
              .subtract(const Duration(days: 1))
              .toUtc()
              .millisecondsSinceEpoch,
          trackId: 1,
          trackTitle: 'Alpha Song',
          albumId: 10,
          albumTitle: 'Alpha Album',
          artistId: 100,
          artistName: 'Artist Alpha',
          listenedMs: 60000,
        ),
        PlayEvent(
          playedAtMs: now
              .subtract(const Duration(days: 2))
              .toUtc()
              .millisecondsSinceEpoch,
          trackId: 1,
          trackTitle: 'Alpha Song',
          albumId: 10,
          albumTitle: 'Alpha Album',
          artistId: 100,
          artistName: 'Artist Alpha',
          listenedMs: 60000,
        ),
        PlayEvent(
          playedAtMs: now
              .subtract(const Duration(days: 3))
              .toUtc()
              .millisecondsSinceEpoch,
          trackId: 2,
          trackTitle: 'Beta Song',
          albumId: 20,
          albumTitle: 'Beta Album',
          artistId: 200,
          artistName: 'Artist Beta',
          listenedMs: 60000,
        ),
      ]);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            storageServiceProvider.overrideWithValue(storage),
            listeningHistoryStoreProvider.overrideWithValue(store),
            artistImageUrlProvider('Artist Alpha')
                .overrideWith((ref) async => artistAlphaImageUrl),
            artistImageUrlProvider('Artist Beta')
                .overrideWith((ref) async => null),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme(),
            home: const StatsScreen(),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();

      final overviewImages = tester.widgetList<CachedNetworkImage>(
        find.descendant(
          of: find.byType(StatsOverviewCard),
          matching: find.byType(CachedNetworkImage),
        ),
      );
      expect(overviewImages, hasLength(1));
      expect(overviewImages.single.imageUrl, artistAlphaImageUrl);

      final topArtistsImages = tester.widgetList<CachedNetworkImage>(
        find.descendant(
          of: find.byType(TopArtistsSection),
          matching: find.byType(CachedNetworkImage),
        ),
      );
      expect(topArtistsImages, hasLength(1));
      expect(topArtistsImages.single.imageUrl, artistAlphaImageUrl);

      final topArtistRows = find.descendant(
        of: find.byType(TopArtistsSection),
        matching: find.byType(InkWell),
      );
      expect(topArtistRows, findsNWidgets(2));
      expect(
        find.descendant(
          of: topArtistRows.at(1),
          matching: find.byType(CachedNetworkImage),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: topArtistRows.at(1),
          matching: find.byType(AlbumCoverImage),
        ),
        findsOneWidget,
      );

      await tester.tap(find.byTooltip('Share Recap'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      final cardWidget = tester.widget<StatsStoryCardWidget>(
        find.byType(StatsStoryCardWidget),
      );
      final alphaProvider = cardWidget.artistImageProviders['id:100'];
      expect(alphaProvider, isA<CachedNetworkImageProvider>());
      expect(
        (alphaProvider! as CachedNetworkImageProvider).url,
        artistAlphaImageUrl,
      );
      expect(cardWidget.artistImageProviders['id:200'], isNull);
    },
  );
}
