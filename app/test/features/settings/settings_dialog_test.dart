import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoardlib/core/constants/app_constants.dart';
import 'package:hoardlib/core/storage/storage_service.dart';
import 'package:hoardlib/features/downloads/providers/downloads_providers.dart';
import 'package:hoardlib/features/settings/presentation/widgets/settings_dialog.dart';
import 'package:hoardlib/features/stats/models/play_event.dart';
import 'package:hoardlib/features/stats/providers/stats_providers.dart';
import 'package:hoardlib/features/stats/services/listening_history_backup_service.dart';
import 'package:hoardlib/features/stats/services/listening_history_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _InMemoryListeningHistoryStore extends ListeningHistoryStore {
  _InMemoryListeningHistoryStore([List<PlayEvent>? initial])
    : events = List<PlayEvent>.of(initial ?? const []);

  List<PlayEvent> events;

  @override
  Future<List<PlayEvent>> loadAll() async {
    final sorted = List<PlayEvent>.of(events)
      ..sort((a, b) => a.playedAtMs.compareTo(b.playedAtMs));
    return sorted;
  }

  @override
  Future<void> append(PlayEvent event) async {
    events.add(event);
  }

  @override
  Future<void> replaceAll(List<PlayEvent> next) async {
    events = List<PlayEvent>.of(next)
      ..sort((a, b) => a.playedAtMs.compareTo(b.playedAtMs));
  }

  @override
  Future<void> clear() async {
    events.clear();
  }
}

class _FakeBackupService extends ListeningHistoryBackupService {
  _FakeBackupService({this.importContent});

  String? importContent;
  List<PlayEvent>? exportedEvents;

  @override
  Future<bool> exportHistory(List<PlayEvent> events, {DateTime? now}) async {
    exportedEvents = List<PlayEvent>.of(events);
    return true;
  }

  @override
  Future<String?> pickImportFileContent() async => importContent;
}

Future<void> _scrollToListeningHistory(WidgetTester tester) async {
  final verticalScrollable = find.byWidgetPredicate(
    (widget) =>
        widget is Scrollable && widget.axisDirection == AxisDirection.down,
  );
  await tester.scrollUntilVisible(
    find.text('Export'),
    200,
    scrollable: verticalScrollable,
  );
  await tester.pumpAndSettle();
}

void main() {
  const existingEvent = PlayEvent(
    playedAtMs: 1000,
    trackId: 1,
    trackTitle: 'Track One',
    albumId: 10,
    albumTitle: 'Album One',
    artistId: 1,
    artistName: 'Artist One',
    listenedMs: 30000,
  );
  const incomingNewEvent = PlayEvent(
    playedAtMs: 2000,
    trackId: 2,
    trackTitle: 'Track Two',
    albumId: 10,
    albumTitle: 'Album One',
    artistId: 1,
    artistName: 'Artist One',
    listenedMs: 45000,
  );

  testWidgets(
    'SettingsDialog defaults to 192.168.254.1:8080 and hides preset chips',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final storageService = StorageService(prefs);
      final store = _InMemoryListeningHistoryStore();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            storageServiceProvider.overrideWithValue(storageService),
            storageUsageProvider.overrideWith((ref) => Future.value(0)),
            listeningHistoryStoreProvider.overrideWithValue(store),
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

  testWidgets(
    'Export is disabled when history is empty and exports plays when present',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final storageService = StorageService(prefs);
      final store = _InMemoryListeningHistoryStore();
      final backupService = _FakeBackupService();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            storageServiceProvider.overrideWithValue(storageService),
            storageUsageProvider.overrideWith((ref) => Future.value(0)),
            listeningHistoryStoreProvider.overrideWithValue(store),
            listeningHistoryBackupServiceProvider.overrideWithValue(
              backupService,
            ),
          ],
          child: const MaterialApp(home: Scaffold(body: SettingsDialog())),
        ),
      );
      await tester.pumpAndSettle();
      await _scrollToListeningHistory(tester);

      final emptyExportButton = tester.widget<OutlinedButton>(
        find.widgetWithText(OutlinedButton, 'Export'),
      );
      expect(emptyExportButton.onPressed, isNull);

      store.events = [existingEvent];
      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey('with_history'),
          overrides: [
            storageServiceProvider.overrideWithValue(storageService),
            storageUsageProvider.overrideWith((ref) => Future.value(0)),
            listeningHistoryStoreProvider.overrideWithValue(store),
            listeningHistoryBackupServiceProvider.overrideWithValue(
              backupService,
            ),
          ],
          child: const MaterialApp(home: Scaffold(body: SettingsDialog())),
        ),
      );
      await tester.pumpAndSettle();
      await _scrollToListeningHistory(tester);

      await tester.tap(find.text('Export'));
      await tester.pumpAndSettle();

      expect(backupService.exportedEvents, [existingEvent]);
      expect(find.text('Exported 1 play'), findsOneWidget);
    },
  );

  testWidgets('Import supports Merge and Replace and handles invalid files', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final storageService = StorageService(prefs);
    final store = _InMemoryListeningHistoryStore([existingEvent]);

    final backupService = _FakeBackupService(
      importContent: ListeningHistoryStore.encodeJsonl([
        existingEvent,
        incomingNewEvent,
      ]),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          storageServiceProvider.overrideWithValue(storageService),
          storageUsageProvider.overrideWith((ref) => Future.value(0)),
          listeningHistoryStoreProvider.overrideWithValue(store),
          listeningHistoryBackupServiceProvider.overrideWithValue(
            backupService,
          ),
        ],
        child: const MaterialApp(home: Scaffold(body: SettingsDialog())),
      ),
    );
    await tester.pumpAndSettle();
    await _scrollToListeningHistory(tester);

    // Merge adds only the new event and skips the duplicate.
    await tester.tap(find.text('Import'));
    await tester.pumpAndSettle();
    expect(find.text('Import Listening History'), findsOneWidget);
    await tester.tap(find.text('Merge'));
    await tester.pumpAndSettle();

    expect(
      find.text('Imported 1 new play (1 duplicate skipped)'),
      findsOneWidget,
    );
    expect(find.text('2 recorded plays'), findsOneWidget);
    expect(await store.loadAll(), [existingEvent, incomingNewEvent]);

    // Replace overwrites existing history.
    ScaffoldMessenger.of(tester.element(find.byType(SettingsDialog)))
        .clearSnackBars();
    await tester.pumpAndSettle();
    backupService.importContent = ListeningHistoryStore.encodeJsonl([
      incomingNewEvent,
    ]);
    await tester.tap(find.text('Import'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Replace'));
    await tester.pumpAndSettle();

    expect(find.text('Replaced listening history with 1 play'), findsOneWidget);
    expect(find.text('1 recorded play'), findsOneWidget);
    expect(await store.loadAll(), [incomingNewEvent]);

    // Invalid content shows an error SnackBar without altering stored history.
    ScaffoldMessenger.of(tester.element(find.byType(SettingsDialog)))
        .clearSnackBars();
    await tester.pumpAndSettle();
    backupService.importContent = 'not valid jsonl at all';
    await tester.tap(find.text('Import'));
    await tester.pumpAndSettle();

    expect(
      find.text(
        'No valid listening history entries found in the selected file.',
      ),
      findsOneWidget,
    );
    expect(await store.loadAll(), [incomingNewEvent]);
  });
}
