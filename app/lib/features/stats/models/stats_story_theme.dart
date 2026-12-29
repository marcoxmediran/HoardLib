import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:hoardlib/core/story/story_palette.dart';

/// Visual layout modes available for the 9:16 Recap story card.
enum StatsStoryLayout {
  editorialAlbums,
  editorial,
  detailed;

  /// Human-readable label shown in the share sheet layout toggle.
  String get label => switch (this) {
    StatsStoryLayout.editorialAlbums => 'Style A',
    StatsStoryLayout.editorial => 'Style B',
    StatsStoryLayout.detailed => 'Style C',
  };
}

/// Atmospheric light-aurora or dark-gradient theme preset for the 9:16 Recap story card.
class const StatsStoryTheme({
  required final String id,
  required final String label,
  required final Brightness brightness,
  required final Color backgroundColor,
  required final Color glowTopLeft,
  required final Color glowTopRight,
  required final Color glowBottom,
  required final Color cardSurface,
  required final Color cardBorder,
  required final Color accentColor,
  required final Color accentContainer,
  required final Color onBackgroundPrimary,
  required final Color onBackgroundSecondary,
  required final Color onBackgroundMuted,
  required final List<Color> swatchColors,
  final bool isDynamic = false,
}) {
  /// Builds a dynamic dark atmospheric theme derived from the top album's [StoryPalette].
  factory StatsStoryTheme.fromStoryPalette(StoryPalette palette) {
    final topRight =
        Color.lerp(
          palette.gradientMiddle,
          palette.ambientGlow.withValues(alpha: 1.0),
          0.45,
        ) ??
        palette.gradientMiddle;

    return StatsStoryTheme(
      id: 'artwork',
      label: 'Artwork',
      brightness: Brightness.dark,
      backgroundColor: palette.gradientBottom,
      glowTopLeft: palette.gradientTop,
      glowTopRight: topRight,
      glowBottom: palette.gradientMiddle,
      cardSurface: const Color(0x1EFFFFFF),
      cardBorder: const Color(0x24FFFFFF),
      accentColor: Colors.white,
      accentContainer: const Color(0x22FFFFFF),
      onBackgroundPrimary: Colors.white,
      onBackgroundSecondary: const Color(0xD9FFFFFF),
      onBackgroundMuted: const Color(0x94FFFFFF),
      swatchColors: [
        palette.gradientTop,
        palette.gradientMiddle,
        palette.gradientBottom,
      ],
      isDynamic: true,
    );
  }

  /// Curated Apple Music Replay–inspired presets offered in the story preview sheet.
  static const List<StatsStoryTheme> presets = [
    StatsStoryTheme(
      id: 'aurora',
      label: 'Aurora',
      brightness: Brightness.light,
      backgroundColor: Color(0xFFFFFFFF),
      glowTopLeft: Color(0xFF4BE3E3),
      glowTopRight: Color(0xFF8B6EFF),
      glowBottom: Color(0xFFFFA8C5),
      cardSurface: Color(0xCCFFFFFF),
      cardBorder: Color(0x16000000),
      accentColor: Color(0xFF6B4EFF),
      accentContainer: Color(0x186B4EFF),
      onBackgroundPrimary: Color(0xFF111114),
      onBackgroundSecondary: Color(0xBD111114),
      onBackgroundMuted: Color(0x88111114),
      swatchColors: [Color(0xFF4BE3E3), Color(0xFF8B6EFF), Color(0xFFFF6B9E)],
    ),
    StatsStoryTheme(
      id: 'midnight',
      label: 'Midnight',
      brightness: Brightness.dark,
      backgroundColor: Color(0xFF0E1118),
      glowTopLeft: Color(0xFF3354A6),
      glowTopRight: Color(0xFF6B46C1),
      glowBottom: Color(0xFF1B3B6F),
      cardSurface: Color(0x1AFFFFFF),
      cardBorder: Color(0x24FFFFFF),
      accentColor: Color(0xFF88B8FF),
      accentContainer: Color(0x2488B8FF),
      onBackgroundPrimary: Color(0xFFFFFFFF),
      onBackgroundSecondary: Color(0xD6FFFFFF),
      onBackgroundMuted: Color(0x94FFFFFF),
      swatchColors: [Color(0xFF3354A6), Color(0xFF6B46C1), Color(0xFF141824)],
    ),
    StatsStoryTheme(
      id: 'sunset',
      label: 'Sunset',
      brightness: Brightness.light,
      backgroundColor: Color(0xFFFFFDFB),
      glowTopLeft: Color(0xFFFF9A76),
      glowTopRight: Color(0xFFF45B84),
      glowBottom: Color(0xFFFFD166),
      cardSurface: Color(0xCCFFFFFF),
      cardBorder: Color(0x16000000),
      accentColor: Color(0xFFE03E62),
      accentContainer: Color(0x1AE03E62),
      onBackgroundPrimary: Color(0xFF161214),
      onBackgroundSecondary: Color(0xBD161214),
      onBackgroundMuted: Color(0x88161214),
      swatchColors: [Color(0xFFFF9A76), Color(0xFFF45B84), Color(0xFFFFD166)],
    ),
    StatsStoryTheme(
      id: 'obsidian',
      label: 'Obsidian',
      brightness: Brightness.dark,
      backgroundColor: Color(0xFF0B0F0F),
      glowTopLeft: Color(0xFF136F63),
      glowTopRight: Color(0xFF1D4E89),
      glowBottom: Color(0xFF183A37),
      cardSurface: Color(0x1AFFFFFF),
      cardBorder: Color(0x24FFFFFF),
      accentColor: Color(0xFF5EEAD4),
      accentContainer: Color(0x245EEAD4),
      onBackgroundPrimary: Color(0xFFFFFFFF),
      onBackgroundSecondary: Color(0xD6FFFFFF),
      onBackgroundMuted: Color(0x94FFFFFF),
      swatchColors: [Color(0xFF136F63), Color(0xFF1D4E89), Color(0xFF0E1414)],
    ),
    StatsStoryTheme(
      id: 'mint',
      label: 'Mint',
      brightness: Brightness.light,
      backgroundColor: Color(0xFFFCFFFE),
      glowTopLeft: Color(0xFF5EEAD4),
      glowTopRight: Color(0xFF60A5FA),
      glowBottom: Color(0xFFA78BFA),
      cardSurface: Color(0xCCFFFFFF),
      cardBorder: Color(0x16000000),
      accentColor: Color(0xFF0D9488),
      accentContainer: Color(0x1A0D9488),
      onBackgroundPrimary: Color(0xFF101616),
      onBackgroundSecondary: Color(0xBD101616),
      onBackgroundMuted: Color(0x88101616),
      swatchColors: [Color(0xFF5EEAD4), Color(0xFF60A5FA), Color(0xFFA78BFA)],
    ),
  ];

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is StatsStoryTheme &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          label == other.label &&
          brightness == other.brightness &&
          backgroundColor == other.backgroundColor &&
          glowTopLeft == other.glowTopLeft &&
          glowTopRight == other.glowTopRight &&
          glowBottom == other.glowBottom &&
          cardSurface == other.cardSurface &&
          cardBorder == other.cardBorder &&
          accentColor == other.accentColor &&
          accentContainer == other.accentContainer &&
          onBackgroundPrimary == other.onBackgroundPrimary &&
          onBackgroundSecondary == other.onBackgroundSecondary &&
          onBackgroundMuted == other.onBackgroundMuted &&
          isDynamic == other.isDynamic &&
          listEquals(swatchColors, other.swatchColors);

  @override
  int get hashCode => Object.hash(
    id,
    label,
    brightness,
    backgroundColor,
    glowTopLeft,
    glowTopRight,
    glowBottom,
    cardSurface,
    cardBorder,
    accentColor,
    accentContainer,
    onBackgroundPrimary,
    onBackgroundSecondary,
    onBackgroundMuted,
    isDynamic,
    Object.hashAll(swatchColors),
  );
}
