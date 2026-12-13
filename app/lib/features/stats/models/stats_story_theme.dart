import 'package:flutter/material.dart';

/// Solid-color light-theme preset for the 9:16 stats story card.
class const StatsStoryTheme({
  required final String id,
  required final String label,
  required final Color backgroundColor,
  final Color cardSurface = Colors.white,
  final Color cardBorder = const Color(0x14000000),
  required final Color accentColor,
  required final Color accentContainer,
  final Color onBackgroundPrimary = const Color(0xFF141416),
  final Color onBackgroundSecondary = const Color(0xB8141416),
  final Color onBackgroundMuted = const Color(0x85141416),
}) {
  /// Curated solid light-theme presets offered in the story preview sheet.
  static const List<StatsStoryTheme> presets = [
    StatsStoryTheme(
      id: 'paper',
      label: 'Paper',
      backgroundColor: Color(0xFFF4F3EF),
      accentColor: Color(0xFF1A1A1D),
      accentContainer: Color(0x14000000),
    ),
    StatsStoryTheme(
      id: 'blush',
      label: 'Blush',
      backgroundColor: Color(0xFFFBEAE8),
      accentColor: Color(0xFFD62849),
      accentContainer: Color(0x1AD62849),
    ),
    StatsStoryTheme(
      id: 'sky',
      label: 'Sky',
      backgroundColor: Color(0xFFEAF2FC),
      accentColor: Color(0xFF2563EB),
      accentContainer: Color(0x1A2563EB),
    ),
    StatsStoryTheme(
      id: 'sage',
      label: 'Sage',
      backgroundColor: Color(0xFFEAF4EE),
      accentColor: Color(0xFF15803D),
      accentContainer: Color(0x1A15803D),
    ),
    StatsStoryTheme(
      id: 'lavender',
      label: 'Lavender',
      backgroundColor: Color(0xFFF1EDFC),
      accentColor: Color(0xFF6D28D9),
      accentContainer: Color(0x1A6D28D9),
    ),
    StatsStoryTheme(
      id: 'sand',
      label: 'Sand',
      backgroundColor: Color(0xFFFBF3E0),
      accentColor: Color(0xFFB45309),
      accentContainer: Color(0x1AB45309),
    ),
    StatsStoryTheme(
      id: 'pure',
      label: 'Pure',
      backgroundColor: Color(0xFFFFFFFF),
      cardSurface: Color(0xFFF6F6F8),
      accentColor: Color(0xFF18181B),
      accentContainer: Color(0x12000000),
    ),
  ];

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is StatsStoryTheme &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          label == other.label &&
          backgroundColor == other.backgroundColor &&
          cardSurface == other.cardSurface &&
          cardBorder == other.cardBorder &&
          accentColor == other.accentColor &&
          accentContainer == other.accentContainer &&
          onBackgroundPrimary == other.onBackgroundPrimary &&
          onBackgroundSecondary == other.onBackgroundSecondary &&
          onBackgroundMuted == other.onBackgroundMuted;

  @override
  int get hashCode => Object.hash(
    id,
    label,
    backgroundColor,
    cardSurface,
    cardBorder,
    accentColor,
    accentContainer,
    onBackgroundPrimary,
    onBackgroundSecondary,
    onBackgroundMuted,
  );
}
