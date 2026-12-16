import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoardlib/core/story/story_color_extractor.dart';
import 'package:hoardlib/core/story/story_palette.dart';

Uint8List _rgbaBuffer(List<(int r, int g, int b, int a, int count)> segments) {
  final bytes = BytesBuilder(copy: false);
  for (final (r, g, b, a, count) in segments) {
    for (var i = 0; i < count; i++) {
      bytes.add([r, g, b, a]);
    }
  }
  return bytes.toBytes();
}

void main() {
  const extractor = StoryColorExtractor();

  group('StoryColorExtractor', () {
    test('returns fallback for empty or short byte buffers', () {
      expect(
        extractor.extractFromRgbaBytes(Uint8List(0)),
        StoryPalette.fallback,
      );
      expect(
        extractor.extractFromRgbaBytes(Uint8List.fromList([255, 0, 0])),
        StoryPalette.fallback,
      );
    });

    test('returns fallback for fully transparent or grayscale images', () {
      final transparent = _rgbaBuffer([(220, 40, 40, 0, 64)]);
      final grayscale = _rgbaBuffer([
        (240, 240, 240, 255, 32),
        (120, 120, 120, 255, 32),
        (20, 20, 20, 255, 32),
      ]);

      expect(
        extractor.extractFromRgbaBytes(transparent),
        StoryPalette.fallback,
      );
      expect(extractor.extractFromRgbaBytes(grayscale), StoryPalette.fallback);
    });

    test('extracts matching hue and clamps dark luminance for vivid cover', () {
      final vividTeal = _rgbaBuffer([(0, 188, 212, 255, 256)]);
      final palette = extractor.extractFromRgbaBytes(vividTeal);

      expect(palette, isNot(StoryPalette.fallback));

      final topHsl = HSLColor.fromColor(palette.gradientTop);
      final bottomHsl = HSLColor.fromColor(palette.gradientBottom);

      // Cyan/teal sits near 187° hue.
      expect((topHsl.hue - 187.0).abs(), lessThan(10.0));
      expect(topHsl.lightness, inInclusiveRange(0.24, 0.32));
      expect(bottomHsl.lightness, inInclusiveRange(0.12, 0.16));

      // All background stops must stay dark enough for backdrop contrast,
      // while the floating card remains light with dark ink.
      expect(palette.gradientTop.computeLuminance(), lessThan(0.16));
      expect(palette.gradientMiddle.computeLuminance(), lessThan(0.10));
      expect(palette.gradientBottom.computeLuminance(), lessThan(0.06));
      expect(palette.cardSurface.computeLuminance(), greaterThan(0.85));
      expect(palette.onCardPrimary.computeLuminance(), lessThan(0.05));
    });

    test(
      'keeps gradient cohesive in single primary hue even on two-tone covers',
      () {
        final twoTone = _rgbaBuffer([
          (140, 40, 220, 255, 160), // Purple primary (~273°)
          (240, 120, 30, 255, 96), // Warm orange secondary (~26°)
        ]);
        final palette = extractor.extractFromRgbaBytes(twoTone);

        final topHsl = HSLColor.fromColor(palette.gradientTop);
        final midHsl = HSLColor.fromColor(palette.gradientMiddle);
        final bottomHsl = HSLColor.fromColor(palette.gradientBottom);

        double angularDiff(double a, double b) {
          final diff = (a - b).abs();
          return diff > 180 ? 360 - diff : diff;
        }

        expect(angularDiff(topHsl.hue, midHsl.hue), lessThan(5.0));
        expect(angularDiff(topHsl.hue, bottomHsl.hue), lessThan(5.0));
        expect(topHsl.lightness, greaterThan(midHsl.lightness));
        expect(midHsl.lightness, greaterThan(bottomHsl.lightness));
      },
    );

    test('prefers vibrant accent over dominant white or black border', () {
      final framedCover = _rgbaBuffer([
        (250, 250, 250, 255, 300), // White border
        (10, 10, 10, 255, 300), // Black background
        (220, 45, 70, 255, 120), // Crimson centerpiece (~351°)
      ]);
      final palette = extractor.extractFromRgbaBytes(framedCover);

      final topHsl = HSLColor.fromColor(palette.gradientTop);
      expect(topHsl.saturation, greaterThanOrEqualTo(0.32));
      expect(topHsl.hue > 330 || topHsl.hue < 20, isTrue);
    });
  });
}
