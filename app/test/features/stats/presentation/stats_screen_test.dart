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
  // Wednesday, December 16, 2026 (week starts Sunday, December 13, 2026).
  final fixedNow = DateTime(2026, 12, 16, 15, 0);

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
          statsClockProvider.overrideWithValue(() => fixedNow),
          storageServiceProvider.overrideWithValue(storage),
          listeningHistoryStoreProvider.overrideWithValue(store),
          artistImageUrlProvider('Artist Alpha')
              .overrideWith((ref) async => null),
          artistImageUrlProvider('Artist Beta')
              .overrideWith((ref) async => null),
          artistImageUrlProvider('Artist Gamma')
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
    final store = _InMemoryHistoryStore([
      // Two short plays for Artist A (within This Week: Sun Dec 13 – Wed Dec 16)
      PlayEvent(
        playedAtMs: DateTime(2026, 12, 15, 10).toUtc().millisecondsSinceEpoch,
        trackId: 1,
        trackTitle: 'Short Hit',
        albumId: 10,
        albumTitle: 'Fast Album',
        artistId: 100,
        artistName: 'Artist Alpha',
        listenedMs: 60000,
      ),
      PlayEvent(
        playedAtMs: DateTime(2026, 12, 14, 14).toUtc().millisecondsSinceEpoch,
        trackId: 1,
        trackTitle: 'Short Hit',
        albumId: 10,
        albumTitle: 'Fast Album',
        artistId: 100,
        artistName: 'Artist Alpha',
        listenedMs: 60000,
      ),
      // One long play for Artist B (Dec 3 -> inside This Month, outside This Week)
      PlayEvent(
        playedAtMs: DateTime(2026, 12, 3, 12).toUtc().millisecondsSinceEpoch,
        trackId: 2,
        trackTitle: 'Long Epic',
        albumId: 20,
        albumTitle: 'Marathon Album',
        artistId: 200,
        artistName: 'Artist Beta',
        listenedMs: 900000,
      ),
      // One play in October 2026 for Artist Gamma (outside This Month)
      PlayEvent(
        playedAtMs: DateTime(2026, 10, 15, 12).toUtc().millisecondsSinceEpoch,
        trackId: 3,
        trackTitle: 'October Tune',
        albumId: 30,
        albumTitle: 'Autumn LP',
        artistId: 300,
        artistName: 'Artist Gamma',
        listenedMs: 180000,
      ),
    ]);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          statsClockProvider.overrideWithValue(() => fixedNow),
          storageServiceProvider.overrideWithValue(storage),
          listeningHistoryStoreProvider.overrideWithValue(store),
          artistImageUrlProvider('Artist Alpha')
              .overrideWith((ref) async => null),
          artistImageUrlProvider('Artist Beta')
              .overrideWith((ref) async => null),
          artistImageUrlProvider('Artist Gamma')
              .overrideWith((ref) async => null),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme(),
          home: const StatsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Default filter is This Month (December 2026): 3 plays total, 17m listened.
    expect(find.byType(StatsOverviewCard), findsOneWidget);
    expect(find.text('December 2026'), findsOneWidget);
    expect(find.text('3 plays'), findsOneWidget);
    expect(find.text('17m'), findsOneWidget);
    expect(find.text('Artist Alpha'), findsWidgets);
    expect(find.text('Artist Beta'), findsWidgets);
    expect(find.text('Artist Gamma'), findsNothing);

    // Filter to This Week: only Artist Alpha's 2 plays remain.
    await tester.tap(find.widgetWithText(ChoiceChip, 'This Week'));
    await tester.pumpAndSettle();

    expect(find.text('This Week'), findsNWidgets(2));
    expect(find.text('2 plays'), findsWidgets);
    expect(find.text('2m'), findsOneWidget);
    expect(find.text('Artist Beta'), findsNothing);

    // Switch back to This Month and sort by Time -> Artist Beta becomes #1.
    await tester.tap(find.widgetWithText(ChoiceChip, 'This Month'));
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

    var cardWidget = tester.widget<StatsStoryCardWidget>(
      find.byType(StatsStoryCardWidget),
    );
    expect(cardWidget.layout, StatsStoryLayout.editorialAlbums);

    // Selecting another theme swatch and layout updates the rendered card.
    await tester.tap(find.byTooltip('Midnight'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Style B'));
    await tester.pumpAndSettle();

    cardWidget = tester.widget<StatsStoryCardWidget>(
      find.byType(StatsStoryCardWidget),
    );
    expect(cardWidget.theme.id, 'midnight');
    expect(cardWidget.layout, StatsStoryLayout.editorial);

    await tester.tap(find.text('Style C'));
    await tester.pumpAndSettle();

    cardWidget = tester.widget<StatsStoryCardWidget>(
      find.byType(StatsStoryCardWidget),
    );
    expect(cardWidget.theme.id, 'midnight');
    expect(cardWidget.layout, StatsStoryLayout.detailed);
  });

  testWidgets('filters by custom month range via MonthRangePickerSheet', (
    WidgetTester tester,
  ) async {
    final storage = await createStorage();
    final store = _InMemoryHistoryStore([
      PlayEvent(
        playedAtMs: DateTime(2026, 12, 15, 10).toUtc().millisecondsSinceEpoch,
        trackId: 1,
        trackTitle: 'Dec Song',
        albumId: 10,
        albumTitle: 'Dec Album',
        artistId: 100,
        artistName: 'Artist Alpha',
        listenedMs: 60000,
      ),
      PlayEvent(
        playedAtMs: DateTime(2026, 10, 15, 12).toUtc().millisecondsSinceEpoch,
        trackId: 3,
        trackTitle: 'October Tune',
        albumId: 30,
        albumTitle: 'Autumn LP',
        artistId: 300,
        artistName: 'Artist Gamma',
        listenedMs: 180000,
      ),
    ]);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          statsClockProvider.overrideWithValue(() => fixedNow),
          storageServiceProvider.overrideWithValue(storage),
          listeningHistoryStoreProvider.overrideWithValue(store),
          artistImageUrlProvider('Artist Alpha')
              .overrideWith((ref) async => null),
          artistImageUrlProvider('Artist Gamma')
              .overrideWith((ref) async => null),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme(),
          home: const StatsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(ChoiceChip, 'Custom'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Oct'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();

    expect(find.text('October 2026'), findsOneWidget);
    expect(find.text('Artist Gamma'), findsWidgets);
    expect(find.text('Artist Alpha'), findsNothing);
    expect(find.text('3m'), findsOneWidget);
  });

  testWidgets(
    'displays resolved Deezer artist images in overview, top artists, and story sheet with fallback',
    (WidgetTester tester) async {
      final storage = await createStorage();
      const artistAlphaImageUrl = 'https://cdn.example.com/artist-alpha.jpg';
      final store = _InMemoryHistoryStore([
        PlayEvent(
          playedAtMs: DateTime(2026, 12, 15, 10).toUtc().millisecondsSinceEpoch,
          trackId: 1,
          trackTitle: 'Alpha Song',
          albumId: 10,
          albumTitle: 'Alpha Album',
          artistId: 100,
          artistName: 'Artist Alpha',
          listenedMs: 60000,
        ),
        PlayEvent(
          playedAtMs: DateTime(2026, 12, 14, 10).toUtc().millisecondsSinceEpoch,
          trackId: 1,
          trackTitle: 'Alpha Song',
          albumId: 10,
          albumTitle: 'Alpha Album',
          artistId: 100,
          artistName: 'Artist Alpha',
          listenedMs: 60000,
        ),
        PlayEvent(
          playedAtMs: DateTime(2026, 12, 13, 10).toUtc().millisecondsSinceEpoch,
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
            statsClockProvider.overrideWithValue(() => fixedNow),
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
