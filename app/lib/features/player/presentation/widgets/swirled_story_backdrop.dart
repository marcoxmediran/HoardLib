import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// Fluid vortex-swirled and heavily blurred backdrop driven by a fragment shader.
///
/// Falls back to a multi-layer transformed and mirrored image stack while the
/// shader or decoded image is loading (or if fragment shaders are unavailable).
class SwirledStoryBackdrop extends StatefulWidget {
  const SwirledStoryBackdrop({super.key, required this.imageProvider});

  /// Asset path of the registered GLSL fragment shader.
  static const String shaderAssetPath = 'shaders/story_swirl_backdrop.frag';

  /// Post-swirl Gaussian blur sigma applied to the backdrop.
  static const double blurSigma = 60.0;

  /// Saturation boost multiplier keeping swirled colors vibrant through blur.
  static const double saturationBoost = 1.48;

  /// Downsampled texture size passed into the swirl fragment shader.
  static const int _sampleSize = 192;

  /// Key attached to the [CustomPaint] rendering the active swirl shader.
  static const Key shaderPaintKey = ValueKey<String>(
    'swirled_story_backdrop_shader',
  );

  final ImageProvider imageProvider;

  @override
  State<SwirledStoryBackdrop> createState() => _SwirledStoryBackdropState();
}

class _SwirledStoryBackdropState extends State<SwirledStoryBackdrop> {
  static ui.FragmentProgram? _cachedProgram;

  ui.FragmentShader? _shader;
  ImageStream? _imageStream;
  ImageStreamListener? _imageStreamListener;
  ImageInfo? _imageInfo;
  ImageProvider? _resolvedProvider;

  static Future<ui.FragmentProgram?> _loadFragmentProgram() async {
    try {
      return await ui.FragmentProgram.fromAsset(
        SwirledStoryBackdrop.shaderAssetPath,
      );
    } catch (_) {
      return null;
    }
  }

  @override
  void initState() {
    super.initState();
    final cached = _cachedProgram;
    if (cached != null) {
      _shader = cached.fragmentShader();
    } else {
      _initShader();
    }
  }

  Future<void> _initShader() async {
    final program = await _loadFragmentProgram();
    if (program != null) {
      _cachedProgram = program;
    }
    if (!mounted || program == null) return;
    setState(() {
      _shader = program.fragmentShader();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _resolveImageIfNeeded();
  }

  @override
  void didUpdateWidget(SwirledStoryBackdrop oldWidget) {
    super.didUpdateWidget(oldWidget);
    _resolveImageIfNeeded();
  }

  void _resolveImageIfNeeded() {
    if (_resolvedProvider == widget.imageProvider) return;

    _detachImageStream();
    _resolvedProvider = widget.imageProvider;

    final resized = ResizeImage(
      widget.imageProvider,
      width: SwirledStoryBackdrop._sampleSize,
      height: SwirledStoryBackdrop._sampleSize,
    );
    final stream = resized.resolve(createLocalImageConfiguration(context));
    final listener = ImageStreamListener(
      _handleImageFrame,
      onError: (_, _) {
        if (!mounted) return;
        _imageInfo?.dispose();
        setState(() {
          _imageInfo = null;
        });
      },
    );
    _imageStream = stream;
    _imageStreamListener = listener;
    stream.addListener(listener);
  }

  void _handleImageFrame(ImageInfo info, bool synchronousCall) {
    if (!mounted) {
      info.dispose();
      return;
    }
    final previous = _imageInfo;
    _imageInfo = info;
    previous?.dispose();
    if (!synchronousCall) {
      setState(() {});
    }
  }

  void _detachImageStream() {
    final stream = _imageStream;
    final listener = _imageStreamListener;
    if (stream != null && listener != null) {
      stream.removeListener(listener);
    }
    _imageStream = null;
    _imageStreamListener = null;
  }

  @override
  void dispose() {
    _detachImageStream();
    _imageInfo?.dispose();
    _imageInfo = null;
    _shader?.dispose();
    _shader = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final shader = _shader;
    final image = _imageInfo?.image;

    return ClipRect(
      child: Stack(
        fit: StackFit.expand,
        children: [
          ColorFiltered(
            colorFilter: ColorFilter.matrix(
              _saturationMatrix(SwirledStoryBackdrop.saturationBoost),
            ),
            child: ImageFiltered(
              imageFilter: ui.ImageFilter.blur(
                sigmaX: SwirledStoryBackdrop.blurSigma,
                sigmaY: SwirledStoryBackdrop.blurSigma,
                tileMode: ui.TileMode.mirror,
              ),
              child: shader != null && image != null
                  ? CustomPaint(
                      key: SwirledStoryBackdrop.shaderPaintKey,
                      painter: _SwirlBackdropPainter(
                        shader: shader,
                        image: image,
                      ),
                    )
                  : _buildFallbackLayers(widget.imageProvider),
            ),
          ),
          ColoredBox(color: Colors.black.withValues(alpha: 0.12)),
        ],
      ),
    );
  }

  Widget _buildFallbackLayers(ImageProvider provider) {
    return Stack(
      fit: StackFit.expand,
      children: [
        Transform.scale(
          scale: 1.9,
          child: Transform.rotate(
            angle: -0.55,
            child: Image(
              image: provider,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
            ),
          ),
        ),
        Opacity(
          opacity: 0.55,
          child: Transform.translate(
            offset: const Offset(42, -58),
            child: Transform.scale(
              scale: 2.2,
              child: Transform.rotate(
                angle: 1.65,
                child: Image(
                  image: provider,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                ),
              ),
            ),
          ),
        ),
        Opacity(
          opacity: 0.45,
          child: Transform.translate(
            offset: const Offset(-48, 72),
            child: Transform.flip(
              flipX: true,
              child: Transform.scale(
                scale: 2.3,
                child: Transform.rotate(
                  angle: -2.35,
                  child: Image(
                    image: provider,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => const SizedBox.shrink(),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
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
}

class _SwirlBackdropPainter extends CustomPainter {
  const _SwirlBackdropPainter({required this.shader, required this.image});

  final ui.FragmentShader shader;
  final ui.Image image;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    shader.setFloat(0, size.width);
    shader.setFloat(1, size.height);
    shader.setImageSampler(0, image, filterQuality: ui.FilterQuality.medium);

    canvas.drawRect(Offset.zero & size, Paint()..shader = shader);
  }

  @override
  bool shouldRepaint(_SwirlBackdropPainter oldDelegate) =>
      oldDelegate.shader != shader || oldDelegate.image != image;
}
