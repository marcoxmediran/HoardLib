import 'package:flutter/material.dart';
import 'package:hoardlib/features/library/models/album.dart';
import 'package:hoardlib/features/library/models/track.dart';
import 'package:hoardlib/features/player/models/story_palette.dart';

/// Fixed 9:16 story card layout showing album art, track metadata, and HoardLib branding.
class StoryCardWidget extends StatelessWidget {
  const StoryCardWidget({
    super.key,
    required this.track,
    required this.album,
    required this.palette,
    this.coverImageProvider,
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

  @override
  Widget build(BuildContext context) {
    final artistText = track.resolveArtistName(album.artistName);
    final albumLine = album.year != null
        ? '${album.title} • ${album.year}'
        : album.title;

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
          Center(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(32, 76, 32, 84),
              child: AnimatedContainer(
                duration: _animationDuration,
                curve: Curves.easeOutCubic,
                decoration: BoxDecoration(
                  color: palette.cardSurface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: palette.cardBorder),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.45),
                      blurRadius: 32,
                      offset: const Offset(0, 16),
                    ),
                  ],
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(8),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.35),
                              blurRadius: 20,
                              offset: const Offset(0, 10),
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
                      const SizedBox(height: 18),
                      Text(
                        track.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          height: 1.2,
                          color: palette.onBackgroundPrimary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        artistText,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w500,
                          color: palette.onBackgroundSecondary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        albumLine,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w400,
                          color: palette.onBackgroundMuted,
                        ),
                      ),
                      const SizedBox(height: 20),
                      Row(
                        children: [
                          Image.asset(
                            'assets/icon/app_icon_monochrome.png',
                            width: 20,
                            height: 20,
                            color: palette.onBackgroundSecondary,
                            colorBlendMode: BlendMode.srcIn,
                            errorBuilder: (_, _, _) => Icon(
                              Icons.album_rounded,
                              size: 18,
                              color: palette.onBackgroundSecondary,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'HoardLib',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.4,
                              color: palette.onBackgroundSecondary,
                            ),
                          ),
                          const Spacer(),
                          if (track.extension.trim().isNotEmpty)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.08),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: palette.cardBorder),
                              ),
                              child: Text(
                                track.extension.trim().toUpperCase(),
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: 0.8,
                                  color: palette.onBackgroundMuted,
                                ),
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

  Widget _buildArtFallback() {
    return Container(
      color: Colors.white.withValues(alpha: 0.08),
      child: Center(
        child: Icon(
          Icons.music_note_rounded,
          size: 72,
          color: palette.onBackgroundMuted,
        ),
      ),
    );
  }
}
