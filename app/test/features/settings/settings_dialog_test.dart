import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoardlib/core/constants/app_constants.dart';
import 'package:hoardlib/core/storage/storage_service.dart';
import 'package:hoardlib/features/downloads/providers/downloads_providers.dart';
import 'package:hoardlib/features/settings/presentation/widgets/settings_dialog.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets(
    'SettingsDialog defaults to 192.168.254.1:8080 and hides preset chips',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final storageService = StorageService(prefs);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            storageServiceProvider.overrideWithValue(storageService),
            storageUsageProvider.overrideWith((ref) => Future.value(0)),
          ],
          child: const MaterialApp(home: Scaffold(body: SettingsDialog())),
        ),
      );

      await tester.pumpAndSettle();

      // Default server URL is pre-filled as 192.168.254.1:8080.
      final urlField = tester.widget<TextField>(find.byType(TextField));
      expect(urlField.controller?.text, AppConstants.defaultServerUrl);
      expect(urlField.controller?.text, 'http://192.168.254.1:8080');

      // Preset chips are removed.
      expect(find.text('Android Emulator'), findsNothing);
      expect(find.text('Localhost'), findsNothing);

      // On-demand library scan card is present.
      expect(find.text('On-Demand Library Scan'), findsOneWidget);
      expect(find.text('Trigger Full Scan'), findsOneWidget);
      expect(find.byIcon(Icons.radar_rounded), findsOneWidget);
    },
  );
}
