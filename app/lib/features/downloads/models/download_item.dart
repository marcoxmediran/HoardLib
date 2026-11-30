import 'package:hoardlib/features/library/models/album.dart';

enum DownloadStatus { idle, downloading, extracting, completed, failed }

/// Tracks the download and extraction progress for an [Album].
class const DownloadItem({
  required final Album album,
  final DownloadStatus status = DownloadStatus.idle,
  final double progress = 0.0,
  final bool isIndeterminate = false,
  final int receivedBytes = 0,
  final int totalBytes = 0,
  final String? errorMessage,
  final DateTime? completedAt,
}) {
  /// Integer percentage (0–100) derived from [progress].
  int get progressPercent => (progress * 100).toInt();

  /// Returns a copy of this download item with the specified fields updated.
  DownloadItem copyWith({
    Album? album,
    DownloadStatus? status,
    double? progress,
    bool? isIndeterminate,
    int? receivedBytes,
    int? totalBytes,
    String? errorMessage,
    DateTime? completedAt,
  }) {
    return DownloadItem(
      album: album ?? this.album,
      status: status ?? this.status,
      progress: progress ?? this.progress,
      isIndeterminate: isIndeterminate ?? this.isIndeterminate,
      receivedBytes: receivedBytes ?? this.receivedBytes,
      totalBytes: totalBytes ?? this.totalBytes,
      errorMessage: errorMessage ?? this.errorMessage,
      completedAt: completedAt ?? this.completedAt,
    );
  }
}
