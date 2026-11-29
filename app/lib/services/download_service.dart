import 'dart:io';
import 'package:archive/archive_io.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:hoardlib/core/network/api_client.dart';
import 'package:hoardlib/models/album.dart';
import 'package:hoardlib/models/download_item.dart';
import 'package:hoardlib/services/storage_service.dart';

class _ExtractZipArgs {
  final String zipPath;
  final String albumDirPath;
  final String tracksSubdirPath;

  const _ExtractZipArgs({
    required this.zipPath,
    required this.albumDirPath,
    required this.tracksSubdirPath,
  });
}

class _ExtractedArchiveResult {
  final String? localCoverPath;
  final Map<String, String> extractedFiles;

  const _ExtractedArchiveResult({
    required this.localCoverPath,
    required this.extractedFiles,
  });
}

_ExtractedArchiveResult _extractZipInIsolate(_ExtractZipArgs args) {
  return DownloadService._extractZipToDisk(
    args.zipPath,
    args.albumDirPath,
    args.tracksSubdirPath,
  );
}

class DownloadService {
  final StorageService _storageService;
  final Dio _downloadDio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 60),
    ),
  );

  DownloadService(this._storageService);

  Future<String> _getAlbumsDirectoryPath() async {
    final appDocDir = await getApplicationDocumentsDirectory();
    final albumsDir = Directory('${appDocDir.path}/hoardlib/albums');
    if (!await albumsDir.exists()) {
      await albumsDir.create(recursive: true);
    }
    return albumsDir.path;
  }

  Future<void> downloadAndExtractAlbum({
    required Album album,
    required ApiClient apiClient,
    required void Function(DownloadItem item) onProgress,
  }) async {
    DownloadItem currentItem = DownloadItem(
      album: album,
      status: DownloadStatus.downloading,
      progress: 0.0,
    );
    onProgress(currentItem);

    final basePath = await _getAlbumsDirectoryPath();
    final albumDir = Directory('$basePath/${album.id}');
    if (!await albumDir.exists()) {
      await albumDir.create(recursive: true);
    }

    final tempZipFile = File('${albumDir.path}/temp_album.zip');

    try {
      final downloadUrl = apiClient.resolveUrl(album.downloadUrl);
      debugPrint('[DownloadService] Starting download: $downloadUrl');

      await _downloadDio.download(
        downloadUrl,
        tempZipFile.path,
        onReceiveProgress: (received, total) {
          if (total > 0) {
            final progress = received / total;
            currentItem = currentItem.copyWith(
              progress: progress.clamp(0.0, 0.95),
              isIndeterminate: false,
              receivedBytes: received,
              totalBytes: total,
            );
            onProgress(currentItem);
          } else {
            currentItem = currentItem.copyWith(
              isIndeterminate: true,
              receivedBytes: received,
              totalBytes: 0,
            );
            onProgress(currentItem);
          }
        },
      );

      // Extraction phase (streamed on a background isolate to avoid OOM/UI freeze)
      currentItem = currentItem.copyWith(
        status: DownloadStatus.extracting,
        progress: 0.96,
        isIndeterminate: true,
      );
      onProgress(currentItem);

      final zipPath = tempZipFile.path;
      final albumDirPath = albumDir.path;
      final tracksSubdirPath = '${albumDir.path}/tracks';

      final extractionResult = await compute(
        _extractZipInIsolate,
        _ExtractZipArgs(
          zipPath: zipPath,
          albumDirPath: albumDirPath,
          tracksSubdirPath: tracksSubdirPath,
        ),
      );

      final localCoverPath = extractionResult.localCoverPath;
      final extractedFiles = extractionResult.extractedFiles;

      // Delete temporary zip
      if (await tempZipFile.exists()) {
        await tempZipFile.delete();
      }

      // Map local paths back to tracks
      final updatedTracks = album.tracks.map((track) {
        String? matchedPath;
        // Search by title or track number
        for (final entry in extractedFiles.entries) {
          final fname = entry.key;
          final sanitizedTitle = track.title.toLowerCase().replaceAll(
            RegExp(r'[^a-z0-9]'),
            '',
          );
          final sanitizedFname = fname.replaceAll(RegExp(r'[^a-z0-9]'), '');

          if (sanitizedFname.contains(sanitizedTitle) ||
              (track.trackNumber != null &&
                  fname.startsWith(
                    track.trackNumber.toString().padLeft(2, '0'),
                  ))) {
            matchedPath = entry.value;
            break;
          }
        }
        // Fallback: match by index if tracks order matches
        if (matchedPath == null && extractedFiles.isNotEmpty) {
          final values = extractedFiles.values.toList()..sort();
          final idx =
              track.trackNumber != null &&
                  track.trackNumber! - 1 < values.length &&
                  track.trackNumber! - 1 >= 0
              ? track.trackNumber! - 1
              : 0;
          if (idx < values.length) {
            matchedPath = values[idx];
          }
        }

        return track.copyWith(localFilePath: matchedPath);
      }).toList();

      final updatedAlbum = album.copyWith(
        isDownloaded: true,
        localCoverPath: localCoverPath,
        tracks: updatedTracks,
      );

      await _storageService.addDownloadedAlbum(updatedAlbum);

      currentItem = currentItem.copyWith(
        album: updatedAlbum,
        status: DownloadStatus.completed,
        progress: 1.0,
        isIndeterminate: false,
        completedAt: DateTime.now(),
      );
      onProgress(currentItem);
    } catch (e, stackTrace) {
      debugPrint('[DownloadService] Download/extract failed: $e\n$stackTrace');
      if (await tempZipFile.exists()) {
        await tempZipFile.delete();
      }
      currentItem = currentItem.copyWith(
        status: DownloadStatus.failed,
        isIndeterminate: false,
        errorMessage: _formatDownloadError(e),
      );
      onProgress(currentItem);
    }
  }

  static _ExtractedArchiveResult _extractZipToDisk(
    String zipPath,
    String albumDirPath,
    String tracksSubdirPath,
  ) {
    final tracksDir = Directory(tracksSubdirPath);
    if (!tracksDir.existsSync()) {
      tracksDir.createSync(recursive: true);
    }
    final canonicalTracksRoot = tracksDir.resolveSymbolicLinksSync();

    String? localCoverPath;
    final extractedFiles = <String, String>{};

    final input = InputFileStream(zipPath);
    try {
      final archive = ZipDecoder().decodeStream(input);
      for (final file in archive) {
        if (!file.isFile) continue;

        final filename = file.name;
        final lowerName = filename.toLowerCase();
        if (lowerName.endsWith('cover.jpg') ||
            lowerName.endsWith('cover.jpeg') ||
            lowerName.endsWith('cover.png')) {
          final coverPath = '$albumDirPath/cover.jpg';
          final output = OutputFileStream(coverPath);
          try {
            file.writeContent(output);
          } finally {
            output.closeSync();
          }
          localCoverPath = coverPath;
        } else {
          final trackFile = File('$tracksSubdirPath/$filename');
          trackFile.parent.createSync(recursive: true);
          final resolvedParent = trackFile.parent.resolveSymbolicLinksSync();
          if (resolvedParent != canonicalTracksRoot &&
              !resolvedParent.startsWith('$canonicalTracksRoot/')) {
            continue;
          }
          final output = OutputFileStream(trackFile.path);
          try {
            file.writeContent(output);
          } finally {
            output.closeSync();
          }
          extractedFiles[lowerName] = trackFile.path;
        }
      }
    } finally {
      input.closeSync();
    }

    return _ExtractedArchiveResult(
      localCoverPath: localCoverPath,
      extractedFiles: extractedFiles,
    );
  }

  static String _formatDownloadError(Object error) {
    if (error is DioException) {
      switch (error.type) {
        case DioExceptionType.connectionTimeout:
          return 'Connection timed out while contacting the server.';
        case DioExceptionType.receiveTimeout:
          return 'Download stalled (no data received for 60 seconds).';
        case DioExceptionType.sendTimeout:
          return 'Request timed out while sending data.';
        case DioExceptionType.badResponse:
          final code = error.response?.statusCode;
          return 'Server returned HTTP ${code ?? 'error'}.';
        case DioExceptionType.connectionError:
          return 'Network connection error.';
        default:
          return error.message ?? 'Download failed.';
      }
    }
    return error.toString();
  }

  Future<void> deleteDownloadedAlbum(int albumId) async {
    final basePath = await _getAlbumsDirectoryPath();
    final albumDir = Directory('$basePath/$albumId');
    if (await albumDir.exists()) {
      await albumDir.delete(recursive: true);
    }
    await _storageService.removeDownloadedAlbum(albumId);
  }

  Future<int> getTotalStorageUsageBytes() async {
    final basePath = await _getAlbumsDirectoryPath();
    final dir = Directory(basePath);
    if (!await dir.exists()) return 0;

    var totalBytes = 0;
    try {
      await for (final entity in dir.list(
        recursive: true,
        followLinks: false,
      )) {
        if (entity is File) {
          totalBytes += await entity.length();
        }
      }
    } catch (_) {}
    return totalBytes;
  }
}
