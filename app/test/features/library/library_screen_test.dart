import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoardlib/core/storage/storage_service.dart';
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
}
