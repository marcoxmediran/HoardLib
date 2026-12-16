import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:hoardlib/features/library/models/album.dart';
import 'package:hoardlib/features/library/models/track.dart';
import 'package:hoardlib/core/story/story_palette.dart';

/// Fixed 9:16 story card layout showing album art, track title/artist, and HoardLib branding.
class StoryCardWidget extends StatelessWidget {
  const StoryCardWidget({
    super.key,
    required this.track,
    required this.album,
    required this.palette,
    this.coverImageProvider,
    this.displayTitle,
    this.displayArtist,
  });

  /// Logical width matching 1080px when rasterized at 3.0x pixel ratio.
  static const double logicalWidth = 360;

  /// Logical height matching 1920px when rasterized at 3.0x pixel ratio.
  static const double logicalHeight = 640;

  static const Duration _animationDuration = Duration(milliseconds: 350);

  final Track track;
  final Album album;
  final StoryPalette palette;
  final ImageProvider? coverImageProvider;
  final String? displayTitle;
  final String? displayArtist;

  @override
  Widget build(BuildContext context) {
    final titleText = (displayTitle != null && displayTitle!.trim().isNotEmpty)
        ? displayTitle!.trim()
        : track.title;
    final artistText =
        (displayArtist != null && displayArtist!.trim().isNotEmpty)
        ? displayArtist!.trim()
        : track.resolveArtistName(album.artistName);

    return SizedBox(
      width: logicalWidth,
      height: logicalHeight,
      child: Stack(
        fit: StackFit.expand,
        children: [
          AnimatedContainer(
            duration: _animationDuration,
            curve: Curves.easeOutCubic,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: const [0.0, 0.5, 1.0],
                colors: [
                  palette.gradientTop,
                  palette.gradientMiddle,
                  palette.gradientBottom,
                ],
              ),
            ),
          ),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(0, -0.2),
                  radius: 0.85,
                  colors: [palette.ambientGlow, Colors.transparent],
                ),
              ),
            ),
          ),
          if (coverImageProvider != null)
            Positioned.fill(child: _buildSwirledBackdrop(coverImageProvider!)),
          Center(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(48, 76, 48, 84),
              child: AnimatedContainer(
                duration: _animationDuration,
                curve: Curves.easeOutCubic,
                decoration: BoxDecoration(
                  color: palette.cardSurface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: palette.cardBorder),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.16),
                      blurRadius: 24,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: Colors.black.withValues(alpha: 0.06),
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.10),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: AspectRatio(
                            aspectRatio: 1,
                            child: coverImageProvider != null
                                ? Image(
                                    image: coverImageProvider!,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, _, _) =>
                                        _buildArtFallback(),
                                  )
                                : _buildArtFallback(),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        titleText,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          height: 1.15,
                          letterSpacing: -0.2,
                          color: palette.onCardPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        artistText,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w500,
                          height: 1.2,
                          color: palette.onCardSecondary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Image.asset(
                            'assets/icon/app_icon_monochrome.png',
                            width: 14,
                            height: 14,
                            color: palette.onCardMuted,
                            colorBlendMode: BlendMode.srcIn,
                            errorBuilder: (_, _, _) => Icon(
                              Icons.album_rounded,
                              size: 14,
                              color: palette.onCardMuted,
                            ),
                          ),
                          const SizedBox(width: 3),
                          Text(
                            'HoardLib',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.3,
                              color: palette.onCardMuted,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSwirledBackdrop(ImageProvider provider) {
    return ClipRect(
      child: Stack(
        fit: StackFit.expand,
        children: [
          ColorFiltered(
            colorFilter: ColorFilter.matrix(_saturationMatrix(1.35)),
            child: ImageFiltered(
              imageFilter: ui.ImageFilter.blur(
                sigmaX: 44,
                sigmaY: 44,
                tileMode: ui.TileMode.mirror,
              ),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Transform.scale(
                    scale: 1.85,
                    child: Transform.rotate(
                      angle: -0.45,
                      child: Image(
                        image: provider,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => const SizedBox.shrink(),
                      ),
                    ),
                  ),
                  Opacity(
                    opacity: 0.5,
                    child: Transform.translate(
                      offset: const Offset(36, 64),
                      child: Transform.scale(
                        scale: 2.1,
                        child: Transform.rotate(
                          angle: 2.2,
                          child: Image(
                            image: provider,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => const SizedBox.shrink(),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          ColoredBox(color: Colors.black.withValues(alpha: 0.10)),
        ],
      ),
    );
  }

  static List<double> _saturationMatrix(double saturation) {
    final invSat = 1 - saturation;
    final r = 0.2126 * invSat;
    final g = 0.7152 * invSat;
    final b = 0.0722 * invSat;
    return [
      r + saturation,
      g,
      b,
      0,
      0,
      r,
      g + saturation,
      b,
      0,
      0,
      r,
      g,
      b + saturation,
      0,
      0,
      0,
      0,
      0,
      1,
      0,
    ];
  }

  Widget _buildArtFallback() {
    return Container(
      color: const Color(0xFFEAECEF),
      child: Center(
        child: Icon(
          Icons.music_note_rounded,
          size: 72,
          color: palette.onCardMuted,
        ),
      ),
    );
  }
}
