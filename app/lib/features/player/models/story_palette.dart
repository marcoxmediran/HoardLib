import 'package:flutter/material.dart';

/// Atmospheric dark color palette extracted from album cover art for story cards.
class const StoryPalette({
  required final Color gradientTop,
  required final Color gradientMiddle,
  required final Color gradientBottom,
  required final Color ambientGlow,
  required final Color cardSurface,
  required final Color cardBorder,
  required final Color onBackgroundPrimary,
  required final Color onBackgroundSecondary,
  required final Color onBackgroundMuted,
}) {
  /// Neutral dark charcoal palette used for missing or monochrome artwork.
  static const StoryPalette fallback = StoryPalette(
    gradientTop: Color(0xFF2C2C2E),
    gradientMiddle: Color(0xFF18181A),
    gradientBottom: Color(0xFF0C0C0E),
    ambientGlow: Color(0x18FFFFFF),
    cardSurface: Color(0x94101012),
    cardBorder: Color(0x1FFFFFFF),
    onBackgroundPrimary: Colors.white,
    onBackgroundSecondary: Color(0xD1FFFFFF),
    onBackgroundMuted: Color(0x99FFFFFF),
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is StoryPalette &&
          runtimeType == other.runtimeType &&
          gradientTop == other.gradientTop &&
          gradientMiddle == other.gradientMiddle &&
          gradientBottom == other.gradientBottom &&
          ambientGlow == other.ambientGlow &&
          cardSurface == other.cardSurface &&
          cardBorder == other.cardBorder &&
          onBackgroundPrimary == other.onBackgroundPrimary &&
          onBackgroundSecondary == other.onBackgroundSecondary &&
          onBackgroundMuted == other.onBackgroundMuted;

  @override
  int get hashCode => Object.hash(
    gradientTop,
    gradientMiddle,
    gradientBottom,
    ambientGlow,
    cardSurface,
    cardBorder,
    onBackgroundPrimary,
    onBackgroundSecondary,
    onBackgroundMuted,
  );
}
