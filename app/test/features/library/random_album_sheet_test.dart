import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoardlib/core/storage/storage_service.dart';
import 'package:hoardlib/features/library/models/album.dart';
import 'package:hoardlib/features/library/presentation/widgets/random_album_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const albumA = Album(
    id: 1,
    title: 'Alpha Unheard',
    year: 2020,
    listened: false,
    hasCover: false,
    coverUrl: '',
    downloadUrl: '',
    artistName: 'Artist A',
    artistId: 1,
  );
  const albumB = Album(
    id: 2,
    title: 'Beta Unheard',
    year: 2021,
    listened: false,
    hasCover: false,
    coverUrl: '',
    downloadUrl: '',
    artistName: 'Artist B',
    artistId: 2,
  );

  testWidgets('Roll Again switches to a different unlistened album', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final storageService = StorageService(prefs);
    Album? opened;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [storageServiceProvider.overrideWithValue(storageService)],
        child: MaterialApp(
          home: Scaffold(
            body: RandomAlbumSheet(
              unlistenedAlbums: const [albumA, albumB],
              onOpenAlbum: (album) => opened = album,
              random: Random(0),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('2 unlistened'), findsOneWidget);
    final initialTitle = find.text('Alpha Unheard').evaluate().isNotEmpty
        ? 'Alpha Unheard'
        : 'Beta Unheard';
    final otherTitle = initialTitle == 'Alpha Unheard'
        ? 'Beta Unheard'
        : 'Alpha Unheard';

    expect(find.text(initialTitle), findsOneWidget);

    await tester.tap(find.text('Roll Again'));
    await tester.pumpAndSettle();

    expect(find.text(otherTitle), findsOneWidget);
    expect(find.text(initialTitle), findsNothing);

    await tester.tap(find.text('View Album'));
    await tester.pumpAndSettle();

    expect(opened?.title, otherTitle);
  });

  testWidgets('Roll Again is disabled when only one unlistened album exists', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final storageService = StorageService(prefs);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [storageServiceProvider.overrideWithValue(storageService)],
        child: MaterialApp(
          home: Scaffold(
            body: RandomAlbumSheet(
              unlistenedAlbums: const [albumA],
              onOpenAlbum: (_) {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final rollButton = tester.widget<TextButton>(
      find.widgetWithText(TextButton, 'Roll Again'),
    );
    expect(rollButton.onPressed, isNull);
  });
}
