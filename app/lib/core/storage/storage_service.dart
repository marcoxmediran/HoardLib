import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Provider for the initialized [StorageService] instance.
///
/// Must be overridden in [ProviderScope] at app startup.
final storageServiceProvider = Provider<StorageService>((ref) {
  throw UnimplementedError('storageServiceProvider must be initialized');
});

/// Lightweight key-value storage wrapper backed by [SharedPreferences].
class StorageService(final SharedPreferences _prefs) {
  /// Initializes [StorageService] by obtaining the [SharedPreferences] instance.
  static Future<StorageService> init() async {
    final prefs = await SharedPreferences.getInstance();
    return StorageService(prefs);
  }

  /// Reads a string value for [key], or `null` if not set.
  String? getString(String key) => _prefs.getString(key);

  /// Persists a string [value] under [key].
  Future<bool> setString(String key, String value) =>
      _prefs.setString(key, value);

  /// Reads a boolean value for [key], or `null` if not set.
  bool? getBool(String key) => _prefs.getBool(key);

  /// Persists a boolean [value] under [key].
  Future<bool> setBool(String key, bool value) => _prefs.setBool(key, value);

  /// Removes the entry stored under [key].
  Future<bool> remove(String key) => _prefs.remove(key);
}
