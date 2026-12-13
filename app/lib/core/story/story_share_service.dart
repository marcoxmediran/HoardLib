import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// Captures a story card widget to PNG and shares it via the platform share sheet.
class StoryShareService {
  const StoryShareService();

  static const String _filePrefix = 'hoardlib_story_';

  /// Rasterizes the widget identified by [boundaryKey] into PNG bytes.
  Future<Uint8List> captureWidget(
    GlobalKey boundaryKey, {
    double pixelRatio = 3.0,
  }) async {
    final renderObject = boundaryKey.currentContext?.findRenderObject();
    if (renderObject is! RenderRepaintBoundary) {
      throw StateError('Story card render boundary is not available.');
    }

    final image = await renderObject.toImage(pixelRatio: pixelRatio);
    try {
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) {
        throw StateError('Failed to encode story card image to PNG.');
      }
      return byteData.buffer.asUint8List();
    } finally {
      image.dispose();
    }
  }

  /// Writes [pngBytes] to a temporary cache file and invokes the native share UI.
  Future<void> shareStoryImage({
    required Uint8List pngBytes,
    required String subject,
    String filePrefix = _filePrefix,
  }) async {
    final tempDir = await getTemporaryDirectory();
    await _cleanupStaleStoryFiles(tempDir, filePrefix);

    final file = File(
      '${tempDir.path}/$filePrefix${DateTime.now().millisecondsSinceEpoch}.png',
    );
    await file.writeAsBytes(pngBytes, flush: true);

    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: 'image/png')],
        subject: subject,
      ),
    );
  }

  Future<void> _cleanupStaleStoryFiles(
    Directory tempDir,
    String filePrefix,
  ) async {
    try {
      await for (final entity in tempDir.list(followLinks: false)) {
        if (entity is! File) continue;
        final fileName = entity.uri.pathSegments.isNotEmpty
            ? entity.uri.pathSegments.last
            : '';
        if (fileName.startsWith(filePrefix) && fileName.endsWith('.png')) {
          try {
            await entity.delete();
          } catch (_) {
            // Best-effort cleanup of previous exports.
          }
        }
      }
    } catch (_) {
      // Ignore directory listing errors.
    }
  }
}
