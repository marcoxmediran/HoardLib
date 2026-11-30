import 'dart:convert';
import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:hoardlib/core/constants/app_constants.dart';
import 'package:hoardlib/core/network/api_client.dart';
import 'package:hoardlib/core/storage/storage_service.dart';
import 'package:hoardlib/features/downloads/models/download_item.dart';
import 'package:hoardlib/features/library/models/album.dart';
import 'package:path_provider/path_provider.dart';

class const _ExtractZipArgs({
  required final String zipPath,
  required final String albumDirPath,
  required final String tracksSubdirPath,
});

class const _ExtractedArchiveResult({
  required final String? localCoverPath,
  required final Map<String, String> extractedFiles,
});

_ExtractedArchiveResult _extractZipInIsolate(_ExtractZipArgs args) {
  return DownloadService._extractZipToDisk(
    args.zipPath,
    args.albumDirPath,
    args.tracksSubdirPath,
  );
}

/// Handles downloading, extracting, indexing, and deleting offline album archives.
class DownloadService(final StorageService _storageService) {
  final Dio _downloadDio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 60),
    ),
  );

  /// Reads the persisted list of downloaded albums from [StorageService].
  List<Album> getDownloadedAlbums() {
    final raw = _storageService.getString(AppConstants.keyDownloadedAlbums);
    if (raw == null || raw.isEmpty) return [];
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .map((item) => Album.fromJson(item as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> _saveDownloadedAlbums(List<Album> albums) async {
    final raw = jsonEncode(albums.map((a) => a.toJson()).toList());
    await _storageService.setString(AppConstants.keyDownloadedAlbums, raw);
  }

  Future<void> _addDownloadedAlbum(Album album) async {
    final current = getDownloadedAlbums();
    final index = current.indexWhere((a) => a.id == album.id);
    if (index >= 0) {
      current[index] = album;
    } else {
      current.add(album);
    }
    await _saveDownloadedAlbums(current);
  }

  Future<void> _removeDownloadedAlbum(int albumId) async {
    final current = getDownloadedAlbums()..removeWhere((a) => a.id == albumId);
    await _saveDownloadedAlbums(current);
  }

  Future<String> _getAlbumsDirectoryPath() async {
    final appDocDir = await getApplicationDocumentsDirectory();
    final albumsDir = Directory('${appDocDir.path}/hoardlib/albums');
    if (!await albumsDir.exists()) {
      await albumsDir.create(recursive: true);
    }
    return albumsDir.path;
  }

  /// Downloads and extracts [album] as a zip archive, reporting progress via [onProgress].
  Future<void> downloadAndExtractAlbum({
    required Album album,
    required ApiClient apiClient,
    required void Function(DownloadItem item) onProgress,
  }) async {
    var currentItem = DownloadItem(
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
          } else {
            currentItem = currentItem.copyWith(
              isIndeterminate: true,
              receivedBytes: received,
              totalBytes: 0,
            );
          }
          onProgress(currentItem);
        },
      );

      // Extraction phase (streamed on a background isolate to avoid OOM/UI freeze)
      currentItem = currentItem.copyWith(
        status: DownloadStatus.extracting,
        progress: 0.96,
        isIndeterminate: true,
      );
      onProgress(currentItem);

      final extractionResult = await compute(
        _extractZipInIsolate,
        _ExtractZipArgs(
          zipPath: tempZipFile.path,
          albumDirPath: albumDir.path,
          tracksSubdirPath: '${albumDir.path}/tracks',
        ),
      );

      if (await tempZipFile.exists()) {
        await tempZipFile.delete();
      }

      final extractedFiles = extractionResult.extractedFiles;
      final updatedTracks = album.tracks.map((track) {
        String? matchedPath;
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
        localCoverPath: extractionResult.localCoverPath,
        tracks: updatedTracks,
      );

      await _addDownloadedAlbum(updatedAlbum);

      currentItem = currentItem.copyWith(
        album: updatedAlbum,
        status: DownloadStatus.completed,
        progress: 1.0,
        isIndeterminate: false,
        completedAt: DateTime.now(),
      );
      onProgress(currentItem);
    } catch (e) {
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
      return switch (error.type) {
        DioExceptionType.connectionTimeout =>
          'Connection timed out while contacting the server.',
        DioExceptionType.receiveTimeout =>
          'Download stalled (no data received for 60 seconds).',
        DioExceptionType.sendTimeout => 'Request timed out while sending data.',
        DioExceptionType.badResponse =>
          'Server returned HTTP ${error.response?.statusCode ?? 'error'}.',
        DioExceptionType.connectionError => 'Network connection error.',
        _ => error.message ?? 'Download failed.',
      };
    }
    return error.toString();
  }

  /// Deletes the offline files and index entry for [albumId].
  Future<void> deleteDownloadedAlbum(int albumId) async {
    final basePath = await _getAlbumsDirectoryPath();
    final albumDir = Directory('$basePath/$albumId');
    if (await albumDir.exists()) {
      await albumDir.delete(recursive: true);
    }
    await _removeDownloadedAlbum(albumId);
  }

  /// Calculates total local storage used by all downloaded albums in bytes.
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
