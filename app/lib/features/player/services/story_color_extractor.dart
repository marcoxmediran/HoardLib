import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:hoardlib/features/player/models/story_palette.dart';

class _ColorBucket {
  int count = 0;
  int sumR = 0;
  int sumG = 0;
  int sumB = 0;

  void add(int r, int g, int b) {
    count++;
    sumR += r;
    sumG += g;
    sumB += b;
  }

  Color meanColor() =>
      Color.fromARGB(255, sumR ~/ count, sumG ~/ count, sumB ~/ count);
}

class _ScoredSwatch {
  const _ScoredSwatch({
    required this.hsl,
    required this.populationFraction,
    required this.score,
  });

  final HSLColor hsl;
  final double populationFraction;
  final double score;
}

/// Extracts a dark, YouTube Music-style atmospheric [StoryPalette] from album art.
class StoryColorExtractor {
  const StoryColorExtractor();

  static const int _sampleSize = 64;
  static const int _minAlpha = 128;
  static const double _minChromaticSaturation = 0.12;
  static const double _minSecondaryHueDelta = 28.0;
  static const double _minSecondaryPopulation = 0.02;
  static const Duration _decodeTimeout = Duration(seconds: 5);

  /// Decodes a downsampled [provider] and extracts an atmospheric [StoryPalette].
  Future<StoryPalette> extractFromImageProvider(ImageProvider provider) async {
    final resized = ResizeImage(
      provider,
      width: _sampleSize,
      height: _sampleSize,
    );
    final stream = resized.resolve(ImageConfiguration.empty);
    final completer = Completer<ImageInfo?>();
    late final ImageStreamListener listener;

    listener = ImageStreamListener(
      (info, _) {
        if (!completer.isCompleted) {
          completer.complete(info);
        } else {
          info.dispose();
        }
      },
      onError: (_, _) {
        if (!completer.isCompleted) {
          completer.complete(null);
        }
      },
    );

    stream.addListener(listener);
    ImageInfo? imageInfo;
    try {
      imageInfo = await completer.future.timeout(
        _decodeTimeout,
        onTimeout: () => null,
      );
      if (imageInfo == null) return StoryPalette.fallback;

      final byteData = await imageInfo.image.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      );
      if (byteData == null) return StoryPalette.fallback;

      return extractFromRgbaBytes(byteData.buffer.asUint8List());
    } catch (_) {
      return StoryPalette.fallback;
    } finally {
      stream.removeListener(listener);
      imageInfo?.dispose();
    }
  }

  /// Extracts a [StoryPalette] from raw RGBA8888 pixel bytes.
  StoryPalette extractFromRgbaBytes(Uint8List rgbaBytes) {
    if (rgbaBytes.length < 4) return StoryPalette.fallback;

    final buckets = <int, _ColorBucket>{};
    var totalOpaquePixels = 0;

    final pixelByteLimit = rgbaBytes.length - (rgbaBytes.length % 4);
    for (var i = 0; i < pixelByteLimit; i += 4) {
      final a = rgbaBytes[i + 3];
      if (a < _minAlpha) continue;

      final r = rgbaBytes[i];
      final g = rgbaBytes[i + 1];
      final b = rgbaBytes[i + 2];
      final key = ((r >> 4) << 8) | ((g >> 4) << 4) | (b >> 4);
      final bucket = buckets.putIfAbsent(key, _ColorBucket.new);
      bucket.add(r, g, b);
      totalOpaquePixels++;
    }

    if (totalOpaquePixels == 0) return StoryPalette.fallback;

    final candidates = <_ScoredSwatch>[];
    for (final bucket in buckets.values) {
      final hsl = HSLColor.fromColor(bucket.meanColor());
      if (hsl.saturation < _minChromaticSaturation) continue;

      final populationFraction = bucket.count / totalOpaquePixels;
      final popWeight = math.sqrt(populationFraction);
      final chromaWeight = 0.25 + 1.75 * hsl.saturation;
      final lightnessWeight = (hsl.lightness < 0.08 || hsl.lightness > 0.92)
          ? 0.08
          : (1.0 - (hsl.lightness - 0.45).abs() * 1.1).clamp(0.15, 1.0);

      candidates.add(
        _ScoredSwatch(
          hsl: hsl,
          populationFraction: populationFraction,
          score: popWeight * chromaWeight * lightnessWeight,
        ),
      );
    }

    if (candidates.isEmpty) return StoryPalette.fallback;

    candidates.sort((a, b) => b.score.compareTo(a.score));
    final primary = candidates.first.hsl;

    var secondary = HSLColor.fromAHSL(
      1.0,
      (primary.hue + 18.0) % 360.0,
      primary.saturation,
      primary.lightness,
    );
    for (final candidate in candidates.skip(1)) {
      if (candidate.populationFraction < _minSecondaryPopulation) continue;
      if (_hueDelta(primary.hue, candidate.hsl.hue) >= _minSecondaryHueDelta) {
        secondary = candidate.hsl;
        break;
      }
    }

    final gradientTop = HSLColor.fromAHSL(
      1.0,
      primary.hue,
      primary.saturation.clamp(0.35, 0.65),
      (primary.lightness * 0.65).clamp(0.24, 0.36),
    ).toColor();

    final gradientMiddle = HSLColor.fromAHSL(
      1.0,
      primary.hue,
      (primary.saturation * 0.85).clamp(0.28, 0.54),
      (primary.lightness * 0.42).clamp(0.13, 0.20),
    ).toColor();

    final gradientBottom = HSLColor.fromAHSL(
      1.0,
      secondary.hue,
      (secondary.saturation * 0.78).clamp(0.22, 0.48),
      (secondary.lightness * 0.25).clamp(0.06, 0.11),
    ).toColor();

    final ambientGlow = HSLColor.fromAHSL(
      0.24,
      primary.hue,
      primary.saturation.clamp(0.45, 0.72),
      0.48,
    ).toColor();

    final cardSurface =
        (Color.lerp(gradientBottom, Colors.black, 0.35) ?? gradientBottom)
            .withValues(alpha: 0.58);

    return StoryPalette(
      gradientTop: gradientTop,
      gradientMiddle: gradientMiddle,
      gradientBottom: gradientBottom,
      ambientGlow: ambientGlow,
      cardSurface: cardSurface,
      cardBorder: Colors.white.withValues(alpha: 0.12),
      onBackgroundPrimary: Colors.white,
      onBackgroundSecondary: Colors.white.withValues(alpha: 0.82),
      onBackgroundMuted: Colors.white.withValues(alpha: 0.60),
    );
  }

  static double _hueDelta(double hueA, double hueB) {
    final diff = (hueA - hueB).abs();
    return diff > 180.0 ? 360.0 - diff : diff;
  }
}
