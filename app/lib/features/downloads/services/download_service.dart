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
import 'package:hoardlib/features/library/models/track.dart';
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

class const _ParsedExtractedFile({
  required final String path,
  required final String baseName,
  required final String normalizedStem,
  final int? trackNumber,
  final String? title,
  final String? normalizedTitle,
  final String? extension,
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
  static final RegExp _trackFileWithArtistPattern = RegExp(
    r'^(\d+)\.?\s*(.+?)\s+-\s+(.+)\.(mp3|flac|m4a|aac|ogg|opus|wav)$',
    caseSensitive: false,
  );
  static final RegExp _trackFilePattern = RegExp(
    r'^(\d+)\.?\s*(.+)\.(mp3|flac|m4a|aac|ogg|opus|wav)$',
    caseSensitive: false,
  );
  static final RegExp _coverFilePattern = RegExp(
    r'^cover\.(jpg|jpeg|png|webp|gif|bmp)$',
    caseSensitive: false,
  );
  static final RegExp _nonUnicodeWordPattern = RegExp(
    r'[^\p{L}\p{N}]',
    unicode: true,
  );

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

  /// Updates the persisted [listened] status for a downloaded album, if present.
  Future<bool> updateDownloadedAlbumListened(int albumId, bool listened) async {
    final current = getDownloadedAlbums();
    final index = current.indexWhere((a) => a.id == albumId);
    if (index < 0 || current[index].listened == listened) return false;
    current[index] = current[index].copyWith(listened: listened);
    await _saveDownloadedAlbums(current);
    return true;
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

      final updatedTracks = matchExtractedFilesToTracks(
        album.tracks,
        extractionResult.extractedFiles,
      );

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
        final baseName = _extractBaseName(filename);
        final coverMatch = _coverFilePattern.firstMatch(baseName);
        if (coverMatch != null) {
          final coverExt = coverMatch.group(1)!.toLowerCase();
          final coverPath = '$albumDirPath/cover.$coverExt';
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
          extractedFiles[filename] = trackFile.path;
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

  /// Matches extracted archive file paths to [tracks] using the server's filename conventions.
  @visibleForTesting
  static List<Track> matchExtractedFilesToTracks(
    List<Track> tracks,
    Map<String, String> extractedFiles,
  ) {
    if (tracks.isEmpty || extractedFiles.isEmpty) return tracks;

    final candidates = [
      for (final entry in extractedFiles.entries)
        if (!_coverFilePattern.hasMatch(_extractBaseName(entry.key)))
          _parseExtractedFile(entry.key, entry.value),
    ];
    if (candidates.isEmpty) return tracks;

    final matchedPaths = List<String?>.filled(tracks.length, null);
    final usedPaths = <String>{};

    void runPass(
      bool Function(Track track, _ParsedExtractedFile candidate) matches,
    ) {
      for (var i = 0; i < tracks.length; i++) {
        if (matchedPaths[i] != null) continue;
        final track = tracks[i];
        final trackExt = track.extension.toLowerCase();
        _ParsedExtractedFile? bestMatch;

        for (final candidate in candidates) {
          if (usedPaths.contains(candidate.path)) continue;
          if (!matches(track, candidate)) continue;
          if (bestMatch == null) {
            bestMatch = candidate;
            if (candidate.extension == trackExt) break;
          } else if (candidate.extension == trackExt) {
            bestMatch = candidate;
            break;
          }
        }

        if (bestMatch != null) {
          matchedPaths[i] = bestMatch.path;
          usedPaths.add(bestMatch.path);
        }
      }
    }

    // Pass 1: Exact trackNumber + case-insensitive title
    runPass(
      (track, candidate) =>
          track.trackNumber != null &&
          candidate.trackNumber == track.trackNumber &&
          candidate.title?.toLowerCase() == track.title.trim().toLowerCase(),
    );

    // Pass 2: trackNumber + Unicode-normalized title
    runPass((track, candidate) {
      if (track.trackNumber == null ||
          candidate.trackNumber != track.trackNumber) {
        return false;
      }
      final normTitle = _normalizeUnicode(track.title);
      return normTitle.isNotEmpty && candidate.normalizedTitle == normTitle;
    });

    // Pass 3: trackNumber only
    runPass(
      (track, candidate) =>
          track.trackNumber != null &&
          candidate.trackNumber == track.trackNumber,
    );

    // Pass 4: Unicode-safe title substring on stem (never match empty string)
    runPass((track, candidate) {
      final normTitle = _normalizeUnicode(track.title);
      return normTitle.isNotEmpty &&
          candidate.normalizedStem.contains(normTitle);
    });

    // Pass 5: Positional fallback
    final sortedPaths = [for (final c in candidates) c.path]..sort();
    for (var i = 0; i < tracks.length; i++) {
      if (matchedPaths[i] != null) continue;
      final trackNumber = tracks[i].trackNumber;
      String? fallbackPath;
      if (trackNumber != null) {
        final idx = trackNumber - 1;
        if (idx >= 0 &&
            idx < sortedPaths.length &&
            !usedPaths.contains(sortedPaths[idx])) {
          fallbackPath = sortedPaths[idx];
        }
      }
      fallbackPath ??= sortedPaths
          .where((path) => !usedPaths.contains(path))
          .firstOrNull;
      if (fallbackPath != null) {
        matchedPaths[i] = fallbackPath;
        usedPaths.add(fallbackPath);
      }
    }

    return [
      for (var i = 0; i < tracks.length; i++)
        tracks[i].copyWith(localFilePath: matchedPaths[i]),
    ];
  }

  static String _extractBaseName(String entryName) {
    final normalized = entryName.replaceAll('\\', '/');
    for (final segment in normalized.split('/').reversed) {
      if (segment.isNotEmpty) return segment;
    }
    return entryName;
  }

  static String _normalizeUnicode(String value) =>
      value.toLowerCase().replaceAll(_nonUnicodeWordPattern, '');

  static String _stripExtension(String baseName) {
    final dotIndex = baseName.lastIndexOf('.');
    return dotIndex > 0 ? baseName.substring(0, dotIndex) : baseName;
  }

  static _ParsedExtractedFile _parseExtractedFile(
    String entryName,
    String path,
  ) {
    final baseName = _extractBaseName(entryName);
    final normalizedStem = _normalizeUnicode(_stripExtension(baseName));

    final withArtistMatch = _trackFileWithArtistPattern.firstMatch(baseName);
    if (withArtistMatch != null) {
      final rawTitle = withArtistMatch.group(3)!.trim();
      return _ParsedExtractedFile(
        path: path,
        baseName: baseName,
        normalizedStem: normalizedStem,
        trackNumber: int.tryParse(withArtistMatch.group(1)!),
        title: rawTitle,
        normalizedTitle: _normalizeUnicode(rawTitle),
        extension: withArtistMatch.group(4)!.toLowerCase(),
      );
    }

    final trackMatch = _trackFilePattern.firstMatch(baseName);
    if (trackMatch != null) {
      final rawTitle = trackMatch.group(2)!.trim();
      return _ParsedExtractedFile(
        path: path,
        baseName: baseName,
        normalizedStem: normalizedStem,
        trackNumber: int.tryParse(trackMatch.group(1)!),
        title: rawTitle,
        normalizedTitle: _normalizeUnicode(rawTitle),
        extension: trackMatch.group(3)!.toLowerCase(),
      );
    }

    return _ParsedExtractedFile(
      path: path,
      baseName: baseName,
      normalizedStem: normalizedStem,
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
