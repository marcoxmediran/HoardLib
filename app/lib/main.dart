import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hoardlib/core/storage/storage_service.dart';
import 'package:hoardlib/core/theme/app_theme.dart';
import 'package:hoardlib/features/settings/providers/settings_providers.dart';
import 'package:hoardlib/features/shell/presentation/main_shell_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final storageService = await StorageService.init();

  runApp(
    ProviderScope(
      retry: (retryCount, error) => null,
      overrides: [storageServiceProvider.overrideWithValue(storageService)],
      child: const HoardLibApp(),
    ),
  );
}

/// Root widget for the HoardLib application.
class HoardLibApp extends ConsumerWidget {
  const HoardLibApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);

    return MaterialApp(
      title: 'HoardLib',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme(),
      darkTheme: AppTheme.darkTheme(),
      themeMode: themeMode,
      home: const MainShellScreen(),
    );
  }
}
