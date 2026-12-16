import 'package:flutter/material.dart';

/// Story card color palette pairing an album-art backdrop gradient with a light floating card.
class const StoryPalette({
  required final Color gradientTop,
  required final Color gradientMiddle,
  required final Color gradientBottom,
  required final Color ambientGlow,
  required final Color cardSurface,
  required final Color cardBorder,
  required final Color onCardPrimary,
  required final Color onCardSecondary,
  required final Color onCardMuted,
}) {
  /// Neutral charcoal backdrop with a crisp light card used when artwork is missing or grayscale.
  static const StoryPalette fallback = StoryPalette(
    gradientTop: Color(0xFF28282A),
    gradientMiddle: Color(0xFF1E1E20),
    gradientBottom: Color(0xFF141416),
    ambientGlow: Color(0x18FFFFFF),
    cardSurface: Color(0xFFFDFDFD),
    cardBorder: Color(0x14000000),
    onCardPrimary: Color(0xFF141416),
    onCardSecondary: Color(0xFF5E5E66),
    onCardMuted: Color(0xFF8A8A92),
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
          onCardPrimary == other.onCardPrimary &&
          onCardSecondary == other.onCardSecondary &&
          onCardMuted == other.onCardMuted;

  @override
  int get hashCode => Object.hash(
    gradientTop,
    gradientMiddle,
    gradientBottom,
    ambientGlow,
    cardSurface,
    cardBorder,
    onCardPrimary,
    onCardSecondary,
    onCardMuted,
  );
}
