import 'package:hoardlib/models/album.dart';

enum DownloadStatus { idle, downloading, extracting, completed, failed }

class DownloadItem {
  final Album album;
  final DownloadStatus status;
  final double progress; // 0.0 to 1.0
  final bool isIndeterminate;
  final int receivedBytes;
  final int totalBytes;
  final String? errorMessage;
  final DateTime? completedAt;

  const DownloadItem({
    required this.album,
    this.status = DownloadStatus.idle,
    this.progress = 0.0,
    this.isIndeterminate = false,
    this.receivedBytes = 0,
    this.totalBytes = 0,
    this.errorMessage,
    this.completedAt,
  });

  int get progressPercent => (progress * 100).toInt();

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
