import 'package:flutter_test/flutter_test.dart';
import 'package:hoardlib/core/constants/app_constants.dart';
import 'package:hoardlib/core/storage/storage_service.dart';
import 'package:hoardlib/features/library/services/pending_listened_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  Future<StorageService> createStorage([
    Map<String, Object> initialValues = const {},
  ]) async {
    SharedPreferences.setMockInitialValues(initialValues);
    final prefs = await SharedPreferences.getInstance();
    return StorageService(prefs);
  }

  group('PendingListenedStore', () {
    test('returns empty map when nothing is stored', () async {
      final storage = await createStorage();
      final store = PendingListenedStore(storage);

      expect(store.load(), isEmpty);
    });

    test('returns empty map on malformed or non-map JSON', () async {
      final malformedStorage = await createStorage({
        AppConstants.keyPendingListenedChanges: '{not valid json',
      });
      expect(PendingListenedStore(malformedStorage).load(), isEmpty);

      final listStorage = await createStorage({
        AppConstants.keyPendingListenedChanges: '[1, 2, 3]',
      });
      expect(PendingListenedStore(listStorage).load(), isEmpty);
    });

    test('round-trips valid entries accurately', () async {
      final storage = await createStorage();
      final store = PendingListenedStore(storage);

      await store.save({1: true, 42: false});

      expect(store.load(), {1: true, 42: false});
    });

    test('skips invalid keys and non-bool values', () async {
      final storage = await createStorage({
        AppConstants.keyPendingListenedChanges:
            '{"1": true, "bad": false, "2": "yes", "3": false}',
      });
      final store = PendingListenedStore(storage);

      expect(store.load(), {1: true, 3: false});
    });
  });
}
