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
}
