import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hoardlib/core/constants/app_constants.dart';
import 'package:hoardlib/core/network/api_client.dart';
import 'package:hoardlib/core/storage/storage_service.dart';

/// Manages the persisted HoardLib server base URL.
class ServerUrlNotifier extends StateNotifier<String> {
  ServerUrlNotifier(this._storageService)
    : super(
        _storageService.getString(AppConstants.keyServerUrl) ??
            AppConstants.defaultAndroidEmulatorUrl,
      );

  final StorageService _storageService;

  /// Persists [newUrl] and updates state.
  Future<void> setUrl(String newUrl) async {
    final cleanUrl = newUrl.trim();
    await _storageService.setString(AppConstants.keyServerUrl, cleanUrl);
    state = cleanUrl;
  }
}

/// Provider for the active server base URL.
final serverUrlProvider = StateNotifierProvider<ServerUrlNotifier, String>((
  ref,
) {
  final storage = ref.watch(storageServiceProvider);
  return ServerUrlNotifier(storage);
});

/// Provides [ApiClient], rebuilding automatically when [serverUrlProvider] changes.
final apiClientProvider = Provider<ApiClient>((ref) {
  final url = ref.watch(serverUrlProvider);
  return ApiClient(baseUrl: url);
});

/// Checks whether the configured HoardLib server is reachable.
final serverStatusProvider = FutureProvider.autoDispose<bool>((ref) async {
  final apiClient = ref.watch(apiClientProvider);
  return apiClient.checkConnection();
});

/// Manages the persisted application [ThemeMode].
class ThemeModeNotifier extends StateNotifier<ThemeMode> {
  ThemeModeNotifier(this._storageService)
    : super(
        _parseThemeMode(_storageService.getString(AppConstants.keyThemeMode)),
      );

  final StorageService _storageService;

  static ThemeMode _parseThemeMode(String? raw) => switch (raw) {
    'light' => ThemeMode.light,
    'dark' => ThemeMode.dark,
    _ => ThemeMode.system,
  };

  /// Persists [mode] and updates state.
  Future<void> setMode(ThemeMode mode) async {
    final serialized = switch (mode) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
    };
    await _storageService.setString(AppConstants.keyThemeMode, serialized);
    state = mode;
  }
}

/// Provider for the active [ThemeMode].
final themeModeProvider = StateNotifierProvider<ThemeModeNotifier, ThemeMode>((
  ref,
) {
  final storage = ref.watch(storageServiceProvider);
  return ThemeModeNotifier(storage);
});
