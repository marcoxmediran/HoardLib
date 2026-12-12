import 'package:flutter/material.dart';

class AppTheme {
  static const Color lightAccentColor = Color(0xFF1A1A1A);
  static const Color darkAccentColor = Color(0xFFF2F2F2);

  static ThemeData lightTheme() {
    const colorScheme = ColorScheme(
      brightness: Brightness.light,
      primary: lightAccentColor,
      onPrimary: Colors.white,
      primaryContainer: Color(0xFFE4E4E4),
      onPrimaryContainer: Color(0xFF141414),
      secondary: Color(0xFF424242),
      onSecondary: Colors.white,
      secondaryContainer: Color(0xFFE6E6E6),
      onSecondaryContainer: Color(0xFF1A1A1A),
      tertiary: Color(0xFF616161),
      onTertiary: Colors.white,
      tertiaryContainer: Color(0xFFEEEEEE),
      onTertiaryContainer: Color(0xFF1A1A1A),
      error: Color(0xFFB3261E),
      onError: Colors.white,
      errorContainer: Color(0xFFF9DEDC),
      onErrorContainer: Color(0xFF410E0B),
      surface: Color(0xFFFAFAFA),
      onSurface: Color(0xFF121212),
      onSurfaceVariant: Color(0xFF616161),
      outline: Color(0xFFBDBDBD),
      outlineVariant: Color(0xFFE0E0E0),
      shadow: Colors.black,
      scrim: Colors.black,
      inverseSurface: Color(0xFF212121),
      onInverseSurface: Color(0xFFF5F5F5),
      inversePrimary: darkAccentColor,
      surfaceContainerLowest: Colors.white,
      surfaceContainerLow: Color(0xFFF5F5F5),
      surfaceContainer: Color(0xFFEEEEEE),
      surfaceContainerHigh: Color(0xFFE6E6E6),
      surfaceContainerHighest: Color(0xFFDDDDDD),
    );

    return _buildTheme(
      colorScheme: colorScheme,
      scaffoldBackgroundColor: colorScheme.surface,
      appBarBackgroundColor: colorScheme.surface,
      appBarForegroundColor: colorScheme.onSurface,
      cardBorderColor: colorScheme.outlineVariant.withValues(alpha: 0.7),
      inactiveTrackColor: colorScheme.surfaceContainerHighest,
    );
  }

  static ThemeData darkTheme() {
    const colorScheme = ColorScheme(
      brightness: Brightness.dark,
      primary: darkAccentColor,
      onPrimary: Color(0xFF121212),
      primaryContainer: Color(0xFF2E2E2E),
      onPrimaryContainer: Color(0xFFF5F5F5),
      secondary: Color(0xFFBDBDBD),
      onSecondary: Color(0xFF121212),
      secondaryContainer: Color(0xFF2C2C2C),
      onSecondaryContainer: Color(0xFFEEEEEE),
      tertiary: Color(0xFF9E9E9E),
      onTertiary: Color(0xFF121212),
      tertiaryContainer: Color(0xFF262626),
      onTertiaryContainer: Color(0xFFE0E0E0),
      error: Color(0xFFF2B8B5),
      onError: Color(0xFF601410),
      errorContainer: Color(0xFF8C1D18),
      onErrorContainer: Color(0xFFF9DEDC),
      surface: Color(0xFF121212),
      onSurface: Color(0xFFF5F5F5),
      onSurfaceVariant: Color(0xFFA8A8A8),
      outline: Color(0xFF4A4A4A),
      outlineVariant: Color(0xFF2C2C2C),
      shadow: Colors.black,
      scrim: Colors.black,
      inverseSurface: Color(0xFFF5F5F5),
      onInverseSurface: Color(0xFF121212),
      inversePrimary: lightAccentColor,
      surfaceContainerLowest: Color(0xFF0E0E0E),
      surfaceContainerLow: Color(0xFF181818),
      surfaceContainer: Color(0xFF1E1E1E),
      surfaceContainerHigh: Color(0xFF262626),
      surfaceContainerHighest: Color(0xFF303030),
    );

    return _buildTheme(
      colorScheme: colorScheme,
      scaffoldBackgroundColor: const Color(0xFF121212),
      appBarBackgroundColor: const Color(0xFF121212),
      cardColor: const Color(0xFF1E1E1E),
      cardBorderColor: Colors.white.withValues(alpha: 0.08),
      navigationBarBackgroundColor: const Color(0xFF181818),
      inactiveTrackColor: Colors.white.withValues(alpha: 0.15),
    );
  }

  static ThemeData _buildTheme({
    required ColorScheme colorScheme,
    required Color scaffoldBackgroundColor,
    required Color appBarBackgroundColor,
    Color? appBarForegroundColor,
    Color? cardColor,
    required Color cardBorderColor,
    Color? navigationBarBackgroundColor,
    required Color inactiveTrackColor,
  }) {
    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: scaffoldBackgroundColor,
      appBarTheme: AppBarTheme(
        centerTitle: false,
        backgroundColor: appBarBackgroundColor,
        foregroundColor: appBarForegroundColor,
        elevation: 0,
        scrolledUnderElevation: 1,
      ),
      cardTheme: CardThemeData(
        color: cardColor,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: cardBorderColor),
        ),
        clipBehavior: Clip.antiAlias,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: navigationBarBackgroundColor,
        elevation: 2,
        height: 68,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        indicatorColor: colorScheme.secondaryContainer,
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: colorScheme.primary,
        inactiveTrackColor: inactiveTrackColor,
        thumbColor: colorScheme.primary,
        trackHeight: 4,
        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
        overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
      ),
      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
      // Prevent nested routes' PredictiveBackGestureDetector from popping
      // behind MainShellScreen's slide-up PlayerScreen overlay.
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {TargetPlatform.android: ZoomPageTransitionsBuilder()},
      ),
    );
  }
}
