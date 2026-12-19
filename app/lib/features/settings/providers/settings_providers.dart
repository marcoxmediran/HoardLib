import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hoardlib/core/constants/app_constants.dart';
import 'package:hoardlib/core/network/api_client.dart';
import 'package:hoardlib/core/storage/storage_service.dart';

/// Manages the persisted HoardLib server base URL.
class ServerUrlNotifier extends Notifier<String> {
  @override
  String build() =>
      ref.watch(storageServiceProvider).getString(AppConstants.keyServerUrl) ??
      AppConstants.defaultServerUrl;

  /// Persists [newUrl] and updates state.
  Future<void> setUrl(String newUrl) async {
    final cleanUrl = newUrl.trim();
    await ref
        .read(storageServiceProvider)
        .setString(AppConstants.keyServerUrl, cleanUrl);
    if (!ref.mounted) return;
    state = cleanUrl;
  }
}

/// Provider for the active server base URL.
final serverUrlProvider = NotifierProvider<ServerUrlNotifier, String>(
  ServerUrlNotifier.new,
);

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
class ThemeModeNotifier extends Notifier<ThemeMode> {
  @override
  ThemeMode build() => _parseThemeMode(
    ref.watch(storageServiceProvider).getString(AppConstants.keyThemeMode),
  );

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
    await ref
        .read(storageServiceProvider)
        .setString(AppConstants.keyThemeMode, serialized);
    if (!ref.mounted) return;
    state = mode;
  }
}

/// Provider for the active [ThemeMode].
final themeModeProvider = NotifierProvider<ThemeModeNotifier, ThemeMode>(
  ThemeModeNotifier.new,
);
